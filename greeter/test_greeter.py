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


if __name__ == "__main__":
    unittest.main()
