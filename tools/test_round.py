#!/usr/bin/env python3
# Shardfall - GPL-3.0-or-later
"""One-page summary of a test round (#206), for the job to write after each round.
  python3 tools/test_round.py <out-dir> [journal.md]
Writes <out-dir>/test-round-N.md (N = next number): answers since the previous round file (PASS / BROKEN / CANTTELL /
SKIP / NOTE), what waits for a retest (objectives whose rev was bumped), and a plain "Ready to play?" line copied from
the journal's last HAND-OVER line."""
import glob, json, os, re, sys

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = sys.argv[1]
journal = sys.argv[2] if len(sys.argv) > 2 else ""
os.makedirs(out, exist_ok=True)
n = 1 + max([int(re.findall(r"(\d+)\.md$", f)[0]) for f in glob.glob(os.path.join(out, "test-round-*.md"))] or [0])
prev_lines = 0
if n > 1:
    m = re.search(r"results lines: (\d+)", open(os.path.join(out, "test-round-%d.md" % (n - 1))).read())
    prev_lines = int(m.group(1)) if m else 0
res = os.path.join(root, "reports", "test-results.md")
lines = [l.rstrip("\n") for l in open(res, encoding="utf-8")] if os.path.exists(res) else []
rows = [[p.strip() for p in l.split(" | ")] for l in lines[prev_lines:] if l.count(" | ") >= 4]
groups = {k: [r for r in rows if r[2] == k] for k in ("PASS", "BROKEN", "CANTTELL", "SKIP", "NOTE", "REGRESSION")}
objs = json.load(open(os.path.join(root, "data", "test_objectives.json"), encoding="utf-8"))
retest = [o["id"] for o in objs if int(o.get("rev", 1)) > 1]
ready = "unknown (no journal given)"
if journal and os.path.exists(journal):
    hs = [l for l in open(journal, encoding="utf-8") if l.startswith("HAND-OVER:")]
    if hs:
        ready = hs[-1].strip()
t = ["# Test round %d" % n, "", "results lines: %d" % len(lines), ""]
for k, title in (("PASS", "Passed"), ("BROKEN", "Broken"), ("CANTTELL", "Could not tell"), ("SKIP", "Skipped"), ("NOTE", "Free notes (triage first)"), ("REGRESSION", "Reopened by a failing guard")):
    t.append("## %s (%d)" % (title, len(groups[k])))
    t += ["- %s: %s %s" % (r[1], r[4], ("(" + r[5] + ")") if len(r) > 5 and r[5] else "") for r in groups[k]] or ["- none"]
    t.append("")
t += ["## Waiting for a retest (fixed, rev bumped)", ", ".join(retest) or "none", "", "## Ready to play?", ready, ""]
open(os.path.join(out, "test-round-%d.md" % n), "w").write("\n".join(t))
print("wrote test-round-%d.md" % n)
