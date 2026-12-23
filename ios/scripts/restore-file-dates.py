#!/usr/bin/env python3
"""Gives every tracked file under ios/ the date of the commit that last changed it.

Git writes files with the current date, so after a checkout Xcode thinks everything changed. With
the commit dates, a restored DerivedData is only rebuilt where the code really changed. Needs the
full history (`fetch-depth: 0`).
"""
import os
import subprocess

root = subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip()
os.chdir(root)
pending = set(subprocess.check_output(["git", "ls-files", "-z", "ios"], text=True).split("\0")) - {""}
total = len(pending)

# Newest commit first: the first time a file shows up is its last change.
log = subprocess.check_output(
    ["git", "log", "-m", "--first-parent", "-z", "--name-only", "--format=%x01%ct", "--", "ios"], text=True)
date = 0
for entry in log.split("\0"):
    for part in entry.split("\n"):
        if part.startswith("\x01"):
            date = int(part[1:])
        elif part in pending:
            os.utime(part, (date, date), follow_symlinks=False)
            pending.discard(part)
print(f"Dates restored for {total - len(pending)} of {total} files.")
