"""Unit tests for Eon OS first-login 125% default display scaling helper."""

from __future__ import annotations

import importlib.machinery
import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path

SCALE_SCRIPT = Path(__file__).resolve().parent / "eon-default-scale"


def load_scale_module():
    loader = importlib.machinery.SourceFileLoader("eon_default_scale_mod", str(SCALE_SCRIPT))
    spec = importlib.util.spec_from_loader("eon_default_scale_mod", loader)
    assert spec is not None
    mod = importlib.util.module_from_spec(spec)
    sys.modules["eon_default_scale_mod"] = mod
    loader.exec_module(mod)
    return mod


mod = load_scale_module()


class DefaultScaleTests(unittest.TestCase):
    def test_normalize_refresh_hz(self) -> None:
        self.assertEqual(mod.normalize_refresh_hz("60.000"), "60.000")
        self.assertEqual(mod.normalize_refresh_hz("60000"), "60.000")
        self.assertEqual(mod.normalize_refresh_hz("144.001"), "144.001")
        self.assertIsNone(mod.normalize_refresh_hz(None))
        self.assertIsNone(mod.normalize_refresh_hz("not-a-number"))
        self.assertIsNone(mod.normalize_refresh_hz("5"))

    def test_parse_randr_kdl_single_and_multi_output(self) -> None:
        sample = """
output "eDP-1" {
    enabled #true
    scale 1.0
    modes {
        mode 1920 1080 60.000 current=#true preferred=#true
        mode 1280 720 60.000
    }
}
output "HDMI-A-1" enabled=#false {
    scale 1.0
    modes {
        mode 2560 1440 120.000 preferred=#true
    }
}
output "DP-1" {
    enabled #true
    scale 2.0
    modes {
        mode 3840 2160 60.000 current=#true
    }
}
"""
        parsed = mod.parse_randr_kdl(sample)
        self.assertEqual(len(parsed), 3)
        self.assertEqual(parsed[0].name, "eDP-1")
        self.assertTrue(parsed[0].enabled)
        self.assertAlmostEqual(parsed[0].scale, 1.0)
        self.assertEqual((parsed[0].width, parsed[0].height, parsed[0].refresh), (1920, 1080, "60.000"))

        self.assertEqual(parsed[1].name, "HDMI-A-1")
        self.assertFalse(parsed[1].enabled)

        self.assertEqual(parsed[2].name, "DP-1")
        self.assertAlmostEqual(parsed[2].scale, 2.0)
        self.assertEqual((parsed[2].width, parsed[2].height), (3840, 2160))

    def test_apply_default_scale_only_scales_100pct_and_writes_sentinel(self) -> None:
        kdl = """
output "eDP-1" {
    enabled #true
    scale 1.0
    modes {
        mode 1920 1080 60.000 current=#true
    }
}
output "DP-1" {
    enabled #true
    scale 2.0
    modes {
        mode 3840 2160 60.000 current=#true
    }
}
"""
        calls: list[tuple[list[str], str]] = []

        def fake_runner(args: list[str], display: str) -> tuple[int, str]:
            calls.append((args, display))
            if args[:3] == ["cosmic-randr", "list", "--kdl"]:
                return 0, kdl
            return 0, ""

        with tempfile.TemporaryDirectory() as tmp:
            rc = mod.apply_default_scale(
                state_home=tmp,
                runtime_dir=tmp,
                runner=fake_runner,
                sleep_fn=lambda _s: None,
            )
            self.assertEqual(rc, 0)
            self.assertEqual(
                calls,
                [
                    (["cosmic-randr", "list", "--kdl"], mod.discover_wayland_displays(tmp)[0]),
                    (
                        [
                            "cosmic-randr",
                            "mode",
                            "eDP-1",
                            "1920",
                            "1080",
                            "--refresh",
                            "60.000",
                            "--scale",
                            "1.25",
                        ],
                        mod.discover_wayland_displays(tmp)[0],
                    ),
                ],
            )
            self.assertTrue((Path(tmp) / "eon-default-scale.done").is_file())

            calls.clear()
            rc2 = mod.apply_default_scale(
                state_home=tmp,
                runtime_dir=tmp,
                runner=fake_runner,
                sleep_fn=lambda _s: None,
            )
            self.assertEqual(rc2, 0)
            self.assertEqual(calls, [])

    def test_apply_default_scale_retries_without_refresh_on_error(self) -> None:
        kdl = """
output "Virtual-1" {
    enabled #true
    scale 1.0
    modes {
        mode 1920 1080 60.000 current=#true
    }
}
"""
        calls: list[list[str]] = []

        def fake_runner(args: list[str], _display: str) -> tuple[int, str]:
            calls.append(args)
            if args[:3] == ["cosmic-randr", "list", "--kdl"]:
                return 0, kdl
            if "--refresh" in args:
                return 1, ""
            return 0, ""

        with tempfile.TemporaryDirectory() as tmp:
            rc = mod.apply_default_scale(
                state_home=tmp,
                runtime_dir=tmp,
                runner=fake_runner,
                sleep_fn=lambda _s: None,
            )
            self.assertEqual(rc, 0)
            self.assertEqual(len(calls), 3)
            self.assertEqual(
                calls[2],
                ["cosmic-randr", "mode", "Virtual-1", "1920", "1080", "--scale", "1.25"],
            )


if __name__ == "__main__":
    unittest.main()
