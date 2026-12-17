"""Unit tests for Eon OS custom GTK4 greeter logic and greetd IPC."""

from __future__ import annotations

import importlib.machinery
import importlib.util
import json
import os
import socket
import struct
import sys
import tempfile
import threading
import unittest
from pathlib import Path

GREETER_DIR = Path(__file__).resolve().parent
GREETER_SCRIPT = GREETER_DIR / "eon-greeter"
STYLE_PATH = GREETER_DIR / "style.css"


def load_greeter_module():
    loader = importlib.machinery.SourceFileLoader("eon_greeter_mod", str(GREETER_SCRIPT))
    spec = importlib.util.spec_from_loader("eon_greeter_mod", loader)
    assert spec is not None
    mod = importlib.util.module_from_spec(spec)
    sys.modules["eon_greeter_mod"] = mod
    loader.exec_module(mod)
    return mod


greeter = load_greeter_module()


def _recv_exact(conn: socket.socket, n: int) -> bytes:
    buf = bytearray()
    while len(buf) < n:
        chunk = conn.recv(n - len(buf))
        if not chunk:
            raise EOFError("short read")
        buf.extend(chunk)
    return bytes(buf)


def _read_ipc(conn: socket.socket) -> dict:
    (size,) = struct.unpack("=I", _recv_exact(conn, 4))
    return json.loads(_recv_exact(conn, size).decode("utf-8"))


def _write_ipc(conn: socket.socket, payload: dict) -> None:
    raw = json.dumps(payload).encode("utf-8")
    conn.sendall(struct.pack("=I", len(raw)) + raw)


class MockGreetdServer:
    """Thread-backed AF_UNIX mock implementing greetd JSON IPC turns."""

    def __init__(self, handler):
        self._tmpdir = tempfile.TemporaryDirectory()
        self.sock_path = os.path.join(self._tmpdir.name, "greetd.sock")
        self._handler = handler
        self._srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self._srv.bind(self.sock_path)
        self._srv.listen(2)
        self._thread = threading.Thread(target=self._serve, daemon=True)
        self._thread.start()

    def _serve(self) -> None:
        conn, _ = self._srv.accept()
        with conn:
            self._handler(conn)

    def close(self) -> None:
        try:
            self._srv.close()
        finally:
            self._thread.join(timeout=2.0)
            self._tmpdir.cleanup()


class GreetdClientTests(unittest.TestCase):
    def test_secret_password_login_and_start_session(self) -> None:
        captured: list[dict] = []

        def handle(conn: socket.socket) -> None:
            m1 = _read_ipc(conn)
            captured.append(m1)
            _write_ipc(conn, {"type": "auth_message", "auth_message_type": "secret", "auth_message": "Password:"})

            m2 = _read_ipc(conn)
            captured.append(m2)
            _write_ipc(conn, {"type": "success"})

            m3 = _read_ipc(conn)
            captured.append(m3)
            _write_ipc(conn, {"type": "success"})

        srv = MockGreetdServer(handle)
        try:
            client = greeter.GreetdClient(srv.sock_path)
            client.authenticate_and_start("eon", "secret123")
        finally:
            srv.close()

        self.assertEqual(captured[0], {"type": "create_session", "username": "eon"})
        self.assertEqual(captured[1], {"type": "post_auth_message_response", "response": "secret123"})
        self.assertEqual(
            captured[2],
            {
                "type": "start_session",
                "cmd": greeter.DEFAULT_SESSION_CMD,
                "env": greeter.DEFAULT_SESSION_ENV,
            },
        )

    def test_wrong_password_cancels_session_and_raises(self) -> None:
        captured: list[dict] = []

        def handle(conn: socket.socket) -> None:
            captured.append(_read_ipc(conn))
            _write_ipc(conn, {"type": "auth_message", "auth_message_type": "secret", "auth_message": "Password:"})
            captured.append(_read_ipc(conn))
            _write_ipc(conn, {"type": "error", "error_type": "auth_error", "description": "Authentication failure"})
            captured.append(_read_ipc(conn))
            _write_ipc(conn, {"type": "success"})

        srv = MockGreetdServer(handle)
        try:
            client = greeter.GreetdClient(srv.sock_path)
            with self.assertRaises(greeter.GreetdError) as ctx:
                client.authenticate_and_start("eon", "wrong")
            self.assertIn("Authentication", str(ctx.exception))
        finally:
            srv.close()

        self.assertEqual(captured[-1], {"type": "cancel_session"})

    def test_info_message_followed_by_secret_and_passwordless(self) -> None:
        captured: list[dict] = []

        def handle_multi(conn: socket.socket) -> None:
            captured.append(_read_ipc(conn))
            _write_ipc(conn, {"type": "auth_message", "auth_message_type": "info", "auth_message": "Banner"})
            captured.append(_read_ipc(conn))
            _write_ipc(conn, {"type": "auth_message", "auth_message_type": "secret", "auth_message": "PIN:"})
            captured.append(_read_ipc(conn))
            _write_ipc(conn, {"type": "success"})
            captured.append(_read_ipc(conn))
            _write_ipc(conn, {"type": "success"})

        srv = MockGreetdServer(handle_multi)
        try:
            greeter.GreetdClient(srv.sock_path).authenticate_and_start("andrii", "4242")
        finally:
            srv.close()

        self.assertEqual(captured[1], {"type": "post_auth_message_response", "response": None})
        self.assertEqual(captured[2], {"type": "post_auth_message_response", "response": "4242"})


class DiscoveryAndAssetsTests(unittest.TestCase):
    def test_discover_users_filters_system_and_nologin(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            passwd = Path(tmp) / "passwd"
            passwd.write_text(
                "\n".join(
                    [
                        "root:x:0:0:root:/root:/bin/ash",
                        "cosmic-greeter:x:101:101:Greeter:/var/lib/cosmic-greeter:/sbin/nologin",
                        "nobody:x:65534:65534:nobody:/:/sbin/nologin",
                        "andrii:x:1000:1000:Andrii K,,,:/home/andrii:/bin/bash",
                        "guest:x:1001:1001::/home/guest:/bin/sh",
                        "locked:x:1002:1002:Locked User:/home/locked:/sbin/nologin",
                    ]
                ),
                encoding="utf-8",
            )
            users = greeter.discover_users(str(passwd))

        self.assertEqual(
            users,
            [
                greeter.UserEntry("andrii", "Andrii K", "/home/andrii"),
                greeter.UserEntry("guest", "Guest", "/home/guest"),
            ],
        )

    def test_resolve_avatar_priority(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            acct_dir = root / "icons"
            home_dir = root / "home" / "eon"
            acct_dir.mkdir(parents=True)
            home_dir.mkdir(parents=True)

            face = home_dir / ".face"
            face.write_bytes(b"png")
            self.assertEqual(
                greeter.resolve_avatar_path("eon", str(home_dir), str(acct_dir), dbus_lookup=None),
                str(face),
            )

            acct_icon = acct_dir / "eon"
            acct_icon.write_bytes(b"png")
            self.assertEqual(
                greeter.resolve_avatar_path("eon", str(home_dir), str(acct_dir), dbus_lookup=None),
                str(acct_icon),
            )

            dbus_icon = root / "custom.png"
            dbus_icon.write_bytes(b"png")
            self.assertEqual(
                greeter.resolve_avatar_path(
                    "eon",
                    str(home_dir),
                    str(acct_dir),
                    dbus_lookup=lambda _u: str(dbus_icon),
                ),
                str(dbus_icon),
            )

    def test_css_parses_cleanly_with_gtk4_provider(self) -> None:
        errors: list[str] = []
        provider = greeter.Gtk.CssProvider()
        provider.connect("parsing-error", lambda _p, _sec, err: errors.append(err.message))
        provider.load_from_path(str(STYLE_PATH))
        self.assertEqual(errors, [])

    def test_inline_svgs_render_textures(self) -> None:
        self.assertIsNotNone(greeter.make_svg_texture(greeter.LOGIN_ARROW_SVG))
        self.assertIsNotNone(greeter.make_svg_texture(greeter.POWER_SVG))
        self.assertIsNotNone(greeter.make_svg_texture(greeter.AVATAR_FALLBACK_SVG))

    def test_circular_avatar_fixed_measurement_and_snapshot(self) -> None:
        greeter.Gtk.init()
        avatar = greeter.CircularAvatar()
        # Wide 400x200 image must NOT expand CircularAvatar past 92x92.
        buf = greeter.GLib.Bytes.new(bytes([64, 128, 192, 255] * (400 * 200)))
        tex = greeter.Gdk.MemoryTexture.new(
            400, 200, greeter.Gdk.MemoryFormat.R8G8B8A8, buf, 400 * 4
        )
        avatar.set_texture(tex)
        for orient in (
            greeter.Gtk.Orientation.HORIZONTAL,
            greeter.Gtk.Orientation.VERTICAL,
        ):
            self.assertEqual(avatar.do_measure(orient, -1), (92, 92, -1, -1))
        snapshot = greeter.Gtk.Snapshot()
        avatar.do_snapshot(snapshot)

    def test_strip_preload_lib(self) -> None:
        self.assertEqual(
            greeter.strip_preload_lib("/usr/lib/libgtk4-layer-shell.so.0"),
            "",
        )
        self.assertEqual(
            greeter.strip_preload_lib("/usr/lib/liblayer-shell-preload.so"),
            "",
        )
        self.assertEqual(
            greeter.strip_preload_lib(
                "/usr/lib/libgtk4-layer-shell.so.0:/usr/lib/liblayer-shell-preload.so:/usr/lib/other.so /tmp/libx.so"
            ),
            "/usr/lib/other.so:/tmp/libx.so",
        )

    def test_wants_locker_mode(self) -> None:
        self.assertTrue(greeter._wants_locker_mode(["--locker"], {}))
        self.assertTrue(greeter._wants_locker_mode(["--lock-now"], {}))
        self.assertTrue(greeter._wants_locker_mode([], {"WAYLAND_DISPLAY": "wayland-1"}))
        self.assertFalse(
            greeter._wants_locker_mode(
                [], {"WAYLAND_DISPLAY": "wayland-1", "GREETD_SOCK": "/run/greetd.sock"}
            )
        )
        self.assertFalse(
            greeter._wants_locker_mode(["--preview-lock"], {"WAYLAND_DISPLAY": "wayland-1"})
        )

    def test_discover_current_user_by_uid(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            passwd = Path(tmp) / "passwd"
            passwd.write_text(
                "root:x:0:0:root:/root:/bin/sh\n"
                "andrii:x:1000:1000:Andrii User,,,:/home/andrii:/bin/bash\n"
                "guest:x:1001:1001:Guest:/home/guest:/bin/sh\n",
                encoding="utf-8",
            )
            found = greeter.discover_current_user(str(passwd), uid=1000)
            self.assertEqual(found.username, "andrii")
            self.assertEqual(found.display_name, "Andrii User")
            self.assertEqual(found.home_dir, "/home/andrii")

    def test_resolve_wallpaper_prefers_cosmic_background_config(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            wp = root / "custom-wall.png"
            wp.write_bytes(b"png")
            cfg = root / "all"
            cfg.write_text(
                f'(\n  output: "all",\n  source: Path("{wp}"),\n)\n',
                encoding="utf-8",
            )
            self.assertEqual(greeter.resolve_wallpaper_path(cosmic_bg_config=cfg), wp)

    def test_pam_conv_callback_allocates_and_copies_secret(self) -> None:
        import ctypes

        libc = greeter._default_libc()
        cb = greeter._build_pam_conv_callback("s3cr3t!", libc_handle=libc)

        msg0 = greeter._PamMessage(msg_style=greeter.PAM_PROMPT_ECHO_OFF, msg=b"Password: ")
        msg1 = greeter._PamMessage(msg_style=greeter.PAM_TEXT_INFO, msg=b"Info")
        msg_arr = (ctypes.POINTER(greeter._PamMessage) * 2)(
            ctypes.pointer(msg0), ctypes.pointer(msg1)
        )
        msg_ptr = ctypes.cast(msg_arr, ctypes.POINTER(ctypes.POINTER(greeter._PamMessage)))
        resp_out = ctypes.c_void_p()

        rc = cb(2, msg_ptr, ctypes.byref(resp_out), None)
        self.assertEqual(rc, greeter.PAM_SUCCESS)
        self.assertTrue(resp_out.value)

        responses = ctypes.cast(resp_out.value, ctypes.POINTER(greeter._PamResponse))
        try:
            self.assertTrue(responses[0].resp)
            secret = ctypes.cast(responses[0].resp, ctypes.c_char_p).value
            self.assertEqual(secret, b"s3cr3t!")
            self.assertFalse(responses[1].resp)
        finally:
            if responses[0].resp:
                libc.free(responses[0].resp)
            libc.free(resp_out.value)

    def test_pam_authenticator_success_and_failures(self) -> None:
        import ctypes

        class FakeLibPam:
            def __init__(self, auth_rc: int, acct_rc: int = 0) -> None:
                self.auth_rc = auth_rc
                self.acct_rc = acct_rc
                self.ended: list[int] = []
                self.seen_password = b""

            def pam_start(self, service, user, conv_ptr, pamh_ptr):
                conv = ctypes.cast(conv_ptr, ctypes.POINTER(greeter._PamConv)).contents
                msg = greeter._PamMessage(msg_style=greeter.PAM_PROMPT_ECHO_OFF, msg=b"Password:")
                msg_arr = (ctypes.POINTER(greeter._PamMessage) * 1)(ctypes.pointer(msg))
                msg_pp = ctypes.cast(msg_arr, ctypes.POINTER(ctypes.POINTER(greeter._PamMessage)))
                resp_out = ctypes.c_void_p()
                rc = conv.conv(1, msg_pp, ctypes.byref(resp_out), None)
                if rc == greeter.PAM_SUCCESS and resp_out.value:
                    libc = greeter._default_libc()
                    resps = ctypes.cast(resp_out.value, ctypes.POINTER(greeter._PamResponse))
                    self.seen_password = ctypes.cast(resps[0].resp, ctypes.c_char_p).value or b""
                    libc.free(resps[0].resp)
                    libc.free(resp_out.value)
                ctypes.cast(pamh_ptr, ctypes.POINTER(ctypes.c_void_p))[0] = ctypes.c_void_p(0x1234)
                return greeter.PAM_SUCCESS

            def pam_authenticate(self, _pamh, _flags):
                return self.auth_rc

            def pam_acct_mgmt(self, _pamh, _flags):
                return self.acct_rc

            def pam_strerror(self, _pamh, code):
                return f"PAM error {code}".encode("utf-8")

            def pam_end(self, _pamh, status):
                self.ended.append(status)
                return greeter.PAM_SUCCESS

        ok_pam = FakeLibPam(auth_rc=0, acct_rc=0)
        greeter.PamAuthenticator("cosmic-greeter", libpam=ok_pam).authenticate("eon", "pass123")
        self.assertEqual(ok_pam.seen_password, b"pass123")
        self.assertEqual(ok_pam.ended, [0])

        bad_pam = FakeLibPam(auth_rc=7)
        with self.assertRaises(greeter.PamAuthError):
            greeter.PamAuthenticator("cosmic-greeter", libpam=bad_pam).authenticate("eon", "wrong")
        self.assertEqual(bad_pam.ended, [7])

        exp_pam = FakeLibPam(auth_rc=0, acct_rc=13)
        with self.assertRaises(greeter.PamAuthError):
            greeter.PamAuthenticator("cosmic-greeter", libpam=exp_pam).authenticate("eon", "pass123")
        self.assertEqual(exp_pam.ended, [13])

    def test_lock_mode_window_uses_auth_fn_and_cleans_clock_timer(self) -> None:
        app = greeter.Gtk.Application(flags=greeter.Gio.ApplicationFlags.NON_UNIQUE)
        calls: list[tuple[str, str]] = []
        unlocked = []
        clock_after_destroy = []

        def on_activate(gtk_app) -> None:
            win = greeter.EonGreeterWindow(
                gtk_app,
                lock_mode=True,
                users=[greeter.UserEntry("eon", "Eon", "/home/eon")],
                auth_fn=lambda u, p: calls.append((u, p)),
                on_unlocked=lambda: unlocked.append(True),
            )
            self.assertFalse(win._prev_user_btn.get_visible())
            self.assertIsNotNone(win._clock_source_id)
            self.assertFalse(win._power_revealer.get_reveal_child())
            win._power_btn.set_active(True)
            self.assertTrue(win._power_revealer.get_reveal_child())
            win._power_btn.set_active(False)
            self.assertFalse(win._power_revealer.get_reveal_child())
            win._on_submit()
            ctx = greeter.GLib.MainContext.default()
            deadline = greeter.GLib.get_monotonic_time() + 500_000
            while not unlocked and greeter.GLib.get_monotonic_time() < deadline:
                ctx.iteration(False)
            win.destroy()
            win.run_dispose()
            clock_after_destroy.append(win._clock_source_id)
            gtk_app.quit()

        app.connect("activate", on_activate)
        app.run([])
        self.assertEqual(calls, [("eon", "")])
        self.assertEqual(unlocked, [True])
        self.assertEqual(clock_after_destroy, [None])

    def test_dynamic_timezone_resolution(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            lt = root / "localtime"
            tzf = root / "timezone"
            tzf.write_text("America/New_York\n", encoding="utf-8")
            self.assertEqual(greeter.detect_system_timezone(lt, tzf), "America/New_York")
            os.symlink("/usr/share/zoneinfo/Europe/Kyiv", lt)
            self.assertEqual(greeter.detect_system_timezone(lt, tzf), "Europe/Kyiv")
            dt = greeter.current_local_datetime(lt, tzf)
            self.assertIsNotNone(dt.tzinfo)
            self.assertEqual(getattr(dt.tzinfo, "key", None), "Europe/Kyiv")


if __name__ == "__main__":
    unittest.main()
