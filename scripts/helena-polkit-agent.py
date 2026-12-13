#!/usr/bin/env python3
"""Native Polkit authentication agent for Helena Desktop.

Implements org.freedesktop.PolicyKit1.AuthenticationAgent on the system bus
and delegates password prompts to helena-shell-rs so system elevation dialogs
appear centered in Helena's frosted-glass UI.
"""

import fcntl
import json
import os
import pwd
import secrets
import signal
import socket
import subprocess
import sys
import threading
import time

import gi

gi.require_version("Gio", "2.0")
gi.require_version("GLib", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

OBJECT_PATH = "/org/helena/PolicyKit1/AuthenticationAgent"
IFACE_NAME = "org.freedesktop.PolicyKit1.AuthenticationAgent"
HELPER_BIN = "/usr/lib/polkit-1/polkit-agent-helper-1"
MAX_ATTEMPTS = 3
PROMPT_TIMEOUT_SECS = 120.0

INTROSPECTION_XML = f"""
<node>
  <interface name="{IFACE_NAME}">
    <method name="BeginAuthentication">
      <arg type="s" name="action_id" direction="in"/>
      <arg type="s" name="message" direction="in"/>
      <arg type="s" name="icon_name" direction="in"/>
      <arg type="a{{ss}}" name="details" direction="in"/>
      <arg type="s" name="cookie" direction="in"/>
      <arg type="a(sa{{sv}})" name="identities" direction="in"/>
    </method>
    <method name="CancelAuthentication">
      <arg type="s" name="cookie" direction="in"/>
    </method>
  </interface>
</node>
"""


def runtime_dir() -> str:
    return os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"


LOG_PATH = os.path.join(runtime_dir(), "helena-polkit-agent.log")


def log_msg(msg: str) -> None:
    ts = time.strftime("%Y-%m-%d %H:%M:%S")
    line = f"[{ts}] {msg}\n"
    try:
        with open(LOG_PATH, "a", encoding="utf-8") as fh:
            fh.write(line)
    except OSError:
        pass


def resolve_session_id(bus: Gio.DBusConnection) -> str:
    env_sid = os.environ.get("XDG_SESSION_ID", "").strip()
    if env_sid:
        return env_sid

    try:
        res = bus.call_sync(
            "org.freedesktop.login1",
            "/org/freedesktop/login1",
            "org.freedesktop.login1.Manager",
            "GetSessionByPID",
            GLib.Variant("(u)", (os.getpid(),)),
            GLib.VariantType("(o)"),
            Gio.DBusCallFlags.NONE,
            5000,
            None,
        )
        sess_obj = res.unpack()[0]
        prop = bus.call_sync(
            "org.freedesktop.login1",
            sess_obj,
            "org.freedesktop.DBus.Properties",
            "Get",
            GLib.Variant("(ss)", ("org.freedesktop.login1.Session", "Id")),
            GLib.VariantType("(v)"),
            Gio.DBusCallFlags.NONE,
            5000,
            None,
        )
        sid = str(prop.unpack()[0]).strip()
        if sid:
            return sid
    except Exception as exc:
        log_msg(f"GetSessionByPID failed: {exc}")

    # Fallback: first active graphical session owned by current user
    uid = os.getuid()
    try:
        res = bus.call_sync(
            "org.freedesktop.login1",
            "/org/freedesktop/login1",
            "org.freedesktop.login1.Manager",
            "ListSessions",
            None,
            GLib.VariantType("(a(susso))"),
            Gio.DBusCallFlags.NONE,
            5000,
            None,
        )
        sessions = res.unpack()[0]
        for sid, s_uid, _user, _seat, sess_obj in sessions:
            if s_uid == uid and sid:
                return sid
    except Exception as exc:
        log_msg(f"ListSessions fallback failed: {exc}")

    return ""


def pick_username(identities) -> str:
    my_uid = os.getuid()
    fallback = None
    for kind, props in identities:
        if kind != "unix-user":
            continue
        uid_val = props.get("uid")
        if uid_val is None:
            continue
        try:
            uid_int = int(uid_val)
            name = pwd.getpwuid(uid_int).pw_name
        except Exception:
            continue
        if uid_int == my_uid:
            return name
        if fallback is None:
            fallback = name
    return fallback or pwd.getpwuid(my_uid).pw_name


def send_shell_command(line: str) -> bool:
    sock_path = os.path.join(runtime_dir(), "helena-shell.sock")
    if not os.path.exists(sock_path):
        return False
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
            sock.settimeout(2.0)
            sock.connect(sock_path)
            sock.sendall((line + "\n").encode("utf-8"))
            sock.recv(64)
        return True
    except OSError as exc:
        log_msg(f"Failed sending command to helena-shell.sock: {exc}")
        return False


def prompt_via_shell(
    cookie: str,
    message: str,
    user: str,
    prompt_text: str,
    error_text: str,
    echo_on: bool,
    cancel_ev: threading.Event,
) -> tuple[bool, str]:
    reply_sock_path = os.path.join(
        runtime_dir(), f"helena-polkit-{os.getpid()}-{secrets.token_hex(6)}.sock"
    )
    try:
        if os.path.exists(reply_sock_path):
            os.unlink(reply_sock_path)
    except OSError:
        pass

    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    try:
        srv.bind(reply_sock_path)
        os.chmod(reply_sock_path, 0o600)
        srv.listen(1)
        srv.settimeout(0.25)

        payload = json.dumps(
            {
                "reply_sock": reply_sock_path,
                "cookie": cookie,
                "message": message,
                "user": user,
                "prompt": prompt_text,
                "error": error_text,
                "echo_on": echo_on,
            },
            separators=(",", ":"),
        )
        if not send_shell_command(f"polkit-prompt {payload}"):
            return False, ""

        deadline = time.monotonic() + PROMPT_TIMEOUT_SECS
        while not cancel_ev.is_set() and time.monotonic() < deadline:
            try:
                conn, _ = srv.accept()
            except socket.timeout:
                continue
            with conn:
                conn.settimeout(2.0)
                chunks = []
                while True:
                    data = conn.recv(4096)
                    if not data:
                        break
                    chunks.append(data)
                    if b"\n" in data:
                        break
                raw = b"".join(chunks).decode("utf-8", errors="replace").strip()
                if not raw:
                    return False, ""
                try:
                    parsed = json.loads(raw)
                except json.JSONDecodeError:
                    return False, ""
                return bool(parsed.get("ok", False)), str(parsed.get("password", ""))
        return False, ""
    finally:
        try:
            srv.close()
        except OSError:
            pass
        try:
            if os.path.exists(reply_sock_path):
                os.unlink(reply_sock_path)
        except OSError:
            pass


class ActiveAuth:
    def __init__(self, cookie: str):
        self.cookie = cookie
        self.cancel_ev = threading.Event()
        self.lock = threading.Lock()
        self.proc = None

    def set_proc(self, proc) -> None:
        with self.lock:
            self.proc = proc

    def cancel(self) -> None:
        self.cancel_ev.set()
        with self.lock:
            proc = self.proc
        if proc is not None and proc.poll() is None:
            try:
                proc.terminate()
            except OSError:
                pass
        send_shell_command(f"polkit-cancel {self.cookie}")


class HelenaPolkitAgent:
    def __init__(self, bus: Gio.DBusConnection):
        self.bus = bus
        self.active_lock = threading.Lock()
        self.active: dict[str, ActiveAuth] = {}
        self.reg_id = 0
        self.registered = False
        self.session_id = ""
        self.locale = (
            os.environ.get("LC_ALL")
            or os.environ.get("LC_MESSAGES")
            or os.environ.get("LANG")
            or "en_US.UTF-8"
        )

    def start(self) -> None:
        node_info = Gio.DBusNodeInfo.new_for_xml(INTROSPECTION_XML)
        iface_info = node_info.lookup_interface(IFACE_NAME)
        self.reg_id = self.bus.register_object(
            OBJECT_PATH,
            iface_info,
            self._on_method_call,
            None,
            None,
        )
        self.session_id = resolve_session_id(self.bus)
        if not self.session_id:
            raise RuntimeError("Could not determine active logind session ID")

        subject = (
            "unix-session",
            {"session-id": GLib.Variant("s", self.session_id)},
        )
        for attempt in range(5):
            try:
                self.bus.call_sync(
                    "org.freedesktop.PolicyKit1",
                    "/org/freedesktop/PolicyKit1/Authority",
                    "org.freedesktop.PolicyKit1.Authority",
                    "RegisterAuthenticationAgent",
                    GLib.Variant("((sa{sv})ss)", (subject, self.locale, OBJECT_PATH)),
                    None,
                    Gio.DBusCallFlags.NONE,
                    5000,
                    None,
                )
                break
            except Exception as exc:
                if "already exists" in str(exc) and attempt < 4:
                    time.sleep(0.25)
                    continue
                raise
        self.registered = True
        log_msg(
            f"Registered Polkit authentication agent on session {self.session_id} ({OBJECT_PATH})"
        )

    def stop(self) -> None:
        with self.active_lock:
            items = list(self.active.values())
        for auth in items:
            auth.cancel()
        if self.registered:
            try:
                subject = (
                    "unix-session",
                    {"session-id": GLib.Variant("s", self.session_id)},
                )
                self.bus.call_sync(
                    "org.freedesktop.PolicyKit1",
                    "/org/freedesktop/PolicyKit1/Authority",
                    "org.freedesktop.PolicyKit1.Authority",
                    "UnregisterAuthenticationAgent",
                    GLib.Variant("((sa{sv})s)", (subject, OBJECT_PATH)),
                    None,
                    Gio.DBusCallFlags.NONE,
                    2000,
                    None,
                )
            except Exception:
                pass
            self.registered = False
        if self.reg_id:
            try:
                self.bus.unregister_object(self.reg_id)
            except Exception:
                pass
            self.reg_id = 0

    def _on_method_call(
        self,
        _connection,
        _sender,
        _object_path,
        _interface_name,
        method_name: str,
        parameters: GLib.Variant,
        invocation: Gio.DBusMethodInvocation,
    ) -> None:
        if method_name == "BeginAuthentication":
            _action_id, message, _icon_name, _details, cookie, identities = parameters.unpack()
            user = pick_username(identities)
            auth = ActiveAuth(cookie)
            with self.active_lock:
                old = self.active.get(cookie)
                self.active[cookie] = auth
            if old is not None:
                old.cancel()
            th = threading.Thread(
                target=self._run_auth,
                args=(auth, message, user, invocation),
                daemon=True,
            )
            th.start()
        elif method_name == "CancelAuthentication":
            (cookie,) = parameters.unpack()
            with self.active_lock:
                auth = self.active.get(cookie)
            if auth is not None:
                auth.cancel()
            invocation.return_value(None)
        else:
            invocation.return_dbus_error(
                "org.freedesktop.DBus.Error.UnknownMethod",
                f"Unknown method: {method_name}",
            )

    def _run_auth(
        self,
        auth: ActiveAuth,
        message: str,
        user: str,
        invocation: Gio.DBusMethodInvocation,
    ) -> None:
        last_error = ""
        outcome = ("failed", "Authentication failed")
        try:
            for attempt in range(MAX_ATTEMPTS):
                if auth.cancel_ev.is_set():
                    outcome = ("cancelled", "Authentication cancelled")
                    break

                if not os.path.exists(HELPER_BIN):
                    outcome = ("failed", f"Missing {HELPER_BIN}")
                    break

                proc = subprocess.Popen(
                    [HELPER_BIN, user],
                    stdin=subprocess.PIPE,
                    stdout=subprocess.PIPE,
                    stderr=subprocess.PIPE,
                    text=True,
                    bufsize=1,
                )
                auth.set_proc(proc)
                try:
                    assert proc.stdin is not None
                    assert proc.stdout is not None
                    proc.stdin.write(auth.cookie + "\n")
                    proc.stdin.flush()

                    helper_ok = False
                    helper_err = ""
                    while True:
                        raw_line = proc.stdout.readline()
                        if raw_line == "":
                            break
                        line = raw_line.rstrip("\r\n")
                        if line.startswith("PAM_PROMPT_ECHO_OFF") or line.startswith(
                            "PAM_PROMPT_ECHO_ON"
                        ):
                            echo_on = line.startswith("PAM_PROMPT_ECHO_ON")
                            prompt_txt = (
                                line.split(" ", 1)[1].strip()
                                if " " in line
                                else "Password:"
                            )
                            ok, pw = prompt_via_shell(
                                auth.cookie,
                                message,
                                user,
                                prompt_txt,
                                last_error,
                                echo_on,
                                auth.cancel_ev,
                            )
                            if not ok or auth.cancel_ev.is_set():
                                outcome = ("cancelled", "Authentication cancelled")
                                if proc.poll() is None:
                                    proc.terminate()
                                return_now = True
                                break
                            return_now = False
                            proc.stdin.write(pw + "\n")
                            proc.stdin.flush()
                        elif line.startswith("PAM_ERROR_MSG"):
                            err = line.split(" ", 1)[1].strip() if " " in line else ""
                            if err:
                                helper_err = err
                        elif line.startswith("SUCCESS"):
                            helper_ok = True
                        elif line.startswith("FAILURE"):
                            helper_ok = False
                    else:
                        return_now = False

                    if auth.cancel_ev.is_set():
                        outcome = ("cancelled", "Authentication cancelled")
                        break

                    if "return_now" in locals() and return_now:
                        break

                    rc = proc.wait(timeout=5)
                    if helper_ok and rc == 0:
                        outcome = ("ok", "")
                        break

                    last_error = (
                        helper_err
                        or (
                            "Incorrect password — please try again."
                            if attempt + 1 < MAX_ATTEMPTS
                            else "Authentication failed."
                        )
                    )
                finally:
                    auth.set_proc(None)
                    if proc.poll() is None:
                        try:
                            proc.kill()
                            proc.wait(timeout=1)
                        except Exception:
                            pass
            else:
                outcome = ("failed", last_error or "Authentication failed")
        except Exception as exc:
            log_msg(f"Auth worker exception: {exc}")
            outcome = ("failed", str(exc))
        finally:
            with self.active_lock:
                cur = self.active.get(auth.cookie)
                if cur is auth:
                    del self.active[auth.cookie]

        def finish_dbus() -> bool:
            kind, err_msg = outcome
            if kind == "ok":
                invocation.return_value(None)
            elif kind == "cancelled":
                invocation.return_dbus_error(
                    "org.freedesktop.PolicyKit1.Error.Cancelled",
                    err_msg,
                )
            else:
                invocation.return_dbus_error(
                    "org.freedesktop.PolicyKit1.Error.Failed",
                    err_msg,
                )
            return False

        GLib.idle_add(finish_dbus)


def main() -> int:
    # Truncate log on fresh start so diagnostics remain concise
    try:
        with open(LOG_PATH, "w", encoding="utf-8"):
            pass
    except OSError:
        pass

    lock_path = os.path.join(runtime_dir(), "helena-polkit-agent.lock")
    lock_fh = open(lock_path, "w", encoding="utf-8")
    try:
        fcntl.flock(lock_fh.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        log_msg("Another helena-polkit-agent instance is already running; exiting.")
        return 0

    try:
        bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
        agent = HelenaPolkitAgent(bus)
        agent.start()
    except Exception as exc:
        log_msg(f"Startup failed: {exc}")
        return 1

    loop = GLib.MainLoop()

    def handle_sig(_signum, _frame) -> None:
        GLib.idle_add(loop.quit)

    signal.signal(signal.SIGTERM, handle_sig)
    signal.signal(signal.SIGINT, handle_sig)

    try:
        loop.run()
    finally:
        agent.stop()
        try:
            lock_fh.close()
        except OSError:
            pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
