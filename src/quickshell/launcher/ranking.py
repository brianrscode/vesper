#!/usr/bin/env python3
"""Small persistent launch counter for the Vesper launcher.

Scores are exponentially decayed with a 30-day time constant.  Only launch
history is recorded; focus and contextual signals intentionally do not belong
to this helper.
"""

import argparse
import fcntl
import json
import math
import os
import tempfile
import time
from pathlib import Path


DECAY_SECONDS = 30 * 24 * 60 * 60
MAX_ENTRIES = 512
def normalize_id(value):
    value = str(value or "").strip()
    if not value or value in {".", ".."} or "/" in value or "\\" in value:
        return ""
    return value if value.lower().endswith(".desktop") else value + ".desktop"


def stats_path():
    override = os.environ.get("VESPER_LAUNCHER_STATS_PATH", "").strip()
    return Path(override).expanduser() if override else Path.home() / ".local/state/vesper/launcher/launch_stats.json"


def _score(entry, now):
    try:
        count = float(entry.get("count", 0))
        last = float(entry.get("last_launch", 0))
    except (AttributeError, TypeError, ValueError):
        return 0.0
    if count <= 0 or last <= 0 or not math.isfinite(count) or not math.isfinite(last):
        return 0.0
    return count * math.exp(-max(0.0, now - last) / DECAY_SECONDS)


def _read(path):
    try:
        with path.open(encoding="utf-8") as stream:
            data = json.load(stream)
        return data if isinstance(data, dict) else {}
    except FileNotFoundError:
        return {}
    except json.JSONDecodeError:
        return {}


def _write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=f".{path.name}.", dir=path.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            json.dump(data, stream, separators=(",", ":"), sort_keys=True)
            stream.write("\n")
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
    finally:
        try:
            os.unlink(temporary)
        except FileNotFoundError:
            pass


def _locked(path):
    path.parent.mkdir(parents=True, exist_ok=True)
    lock = path.with_name(path.name + ".lock")
    handle = lock.open("a+", encoding="utf-8")
    fcntl.flock(handle.fileno(), fcntl.LOCK_EX)
    return handle


def rank(now=None, path=None):
    now = time.time() if now is None else float(now)
    path = stats_path() if path is None else Path(path)
    handle = _locked(path)
    try:
        data = _read(path)
        scores = {normalize_id(key): _score(value, now) for key, value in data.items()}
        return {key: value for key, value in scores.items() if key and value > 0}
    finally:
        fcntl.flock(handle.fileno(), fcntl.LOCK_UN)
        handle.close()


def log_launch(desktop_id, now=None, path=None):
    desktop_id = normalize_id(desktop_id)
    if not desktop_id:
        return False
    now = time.time() if now is None else float(now)
    path = stats_path() if path is None else Path(path)
    handle = _locked(path)
    try:
        data = _read(path)
        entry = data.get(desktop_id, {})
        old_score = _score(entry, now)
        data[desktop_id] = {"count": old_score + 1.0, "last_launch": now}
        kept = sorted(data.items(), key=lambda item: _score(item[1], now), reverse=True)[:MAX_ENTRIES]
        _write(path, dict(kept))
        return True
    except (OSError, ValueError, TypeError):
        return False
    finally:
        fcntl.flock(handle.fileno(), fcntl.LOCK_UN)
        handle.close()


def main(argv=None):
    parser = argparse.ArgumentParser(description="Vesper launcher launch ranking")
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--rank", action="store_true", help="print scores as JSON")
    group.add_argument("--log-launch", action="store_true", help="record one launch")
    parser.add_argument("--id", help="desktop application ID")
    args = parser.parse_args(argv)
    if args.log_launch:
        if not args.id or not log_launch(args.id):
            return 2
        return 0
    try:
        print(json.dumps(rank(), separators=(",", ":"), sort_keys=True))
        return 0
    except (OSError, ValueError, TypeError):
        print("{}")
        return 0


if __name__ == "__main__":
    raise SystemExit(main())
