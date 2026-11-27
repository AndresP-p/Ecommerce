"""Boundary tests without an Odoo database or clock patching."""
import importlib.util
from datetime import datetime, timedelta
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location('publication_policy', Path(__file__).resolve().parents[1] / 'models' / 'publication_policy.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class PublicationTests(unittest.TestCase):
    def test_window_includes_start_but_excludes_expiry(self):
        start = datetime(2026, 11, 18, 12)
        for now, expected in [(start - timedelta(seconds=1), False), (start, True),
                              (start + timedelta(days=30, seconds=-1), True),
                              (start + timedelta(days=30), False)]:
            self.assertEqual(module.is_new_publication(start, 30, now), expected)

    def test_missing_publication_or_disabled_window_is_not_new(self):
        now = datetime(2026, 11, 18)
        self.assertFalse(module.is_new_publication(None, 30, now))
        self.assertFalse(module.is_new_publication(now, 0, now))

    def test_invalid_duration_is_rejected(self):
        for value in [-1, 366, True, 1.5]:
            with self.assertRaises(ValueError):
                module.is_new_publication(None, value, datetime(2026, 11, 18))


if __name__ == '__main__':
    unittest.main()
