#!/usr/bin/env python3
"""Breaks the app's code one change at a time and reports which tests notice.

Usage: scripts/mutate.py <breaks.json>

<breaks.json> is a list of breaks:

    [{"name": "the picker ignores codes",
      "file": "doubletime/Model/TimezoneSearch.swift",
      "old": "$0.abbreviations.contains { $0.localizedStandardContains(query) }",
      "new": "false",
      "ui": "testPickingACityChangesTheClock"}]

`old` must occur exactly once in `file`. `ui` names the one UI test to run; without it the break runs
the whole unit suite.

The breaks go into copies under .build/mutate, never into this checkout, and are built without the
shared compilation cache. Unit breaks run three at a
time. UI breaks run after them, one at a time, because they share the pointer.

Prints one row per break: CAUGHT with the failing tests, SURVIVED, or ERROR when the build failed or
no test ran. Exits 1 unless every break was caught.
"""
import concurrent.futures
import json
import pathlib
import queue
import re
import subprocess
import sys

WORKERS = 3
REPO = pathlib.Path(__file__).resolve().parent.parent
COPIES = REPO / ".build/mutate"


def make_copy(number: int) -> pathlib.Path:
    copy = COPIES / str(number)
    copy.mkdir(parents=True, exist_ok=True)
    subprocess.run(["rsync", "-a", "--checksum", "--delete", "--exclude=/.build", "--exclude=/.git",
                    f"{REPO}/", f"{copy}/"], check=True)
    # Its own bundle identifier: two hosts that share one end each other's runs.
    project = copy / "doubletime.xcodeproj/project.pbxproj"
    project.write_text(project.read_text().replace("doubletime.testing", f"doubletime.testing{number}"))
    return copy


def test(copy: pathlib.Path, ui: str | None) -> tuple[str, str]:
    scheme, only = ("UI Tests", [f"-only-testing:doubletimeUITests/ClockUITests/{ui}"]) if ui else ("doubletime", [])
    output = subprocess.run(
        ["xcodebuild", "test", "-project", "doubletime.xcodeproj", "-scheme", scheme,
         "-destination", "platform=macOS,arch=arm64", "-derivedDataPath", ".build/dd", *only],
        cwd=copy, text=True,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT).stdout
    failed = re.search(r"^Failing tests:\n((?:\t.*\n)+)", output, re.M)
    if failed:
        return "CAUGHT", "; ".join(sorted(set(failed[1].strip().split("\n\t"))))
    if "** TEST SUCCEEDED **" in output and re.search(r"Test [Cc]ase '.*' passed", output):
        return "SURVIVED", ""
    return "ERROR", next(iter(re.findall(r"error: (.{0,120})", output)), "no test ran")


def run(item: dict, copies: queue.Queue) -> bool:
    copy = copies.get()
    path = copy / item["file"]
    original = path.read_text()
    path.write_text(original.replace(item["old"], item["new"]))
    try:
        verdict, detail = test(copy, item.get("ui"))
    finally:
        path.write_text(original)
        copies.put(copy)
    print(f"{verdict:<9} {item['name']}" + (f"  [{detail}]" if detail else ""), flush=True)
    return verdict == "CAUGHT"


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__, file=sys.stderr)
        return 2
    breaks = json.loads(pathlib.Path(sys.argv[1]).read_text())
    for item in breaks:
        count = (REPO / item["file"]).read_text().count(item["old"])
        if count != 1:
            print(f"ERROR: {item['name']}: `old` occurs {count} times in {item['file']}", file=sys.stderr)
            return 2

    copies = queue.Queue()
    for number in range(WORKERS):
        copies.put(make_copy(number))
    caught = []
    for group, workers in ([b for b in breaks if "ui" not in b], WORKERS), ([b for b in breaks if "ui" in b], 1):
        with concurrent.futures.ThreadPoolExecutor(workers) as pool:
            caught += pool.map(lambda item: run(item, copies), group)
    print(f"\n{sum(caught)} of {len(breaks)} caught")
    return 0 if all(caught) else 1


if __name__ == "__main__":
    sys.exit(main())
