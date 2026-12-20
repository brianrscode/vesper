import os
import sys
import tempfile
import unittest
from unittest import mock
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parents[1] / "src/quickshell/launcher"))
import ranking


class RankingTest(unittest.TestCase):
    def test_persists_decays_and_recovers_corrupt_file(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "stats.json"
            self.assertTrue(ranking.log_launch("org.example.App", now=1000, path=path))
            self.assertEqual(ranking.rank(now=1000, path=path)["org.example.App.desktop"], 1.0)
            self.assertLess(ranking.rank(now=1000 + ranking.DECAY_SECONDS, path=path)["org.example.App.desktop"], 0.4)
            path.write_text("not json", encoding="utf-8")
            self.assertEqual(ranking.rank(now=1000, path=path), {})

    def test_cli_parsing_and_normalization(self):
        self.assertEqual(ranking.normalize_id("/bad"), "")
        self.assertEqual(ranking.normalize_id("org.example.App"), "org.example.App.desktop")
        with tempfile.TemporaryDirectory() as directory:
            previous = os.environ.get("VESPER_LAUNCHER_STATS_PATH")
            os.environ["VESPER_LAUNCHER_STATS_PATH"] = str(Path(directory) / "stats.json")
            try:
                self.assertEqual(ranking.main(["--log-launch", "--id", "org.example.App"]), 0)
            finally:
                if previous is None:
                    os.environ.pop("VESPER_LAUNCHER_STATS_PATH", None)
                else:
                    os.environ["VESPER_LAUNCHER_STATS_PATH"] = previous

    def test_read_error_does_not_overwrite_existing_history(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "stats.json"
            self.assertTrue(ranking.log_launch("org.example.App", now=1000, path=path))
            previous = path.read_bytes()
            with mock.patch.object(ranking, "_read", side_effect=PermissionError("read failed")):
                with mock.patch.object(ranking, "_write") as write:
                    self.assertFalse(ranking.log_launch("org.example.App", now=1001, path=path))
                    write.assert_not_called()
            self.assertEqual(path.read_bytes(), previous)


if __name__ == "__main__":
    unittest.main()
