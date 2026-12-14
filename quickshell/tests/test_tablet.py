"""Tablet inputs, without moving the display or requiring a switch."""
import importlib
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
posture = importlib.import_module("tablet-posture")
rotation = importlib.import_module("tablet-rotation")


class SwitchTests(unittest.TestCase):
    def test_only_tablet_bit_counts(self):
        for bits in (0, 1, 2, 3, 4, 0xFFFF):
            with patch.object(posture.fcntl, "ioctl", return_value=bits.to_bytes(4, "little")):
                self.assertEqual(posture.folded(7), bool(bits & 2))

    def test_already_folded_then_missed_event_then_burst(self):
        quiet = ([], [], [])
        readable = ([7], [], [])
        with (patch.object(posture, "folded", side_effect=[True, False, False, True]),
              patch.object(posture.select, "select", side_effect=[quiet, readable, readable]),
              patch.object(posture.os, "read", return_value=b"events")):
            stream = posture.states(7)
            self.assertEqual([next(stream) for _ in range(3)], ["on", "off", "on"])


class OrientationTests(unittest.TestCase):
    def test_quarter_turns(self):
        for transform, axes in enumerate([(0, -9.8), (9.8, 0), (0, 9.8), (-9.8, 0)]):
            self.assertEqual(rotation.orientation_for(*axes, 0), transform)

    def test_flat_diagonal_and_jolts(self):
        for axes in [(0, 0, 9.8), (0, 4, 9), (7, -7, 0), (0, 0.1, 0), (0, 15, 0)]:
            self.assertIsNone(rotation.orientation_for(*axes))

    def test_inclined_screen(self):
        self.assertEqual(rotation.orientation_for(0.32, -7.53, -6.05), 0)
        self.assertEqual(rotation.orientation_for(-6.1, 0.1, -7.7), 3)


if __name__ == "__main__":
    unittest.main()
