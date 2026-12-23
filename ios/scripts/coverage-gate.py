#!/usr/bin/env python3
"""Fails when the domain or the ViewModels of a module are tested below the minimum (RNF-05).

Usage: coverage-gate.py Core.xcresult Features.xcresult

Views, UIKit cells and generated code are left out: the snapshot tests cover them, and counting
them would hide a ViewModel without tests.
"""
import json
import re
import subprocess
import sys

MINIMUM = 0.70
DOMAIN = re.compile(r"/Packages/(Core)/Sources/Core/")
# ViewModels, models and flows (the routers): the classes that hold screen state and decisions.
VIEW_MODELS = re.compile(r"/Packages/Features/Sources/(\w+)/(?!Views/)(?:.*/)?\w*(?:Models?|Flow(?:\+\w+)?|Overview)\.swift$")


def covered_files(bundle):
    report = subprocess.check_output(["xcrun", "xccov", "view", "--report", "--json", bundle])
    for target in json.loads(report)["targets"]:
        yield from target["files"]


def main(bundles):
    files = {}
    for bundle in bundles:
        for file in covered_files(bundle):
            match = DOMAIN.search(file["path"]) or VIEW_MODELS.search(file["path"])
            if not match:
                continue
            # A module can be built into several bundles: keep the run that covers the file best.
            best = files.get(file["path"])
            if best is None or file["coveredLines"] > best[1]:
                files[file["path"]] = (match.group(1), file["coveredLines"], file["executableLines"])

    modules = {}
    for module, covered, executable in files.values():
        total = modules.setdefault(module, [0, 0])
        total[0] += covered
        total[1] += executable
    if "Core" not in modules or len(modules) < 2:
        sys.exit("error: no coverage found; were the tests run with -enableCodeCoverage YES?")

    failed = False
    for module, (covered, executable) in sorted(modules.items()):
        ratio = covered / executable
        failed = failed or ratio < MINIMUM
        print(f"{'ok  ' if ratio >= MINIMUM else 'FAIL'} {module:<18} {ratio:6.1%}  ({covered}/{executable} lines)")
    if failed:
        sys.exit(f"error: coverage is below {MINIMUM:.0%}")


main(sys.argv[1:])
