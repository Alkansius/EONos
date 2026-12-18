#!/usr/bin/env python3
"""Unit tests for Eon OS passive D-Bus notification monitor bridge."""

from __future__ import annotations

import importlib.machinery
import importlib.util
import unittest
from pathlib import Path

SCRIPT_PATH = Path(__file__).resolve().parent / "eon-notify-bridge"


def _load_bridge():
    loader = importlib.machinery.SourceFileLoader("eon_notify_bridge", str(SCRIPT_PATH))
    spec = importlib.util.spec_from_loader("eon_notify_bridge", loader)
    assert spec is not None
    mod = importlib.util.module_from_spec(spec)
    loader.exec_module(mod)
    return mod


bridge = _load_bridge()


class TestNotifyBridge(unittest.TestCase):
    def test_clean_text_strips_html_and_flattens_whitespace(self) -> None:
        self.assertEqual(bridge.clean_text("<b>Hello</b>\t<i>world</i>\n&amp; Co"), "Hello world & Co")
        self.assertEqual(bridge.clean_text(""), "")

    def test_format_notify_and_close_lines(self) -> None:
        line = bridge.format_notify_line(
            42, 0, "Eon OS", "update-manager", "Оновлення", "Готово\nдо перезапуску", "14:05"
        )
        parts = line.split("\t")
        self.assertEqual(len(parts), 8)
        self.assertEqual(parts, ["N", "42", "0", "Eon OS", "update-manager", "Оновлення", "Готово до перезапуску", "14:05"])
        self.assertEqual(bridge.format_close_line(42), "C\t42")

    def test_format_notify_defaults_empty_app_name(self) -> None:
        line = bridge.format_notify_line(1, 0, "", "", "Title", "Body", "09:30")
        self.assertEqual(line.split("\t")[3], "System")

    def test_recent_deduper_suppresses_portal_plus_notify_duplicate(self) -> None:
        deduper = bridge.RecentDeduper(window_secs=2.0)
        self.assertFalse(deduper.is_duplicate("Telegram", "New message", now=10.0))
        self.assertTrue(deduper.is_duplicate("Telegram", "New message", now=10.8))
        self.assertFalse(deduper.is_duplicate("Telegram", "New message", now=12.5))
        self.assertFalse(deduper.is_duplicate("Telegram", "Other", now=12.6))


if __name__ == "__main__":
    unittest.main()
