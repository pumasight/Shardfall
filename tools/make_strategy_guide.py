#!/usr/bin/env python3
"""Shardfall strategy guide, generated from the game's own files so it never goes stale.
Writes docs/strategy-guide.html (self-contained, no scripts, no motion).
  Tables (units, buildings, numbers, drills, controls, recent changes) are READ from: scripts/g.gd, scripts/drills.gd,
  README.md and git log. The written advice is in PROSE below: when a change alters how the game should be played, edit PROSE too.
Run: python3 tools/make_strategy_guide.py   (also: tools/make_strategy_guide.py --check  exits 1 if the file is out of date)
Made by Claude for Tim Hall, 2026-12-09."""
import html, os, re, subprocess, sys, datetime

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "strategy-guide.html")
CSS = """
:root{--bg:#f6f3ee;--ink:#25221f;--mute:#6f665c;--line:#ddd5c9;--card:#fff;--a:#2f6f8f;--b:#b5543f;--c:#4f8a5b;--d:#b07d1e;--e:#6b4e8f}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:17px/1.55 "Noto Sans",system-ui,sans-serif}
.w{max-width:1040px;margin:0 auto;padding:30px 22px 60px}
h1{font:700 34px/1.2 "Noto Serif",Georgia,serif;margin:0 0 6px}h2{font:700 22px "Noto Serif",Georgia,serif;margin:34px 0 10px;padding-top:8px;border-top:3px solid var(--ink)}
.sub{color:var(--mute);margin:0 0 18px}.g{display:grid;gap:14px}.g2{grid-template-columns:repeat(2,1fr)}.g3{grid-template-columns:repeat(3,1fr)}.g4{grid-template-columns:repeat(4,1fr)}
@media(max-width:800px){.g2,.g3,.g4{grid-template-columns:1fr}}
.c{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:14px 16px}.c h3{margin:0 0 6px;font-size:17px}
.c.t{border-top:5px solid var(--col,var(--a))}.big{font:700 40px/1 "Noto Serif",serif;color:var(--col,var(--a))}
.n{display:inline-flex;width:30px;height:30px;border-radius:50%;background:var(--col,var(--a));color:#fff;font-weight:700;align-items:center;justify-content:center;margin-right:8px}
table{width:100%;border-collapse:collapse;background:var(--card);border:1px solid var(--line);border-radius:10px;overflow:hidden;font-size:15px}
th,td{padding:7px 10px;text-align:left;border-bottom:1px solid var(--line);vertical-align:top}th{background:#ece5da;font-size:13px;text-transform:uppercase;letter-spacing:.04em}
kbd{background:#fff;border:1px solid #b9b0a3;border-bottom-width:2px;border-radius:5px;padding:0 6px;font:600 14px ui-monospace,monospace}
.tip{background:#fff8e1;border-left:5px solid var(--d);padding:10px 14px;border-radius:8px;margin:12px 0}
.bad{background:#fdecea;border-left:5px solid var(--b);padding:10px 14px;border-radius:8px;margin:12px 0}
.flow{display:flex;flex-wrap:wrap;gap:8px;align-items:center}.flow .s{background:var(--card);border:2px solid var(--col,var(--a));border-radius:10px;padding:8px 12px;font-weight:600}.flow .ar{color:var(--mute);font-size:22px}
.foot{margin-top:40px;color:var(--mute);font-size:14px}ul{margin:6px 0 0;padding-left:20px}li{margin:3px 0}
.pill{display:inline-block;border-radius:12px;padding:1px 10px;font-size:13px;font-weight:600;color:#fff;background:var(--col,var(--a))}
"""


def read(p):
    with open(os.path.join(ROOT, p), encoding="utf-8") as f:
        return f.read()


def esc(s):
    return html.escape(str(s))


def table_block(src, name):
    m = re.search(r"const %s := \{\n(.*?)\n\}\n" % name, src, re.S)
    return m.group(1) if m else ""


def entries(block):
    """{id: text of its dict} for the top-level entries of a const table."""
    out, cur, depth, key = {}, [], 0, None
    for line in block.split("\n"):
        if depth == 0:
            m = re.match(r'\t"(\w+)": \{', line)
            if m:
                key, cur = m.group(1), []
        if key:
            cur.append(line)
            depth += line.count("{") - line.count("}")
            if depth == 0:
                out[key] = "\n".join(cur)
                key = None
    return out


def field(txt, k, default=None):
    m = re.search(r'"%s": ("([^"]*)"|[-\d.]+|true|false)' % k, txt)
    if not m:
        return default
    return m.group(2) if m.group(2) is not None else m.group(1)


def const(src, name, default="?"):
    m = re.search(r"const %s\s*:?=\s*([-\d.]+)" % name, src)
    return m.group(1) if m else default


def num(v, nd=1):
    try:
        f = float(v)
        return str(int(f)) if f == int(f) else f"{f:.{nd}f}"
    except Exception:
        return "-"


def pct(v):
    try:
        return f"{round(float(v) * 100)}%"
    except Exception:
        return "?"


def build():
    g = read("scripts/g.gd")
    units, blds = entries(table_block(g, "UNITS")), entries(table_block(g, "BUILDINGS"))
    uorder = re.search(r"const UNIT_ORDER := \[(.*?)\]", g, re.S)
    uorder = re.findall(r'"(\w+)"', uorder.group(1)) if uorder else list(units)
    border = re.findall(r'"(\w+)"', (re.search(r"const BUILD_ORDER := \[(.*?)\]", g, re.S) or [0, ""])[1])

    # --- tables
    rows = []
    for k in uorder:
        t = units.get(k)
        if not t:
            continue
        armed = float(field(t, "dmg", 0) or 0) > 0
        rows.append("<tr><td><b>%s</b></td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>" % (
            esc(field(t, "name")), num(field(t, "cost")), esc(field(t, "from", "")).replace("factory", "Factory").replace("barracks", "Barracks"),
            num(field(t, "hp")), num(field(t, "range")) if float(field(t, "range", 0) or 0) > 0 else "-",
            num(field(t, "speed")), esc(field(t, "hint", ""))))
    unit_table = ('<table><tr><th>Unit</th><th>Cost</th><th>Built at</th><th>HP</th><th>Range</th><th>Speed</th><th>What it is for</th></tr>%s</table>' % "".join(rows))

    names = {k: field(t, "name") for k, t in blds.items()}
    chain = []
    for k in border:
        t = blds.get(k)
        if t:
            req = field(t, "req", "")
            chain.append((field(t, "name"), num(field(t, "cost")), names.get(req, "") if req else ""))
    brow = "".join("<tr><td><b>%s</b></td><td>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>" % (
        esc(n), c, esc(r) or "-", esc(field(blds[k], "power", "0")), esc(field(blds[k], "hint", "")))
        for k, (n, c, r) in zip([x for x in border if x in blds], chain))
    hq = blds.get("hq")
    if hq:
        brow = "<tr><td><b>%s</b></td><td>-</td><td>-</td><td>%s</td><td>%s</td></tr>" % (
            esc(field(hq, "name")), esc(field(hq, "power", "0")), esc(field(hq, "hint", ""))) + brow
    build_table = '<table><tr><th>Building</th><th>Cost</th><th>Needs</th><th>Power</th><th>What it does</th></tr>%s</table>' % brow
    flow = '<span class="ar">&rarr;</span>'.join(
        '<div class="s" style="--col:var(--%s)">%s <small>%s</small></div>' % ("acdebd"[i % 6] if False else ["d", "c", "a", "e", "b", "a", "e"][i % 7], esc(n), c)
        for i, (n, c, r) in enumerate(chain))

    hg_dmg, hg_rng, hg_sight = const(g, "HIGH_GROUND_DAMAGE"), const(g, "HIGH_GROUND_RANGE"), const(g, "HIGH_GROUND_SIGHT")
    forest, salvage, rubble = const(g, "FOREST_SIGHT"), const(g, "SALVAGE"), const(g, "RUBBLE")
    hg_rng_p = round((float(hg_rng) - 1) * 100) if hg_rng != "?" else "?"
    hg_sight_p = round((float(hg_sight) - 1) * 100) if hg_sight != "?" else "?"

    # --- drills
    d = read("scripts/drills.gd")
    drills = re.findall(r'"name": "([^"]+)", "drill": true, "par_minutes": (\d+)', d)
    drill_html = " &middot; ".join("<b>%s</b> (%s min)" % (esc(n), m) for n, m in drills)

    # --- controls from the README table
    rd = read("README.md")
    m = re.search(r"## Controls\n(.*?)\nBarracks and factories", rd, re.S)
    crow = ""
    if m:
        for line in m.group(1).split("\n"):
            c = [x.strip() for x in line.strip().strip("|").split("|")]
            if len(c) == 2 and c[0] not in ("Input", "---") and not set(c[0]) <= set("-"):
                crow += "<tr><td>%s</td><td>%s</td></tr>" % (esc(c[0].replace("`", "")), esc(re.sub(r"[`*]", "", c[1])))
    controls = '<table><tr><th>Input</th><th>Action</th></tr>%s</table>' % crow

    # --- what changed lately
    try:
        log = subprocess.run(["git", "-C", ROOT, "log", "-n", "400", "--format=%h|%ad|%s", "--date=short", "--", "scripts", "data", "tests"],
                             capture_output=True, text=True, timeout=20).stdout.split("\n")
        head = subprocess.run(["git", "-C", ROOT, "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip()
    except Exception:
        log, head = [], "?"
    chg = []
    for l in log:
        p = l.split("|", 2)
        if len(p) == 3 and p[2].startswith("Job change"):
            s = re.sub(r"^Job change\s*#?\w*:?\s*", "", p[2])
            if not re.search(r"(refactor|lint|ratchet|perf|check|test|docs|baseline|^step \d|throttle|director guards|saveload|feature modules)", s, re.I):
                chg.append("<li><span style='color:var(--mute)'>%s</span> %s</li>" % (p[1], esc(s)))
        if len(chg) >= 12:
            break
    changes = "<ul>%s</ul>" % "".join(chg) if chg else "<p>No recent gameplay changes found.</p>"

    body = PROSE
    for k, v in {
        "@@FLOW@@": flow, "@@UNIT_TABLE@@": unit_table, "@@BUILD_TABLE@@": build_table, "@@HG_DMG@@": pct(hg_dmg),
        "@@HG_RANGE@@": str(hg_rng_p), "@@HG_SIGHT@@": str(hg_sight_p), "@@FOREST@@": num(forest), "@@SALVAGE@@": pct(salvage),
        "@@RUBBLE@@": pct(rubble), "@@DRILLS@@": drill_html, "@@CONTROLS@@": controls, "@@CHANGES@@": changes,
        "@@COMMIT@@": head, "@@DATE@@": datetime.date.today().isoformat(),
    }.items():
        body = body.replace(k, v)
    return '<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Shardfall Strategy Guide</title><style>%s</style></head><body><div class="w">%s</div></body></html>' % (CSS, body)


PROSE = """
<h1>Shardfall Strategy Guide</h1>
<p class="sub">How to win: economy first, the right unit for the job, and orders your troops can keep. This page rebuilds itself from the game's files, so it stays current.</p>

<div class="g g3">
 <div class="c t" style="--col:var(--c)"><div class="big">1</div><h3>Income</h3>Crystals &rarr; Harvester &rarr; Refinery &rarr; credits. No income, no army. Keep <b>two harvesters</b>.</div>
 <div class="c t" style="--col:var(--a)"><div class="big">2</div><h3>Right unit</h3>Every unit has a counter. Mixed armies beat big single-type armies.</div>
 <div class="c t" style="--col:var(--b)"><div class="big">3</div><h3>Orders that hold</h3>Posts, squads and a base minimum, so your units stay where they are useful.</div>
</div>
<p><b>Goal:</b> destroy every enemy structure. <b>You lose</b> when all your buildings are gone (in Skirmish, all your fighters too).</p>

<h2>1. The opening: build in this order</h2>
<div class="flow">@@FLOW@@</div>
<ul>
 <li>Each building needs the one before it (the tech chain). <b>Low power slows production and switches turrets off</b>, so add a Power Plant before you add anything big.</li>
 <li>Build a <b>second Harvester (900)</b> early. It is the best investment in the game, and it is also the enemy's favourite target.</li>
 <li>Set a <b>rally point</b> (select Barracks/Factory, right-click the ground) so new units gather where you want them.</li>
 <li>Scouts (60) and Air Scouts (40) are cheap eyes. Find the enemy's harvesters and turrets before you commit.</li>
</ul>

<h2>2. Who beats whom</h2>
@@UNIT_TABLE@@
<div class="tip"><b>Rule of thumb:</b> infantry beats infantry, rockets beat armour, tanks beat buildings and vehicles, mortars beat everything that stands still. Bring a few of each, and protect the soft ones (medics, mortars, sensors) with the hard ones.</div>

<div class="tip"><b>Difficulty in missions 2-8:</b> Normal is the standard game. <b>Hard</b> sends the first wave after about 80 s instead of 120, waves come every ~80 s instead of ~100, the enemy builds its extra defences sooner and starts with 2 more troopers (and 1 more tank from mission 3). <b>Easy</b> is the gentler mirror (first wave ~170 s, ~130 s gaps, one trooper fewer). Mission 1 is economy only, so it does not change.</div>

<h2>3. Terrain is a weapon</h2>
<div class="g g4">
 <div class="c t" style="--col:var(--d)"><h3>High ground</h3>Standing above the target: <b>+@@HG_RANGE@@% range</b>, <b>+@@HG_SIGHT@@% sight</b>. Shooting up the hill from below does only <b>@@HG_DMG@@ damage</b>. Take the hill first.</div>
 <div class="c t" style="--col:var(--c)"><h3>Forest</h3>Units in the trees are seen only from about <b>@@FOREST@@</b> away. Good for ambushes and for hiding your harvesters' escorts.</div>
 <div class="c t" style="--col:var(--a)"><h3>Roads</h3>Units move faster on roads. Lay one with <kbd>L</kbd> then two clicks, between your base and the front.</div>
 <div class="c t" style="--col:var(--e)"><h3>River</h3>From mission 9 on. Cross at the <b>bridge</b> or the <b>ferry</b>; both are choke points you can hold with a few units.</div>
</div>
<p style="color:var(--mute)">Tanks and mortars can also shell a plateau cliff (about 90 s with 3-4 tanks) to open a new way up.</p>

<h2>4. Command your troops, not just your units</h2>
<div class="g g2">
 <div class="c"><h3>Orders list (posts)</h3>Press <kbd>{</kbd> to pick a post kind (Hold, High ground, Defend, Move, Attack-move, Wait, Guard, Patrol, Retreat), then right-click: each click adds post <b>A, B, C&hellip;</b> Units work down the list. <kbd>}</kbd> sets how a post ends (never, 20 s, until clear, until hurt). The ORDERS card lets you drag to reorder.</div>
 <div class="c"><h3>Self-control (automatic)</h3>Posted units chase only a short leash (tanks 4 cells, infantry 6) and walk back. Spare men above the <b>base minimum (default 3)</b> gather behind the thinnest forward squad and go in together. If the base is attacked, the base comes first. Tick <i>Alone on purpose</i> to exclude a squad.</div>
 <div class="c"><h3>Quick orders</h3><kbd>F</kbd> + click attack-move &middot; <kbd>X</kbd> stop &middot; <kbd>G</kbd> hold ground &middot; <kbd>J</kbd> hold squad &middot; <kbd>K</kbd> squad attack &middot; <kbd>1-9</kbd> <kbd>0</kbd> pick an officer &middot; <kbd>H</kbd> jump to base &middot; <kbd>`</kbd> back to where the camera was.</div>
 <div class="c"><h3>Autopilot and staff</h3><kbd>O</kbd> turns autopilot on; <kbd>P</kbd>/<kbd>B</kbd>/<kbd>U</kbd> set doctrine; <kbd>Y</kbd>/<kbd>N</kbd> approve or reject staff proposals. Any order you give yourself wins.</div>
</div>

<h2>5. Morale, rank and conscience</h2>
<ul>
 <li><b>Morale</b> rises with wins and falls with losses (up to 30 points a minute). Shaken troops fire slower and retreat sooner; under 20, some run. Do not trade units for nothing.</li>
 <li><b>Rank:</b> survivors are promoted (Recruit &rarr; Private &rarr; Sergeant &rarr; Captain &rarr; Commander) with more HP and damage. A veteran squad is worth protecting: pull wounded units back to a Medic.</li>
 <li><b>Prisoners and decisions:</b> how you treat prisoners and answer claims is recorded in the recap (Humanity, Integrity, Care). It never changes play unless you switch Reputation on. This is part of the officer stories: switch them on in F4, or play Chaos.</li>
</ul>

<h2>6. Mistakes to avoid</h2>
<div class="bad"><ul>
 <li>One harvester only. A single raid ends your income.</li>
 <li>Building turrets with no spare power: they switch off when power runs low.</li>
 <li>All one unit type. Tanks alone die to a few rocket troopers and an infantry swarm.</li>
 <li>Mortars with no spotter or no guard: they cannot see, and cannot hit what is close.</li>
 <li>Sending lone units forward. They fight alone and the enemy picks them off. Send squads.</li>
 <li>Leaving the base empty: keep the base minimum filled.</li>
</ul></div>

<h2>7. Learn it in short drills</h2>
<p>Under <b>New game</b>, below the campaign, are short single missions that each teach one idea. They are never locked and end with advice from your real losses:</p><p>@@DRILLS@@</p>
<p>Helping to test a new build? Press <kbd>Ctrl+T</kbd> for the <b>TEST card</b>: things to play and check, each with steps. <b>Pass</b> removes one; <b>Broken</b> keeps it and takes a one-line note.</p>
<div class="tip">Campaign: missions 1-6 desert, 7-8 forest, 9 onward on the river map. <kbd>F1</kbd> in the game shows every control.</div>
<h2>8. Reference (generated from the game)</h2>
<h3>Buildings</h3>@@BUILD_TABLE@@
<p style="color:var(--mute)">Salvage: a wrecked vehicle leaves @@SALVAGE@@ of its price for harvesters; a destroyed building leaves @@RUBBLE@@ as rubble.</p>
<details><summary><b>All controls</b> (press F1 in the game for the same list)</summary>@@CONTROLS@@</details>
<h2>What changed lately</h2>@@CHANGES@@
<p class="foot">Generated @@DATE@@ from commit @@COMMIT@@. This page is rebuilt from the game's own files (tools/make_strategy_guide.py), so costs, ranges, drills, controls and the change list are always current. Made by Claude for Tim Hall.</p>
"""

if __name__ == "__main__":
    out = build()
    if "--check" in sys.argv:
        cur = open(OUT, encoding="utf-8").read() if os.path.exists(OUT) else ""
        strip = lambda s: re.sub(r"<h2>What changed lately</h2>.*?</p>\s*</div></body>", "", s, flags=re.S)
        sys.exit(0 if strip(cur) == strip(out) else 1)
    with open(OUT, "w", encoding="utf-8") as f:
        f.write(out)
    print("wrote", OUT)
