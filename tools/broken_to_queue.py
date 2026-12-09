#!/usr/bin/env python3
# Shardfall - GPL-3.0-or-later
"""Prints a queue line for every objective whose LATEST answer in reports/test-results.md is BROKEN.
Usage: python3 tools/broken_to_queue.py [results.md] [data/test_objectives.json]
An answer line is: date | id | PASS or BROKEN | from | note. A later PASS clears an earlier BROKEN.
"""
import json, os, sys

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
res = sys.argv[1] if len(sys.argv) > 1 else os.path.join(root, "reports", "test-results.md")
data = sys.argv[2] if len(sys.argv) > 2 else os.path.join(root, "data", "test_objectives.json")
titles = {}
if os.path.exists(data):
    with open(data, encoding="utf-8") as f:
        titles = {o["id"]: o["title"] for o in json.load(f)}
last = {}
if os.path.exists(res):
    for line in open(res, encoding="utf-8"):
        parts = [p.strip() for p in line.split(" | ")]
        if len(parts) >= 5 and parts[2] in ("PASS", "BROKEN"):
            last[parts[1]] = parts
for id, p in last.items():
    if p[2] == "BROKEN":
        print('- [ ] FIX test objective %s "%s" (from %s) is BROKEN. Tim\'s note: %s. When fixed, bump "rev" of this entry in data/test_objectives.json so it is open again.'
              % (id, titles.get(id, id), p[3], p[4] or "(none)"))
