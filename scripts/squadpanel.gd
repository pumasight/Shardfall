# Shardfall - GPL-3.0-or-later
## Job change #36 part 3: the officer panel. Shown when every selected unit is in the same player squad.
## Praise / Encourage / Reprimand call officer.gd (the same rules for both teams), and the reply goes to the log.
## Feature switch "squadpanel" (F4 list, default on).
extends VBoxContainer

const OfficerScript = preload("res://scripts/officer.gd")

var main          # main.gd: selected units
var hud_ref       # hud.gd: message()
var shown := false  # true while a squad is selected (hud.gd shows the OFFICER card)
var squad = null  # the squad shown right now (null = panel hidden)
var _title: Label
var _card: Label
var _bar: ProgressBar
var _lead: Label
var _why: Label
var _work: Label
var _cool: Label
var _reply: Label
var _auth: Button
var _decision: Label
var _bm_label: Label
var _alone: CheckBox
var _ident: Label       # #199: the Identity tab text
var _tab_btn: Button
var _show_ident := false
# Job change #78 slice 5: what each authority level lets the leader do on his own (shown as the tooltip).
const AUTH_TIPS := [
	"Cautious: the leader holds his ground. He still withdraws when outnumbered, but waits 90 s between withdrawals.",
	"Balanced: the leader holds, and pulls back 10 m or to cover when outnumbered (every 45 s).",
	"Bold: same as Balanced for now; counter-attacks come later.",
]


func _ready() -> void:
	# #138: this is the BODY of the OFFICER card (hud.gd wraps it in _card), so it carries no frame of its own.
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(240, 0)
	var box := self
	_title = _text(box)
	_tab_btn = Button.new()   # #199: Orders / Identity tabs on the same card
	_tab_btn.focus_mode = Control.FOCUS_NONE
	_tab_btn.tooltip_text = "Who he is: blurb, record, medals."
	_tab_btn.pressed.connect(func():
		_show_ident = not _show_ident
		_refresh())
	box.add_child(_tab_btn)
	_ident = _text(box)
	_card = _text(box)
	_bar = ProgressBar.new()
	_bar.max_value = 100.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(200, 14)
	box.add_child(_bar)
	_lead = _text(box)
	_why = _text(box)
	_work = _text(box)
	_cool = _text(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	if G.Features.on("officer_stories"):   # otherwise the grade after the mission is the judgement
		_btn(row, "Praise", _praise)
	_btn(row, "Encourage", _encourage)
	if G.Features.on("officer_stories"):
		_btn(row, "Reprimand", _reprimand)
	var row2 := HBoxContainer.new()   # second row: five buttons in one row made the side column too wide
	box.add_child(row2)
	_btn(row2, "Go there", go_there)
	_btn(row2, "Bring together", _bring_together)   # #93d
	_btn(row2, "Roll call", _roll_call)
	# Job change #78 slice 5: authority button (Cautious / Balanced / Bold), cycles on click.
	_auth = Button.new()
	_auth.focus_mode = Control.FOCUS_NONE
	_auth.tooltip_text = "How freely the officer acts: Cautious, Balanced or Bold. Click to change."
	_auth.pressed.connect(_cycle_authority)
	box.add_child(_auth)
	var row3 := HBoxContainer.new()   # #188b: how many men the base keeps, and the "leave this squad alone" switch
	box.add_child(row3)
	_bm_label = Label.new()
	_bm_label.add_theme_font_size_override("font_size", 12)
	_bm_label.tooltip_text = "Men the base keeps back. Extra base men reinforce thin squads far out."
	row3.add_child(_bm_label)
	_btn(row3, "-", func(): G.issue(G.PLAYER, {"type": "base_min", "delta": -1}))
	_btn(row3, "+", func(): G.issue(G.PLAYER, {"type": "base_min", "delta": 1}))
	_alone = CheckBox.new()
	_alone.text = "Alone on purpose"
	_alone.focus_mode = Control.FOCUS_NONE
	_alone.tooltip_text = "This squad is never reinforced (a lone post or a decoy)."
	_alone.toggled.connect(func(on: bool):
		if squad != null:
			G.issue(G.PLAYER, {"type": "alone", "squad": squad, "on": on}))
	box.add_child(_alone)
	_decision = _text(box)
	_reply = _text(box)


## Called every frame by hud.gd with the selected units. Shows the panel only for one whole squad.
func show_for(sel: Array) -> void:
	squad = _squad_of(sel)
	if squad == null or main == null or hud_ref == null or not G.Features.on("squadpanel"):
		squad = null
		shown = false
		return
	shown = true
	_refresh()


## The one squad all selected units belong to (null if any unit is not a player squad member).
func _squad_of(sel: Array):
	var found = null
	for u in sel:
		if not is_instance_valid(u) or u.get("team") != G.PLAYER:
			return null
		var s = u.get("squad")
		if s == null or (found != null and s != found):
			return null
		found = s
	if found == null or found.rec.is_empty():
		return null
	return found


func _refresh() -> void:
	var o: Dictionary = squad.rec
	var coh: float = G.Bonds.cohesion(squad) if OfficerScript.conscience_on() else 0.0
	var v := clampf(OfficerScript.leadership(o, 0) + coh, 0.0, 100.0)
	if G.Company.kind_of(squad.living()) == "mixed":
		_title.text = G.SquadView.company_line(squad)
	else:
		_title.text = "%s squad - officer %s" % [squad.name, squad.officer]
	_card.text = OfficerScript.card_line(o)
	_tab_btn.text = "Hide biography" if _show_ident else "Show biography"
	_ident.visible = _show_ident
	_ident.text = G.OfficerIdentity.text_for(o, squad.officer, squad.leader) if _show_ident else ""
	if G.OfficerScript.conscience_on() and o.has("leaning"):
		_card.text += "\n" + OfficerScript.leaning_line(o)
		var tl := OfficerScript.troubled_line(o)
		if tl != "":
			_card.text += "\n" + tl
		var sl := OfficerScript.stage_line(o)
		if sl != "":
			_card.text += "\n" + sl
		var bl: String = G.Bonds.line(squad.team, squad)
		if bl != "":
			_card.text += "\n" + bl
	_bar.value = v
	_lead.text = "Leadership: %s (%d)" % [OfficerScript.label(v), int(v)]
	_why.text = "%s: %s. Confidence %d, trust %d." % [squad.officer, OfficerScript.label(v), int(o["confidence"]), int(o["trust"])]
	var cl := OfficerScript.level(o)
	if cl > 0:
		_why.text += " Conflict with your orders: %s (%d)." % [["", "mild", "firm", "hard"][cl], int(OfficerScript.conflict_leadership(o))]
	elif OfficerScript.agreeable(o):
		_why.text += " Agrees with your decisions (+%d)." % int(OfficerScript.AGREE_LEADERSHIP)
	if coh < 0.0:
		_why.text += " Rival officers close by: cohesion %d." % int(coh)
	_work.text = "Work record: held %d, lost %d, kills %d, %s infantry" % [int(o["held"]), int(o["lost"]), int(o["kills"]), G.Company.cap_text(squad.living())]
	# Job change #86 slice 2: the squad flag for illness (green "+" on each sick trooper).
	var sick := 0
	for m in squad.members:
		if is_instance_valid(m) and m.sick_until > 0.0:
			sick += 1
	if sick > 0:
		_work.text += " - SICK: %d" % sick
	_cool.text = "Next feedback in %d s" % ceili(float(o["cool"])) if float(o["cool"]) > 0.0 else "Feedback ready"
	_bm_label.text = "Base keeps %d men " % G.Reinforce.base_min[G.PLAYER]
	if _alone.button_pressed != squad.alone_on_purpose:
		_alone.set_pressed_no_signal(squad.alone_on_purpose)
	_auth.text = "Authority: %s" % squad.authority_name()
	_auth.tooltip_text = AUTH_TIPS[clampi(squad.authority, 0, AUTH_TIPS.size() - 1)] + "\nClick to change."
	# Job change #78 slice 6: what the leader last did without being asked.
	_decision.text = "Last decision: %s" % squad.last_decision if squad.last_decision != "" else "Last decision: none yet"
	if not squad.objective.is_empty():
		_decision.text = "Objective: %s" % squad.objective["label"]


## Job change #78 slice 7: centre the camera on the squad (same jump the "." key makes to idle units).
func go_there() -> void:
	if squad == null or main == null or main.get("cam") == null:
		return
	main.cam.position = squad._centre()


## Job change #78 slice 5: step the leader's authority and tell the player what changed.
func _cycle_authority() -> void:
	if squad == null:
		return
	squad.cycle_authority()
	_refresh()
	if hud_ref != null:
		hud_ref.message("%s (Squad %s): authority now %s" % [squad.officer, squad.name, squad.authority_name()])


func _roll_call() -> void:
	if squad != null:
		for line in G.SquadView.roll_call(squad):
			hud_ref.message(line, Color(0.85, 0.92, 1.0), "report")


## Praise after good work (judged by the work record) or poor work.
func _praise() -> void:
	if squad == null:
		return
	var good: bool = OfficerScript.good_work(squad.rec)
	if not good:
		G.Bonds.on_undeserved_praise(squad.team, squad.rec)   # #93c: rivals resent unearned praise
	_say(OfficerScript.praise(squad.rec, good)["reply"])


## #93d: calm the worst bond this officer has (a Rival first). Free, once per pair per 5 minutes.
func _bring_together() -> void:
	if squad == null:
		return
	var other = G.Bonds.bring_together(squad)
	if other == null:
		_reply.text = "Nobody needs bringing together right now."
	else:
		_reply.text = "%s and %s talk it over." % [squad.officer, other.officer]
	_refresh()


func _encourage() -> void:
	if squad == null:
		return
	# The morale lift it returns is for #33 (morale); not applied yet.
	_say(OfficerScript.encourage(squad.rec)["reply"])


## Reprimand from the panel is private (not in front of the squad).
func _reprimand() -> void:
	if squad == null:
		return
	_say(OfficerScript.reprimand(squad.rec, not OfficerScript.good_work(squad.rec), false, G.time)["reply"])


func _say(reply: String) -> void:
	if squad == null:
		return
	_reply.text = "%s: \"%s\"" % [squad.officer, reply]
	_refresh()
	if hud_ref != null:
		hud_ref.message(_reply.text)


func _text(box: VBoxContainer) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 12)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(200, 0)
	box.add_child(l)
	return l


func _btn(row: HBoxContainer, t: String, cb: Callable) -> void:
	var bt := Button.new()
	bt.text = t
	bt.focus_mode = Control.FOCUS_NONE
	bt.pressed.connect(cb)
	row.add_child(bt)
