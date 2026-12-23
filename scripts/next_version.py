#!/usr/bin/env python3
"""Works out the next version and its release notes from the commits (docs/en/standards/versioning).

`fix` raises the patch, `feat` the minor, and `!` or `BREAKING CHANGE` the major. Commits that do
not change the product (docs, tests, CI...) never make a release by themselves.

Usage: next_version.py            prints the next version, or nothing when there is none
       next_version.py --notes    prints the release notes in Markdown
"""
import re
import subprocess
import sys

COMMIT = re.compile(r"^(?P<type>[a-z]+)(?:\((?P<scope>[a-z0-9-]+)\))?(?P<breaking>!)?: (?P<text>.+)$")
SECTIONS = [("feat", "New"), ("fix", "Fixed"), ("perf", "Faster")]


def parse(messages):
    """The conventional commits among `messages`; anything else is ignored."""
    commits = []
    for message in messages:
        subject, _, body = message.strip().partition("\n")
        match = COMMIT.match(subject)
        if match:
            commit = match.groupdict()
            commit["breaking"] = bool(commit["breaking"]) or "BREAKING CHANGE" in body
            commits.append(commit)
    return commits


def next_version(last, commits):
    major, minor, patch = (int(part) for part in last.split("."))
    if any(commit["breaking"] for commit in commits):
        return f"{major + 1}.0.0"
    types = {commit["type"] for commit in commits}
    if "feat" in types:
        return f"{major}.{minor + 1}.0"
    if types & {"fix", "perf"}:
        return f"{major}.{minor}.{patch + 1}"
    return None


def notes(commits):
    groups = [("Breaking changes", [c for c in commits if c["breaking"]])]
    groups += [(title, [c for c in commits if c["type"] == kind and not c["breaking"]]) for kind, title in SECTIONS]
    blocks = []
    for title, group in groups:
        if group:
            lines = [f"- {'**' + c['scope'] + ':** ' if c['scope'] else ''}{c['text']}" for c in group]
            blocks.append("\n".join([f"## {title}", "", *lines]))
    return "\n\n".join(blocks)


def git(*arguments):
    return subprocess.run(["git", *arguments], capture_output=True, text=True)


def main(arguments):
    tag = git("describe", "--tags", "--abbrev=0", "--match", "v[0-9]*").stdout.strip()
    log = git("log", "-z", "--format=%B", f"{tag}..HEAD" if tag else "HEAD")
    if log.returncode != 0:
        sys.exit(log.stderr)
    commits = parse(log.stdout.split("\0"))
    if "--notes" in arguments:
        print(notes(commits))
    else:
        print(next_version(tag.removeprefix("v") or "0.0.0", commits) or "")


if __name__ == "__main__":
    main(sys.argv[1:])
