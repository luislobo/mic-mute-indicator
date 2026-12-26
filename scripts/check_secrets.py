"""Offline tripwire for common credentials in the current tracked files."""
import re
import subprocess
import sys
from pathlib import Path

PATTERN = re.compile(
    rb"-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY-----"
    rb"|\bgh[pousr]_[A-Za-z0-9]{36,}\b"
    rb"|\bgithub_pat_[A-Za-z0-9_]{60,}\b"
    rb"|\b(?:AKIA|ASIA)[A-Z0-9]{16}\b"
)


def suspicious(path):
    return path.suffix.lower() in {".pfx", ".p12", ".key"} or (
        not path.is_symlink() and PATTERN.search(path.read_bytes()) is not None
    )


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[1]
    files = subprocess.check_output(["git", "ls-files", "-z"], cwd=root).decode().split("\0")
    matches = [name for name in files if name and suspicious(root / name)]
    for name in matches:
        print(f"Possible credential in {name!r}", file=sys.stderr)
    sys.exit(int(bool(matches)))
