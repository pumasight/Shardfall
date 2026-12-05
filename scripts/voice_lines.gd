# Shardfall - GPL-3.0-or-later
# ONE table of spoken lines (#153). tools/voices/render.py reads LINES and VOICES from this file,
# so to change a line or a voice edit it here and run tools/voices/render.sh. Lines are short, plain, role based
# (no names): the speaker's voice carries the character. Importance comes from message_kinds.gd (kind -> 1-5).
extends RefCounted

const MK = preload("res://scripts/message_kinds.gd")

## role -> [Kokoro voice, language]. Staff: one fixed voice each. Officers: a pool, picked by officer number + trait.
const VOICES := {
	"quartermaster": ["bm_george", "en-gb"],
	"operations": ["am_michael", "en-us"],
	"intelligence": ["af_nicole", "en-us"],
	"logistics": ["bm_lewis", "en-gb"],
	"personnel": ["bf_emma", "en-gb"],
	"enemy": ["am_onyx", "en-us"],
}
const OFFICER_POOL := [["am_adam", "en-us"], ["am_eric", "en-us"], ["am_liam", "en-us"], ["bm_daniel", "en-gb"],
	["af_river", "en-us"], ["af_sarah", "en-us"], ["bf_alice", "en-gb"], ["am_echo", "en-us"]]
const SQUAD_NAMES := ["alpha", "bravo", "charlie", "delta", "echo", "foxtrot", "golf", "hotel"]

## id -> [text, kind, role, keywords ("a|b": the message must hold one; "" = default for this kind and role)].
## One line per row. Format is read by tools/voices/render.py: keep it on one line per entry.
const LINES := {
	"enemy_building_down__operations": ["Enemy structure destroyed.", "enemy_building_down", "operations", ""],
	"base_attacked__operations": ["Base under attack!", "base_attacked", "operations", ""],
	"base_attacked__officer": ["Contact at the base. Need support!", "base_attacked", "officer", ""],
	"building_lost__operations": ["We lost a building.", "building_lost", "operations", ""],
	"objective__ok": ["Objective complete.", "objective", "operations", "complete|victory"],
	"objective__fail": ["Objective failed.", "objective", "operations", "failed|defeat"],
	"objective__operations": ["Objective update.", "objective", "operations", ""],
	"save_failed__operations": ["Save failed.", "save_failed", "operations", ""],
	"wave_warning__intelligence": ["Enemy attack wave incoming.", "wave_warning", "intelligence", ""],
	"wave_warning__operations": ["Enemy force approaching.", "wave_warning", "operations", ""],
	"enemy_sighted__intelligence": ["Enemy units spotted.", "enemy_sighted", "intelligence", ""],
	"enemy_sighted__officer": ["Enemy in sight.", "enemy_sighted", "officer", ""],
	"promotion__personnel": ["A soldier has been promoted.", "promotion", "personnel", "promoted"],
	"promotion__fallen": ["We have lost an officer.", "promotion", "personnel", ""],
	"support_request__officer": ["We are in contact. Requesting support.", "support_request", "officer", ""],
	"support_request__retreat": ["Pulling back. We are outnumbered.", "support_request", "officer", "pulling back|outnumbered"],
	"support_request__operations": ["A squad requests support.", "support_request", "operations", ""],
	"decision__operations": ["Sir, a decision is waiting.", "decision", "operations", ""],
	"defection__personnel": ["An officer has left his post.", "defection", "personnel", ""],
	"harvester_lost__logistics": ["Harvester lost.", "harvester_lost", "logistics", ""],
	"comeback__quartermaster": ["Reserves are on the way.", "comeback", "quartermaster", ""],
	"unit_ready__quartermaster": ["Production complete.", "unit_ready", "quartermaster", ""],
	"unit_ready__logistics": ["Salvage delivered.", "unit_ready", "logistics", "salvaged"],
	"weather__intelligence": ["Weather change reported.", "weather", "intelligence", ""],
	"report__operations": ["Operations report.", "report", "operations", ""],
	"report__officer": ["Squad reporting in.", "report", "officer", ""],
	"report__intelligence": ["Intelligence report.", "report", "intelligence", ""],
	"staff_setting__quartermaster": ["Quartermaster, understood.", "staff_setting", "quartermaster", ""],
	"staff_setting__operations": ["Operations, understood.", "staff_setting", "operations", ""],
	"order_ack__officer": ["Yes, sir.", "order_ack", "officer", ""],
	"order_ack__operations": ["Order received.", "order_ack", "operations", ""],
	"order_fail__quartermaster": ["Unable to comply.", "order_fail", "quartermaster", ""],
	"order_fail__operations": ["That order cannot be carried out.", "order_fail", "operations", ""],
	"tip__operations": ["Commander, a tip for you.", "tip", "operations", ""],
	"enemy_taunt__enemy": ["Your base will fall.", "base_attacked", "enemy", "general"],
	"enemy_report__enemy": ["General, the front is quiet.", "report", "enemy", "enemy general"],
}

const DEFAULT_ROLE := {"enemy_building_down": "operations", "base_attacked": "operations", "building_lost": "operations",
	"objective": "operations", "save_failed": "operations", "wave_warning": "intelligence", "enemy_sighted": "intelligence",
	"promotion": "personnel", "support_request": "officer", "decision": "operations", "defection": "personnel",
	"harvester_lost": "logistics", "comeback": "quartermaster", "unit_ready": "quartermaster", "weather": "intelligence",
	"report": "operations", "staff_setting": "quartermaster", "order_ack": "officer", "order_fail": "operations", "tip": "operations"}


## Who is speaking, from the words of the message (display only; no game state).
static func role_of(text: String, kind: String) -> String:
	var low := text.to_lower()
	if low.contains("quartermaster"): return "quartermaster"
	if low.contains("operations"): return "operations"
	if low.contains("logistics") or low.contains("scrap") or low.contains("salvage"): return "logistics"
	if low.contains("personnel"): return "personnel"
	if low.contains("intel"): return "intelligence"
	if low.contains("general"): return "enemy"
	if low.contains("squad") or low.contains("(squad "): return "officer"
	return String(DEFAULT_ROLE.get(kind, "operations"))


## Line id for a message, "" when the kind has no voice (other / unknown).
static func line_for(text: String, kind: String = "") -> String:
	var id := kind if MK.KINDS.has(kind) else MK.kind_of(text)
	if id == "":
		return ""
	var role := role_of(text, id)
	var low := text.to_lower()
	var best := ""
	var best_score := -1
	for lid in LINES:
		var row: Array = LINES[lid]
		if row[1] != id:
			continue
		var score := 0
		if row[2] == role:
			score += 2
		var kws := String(row[3])
		if kws != "":
			var hit := false
			for k in kws.split("|"):
				if low.contains(k):
					hit = true
			if not hit:
				continue
			score += 3
		if score > best_score:
			best_score = score
			best = lid
	return best


static func importance_of(lid: String) -> int:
	return MK.importance_of_kind(String(LINES[lid][1])) if LINES.has(lid) else 5


## Officer voice index from the officer number and trait (stable, never the sim RNG).
static func officer_voice(n: int, trait_name: String) -> int:
	var t := 0
	var order: Array = ["Bold", "Careful", "Stubborn", "Loyal", "Proud", "Anxious", "Cunning", "Reckless", "Steady", "Ambitious"]
	if trait_name in order:
		t = order.find(trait_name)
	return (n * 3 + t) % OFFICER_POOL.size()


## Squad number from words like "Alpha squad" / "Squad Bravo"; 0 when none.
static func squad_of(text: String) -> int:
	var low := text.to_lower()
	for i in SQUAD_NAMES.size():
		if low.contains(SQUAD_NAMES[i]):
			return i
	return 0


## res:// path of the recording for a line and its speaker (n = officer number for officer lines, else ignored).
static func path_for(lid: String, n: int = 0, trait_name: String = "") -> String:
	if not LINES.has(lid):
		return ""
	var role: String = LINES[lid][2]
	if role == "officer":
		return "res://assets/voice/officer%d/%s.ogg" % [officer_voice(n, trait_name), lid]
	return "res://assets/voice/%s/%s.ogg" % [role, lid]
