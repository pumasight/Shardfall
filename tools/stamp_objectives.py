#!/usr/bin/env python3
# Shardfall - GPL-3.0-or-later
"""Fills "build_n" / "build" / "build_rev" in data/test_objectives.json (#206).
build_n = number of commits in the game repo when the objective was added or last bumped (rev changed). The TEST card
uses it for "NEW SINCE YOU LAST TESTED". Run it after adding an objective or bumping "rev", before the commit.
New or bumped entries get (commit count + 1): the commit that is about to be made. Old entries without a stamp get the
commit that first added their id. Safe to run twice."""
import json, os, subprocess

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
path = os.path.join(root, "data", "test_objectives.json")


def git(*a):
    return subprocess.run(["git", "-C", root, *a], capture_output=True, text=True).stdout.strip()


head = git("rev-parse", "--short", "HEAD")
nxt = int(git("rev-list", "--count", "HEAD") or 0) + 1
data = json.load(open(path, encoding="utf-8"))
for o in data:
    rev = int(o.get("rev", 1))
    if "build_n" not in o:
        first = git("log", "--format=%h", "-S", '"id": "%s"' % o["id"], "--", "data/test_objectives.json").splitlines()
        if first:
            o["build"] = first[-1]
            o["build_n"] = int(git("rev-list", "--count", first[-1]))
        else:
            o["build"], o["build_n"] = "after " + head, nxt
        o["build_rev"] = rev
    elif int(o.get("build_rev", 1)) != rev:
        o["build"], o["build_n"], o["build_rev"] = "after " + head, nxt, rev
json.dump(data, open(path, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
open(path, "a").write("\n")
print("stamped", len(data), "objectives; next build_n", nxt)
