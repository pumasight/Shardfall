#!/usr/bin/env python3
# Shardfall - GPL-3.0-or-later
"""Prints a queue line for every objective whose LATEST answer in reports/test-results.md is BROKEN.
Usage: python3 tools/broken_to_queue.py [results.md] [data/test_objectives.json]
An answer line is: date | id | PASS, BROKEN, CANTTELL, SKIP or NOTE | from | note | attachments (#206).
A later PASS clears an earlier BROKEN. A free note (id free-..., NOTE) is printed as a FIX candidate to triage until a
line "date | free-... | TRIAGED | ... " is appended for it (the job does that after it made a queue item or dismissed it).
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
notes = {}
if os.path.exists(res):
    for line in open(res, encoding="utf-8"):
        parts = [p.strip() for p in line.split(" | ")]
        if len(parts) >= 5 and parts[2] in ("PASS", "BROKEN"):
            last[parts[1]] = parts
        elif len(parts) >= 5 and parts[2] == "NOTE":
            notes[parts[1]] = parts
        elif len(parts) >= 3 and parts[2] == "TRIAGED":
            notes.pop(parts[1], None)
for id, p in last.items():
    if p[2] == "BROKEN":
        att = (" Attachments: %s." % p[5]) if len(p) > 5 and p[5] else ""
        print('- [ ] FIX test objective %s "%s" (from %s) is BROKEN. Tim\'s note: %s.%s When fixed, bump "rev" of this entry in data/test_objectives.json (run tools/stamp_objectives.py) so it is open again.'
              % (id, titles.get(id, id), p[3], p[4] or "(none)", att))
for id, p in notes.items():
    att = (" Attachments: %s." % p[5]) if len(p) > 5 and p[5] else ""
    print('- [ ] FIX (triage) free note %s from Tim: "%s".%s Reproduce, then fix or dismiss; append "date | %s | TRIAGED | free | what you did" to reports/test-results.md.'
          % (id, p[4], att, id))
