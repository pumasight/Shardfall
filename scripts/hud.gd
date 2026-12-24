extends CanvasLayer
## Sidebar (credits, power, build and train buttons, minimap), messages, selection info, help, end screen.

const CamNav = preload("res://scripts/cam_nav.gd")   # #179
const MinimapScript = preload("res://scripts/minimap.gd")
const TrainingScript = preload("res://scripts/training.gd")
const LevelsScript = preload("res://scripts/levels.gd")
const FxFilter = preload("res://scripts/fx_filter.gd")
const OptHelp = preload("res://scripts/options_help.gd")   # #136
const MK = preload("res://scripts/message_kinds.gd")   # #154
const ReplayRec = preload("res://scripts/replay.gd")   # Job change #95c: Replay button on the start screen
const OverlayScript = preload("res://scripts/overlay.gd")
const ObjectiveScript = preload("res://scripts/objective.gd")
const BattleScript = preload("res://scripts/battle.gd")   # #134
const BattleBarScript = preload("res://scripts/battle_bar.gd")
const Models = preload("res://scripts/models.gd")   # #122 3c: art look for button icons
const Features = preload("res://scripts/features.gd")
const Daynight = preload("res://scripts/daynight.gd")
const Weather = preload("res://scripts/weather.gd")
const TruceBorderScript = preload("res://scripts/truce_border.gd")
const PanelLayoutScript = preload("res://scripts/panel_layout.gd")
const UnitCardScript = preload("res://scripts/unitcard.gd")
var panel_layout   # #120: drag cards by their header (panel_layout.gd)
const BldPanelScript = preload("res://scripts/bldpanel.gd")
const SquadPanelScript = preload("res://scripts/squadpanel.gd")
const CommanderPanelScript = preload("res://scripts/commander_panel.gd")
const OrdersPanelScript = preload("res://scripts/orders_panel.gd")   # #187b
const PauseMenuScript = preload("res://scripts/pause_menu.gd")
const HelpPanelScript = preload("res://scripts/helppanel.gd")
const SIDEBAR_W := 250
const FLOW_MIN_W := 330.0   # narrowest a build-button card may be dragged (about 3 buttons per row), so the top bar cannot become a tall column


var main
var credits_lbl: Label
var power_lbl: Label
var power_bar: ProgressBar
var forces_lbl: Label   # how many troops / vehicles / harvesters / squads the player has
var status_extra: Label   # #161: war fatigue / morale words when the power bar is hidden
var power_state := -1   # 0 ok, 1 tight, 2 low: which fill colour is showing
var sel_lbl: Label
var sel_card: PanelContainer   # #129 step 3: the SELECTED card
var bld_panel   # Job change #68: command panel for one selected player building
var officer_card: PanelContainer   # #138: the OFFICER card (body = squad_panel)
var orders_panel   # #187b: body of the ORDERS card
var orders_card: PanelContainer
var unit_card: PanelContainer   # #198
var unit_panel
var commander_panel   # COMMANDERS card (Tim 2026-12-24)
var commander_card: PanelContainer
var cmd_float: HBoxContainer   # commander panel beside the selected commander
var cmd_strip: VBoxContainer   # names down the left edge
var squad_panel   # Job change #36 part 3: officer panel for one selected squad
var msgs: VBoxContainer
# Job change #76: non-urgent alerts. Mode 0 = calm list, 1 = quiet (urgent only), 2 = old pop-up messages.
const DIGEST_LIFE := 20.0   # seconds before an unpinned alert fades out
const DIGEST_MAX := 6
var digest_mode := 0
var digest_box: VBoxContainer
var digest_items: Array = []   # each: {btn, t, pinned, at, text, n}
var minimap
var help_panel: PanelContainer
var overview_panel: PanelContainer   # Job change #97 part 3: hold-to-show keys list
var overview_lbl: Label
var info_panel: PanelContainer   # change #58: hover info box (key I)
var info_lbl: Label
var features_panel: PanelContainer
var playtest_panel: PanelContainer   # Job change #79
var playtest_focus := 0   # Job change #79 part 3c: index of the item marked ">" in the F10 panel
var level_panel: PanelContainer   # level select, see _build_level_panel()
# Job change #102 step 2: the M panel is a page in the right panel. It replaces the cards while open.
var mission_page: ScrollContainer
var features_page: ScrollContainer   # #102 step 3: holds features_panel inside the right panel
var help_page: ScrollContainer       # #102 step 4: F1 help sheet inside the right panel
var playtest_page: ScrollContainer  # #102 step 6: F10 playtest checklist inside the right panel
var result_page: ScrollContainer  # #105 step 1: level-complete / defeat screen inside the right panel
var side_cards: VBoxContainer
var help_t := 25.0
var help_lbl: Label   # Job change #97: shows the Controls table (pause menu)
var help_sheet: Control   # the F1 help sheet (helppanel.gd, generated from the keymap)
const STATUS_W := 86.0   # each small panel beside the mini map
const STATUS_FONT := 10   # the small text of the STATUS card beside the mini map
var side_panel: Control
var left_panel: PanelContainer   # #116 step 3: left-edge panel holding the MESSAGES card
var hint_panel: PanelContainer   # campaign hint pop-up, created on first use
var hint_lbl: Label
var hint_t := 0.0
var obj_panel: PanelContainer   # #69 always-visible objective box
var top_bar: PanelContainer     # #116 top bar; the objective box sits under it (fix 2026-12-03: they overlapped)
var obj_lbl: Label
var obj_lose_lbl: Label
var obj_collapsed := true   # the objective box is off until F2 / Alt+O (the start-of-mission banner still shows)
var obj_intro: PanelContainer = null   # #129: the big start-of-mission banner
var obj_intro_lbl: Label = null
var obj_intro_t := 7.0   # seconds the big centred intro shows at level start
var chip: Label   # control-mode chip: STRATEGIC / AUTOPILOT / DIRECT: <squad>
# Job change #102 step 1: status badges in the STATUS card (mode, time, weather, idle). The chip is an old place now.
var badge_mode: Label
var badge_time: Label
var badge_wx: Label
var badge_truce: Label   # Job change #102: truce countdown or "War"
var badge_idle: Label
var _badge_last := ""
var end_panel: PanelContainer
var end_lbl: Label
var truce_border   # #73 truce / war frame (truce_border.gd)
var _btn_t := 0.0   # seconds until the next build/unit button refresh
var build_btns := {}
var unit_btns := {}
var shown_money := 0.0


func _ready() -> void:
	panel_layout = PanelLayoutScript.new()
	add_child(panel_layout)
	var overlay = OverlayScript.new()
	overlay.main = main
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	if G.Features.testing():   # #151: small reminder that saves go to the testing folder
		var tt := Label.new()
		tt.text = "testing: saves go to the testing folder"
		tt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 6)
		tt.add_theme_font_size_override("font_size", 11)
		tt.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
		tt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tt)
	# Truce / war frame (#73): above the game view, under the menu panels built below.
	# Job change #99b: the frame sits in its own CanvasLayer above the HUD, so the side panel
	# (added below) cannot cover its right edge.
	var frame_layer := CanvasLayer.new()
	frame_layer.layer = layer + 1
	add_child(frame_layer)
	truce_border = TruceBorderScript.new()
	truce_border.hud_ref = self
	frame_layer.add_child(truce_border)

	var side := PanelContainer.new()
	side_panel = side
	side.anchor_left = 1.0
	side.anchor_right = 1.0
	side.anchor_bottom = 1.0
	side.offset_left = -SIDEBAR_W
	side.grow_horizontal = Control.GROW_DIRECTION_BEGIN   # a wide card grows the panel leftwards, never off the window
	var side_style := _style(Color(0.07, 0.08, 0.1, 0.94))
	side_style.content_margin_right = 14.0   # Tim 2026-12-24: the scrollbar stays clear of the frame's scroll strip
	side_style.content_margin_left = 6.0     # same total as before, so the full-panel pages still fit
	side.add_theme_stylebox_override("panel", side_style)
	add_child(side)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)   # Job change #106: gap between cards
	# #129 step 7: the column scrolls when the docked cards are taller than the window (wheel over it scrolls).
	var col_scroll := ScrollContainer.new()
	col_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	# Tim 2026-12-24: the mini map is pinned at the very top, above the scrolling cards.
	var column := VBoxContainer.new()
	side.add_child(column)
	col_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(col_scroll)
	col_scroll.add_child(vb)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_cards = vb
	panel_layout.dock_target = vb
	panel_layout.dock_rect = func(): return side.get_global_rect()
	if main.cam != null:
		main.cam.panel_rect = func(): return side.get_global_rect()
	mission_page = ScrollContainer.new()
	mission_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	mission_page.visible = false
	side.add_child(mission_page)
	# Job change #102 step 3: the F4 features panel is a right-panel page too (same pattern as the mission page).
	features_page = ScrollContainer.new()
	features_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	features_page.visible = false
	side.add_child(features_page)
	help_page = ScrollContainer.new()
	help_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	help_page.visible = false
	side.add_child(help_page)
	playtest_page = ScrollContainer.new()
	playtest_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	playtest_page.visible = false
	side.add_child(playtest_page)
	result_page = ScrollContainer.new()
	result_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_page.visible = false
	side.add_child(result_page)
	# Job change #106 step 5: the title, money and power bar sit in a STATUS card like the others.
	var st := VBoxContainer.new()
	st.add_theme_constant_override("separation", 2)
	# Job change #116 step 1: credits and power live in a top bar (centred, clear of the side panel and the alerts).
	var top := PanelContainer.new()
	top_bar = top
	top.anchor_left = 0.5
	top.anchor_right = 0.5
	top.offset_left = -600.0
	top.offset_right = 600.0
	top.offset_top = 6.0
	# Job change #129 step 1: the top bar is now only a see-through holder for the STRUCTURES/UNITS cards;
	# money and power moved into the STATUS card. It cannot be dragged or resized itself any more.
	top.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var top_vb := VBoxContainer.new()   # Job change #116 step 2: row 1 credits+power, row 2 the build cards
	top_vb.add_theme_constant_override("separation", 6)
	top.add_child(top_vb)
	var top_hb := HBoxContainer.new()   # credits + power: first rows of the STATUS card (added to `st` below)
	top_hb.add_theme_constant_override("separation", 12)
	st.add_child(top_hb)
	st.move_child(top_hb, 0)
	var top_cards := HBoxContainer.new()
	top_cards.add_theme_constant_override("separation", 8)
	top_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	top_vb.add_child(top_cards)
	credits_lbl = _label("", 14, Color(1.0, 0.85, 0.35))
	top_hb.add_child(credits_lbl)
	# Job change #106 step 2: power as a bar. The numbers text sits on the bar; fill colour says the state.
	power_bar = ProgressBar.new()
	power_bar.show_percentage = false
	power_bar.custom_minimum_size = Vector2(40, 14)
	power_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL   # #120 step 3b: stretches with the top bar
	power_bar.add_theme_stylebox_override("background", _bar_box(Color(0.15, 0.16, 0.19)))
	top_hb.add_child(power_bar)
	power_lbl = _label("", 9, Color.WHITE)
	power_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	power_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	power_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	power_bar.add_child(power_lbl)
	status_extra = _label("", STATUS_FONT, Color(0.8, 0.85, 0.9))
	status_extra.visible = false
	st.add_child(status_extra)
	st.move_child(status_extra, 1)
	forces_lbl = _label("", STATUS_FONT, Color(0.85, 0.9, 1.0))
	st.add_child(forces_lbl)
	st.move_child(forces_lbl, 2)
	# Job change #102 step 1: one compact grid of words; normal = dim, abnormal = bright.
	var bg := GridContainer.new()
	bg.columns = 1
	bg.add_theme_constant_override("h_separation", 6)
	bg.add_theme_constant_override("v_separation", 0)
	badge_mode = _badge()
	bg.add_child(badge_mode)
	badge_idle = _badge()
	bg.add_child(badge_idle)
	badge_time = _badge()
	bg.add_child(badge_time)
	badge_wx = _badge()
	bg.add_child(badge_wx)
	badge_truce = _badge()
	bg.add_child(badge_truce)
	var st2 := VBoxContainer.new()
	st2.add_theme_constant_override("separation", 2)
	st2.add_child(bg)
	# Tim 2026-12-06: game speed on screen (keys - and = do the same).
	var sp := HBoxContainer.new()
	var spd_down := _button()
	spd_down.text = "<<"
	spd_down.tooltip_text = "Slower game speed (- key)"
	spd_down.pressed.connect(func(): if main != null: main._step_speed(-1))
	sp.add_child(spd_down)
	speed_ui = _label("Speed 1x", STATUS_FONT, Color(0.8, 0.9, 1.0))
	speed_ui.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_ui.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.add_child(speed_ui)
	var spd_up := _button()
	spd_up.text = ">>"
	spd_up.tooltip_text = "Faster game speed (= key). Replays stay identical at any speed."
	spd_up.pressed.connect(func(): if main != null: main._step_speed(1))
	sp.add_child(spd_up)
	for sb in [spd_down, spd_up]:
		sb.custom_minimum_size = Vector2(22, 18)
		sb.add_theme_font_size_override("font_size", STATUS_FONT)
	st2.add_child(sp)
	var status_card := _card("STATUS", Color(1.0, 0.8, 0.35), st)
	vb.add_child(status_card)
	# Job change #129 step 2: the objective is a collapsible card right under STATUS (header click folds it).
	var obj_body := VBoxContainer.new()
	obj_lbl = _label("", 15, Color(0.9, 1.0, 0.85))
	obj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	obj_lbl.custom_minimum_size = Vector2(200, 0)
	obj_lose_lbl = _label("", 11, Color(1.0, 0.7, 0.65))
	obj_lose_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	obj_lose_lbl.custom_minimum_size = Vector2(200, 0)
	obj_body.add_child(obj_lbl)
	obj_body.add_child(obj_lose_lbl)
	obj_panel = _card("OBJECTIVE", Color(0.6, 0.95, 0.6), obj_body)
	add_child(obj_panel)   # Tim 2026-12-24: on the main screen, F2 or Alt+O shows and hides it
	obj_panel.custom_minimum_size = Vector2(290, 0)
	obj_panel.visible = false
	# Job change #134: BATTLE card (who is winning). Starts folded to one line: the header shows the verdict.
	card_folded["BATTLE"] = true
	var bat_body := VBoxContainer.new()
	battle = BattleScript.new()
	battle_bar = BattleBarScript.new()
	battle_bar.battle = battle
	battle_lbl = _label("", 12, Color(0.9, 0.92, 0.95))
	battle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	battle_lbl.custom_minimum_size = Vector2(200, 0)
	bat_body.add_child(battle_bar)
	bat_body.add_child(battle_lbl)
	battle_panel = _card("BATTLE", Color(0.95, 0.6, 0.35), bat_body)
	vb.add_child(battle_panel)
	var g1 := HFlowContainer.new()   # #120 3c: re-flows when the card is resized
	g1.custom_minimum_size = Vector2(428, 0)
	top_cards.add_child(_card("STRUCTURES", Color(0.45, 0.7, 1.0), g1, Vector2(FLOW_MIN_W, 0), false))
	for k in G.BUILD_ORDER:
		var b := _button()
		b.pressed.connect(Callable(main, "start_place").bind(k))
		b.custom_minimum_size = Vector2(104, 44)   # compact for the top bar
		g1.add_child(b)
		build_btns[k] = b
	var g2 := HFlowContainer.new()
	g2.custom_minimum_size = Vector2(752, 0)
	top_cards.add_child(_card("UNITS", Color(0.5, 0.9, 0.5), g2, Vector2(FLOW_MIN_W, 0), false))
	for k in G.UNIT_ORDER:
		var b := _button()
		b.pressed.connect(_train.bind(k))
		b.gui_input.connect(_unit_btn_input.bind(k))
		b.tooltip_text = _counter_hint(k)
		b.custom_minimum_size = Vector2(104, 44)
		g2.add_child(b)
		unit_btns[k] = b
	# Request 1: game buttons (same actions as the Esc menu; the action table is pause_menu.gd SIDE_ITEMS).
	var g3 := GridContainer.new()
	g3.columns = 2
	# Job change #106 step 4: the game buttons start folded (click the GAME header to open them).
	card_folded["GAME"] = true
	var game_card := _card("GAME", Color(0.7, 0.72, 0.78), g3)
	vb.add_child(game_card)
	game_card.visible = false   # Tim 2026-12-24: these live in the Esc menu now
	for item in PauseMenuScript.SIDE_ITEMS:
		var gb := _button()
		gb.text = item[1]
		gb.tooltip_text = item[2]
		gb.custom_minimum_size = Vector2(112, 30)
		gb.set_meta("side_action", item[0])   # the sidepanel self-test finds these
		gb.pressed.connect(Callable(main, "_menu_action").bind(item[0]))
		g3.add_child(gb)
	# Job change #100 step 1: one message log in the side panel (newest on top, colour coded, time stamp).
	log_scroll = ScrollContainer.new()
	log_scroll.custom_minimum_size = Vector2(0, 120)
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	log_box = VBoxContainer.new()
	log_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_box.add_theme_constant_override("separation", 2)
	log_scroll.add_child(log_box)
	# Job change #116 step 3: MESSAGES live in a collapsible panel on the left edge (fold it with its header).
	log_scroll.custom_minimum_size = Vector2(250, 200)
	var left := PanelContainer.new()
	left.offset_left = 8.0
	left.offset_top = 60.0
	left.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)
	left_panel = left
	left.visible = false   # Tim 2026-12-24: news shows at the top and fades; history is in the Esc menu
	toast_box = VBoxContainer.new()
	toast_box.anchor_right = 1.0
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_box)
	toast_layer = Control.new()
	toast_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_layer)
	left.add_child(_card("MESSAGES", Color(0.6, 0.8, 1.0), log_scroll, Vector2(150, 60), true))
	_setup_msg_states()
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)
	var mm = MinimapScript.new()
	mm.main = main
	# Tim 2026-12-24: STATUS sits beside the mini map, in small text.
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 4)
	column.add_child(map_row)
	column.move_child(map_row, 0)
	vb.remove_child(status_card)
	map_row.add_child(status_card)
	map_row.add_child(mm)   # full size, between the two small panels
	mm.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var right_card := PanelContainer.new()
	var right_style: StyleBoxFlat = status_card.get_theme_stylebox("panel").duplicate()
	right_style.set_content_margin_all(4)
	right_card.add_theme_stylebox_override("panel", right_style)
	right_card.add_child(st2)
	map_row.add_child(right_card)
	for c in [status_card, right_card]:
		c.custom_minimum_size = Vector2(STATUS_W, 0)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tight: StyleBoxFlat = status_card.get_theme_stylebox("panel")
	tight.set_content_margin_all(4)
	vb.visibility_changed.connect(func(): map_row.visible = vb.visible)   # full-column pages (help, results) cover it
	minimap = mm
	# Job change #116 step 4: layout Classic = the old right-panel cards. Switch "New top bar + left panel layout" off
	# in the F4 features panel (takes effect next game). Same cards, only moved.
	if not G.Features.on("new_layout"):
		var at := 1
		for t in ["STRUCTURES", "UNITS"]:
			for sc in section_cards:
				if sc[0] == t:
					sc[1].get_parent().remove_child(sc[1])
					vb.add_child(sc[1])
					vb.move_child(sc[1], at)
					at += 1
					# Classic fit: the button flows re-wrap to the column width (they were 428/752 px
					# wide for the top bar and made the column cover most of a 1280 px window).
					var fb = card_bodies.get(t)
					if fb is Control:
						fb.custom_minimum_size.x = 240.0
					sc[1].custom_minimum_size.x = 0.0
		for sc in section_cards:
			if sc[0] == "MESSAGES":
				sc[1].get_parent().remove_child(sc[1])
				vb.add_child(sc[1])
				vb.move_child(sc[1], vb.get_child_count() - 2)
		left.visible = false
		top.visible = false

	# Job change #129 step 3: selection info + building commands are the SELECTED card (side column).
	var sel_body := VBoxContainer.new()
	sel_body.custom_minimum_size = Vector2(240, 0)
	sel_lbl = _label("", 15, Color.WHITE)
	sel_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sel_body.add_child(sel_lbl)
	bld_panel = BldPanelScript.new()
	bld_panel.main = main
	bld_panel.hud_ref = self
	add_child(bld_panel)   # Tim 2026-12-24: floats beside the building, not in the side panel
	sel_card = _card("SELECTED", Color(0.95, 0.75, 0.5), sel_body, Vector2(200, 0), false)
	vb.add_child(sel_card)
	vb.move_child(sel_card, obj_panel.get_index() + 1)
	# Job change #130 step 1: "N to test [F10]" is the TO TEST card (hides itself at 0 items). Classic keeps the old label.
	pt_btn = Button.new()
	pt_btn.flat = true
	pt_btn.add_theme_font_size_override("font_size", 14)
	pt_btn.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
	pt_btn.tooltip_text = "Click or press F10: open the play-test checklist."
	pt_btn.pressed.connect(func(): toggle_playtest_panel(main.playtest_list()))
	pt_card = _card("TO TEST", Color(0.55, 0.8, 1.0), pt_btn)
	pt_card.visible = false
	vb.add_child(pt_card)
	vb.move_child(pt_card, vb.get_child_count() - 2)
	# #134: BATTLE sits right under OBJECTIVE (both layouts); deferred because later setup code inserts other cards.
	(func(): vb.move_child(battle_panel, obj_panel.get_index() + 1)).call_deferred()
	commander_panel = CommanderPanelScript.new()
	commander_panel.main = main
	commander_panel.hud_ref = self
	commander_card = _card("COMMANDERS", Color(1.0, 0.82, 0.1), commander_panel)
	commander_card.visible = false
	# Tim 2026-12-24: no more side cards for commanders. Their panel floats beside the selected commander, with the
	# officer and orders details folded into it, and a strip of names down the left edge jumps between them.
	cmd_float = HBoxContainer.new()   # side by side: a tall officer card must not push the orders off the commander
	cmd_float.theme = Theme.new()
	cmd_float.theme.default_font_size = 12
	cmd_float.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cmd_float.visible = false
	add_child(cmd_float)
	cmd_float.add_child(commander_card)
	commander_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card_heads["COMMANDERS"].visible = false
	cmd_strip = VBoxContainer.new()
	cmd_strip.add_theme_constant_override("separation", 3)
	add_child(cmd_strip)
	commander_panel.strip = cmd_strip
	squad_panel = SquadPanelScript.new()
	squad_panel.main = main
	squad_panel.hud_ref = self
	# #138: the officer box is a normal card (drag, resize, dock, fold, hide, opacity, layouts), shown while a squad is selected.
	officer_card = _card("OFFICER", Color(0.85, 0.7, 0.95), squad_panel, Vector2(200, 0), false)
	officer_card.visible = false
	cmd_float.add_child(officer_card)
	officer_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card_folded["OFFICER"] = true
	set_card_folded("OFFICER", true)
	# #187b: the ORDERS card (orders list of the selection), shown while a selected unit has a list.
	orders_panel = OrdersPanelScript.new()
	orders_panel.main = main
	orders_card = _card("ORDERS", Color(0.6, 0.85, 1.0), orders_panel, Vector2(200, 0), false)
	orders_card.visible = false
	cmd_float.add_child(orders_card)
	orders_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	# #198: the UNIT card (display only), sits under SELECTED, shown while player units are selected.
	unit_panel = UnitCardScript.new()
	unit_panel.main = main
	unit_card = _card("UNIT", Color(0.95, 0.85, 0.55), unit_panel, Vector2(200, 0), false)
	unit_card.visible = false
	vb.add_child(unit_card)
	vb.move_child(unit_card, sel_card.get_index() + 1)

	msgs = VBoxContainer.new()
	msgs.position = Vector2(14, 10)
	msgs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(msgs)
	# Job change #76: calm alerts list, left of the sidebar (see alert()).
	digest_box = VBoxContainer.new()
	digest_box.anchor_left = 1.0
	digest_box.anchor_right = 1.0
	digest_box.offset_left = -SIDEBAR_W - 360.0
	digest_box.offset_right = -SIDEBAR_W - 10.0
	digest_box.offset_top = 10.0
	digest_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	digest_box.visible = old_places
	add_child(digest_box)

	help_panel = PanelContainer.new()
	help_panel.position = Vector2(14, 150)
	help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_panel.add_theme_stylebox_override("panel", _style(Color(0.05, 0.06, 0.08, 0.85)))
	# F1 shows the sheet built from keymap.gd (helppanel.gd) in the right panel (#102 step 4); the Controls screen uses help_lbl.
	var sheet_h := minf(620.0, get_viewport().get_visible_rect().size.y - 190.0)
	help_sheet = HelpPanelScript.build(_mono(), sheet_h, SIDEBAR_W - 40.0)   # panel margins add ~16 px
	help_panel.add_child(help_sheet)
	help_lbl = _label("", 15, Color(0.9, 0.92, 0.95))
	help_lbl.add_theme_font_override("font", _mono())
	help_lbl.visible = false
	help_panel.add_child(help_lbl)
	# Job change #98c: a new PanelContainer is visible by default, which left the F1 panel open (and
	# edge scrolling blocked) from the first frame. Start hidden; F1 / Controls show it.
	help_panel.visible = false
	add_child(help_panel)
	overview_panel = PanelContainer.new()
	overview_panel.position = Vector2(14, 150)
	overview_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overview_panel.visible = false
	overview_panel.add_theme_stylebox_override("panel", _style(Color(0.05, 0.06, 0.08, 0.85)))
	overview_lbl = _label("", 13, Color(0.9, 0.92, 0.95))
	overview_lbl.add_theme_font_override("font", _mono())
	overview_panel.add_child(overview_lbl)
	add_child(overview_panel)

	chip = _label("STRATEGIC", 16, Color(0.8, 0.9, 1.0))
	chip.position = Vector2(14, 120)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(chip)

	end_panel = PanelContainer.new()
	end_panel.set_anchors_preset(Control.PRESET_CENTER)
	end_panel.add_theme_stylebox_override("panel", _style(Color(0.05, 0.06, 0.08, 0.92)))
	end_lbl = _label("", 22, Color.WHITE)
	end_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_panel.add_child(end_lbl)
	end_panel.visible = false
	add_child(end_panel)

	var free_layer := Control.new()   # #120: dragged cards live here, above the panels
	free_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	free_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(free_layer)
	panel_layout.setup(free_layer)
	panel_layout.on_menu = _open_panel_menu   # #120 step 4
	_apply_unlocks()
	_build_level_panel()
	shown_money = G.money[0]


func _process(delta: float) -> void:
	_update_objective(delta)
	_update_battle()
	bld_panel.show_for(_one_building())
	_update_sel_card()
	_update_pt_card()
	_tick_msg_state(delta)
	commander_panel.refresh(delta)
	commander_card.visible = commander_panel.shown and not panel_layout.is_hidden("COMMANDERS")
	squad_panel.show_for(main.selected)
	officer_card.visible = squad_panel.shown and not panel_layout.is_hidden("OFFICER")
	orders_panel.refresh()
	orders_card.visible = orders_panel.shown and not panel_layout.is_hidden("ORDERS")
	_place_commander()
	unit_panel.refresh(delta)
	unit_card.visible = unit_panel.shown and not panel_layout.is_hidden("UNIT")
	digest_tick(delta)
	toast_tick(delta)
	var m: int = G.money[0]
	shown_money = move_toward(shown_money, m, maxf(300.0, absf(m - shown_money) * 4.0) * delta)
	credits_lbl.text = "$ %d" % int(shown_money)
	_refresh_badges()
	var made := G.power_made(0)
	var used := G.power_used(0)
	var state := 0
	if used > made:
		state = 2
		power_lbl.text = "Power %d / %d   LOW POWER - build a Power Plant" % [used, made]
	else:
		power_lbl.text = "Power %d / %d" % [used, made]
		if used * 10 > made * 9 and made > 0:
			state = 1   # above 90% of supply
	power_lbl.modulate = Color.WHITE
	power_bar.max_value = maxf(1.0, float(maxi(made, used)))
	power_bar.value = used
	if state != power_state:
		power_state = state
		var fills: Array[Color] = [Color(0.3, 0.75, 0.4), Color(0.9, 0.7, 0.2), Color(0.85, 0.3, 0.25)]
		var fill: Color = fills[state]
		power_bar.add_theme_stylebox_override("fill", _bar_box(fill))
	# #161: the bar shows only when power is short, or when F4 "Power bar on status" is on; otherwise hover a Power Plant.
	var bar_on := state == 2 or G.Features.on("power_bar_status")
	power_bar.visible = bar_on
	var xtra := ""
	if G.Fatigue.percent(0) > 0:
		xtra += "War fatigue %d%%" % G.Fatigue.percent(0)
	if G.Morale.on():
		xtra += ("   " if xtra != "" else "") + "Morale: %s" % G.Morale.word(0)
	if bar_on and xtra != "":
		power_lbl.text += "   " + xtra
	status_extra.text = xtra
	forces_lbl.text = main.forces_text().replace("   ", "\n")
	status_extra.visible = xtra != "" and not bar_on
	_btn_t -= delta
	if _btn_t <= 0.0:
		_btn_t = 0.2   # buttons refresh at ~5 Hz (perf #194); text/colour barely change faster
		_refresh_buttons(m)
	sel_lbl.text = main.selection_text() if not main.selected.is_empty() else "Nothing selected"
	for l in msgs.get_children():
		var t: float = l.get_meta("t") - delta
		l.set_meta("t", t)
		l.modulate.a = clampf(t, 0.0, 1.0)
		if t <= 0.0:
			l.queue_free()
	if hint_panel != null and hint_panel.visible:
		hint_t -= delta
		if hint_t <= 0.0:
			hint_panel.visible = false
	if help_t > 0.0:
		help_t -= delta
		if help_t <= 0.0:
			help_panel.visible = false


func set_chip(text: String) -> void:
	if chip != null and chip.text != text:
		chip.text = text


func ping_minimap(pos: Vector3) -> void:
	if minimap != null:
		minimap.ping(pos)


var idle_lbl: Label = null   # Job change #74: amber "N idle" count under the objective box

## Job change #74: shows how many idle units are waiting for orders (0 hides it).
## Job change #100 step 3: the count goes to the message log (rate-limited: at most one line per 20 s).
## The on-map label is an old place, so it shows only when old_places is on.
var _idle_last := -1
var _idle_log_ms := -999999

func set_idle_count(n: int) -> void:
	if n != _idle_last and n > 0:
		var ms := Time.get_ticks_msec()
		if ms - _idle_log_ms > 20000:
			_idle_log_ms = ms
			log_line("%d idle units wait for orders  [.]" % n, Color(1.0, 0.85, 0.4))
	_idle_last = n
	if idle_lbl == null:
		if n <= 0 or not old_places:
			return
		idle_lbl = _label("", 16, Color(1.0, 0.85, 0.4))
		idle_lbl.position = Vector2(get_viewport().get_visible_rect().size.x * 0.5 - 60.0, 96.0)
		add_child(idle_lbl)
	idle_lbl.text = "%d idle  [.]" % n
	idle_lbl.visible = n > 0 and old_places


func _refresh_buttons(m: int) -> void:
	for k in build_btns:
		var b: Button = build_btns[k]
		var s: Dictionary = G.BUILDINGS[k]
		var ok := G.can_build(0, k)
		b.disabled = not ok or G.game_over
		_set_icon(b, k)
		b.text = "%s\n$%d" % [s["name"], s["cost"]]
		b.modulate = READY_GREEN if _ready_now(k) else (Color.WHITE if ok and m >= int(s["cost"]) else Color(0.6, 0.6, 0.6))
		if k == "bunker":
			# Change #55 step 2: say why a bunker is unavailable (its slot is per phase, not a tech rule).
			var phase_name: String = G.Bunkers.phase_name(G.bunker_phase())
			if not G.bunker_free(0):
				b.tooltip_text = "Bunker: already built this phase (%s). One per phase." % phase_name
			elif ok:
				b.tooltip_text = "Bunker: available this phase (%s)" % phase_name
			else:
				b.tooltip_text = "Requires %s" % G.BUILDINGS[s["req"]]["name"]
		elif ok:
			b.tooltip_text = "%s: %s" % [s["name"], s.get("hint", "")]
		else:
			var req: String = s["req"]
			b.tooltip_text = "Requires %s\n%s" % [(G.BUILDINGS[req]["name"] if req != "" else "Command Center"), s.get("hint", "")]
	for k in unit_btns:
		var b: Button = unit_btns[k]
		var s: Dictionary = G.UNITS[k]
		var ok := G.can_train(0, k)
		b.disabled = not ok or G.game_over
		_set_icon(b, k)
		var q: Array = G.queues[0][s["from"]]
		var n := q.count(k)
		var extra := ""
		if n > 0:
			extra = "  x%d" % n
			if q[0] == k:
				var pr: float = clampf(G.progress[0][s["from"]], 0.0, 1.0)
				var filled := int(round(pr * 6.0))
				extra += "\n[%s%s] %d%%" % ["#".repeat(filled), "-".repeat(6 - filled), int(pr * 100.0)]
		if G.repeat_kind[0][s["from"]] == k:
			extra += "  (repeat)"   # Job change #84
		b.text = "%s\n$%d%s" % [s["name"], G.unit_cost(0, k), extra]
		b.modulate = READY_GREEN if _ready_now(k) else (Color.WHITE if ok and m >= int(s["cost"]) else Color(0.6, 0.6, 0.6))
		b.tooltip_text = _counter_hint(k) + ("" if ok else ("\nNot yet available (tech)" if G.Breakthrough.locked(0, k) else "\nRequires %s" % G.BUILDINGS[s["from"]]["name"])) + "\nBreakthrough: the other side may field new units early; scout and expect surprises."


var env_lbl: Label = null   # Job change #81 step 2b: "Night - Rain" line under the idle count
var _env_last := ""

## Job change #81 step 2b: time of day and weather in one small line (hidden when both features are off).
func _update_env_label() -> void:
	var day_on: bool = Features.on("daynight")
	var wx_on: bool = Features.on("weather")
	if not day_on and not wx_on:
		if env_lbl != null:
			env_lbl.visible = false
		return
	if env_lbl == null:
		env_lbl = _label("", 14, Color(0.8, 0.9, 1.0))
		env_lbl.position = Vector2(get_viewport().get_visible_rect().size.x * 0.5 - 60.0, 118.0)
		env_lbl.mouse_filter = Control.MOUSE_FILTER_PASS   # hover shows the explanation, clicks pass through
		add_child(env_lbl)
	var parts: Array = []
	if day_on:
		parts.append(Daynight.phase_name())
	if wx_on:
		parts.append(Weather.state_name())
	env_lbl.text = " - ".join(parts)
	env_lbl.visible = old_places   # Job change #100 step 3: the line goes to the log, the on-map text is an old place
	if env_lbl.text != _env_last:
		_env_last = env_lbl.text
		log_line("Sky: " + env_lbl.text, Color(0.8, 0.9, 1.0))
	var tips: Array = []
	if day_on:
		tips.append(G.Info.env_text(Daynight.phase_name().to_lower()))
	if wx_on:
		tips.append(G.Info.env_text("sky_" + Weather.state_name().to_lower().replace(" ", "_")))
	env_lbl.tooltip_text = "\n".join(tips)


var battle: RefCounted           # #134 BATTLE card maths (battle.gd), display only
var battle_bar: Control
var battle_lbl: Label
var battle_panel: PanelContainer
var pt_card: PanelContainer   # #130 step 1: the TO TEST card
var pt_btn: Button
var pt_count := 0
var playtest_badge: Label = null   # Job change #79 part 3b: "N to test [F10]" under the idle count

## Job change #79 part 3b: small badge with the number of untested checklist items (0 hides it).
func set_playtest_badge(n: int) -> void:
	pt_count = n
	if pt_card != null and G.Features.on("new_layout"):
		pt_btn.text = "%d to test  [F10]" % n
		_update_pt_card()
		return
	if playtest_badge == null:
		if n <= 0:
			return
		playtest_badge = _label("", 15, Color(0.7, 0.9, 1.0))
		playtest_badge.position = Vector2(get_viewport().get_visible_rect().size.x * 0.5 - 60.0, 120.0)
		add_child(playtest_badge)
	playtest_badge.text = "%d to test  [F10]" % n
	playtest_badge.visible = n > 0


## Job change (Tim 2026-12-02): persistent mode banner (top centre, "" hides it) and a big feedback line
## (green = done, red = why it failed) that fades after about 3 s.
var mode_banner: Label = null
var mode_feedback: Label = null
var _feedback_id := 0   # newer feedback cancels the fade of older feedback


func _ensure_mode_labels() -> void:
	if mode_banner != null:
		return
	mode_banner = _label("", 22, Color(0.8, 0.95, 1.0))
	mode_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	mode_banner.add_theme_constant_override("outline_size", 6)
	mode_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_banner.visible = false
	add_child(mode_banner)
	mode_feedback = _label("", 26, Color.WHITE)
	mode_feedback.add_theme_color_override("font_outline_color", Color.BLACK)
	mode_feedback.add_theme_constant_override("outline_size", 6)
	mode_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_feedback.visible = false
	add_child(mode_feedback)


func _place_mode_labels() -> void:
	var w: float = get_viewport().get_visible_rect().size.x
	mode_banner.position = Vector2(w * 0.5 - 450.0, 14.0)
	mode_banner.size = Vector2(900.0, 0.0)
	mode_feedback.position = Vector2(w * 0.5 - 450.0, 92.0)
	mode_feedback.size = Vector2(900.0, 0.0)


func show_mode_banner(text: String) -> void:
	_ensure_mode_labels()
	mode_banner.text = text
	mode_banner.visible = text != ""
	_place_mode_labels()


func show_feedback(text: String, ok: bool) -> void:
	_ensure_mode_labels()
	_feedback_id += 1
	var id := _feedback_id
	mode_feedback.text = text
	mode_feedback.add_theme_color_override("font_color", Color(0.5, 1.0, 0.55) if ok else Color(1.0, 0.45, 0.4))
	mode_feedback.visible = true
	_place_mode_labels()
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_callback(func():
		if id == _feedback_id and is_instance_valid(mode_feedback):
			mode_feedback.visible = false)


## Big outcome banner in the middle of the game view: VICTORY (green/gold) or DEFEAT (red), pops in, holds, fades.
## `sub` is a smaller line under it (the mission name). Display only; the result page follows in the side panel.
var _result_banner: Control = null

func show_result_banner(win: bool, sub: String) -> void:
	if is_instance_valid(_result_banner):
		_result_banner.queue_free()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	var col := Color(0.55, 1.0, 0.5) if win else Color(1.0, 0.4, 0.35)
	var big := _label("VICTORY" if win else "DEFEAT", 140, col)
	big.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.05))
	big.add_theme_constant_override("outline_size", 22)
	big.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	big.add_theme_constant_override("shadow_offset_y", 6)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(big)
	if sub != "":
		var s := _label(sub, 34, Color(1.0, 0.95, 0.75))
		s.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.05))
		s.add_theme_constant_override("outline_size", 8)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(s)
	var w: float = maxf(vp.x - 440.0, 600.0)   # the game view: the side panel takes the right edge
	box.size = Vector2(w, 260.0)
	box.position = Vector2(0.0, vp.y * 0.5 - 150.0)
	box.pivot_offset = Vector2(w * 0.5, 130.0)
	box.scale = Vector2(0.6, 0.6)
	box.modulate.a = 0.0
	add_child(box)
	_result_banner = box
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(box, "modulate:a", 1.0, 0.25)
	tw.tween_property(box, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(3.2)
	tw.chain().tween_property(box, "modulate:a", 0.0, 0.8)
	tw.chain().tween_callback(box.queue_free)


## Job change #100 step 1: every message goes through here. It always lands in the side-panel log;
## the old on-map pop-up stack is only shown when old_places is on (default off).
const MESSAGE_LOG_MAX := 60
var log_box: VBoxContainer
## Tim 2026-12-24: the newest messages show at the top of the screen and fade as they get old.
const TOAST_MAX := 4
const TOAST_SECS := 7.0        # s on screen; urgent news stays TOAST_URGENT
const TOAST_URGENT := 12.0
const TOAST_FADE := 4.0        # the last seconds of that, fading out
var toast_box: VBoxContainer
var toast_layer: Control   # messages that float over the unit or building they are about


## What a message is about: a unit / building (the text follows it), a map point, or null (top of screen).
## Attack warnings always sit over the Command Center (Tim 2026-12-24).
func toast_anchor(text: String, kind_id: String, at: Vector3 = Vector3.INF):
	if kind_id in ["base_attacked", "building_lost", "wave_warning"] or text.to_lower().contains("under attack"):
		var hq = G.nearest_building(G.PLAYER, "hq", Vector3.ZERO)
		if hq != null:
			return hq
	if at != Vector3.INF:
		return at
	for q in G.squads[G.PLAYER]:
		if q.leader == null or not is_instance_valid(q.leader):
			continue
		if (q.officer != "" and text.contains(q.officer)) or text.contains("Squad " + q.name) or text.contains(q.name + " squad"):
			return q.leader
	for k in G.UNITS:
		if text == "%s ready" % G.UNITS[k]["name"]:
			return G.nearest_building(G.PLAYER, G.UNITS[k]["from"], Vector3.ZERO)
	for k in G.BUILDINGS:
		if text.begins_with(G.BUILDINGS[k]["name"]):
			return G.nearest_building(G.PLAYER, k, Vector3.ZERO)
	return null


func _place_toasts() -> void:
	if toast_layer == null or main == null or main.cam == null or main.cam.cam == null:
		return
	var view := get_viewport().get_visible_rect().size
	var right: float = view.x - side_width()
	var top: float = toast_box.offset_top
	var stack := {}   # anchor -> how many lines already sit over it (newest lowest)
	var list := toast_layer.get_children()
	list.reverse()
	for l in list:
		var a = l.get_meta("anchor")
		if typeof(a) == TYPE_OBJECT and not is_instance_valid(a):   # "is" errors on a freed unit
			l.visible = false
			continue
		var p: Vector3 = a if a is Vector3 else a.position
		var sp: Vector2 = main.cam.cam.unproject_position(G.lifted(p) + Vector3(0.0, 3.0, 0.0))
		var i: int = stack.get(a, 0)
		stack[a] = i + 1
		var sz: Vector2 = l.get_combined_minimum_size()
		l.position = Vector2(clampf(sp.x - sz.x * 0.5, 4.0, maxf(4.0, right - sz.x)),
			clampf(sp.y - 55.0 - i * 20.0, top, maxf(top, view.y - sz.y - 4.0)))


func toast(text: String, col: Color, urgent := false, anchor = null) -> void:
	if toast_box == null:
		return
	var l := _label(text, 17, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("left", TOAST_URGENT if urgent else TOAST_SECS)
	l.set_meta("anchor", anchor)
	var box: Control = toast_box
	if anchor != null and toast_layer != null:
		box = toast_layer
		l.add_theme_font_size_override("font_size", 14)
	box.add_child(l)
	while box.get_child_count() > (TOAST_MAX if box == toast_box else TOAST_MAX * 2):
		var old := box.get_child(0)
		box.remove_child(old)
		old.queue_free()


## The right panel's width now (it is wider when the mini map has its two small panels).
func side_width() -> float:
	return maxf(SIDEBAR_W, side_panel.size.x) if side_panel != null else float(SIDEBAR_W)


func toast_tick(delta: float) -> void:
	if toast_box == null:
		return
	var bar: Control = top_bar
	toast_box.offset_right = -side_width()
	toast_box.offset_top = bar.get_global_rect().end.y + 6.0 if bar != null and bar.visible else 10.0
	for l in toast_box.get_children() + (toast_layer.get_children() if toast_layer != null else []):
		var t: float = l.get_meta("left") - delta
		l.set_meta("left", t)
		l.modulate.a = clampf(t / TOAST_FADE, 0.0, 1.0)
		if t <= 0.0:
			l.get_parent().remove_child(l)
			l.queue_free()
	_place_toasts()
var log_scroll: ScrollContainer
var old_places := false   # Options "Messages: Old places" will set this; off = right panel only


func log_line(text: String, col: Color = Color.WHITE, kind: String = "", at: Vector3 = Vector3.INF) -> void:
	if log_box == null:
		return
	var ms := Time.get_ticks_msec()
	var info: Array = MK.classify(text, kind)   # [importance, category, kind id] (#154)
	var imp: int = info[0]
	var on := MK.colours_on()
	var cb: bool = G.Features.colourblind()
	var shown := ("%d:%02d  " % [ms / 60000, (ms / 1000) % 60]) + (MK.symbol(imp) if on else "") + text
	var l := _label(shown, 14, MK.text_colour(imp, col, cb) if on else col)
	l.set_meta("imp", imp)
	l.set_meta("cat", info[1])
	l.set_meta("kind", info[2])
	l.set_meta("raw", text)
	l.set_meta("call_col", col)
	_make_clickable(l, text, info[2])
	_style_msg_label(l)
	l.visible = MK.passes(imp, info[1], msg_filter_max, msg_filter_cat)
	if imp == 1:
		msg_flash = 1.6   # header pulses briefly; nothing pops up and focus is never taken
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_box.add_child(l)
	log_box.move_child(l, 0)   # newest on top
	while log_box.get_child_count() > MESSAGE_LOG_MAX:
		# queue_free() alone leaves the node in the tree until the frame ends, so the count never drops and this
		# loop never ends (it ate 24 GB and got the job OOM-killed). Take it out of the box first.
		var old := log_box.get_child(log_box.get_child_count() - 1)
		log_box.remove_child(old)
		old.queue_free()
	log_scroll.scroll_vertical = 0
	if l.visible:
		toast(text, MK.text_colour(imp, col, cb) if on else col, imp == 1, toast_anchor(text, str(info[2]), at))
	if G.voice != null:
		# #153/#165: speaks it when the Quiet - Noisy slider allows, and ONLY when the line is visible in the log
		# (a filtered-out line used to be spoken with no text on screen).
		G.voice.on_message(text, info[2], l.visible)
	if card_folded.get("MESSAGES", false):
		msg_unread += 1
		set_card_folded("MESSAGES", true)   # refreshes the header counter


## #153: click a line to hear it (any importance). Lines stay pass-through so drag, scroll and resize still work.
func _make_clickable(l: Label, text: String, kind: String) -> void:
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	var voiced: bool = G.voice != null and G.voice.has_voice(text, kind)
	l.tooltip_text = "Click to hear it" if voiced else "No voice for this line"
	l.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and G.voice != null:
			if not G.voice.play_clicked(text, kind):
				l.tooltip_text = "No voice for this line")


## Tim 2026-12-06: no flashing. When something finishes its button turns steady green for a few seconds, then goes back.
func bounce_button(k: String) -> void:
	_ready_until[k] = Time.get_ticks_msec() + int(READY_SECS * 1000.0)   # the refresh paints it green, then lets go


var _ready_until := {}


func _ready_now(k: String) -> bool:
	return _ready_until.get(k, 0) > Time.get_ticks_msec()


const READY_GREEN := Color(0.55, 1.0, 0.6)
const READY_SECS := 4.0


func message(text: String, col: Color = Color.WHITE, kind: String = "") -> void:
	log_line(text, col, kind)
	if MK.colours_on():
		col = MK.text_colour(MK.classify(text, kind)[0], col, G.Features.colourblind())
	var l := _label(text, 19, col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.set_meta("t", 4.5)
	l.visible = old_places
	msgs.add_child(l)
	if G.sfx != null:
		G.sfx.play("blip", null, -12.0)
	if msgs.get_child_count() > 6:
		msgs.get_child(0).queue_free()


## Job change #76: non-urgent news (waves, truces, sightings, idle reminders, staff notes) goes into the
## calm list instead of covering the screen. Urgent news keeps using message(). `at` = where to jump on click.
var alert_count := 0   # Job change #135: skip-ahead stops when this changes
var fight_alert_count := 0   # only alerts that mean a fight (see MK.FIGHT_KINDS): what skip-ahead and slow-down watch

func alert(text: String, col: Color = Color.WHITE, at: Vector3 = Vector3.INF, kind: String = "") -> void:
	alert_count += 1
	if MK.is_fight_kind(str(MK.classify(text, kind)[2])):
		fight_alert_count += 1
	log_line(text, col, kind, at)
	if MK.colours_on():
		col = MK.text_colour(MK.classify(text, kind)[0], col, G.Features.colourblind())
	if not old_places:
		return   # right-panel log only (Job change #100 step 1)
	if digest_mode == 2:
		message(text, col)
		return
	if digest_mode == 1:
		return   # quiet: only urgent messages show
	for it in digest_items:   # same news again: count it on the existing line
		if it["text"] == text:
			it["n"] += 1
			it["t"] = DIGEST_LIFE
			it["btn"].text = _digest_text(it)
			return
	var b := Button.new()
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", col)
	b.add_theme_color_override("font_outline_color", Color.BLACK)
	b.add_theme_constant_override("outline_size", 4)
	var it := {"btn": b, "t": DIGEST_LIFE, "pinned": false, "at": at, "text": text, "n": 1}
	b.gui_input.connect(_digest_input.bind(it))
	b.text = text
	digest_box.add_child(b)
	digest_box.move_child(b, 0)   # newest on top
	digest_items.append(it)
	while digest_items.size() > DIGEST_MAX:
		digest_remove(digest_items[0])


func _digest_text(it: Dictionary) -> String:
	var t: String = it["text"]
	if it["n"] > 1:
		t += "  x%d" % it["n"]
	if it["pinned"]:
		t += "  [pinned]"
	return t


func _digest_input(ev, it: Dictionary) -> void:
	if not (ev is InputEventMouseButton and ev.pressed):
		return
	if ev.button_index == MOUSE_BUTTON_LEFT:
		digest_jump(it)
	elif ev.button_index == MOUSE_BUTTON_RIGHT:
		it["pinned"] = not it["pinned"]
		it["btn"].text = _digest_text(it)
		it["btn"].modulate.a = 1.0


## Click on an alert: move the camera to where it happened (no-op if it has no place).
func digest_jump(it: Dictionary) -> void:
	var at: Vector3 = it["at"]
	if at == Vector3.INF or G.cam == null:
		return
	CamNav.remember(G.cam.position)   # #179: the camera-return key comes back
	G.cam.position = Vector3(at.x, G.cam.position.y, at.z)


func digest_remove(it: Dictionary) -> void:
	digest_items.erase(it)
	if is_instance_valid(it["btn"]):
		it["btn"].queue_free()


## Fade and expire calm alerts. Pinned ones stay until right-clicked again.
func digest_tick(delta: float) -> void:
	for it in digest_items.duplicate():
		if not it["pinned"]:
			it["t"] -= delta
			if it["t"] <= 0.0:
				digest_remove(it)
				continue
			it["btn"].modulate.a = clampf(it["t"] / 3.0, 0.0, 1.0)


## F12: calm list -> quiet (urgent only) -> old pop-ups -> calm list.
func cycle_digest_mode() -> String:
	digest_mode = (digest_mode + 1) % 3
	var names := ["Alerts: calm list", "Alerts: quiet (urgent only)", "Alerts: old pop-up messages"]
	message(names[digest_mode])
	return names[digest_mode]


## Change #58: show the hover info box near the mouse; empty text hides it.
func show_info(text: String, at: Vector2) -> void:
	if text == "":
		if info_panel != null:
			info_panel.visible = false
		return
	if info_panel == null:
		info_panel = PanelContainer.new()
		info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_panel.add_theme_stylebox_override("panel", _style(Color(0.05, 0.07, 0.1, 0.94)))
		info_lbl = _label("", 15, Color(0.92, 0.95, 1.0))
		info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		info_lbl.custom_minimum_size = Vector2(300, 0)
		info_panel.add_child(info_lbl)
		add_child(info_panel)
	info_lbl.text = text
	info_panel.size = Vector2.ZERO
	info_panel.position = at + Vector2(18, 18)
	info_panel.visible = true


## Campaign hint pop-up (top centre). Click it to dismiss; it also fades after 20 s.
func show_hint(text: String) -> void:
	log_line("Hint: " + text, Color(1.0, 0.95, 0.7))   # Job change #100 step 2: hints live in the message log
	if not old_places:
		return   # the on-map pop-up is an old place; off by default
	if hint_panel == null:
		hint_panel = PanelContainer.new()
		hint_panel.anchor_left = 0.5
		hint_panel.anchor_right = 0.5
		hint_panel.offset_left = -300
		hint_panel.offset_right = 300
		hint_panel.offset_top = 70
		hint_panel.add_theme_stylebox_override("panel", _style(Color(0.08, 0.1, 0.14, 0.92)))
		hint_lbl = _label("", 18, Color(1.0, 0.95, 0.7))
		hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		hint_lbl.custom_minimum_size = Vector2(560, 0)
		hint_panel.add_child(hint_lbl)
		hint_panel.gui_input.connect(_on_hint_input)
		add_child(hint_panel)
	hint_lbl.text = "Hint: " + text
	hint_panel.visible = true
	hint_t = 20.0


## #69 / #129 step 2: the objective lives in the OBJECTIVE card; the big banner shows once at mission start.
func _update_objective(delta: float) -> void:
	if obj_intro == null:
		obj_intro = PanelContainer.new()
		obj_intro.anchor_left = 0.5
		obj_intro.anchor_right = 0.5
		obj_intro.offset_left = -330
		obj_intro.offset_right = 330
		obj_intro.offset_top = 150
		obj_intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
		obj_intro.add_theme_stylebox_override("panel", _style(Color(0.08, 0.1, 0.14, 0.85)))
		obj_intro_lbl = _label("", 24, Color(0.9, 1.0, 0.85))
		obj_intro_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		obj_intro_lbl.custom_minimum_size = Vector2(640, 0)
		obj_intro.add_child(obj_intro_lbl)
		add_child(obj_intro)
	if obj_intro_t > 0.0:
		obj_intro_t -= delta
	obj_text_refresh()
	_update_env_label()
	obj_panel.visible = not obj_collapsed and not G.game_over and not panel_layout.is_hidden("OBJECTIVE")
	if obj_panel.visible:
		obj_panel.position = Vector2(8.0, top_bar.get_global_rect().end.y + 8.0 if top_bar != null and top_bar.visible else 8.0)
	# the big intro would cover the mission page, so it waits for it to close
	obj_intro.visible = obj_intro_t > 0.0 and not G.game_over and not (level_panel != null and level_panel.visible)
	if idle_lbl != null:   # old layout only: sits just under the screen-centre, clear of every card
		idle_lbl.position = Vector2(get_viewport().get_visible_rect().size.x * 0.5 - 60.0, 96.0)


var _obj_last_title := ""

## Rebuilds the box text from the live game state.
func obj_text_refresh() -> void:
	var d: Dictionary = ObjectiveScript.describe(main.level, G)
	var lesson: String = str(main.level.get("lesson", ""))
	obj_lbl.text = "%s\n%s" % [d["title"], d["goal"]]
	if str(d.get("next", "")) != "":
		obj_lbl.text += "\n" + str(d["next"])
	if obj_intro_t > 0.0 and lesson != "" and obj_intro_lbl != null:
		obj_intro_lbl.text = "%s\n%s\n%s" % [d["title"], d["goal"], lesson]
	elif obj_intro_lbl != null:
		obj_intro_lbl.text = "%s\n%s" % [d["title"], d["goal"]]
	obj_lose_lbl.text = d["lose"]
	# Job change #100 step 3: an objective change is news, so it also goes to the log.
	if str(d["title"]) != _obj_last_title:
		_obj_last_title = str(d["title"])
		log_line("Objective: " + _obj_last_title + " - " + str(d["goal"]), Color(0.9, 1.0, 0.85))


## #134: refresh the BATTLE card (the maths runs once per ~2 s of game time; this never touches the sim).
func _update_battle() -> void:
	if battle_panel == null:
		return
	battle_panel.visible = not G.game_over and not panel_layout.is_hidden("BATTLE")
	if not battle_panel.visible or G.paused:
		return
	var before: float = battle._next_t
	battle.update(G, main.last_seen, G.Features.on("battle_exact"))
	if battle._next_t == before:
		return   # not time yet
	var unk_txt := "" if battle.unknown.is_empty() else "  (? = unknown, not scouted)"
	battle_lbl.text = "%s, %s.\n%s%s" % [BattleScript.word(battle.score), BattleScript.trend_mark(battle.trend), battle.line, unk_txt]
	battle_bar.queue_redraw()
	_battle_head_text()


func _battle_head_text() -> void:
	var folded: bool = card_folded.get("BATTLE", false)
	var arrow := "^" if battle.trend >= BattleScript.TREND_EPS else ("v" if battle.trend <= -BattleScript.TREND_EPS else "-")
	card_heads["BATTLE"].text = _fold_mark("BATTLE  %s %s" % [BattleScript.word(battle.score), arrow], not folded)


func toggle_objective() -> void:
	obj_collapsed = not obj_collapsed
	obj_intro_t = 0.0


func _on_hint_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		hint_panel.visible = false


## Level select (press M). Lists Sandbox plus every campaign level in scripts/levels.gd.
## Shown at the first start of a run only (not in tests, not when SHARDFALL_LEVEL is set).
func _build_level_panel() -> void:
	level_panel = PanelContainer.new()
	level_panel.anchor_left = 0.5
	level_panel.anchor_right = 0.5
	level_panel.offset_left = -200
	level_panel.offset_right = 200
	level_panel.offset_top = 120
	level_panel.add_theme_stylebox_override("panel", _style(Color(0.08, 0.1, 0.14, 0.95)))
	var box := VBoxContainer.new()
	level_panel.add_child(box)
	var back := _button()   # Job change #102 step 2: Back returns to the status and build cards
	back.text = "< Back (M)"
	back.pressed.connect(close_mission_page)
	box.add_child(back)
	box.add_child(_label("Choose a mission", 18, Color(1.0, 0.95, 0.7)))
	box.add_child(_label(G.Features.notes_line() + "  (F4: features)", 12, Color(0.7, 0.8, 0.9)))
	var skb := _button()   # #148: an obvious Skirmish entry at the top (id 0 = Sandbox, everything unlocked)
	skb.set_meta("level_entry", true)   # the self-test counts these
	skb.text = "Skirmish (choose a map)"
	skb.tooltip_text = "Sandbox game on the map chosen below, everything unlocked."
	skb.custom_minimum_size = Vector2(0, 34)
	skb.pressed.connect(_pick_level.bind(0))
	if not TrainingScript.available(0):
		skb.disabled = true
		skb.tooltip_text = TrainingScript.why_locked(0)
	box.add_child(skb)
	var map_note := _add_map_rows(box, null)   # #143/#148: Map + River crossing with a one-line explanation each
	var entries := []
	var ids: Array = LevelsScript.ids()
	ids.sort()
	for id in ids:
		var lv: Dictionary = LevelsScript.get_level(id)
		entries.append([id, "L%d  %s" % [id, lv.get("name", "")], lv.get("lesson", "")])
	var db := _button()   # Difficulty (Job change #62): cycles Easy / Normal / Hard, applies from the next Skirmish
	db.text = "Enemy difficulty: %s" % G.Features.DIFFICULTY_NAMES[G.Features.difficulty()]
	db.tooltip_text = "Easy / Normal / Hard limits how smart the Skirmish enemy can roll. Campaign levels are unaffected."
	db.pressed.connect(func():
		G.Features.set_difficulty((G.Features.difficulty() + 1) % 3)
		db.text = "Enemy difficulty: %s" % G.Features.DIFFICULTY_NAMES[G.Features.difficulty()])
	box.add_child(db)
	var pb := _button()   # Presets (#94 start-screen step): same cycle as the F4 features panel
	pb.text = "Preset: %s" % G.Features.preset_status().capitalize()
	pb.tooltip_text = G.Features.preset_info()
	pb.pressed.connect(func():
		G.Features.set_preset(G.Features.next_preset())
		pb.text = "Preset: %s" % G.Features.preset_status().capitalize()
		pb.tooltip_text = G.Features.preset_info())
	box.add_child(pb)
	var ub := _button()   # UI scale (Job change #63): cycles 100/125/150/200 %, applied at once
	ub.text = "UI size: %d%%" % roundi(G.Features.ui_scale() * 100)
	ub.tooltip_text = "Makes all text and buttons larger. Saved for next time."
	ub.pressed.connect(func():
		var v: float = G.Features.next_ui_scale(G.Features.ui_scale())
		G.Features.set_ui_scale(v)
		get_window().content_scale_factor = v
		ub.text = "UI size: %d%%" % roundi(v * 100))
	box.add_child(ub)
	var asb := _button()   # #151: autosave is the player's choice; default off
	var as_text := func(m: String) -> String: return "Autosave: %s" % {"off": "off", "phase": "at phase changes", "timed": "every 5 minutes"}[m]
	asb.text = as_text.call(G.Features.autosave())
	asb.tooltip_text = "Off (default): the game never saves by itself. Otherwise it writes only the 'auto' slot, never your own saves. 'Quit without saving' also removes this session's autosave."
	asb.pressed.connect(func():
		var v: String = G.Features.next_autosave(G.Features.autosave())
		G.Features.set_autosave(v)
		asb.text = as_text.call(v))
	box.add_child(asb)
	var tmb := _button()
	tmb.text = "Testing mode: %s" % ("on" if G.Features.testing() else "off")
	tmb.tooltip_text = "On: every save goes to a separate testing folder, so a test save can never replace one of your own. Saves in both folders stay listed under Load; testing ones are marked [testing]."
	tmb.pressed.connect(func():
		G.Features.set_testing(not G.Features.testing())
		tmb.text = "Testing mode: %s" % ("on" if G.Features.testing() else "off"))
	box.add_child(tmb)
	var cbb := _button()   # colourblind palette (#63 step 2): blue/orange + minimap shapes; units pick it up on the next game
	cbb.text = "Colourblind palette: %s" % ("on" if G.Features.colourblind() else "off")
	cbb.tooltip_text = "Blue vs orange teams and diamond-shaped enemies on the minimap. Applies to units built after the change; restart a level to recolour everything."
	cbb.pressed.connect(func():
		var v: bool = not G.Features.colourblind()
		G.Features.set_colourblind(v)
		G.TEAM_COLORS = G.TEAM_COLORS_CB if v else G.TEAM_COLORS_NORMAL
		cbb.text = "Colourblind palette: %s" % ("on" if v else "off"))
	box.add_child(cbb)
	var cfb := _button()   # Job change #173: crystal field bars always / near (switch them off in F4)
	cfb.text = "Crystal field bars: %s" % G.CrystalBars.mode()
	cfb.tooltip_text = "The bar above each crystal field. Always: every field you have seen. Near: only damaged fields or ones with a selected harvester close. Switch it off completely in F4."
	cfb.pressed.connect(func():
		var v: String = G.CrystalBars.next_mode(G.CrystalBars.mode())
		G.CrystalBars.set_mode(v)
		cfb.text = "Crystal field bars: %s" % v)
	box.add_child(cfb)
	var fab := _button()   # Job change #105 step 5: end-of-level fanfare on / quiet / off
	fab.text = "Victory fanfare: %s" % G.Features.fanfare()
	fab.tooltip_text = "What happens when a level ends. On: banner and fanfare. Quiet: banner, no sound. Off: no banner, no sound. The message log line and result card always appear."
	fab.pressed.connect(func():
		var v: String = G.Features.next_fanfare(G.Features.fanfare())
		G.Features.set_fanfare(v)
		fab.text = "Victory fanfare: %s" % v)
	box.add_child(fab)
	# Job change #103 step 5: terrain look. 3D relief is the default; Flat is the old plane (slow PCs).
	var tlb := _button()
	tlb.text = "Terrain: %s" % ("3D relief" if G.Features.terrain_look() == "3d" else "Flat")
	tlb.tooltip_text = "3D relief shows hills and plateaus with height. Flat keeps the old plain ground, for slow computers."
	tlb.pressed.connect(func():
		var tv: String = G.Features.next_terrain_look(G.Features.terrain_look())
		G.Features.set_terrain_look(tv)
		tlb.text = "Terrain: %s" % ("3D relief" if tv == "3d" else "Flat"))
	box.add_child(tlb)
	# Job change #122: art look classic / new (new = Canopus CC-BY models). Default classic; saved.
	var alb := _button()
	alb.text = "Art look: %s" % G.Features.art_look()
	alb.tooltip_text = "Classic: the original models. New: Canopus CC-BY models (trooper, tank, harvester so far; Rocket Trooper stays classic). Applies to units built after the switch."
	alb.pressed.connect(func():
		var av: String = G.Features.next_art_look(G.Features.art_look())
		G.Features.set_art_look(av)
		alb.text = "Art look: %s" % av)
	box.add_child(alb)
	# Job change #104 option: hover name tag on / off (the tag shows after a short rest, no key).
	var hvb := _button()
	hvb.text = "Hover info: %s" % G.Features.hover_mode()
	hvb.tooltip_text = "Tag: a short name after the mouse rests on a unit, building or object. Off: no hover tag (press I for the full info box)."
	hvb.pressed.connect(func():
		var hv: String = G.Features.next_hover_mode(G.Features.hover_mode())
		G.Features.set_hover_mode(hv)
		hvb.text = "Hover info: %s" % hv)
	box.add_child(hvb)
	# Job change #101 step 3: heavy-fog look (patchy banks / classic haze). Visual only.
	var fgb := _button()
	fgb.text = "Fog look: %s" % G.Features.fog_look()
	fgb.tooltip_text = "Heavy fog: 'patchy' shows soft fog banks on the ground with gaps; 'classic' is the plain haze with no banks."
	fgb.pressed.connect(func():
		var fv: String = G.Features.next_fog_look(G.Features.fog_look())
		G.Features.set_fog_look(fv)
		fgb.text = "Fog look: %s" % fv)
	box.add_child(fgb)
	var CamScript = preload("res://scripts/rts_camera.gd")
	# Job change #98 step 5b: edge scroll options (switch, band width, speed). Saved in camera.cfg.
	var esb := _button()
	esb.text = "Edge scroll: %s" % ("on" if CamScript.edge_scroll_on else "off")
	esb.tooltip_text = "Move the map when the mouse touches the window edge. Band and speed are below."
	esb.pressed.connect(func():
		CamScript.edge_scroll_on = not CamScript.edge_scroll_on
		CamScript.save_settings()
		esb.text = "Edge scroll: %s" % ("on" if CamScript.edge_scroll_on else "off"))
	box.add_child(esb)
	var ebb := _button()
	ebb.text = "Edge band: %d px" % roundi(CamScript.edge_band)
	ebb.tooltip_text = "How deep the edge zone is. Narrow (12 px) needs a precise mouse; wide (48 px) is easier to hit."
	ebb.pressed.connect(func():
		var bands := [12.0, 24.0, 48.0]
		CamScript.edge_band = bands[(bands.find(CamScript.edge_band) + 1) % bands.size()]
		CamScript.save_settings()
		ebb.text = "Edge band: %d px" % roundi(CamScript.edge_band))
	box.add_child(ebb)
	var esp := _button()
	var speed_names := {0.5: "slow", 1.0: "normal", 1.6: "fast"}
	esp.text = "Edge speed: %s" % speed_names.get(CamScript.edge_speed, "normal")
	esp.tooltip_text = "How fast the map moves at the edge: slow, normal or fast."
	esp.pressed.connect(func():
		var speeds := [0.5, 1.0, 1.6]
		CamScript.edge_speed = speeds[(speeds.find(CamScript.edge_speed) + 1) % speeds.size()]
		CamScript.save_settings()
		esp.text = "Edge speed: %s" % speed_names.get(CamScript.edge_speed, "normal"))
	box.add_child(esp)
	var MusicScript = preload("res://scripts/music.gd")   # #123: on/off and volume, saved in music.cfg
	var mub := _button()
	mub.text = "Music: %s (%d%%)" % ["on" if MusicScript.enabled else "off", roundi(MusicScript.volume * 100)]
	mub.tooltip_text = "Click: switch music on or off. Right-click: next volume step. F9 mutes all sound."
	mub.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_LEFT:
				MusicScript.enabled = not MusicScript.enabled
			elif ev.button_index == MOUSE_BUTTON_RIGHT:
				MusicScript.volume = MusicScript.VOLUMES[(MusicScript.VOLUMES.find(MusicScript.volume) + 1) % MusicScript.VOLUMES.size()] if MusicScript.volume in MusicScript.VOLUMES else MusicScript.DEFAULT_VOLUME
			else:
				return
			if G.music != null:
				G.music.save_settings()
			mub.text = "Music: %s (%d%%)" % ["on" if MusicScript.enabled else "off", roundi(MusicScript.volume * 100)])
	box.add_child(mub)
	var mcl := Label.new()   # credit line required by the music licence (CC BY 4.0)
	mcl.text = MusicScript.CREDIT_SHORT
	mcl.tooltip_text = MusicScript.CREDIT_FULL
	mcl.mouse_filter = Control.MOUSE_FILTER_PASS
	mcl.add_theme_font_size_override("font_size", 11)
	mcl.add_theme_color_override("font_color", Color(0.65, 0.7, 0.75))
	box.add_child(mcl)
	var SG = preload("res://scripts/savegame.gd")
	var load_slots := ["quick", "auto"]
	if G.Features.testing():   # #151: both folders are listed, testing saves are marked
		load_slots += ["t:quick", "t:auto"]
	for slot in load_slots:   # Load buttons (Job change #59 step 4): only for slots that exist
		if SG.exists(slot):
			var lb := _button()
			lb.text = ("Load %s save [testing]" % slot.trim_prefix("t:")) if slot.begins_with("t:") else ("Load %s save" % slot)
			lb.tooltip_text = "Continue the %s save (F5 writes 'quick'; 'auto' only exists if you switched Autosave on)." % slot.trim_prefix("t:")
			lb.pressed.connect(_load_slot.bind(slot))
			box.add_child(lb)
	if ReplayRec.newest_file() != "":   # Job change #95c: watch the newest saved game (main asks if a game runs)
		var rpb := _button()
		rpb.text = "Replay last game"
		rpb.tooltip_text = "Watch the newest saved game again (replays are in user://replays/)."
		rpb.pressed.connect(func(): main.replay_newest())
		box.add_child(rpb)
	for e in entries:
		var b := _button()
		b.set_meta("level_entry", true)   # the self-test counts these only
		b.text = e[1]
		b.tooltip_text = e[2]
		b.custom_minimum_size = Vector2(0, 34)   # Job change #102 step 2: fills the page width
		b.pressed.connect(_pick_level.bind(e[0]))
		if not TrainingScript.available(int(e[0])):
			b.disabled = true
			b.tooltip_text = TrainingScript.why_locked(int(e[0]))
		b.mouse_entered.connect(map_note.call.bind(int(e[0])))   # #148: grey the map controls, say why
		box.add_child(b)
	var qgb := _button()   # fix: quit game on the start screen (main asks only when a game is running and unsaved)
	qgb.text = "Quit game"
	qgb.tooltip_text = "Leave Shardfall (Ctrl+Q does the same)."
	qgb.pressed.connect(func(): main._request_quit())
	box.add_child(qgb)
	add_child(level_panel)
	level_panel.visible = not LevelsScript.chosen_set \
		and OS.get_environment("SHARDFALL_TEST") == "" and OS.get_environment("SHARDFALL_LEVEL") == ""


## Job change #143: Map and River crossing buttons. `fx_group` null = the mission page (explanation label under each
## button); else the F4 page (the explanation is the help line from options_help.gd). Applies from the next Sandbox game.
func _add_map_rows(box: Control, fx_group: Variant) -> Callable:
	var MC = preload("res://scripts/map_choice.gd")
	var mb := _button()
	var cb := _button()
	var lab := {}   # explanation labels (mission page only); a dict because lambdas copy plain variables
	var refresh := func():
		if lab.has("pm"):
			var lv: Dictionary = LevelsScript.get_level(int(lab["sel"]))
			lab["pm"].disabled = lv.is_empty()
			if lv.is_empty():
				lab["pm"].text = "Mission map: point at a mission"
				lab["pl"].text = "Campaign missions can be played on another map. Their goals and enemy stay the same."
			else:
				lab["pm"].text = "Mission map: %s" % MC.pick_label(lv, MC.pick_of(int(lab["sel"])))
				var greyed := []
				for c in MC.mission_choices(lv):
					if not c["ok"]:
						greyed.append("%s: %s" % [c["label"], c["why"]])
				lab["pl"].text = str(lv.get("name", "")) + (": not available - " + "; ".join(greyed) if not greyed.is_empty() else ": any map works.") \
					+ (" Custom-map results keep their own records." if MC.pick_of(int(lab["sel"])) != "" else "")
		mb.text = "Map: %s" % MC.KIND_NAMES[MC.kind_now]
		cb.text = "River crossing: %s" % MC.CROSSING_NAMES[MC.crossing_now]
		cb.disabled = MC.kind_now != "river"
		if not lab.is_empty():
			lab["m"].text = MC.KIND_INFO[MC.kind_now] + "  (Skirmish only)"
			lab["c"].text = MC.CROSSING_INFO[MC.crossing_now] if MC.kind_now == "river" else "Only on the Forest + river map."
		else:
			_fx_now("map_kind", MC.KIND_NAMES[MC.kind_now])
			_fx_now("river_crossing", MC.CROSSING_NAMES[MC.crossing_now])
	var save := func():
		if G.Features.on("mission_memory"):
			preload("res://scripts/mission_memory.gd").put_map(MC.kind_now, MC.crossing_now)
	mb.tooltip_text = "Desert, Forest or Forest + river for the next Skirmish game. Missions have their own Mission map button below."
	cb.tooltip_text = "How units cross the river: a bridge, ferry rafts, or both."
	mb.pressed.connect(func():
		MC.kind_now = MC.next_kind(MC.kind_now)
		save.call()
		refresh.call())
	cb.pressed.connect(func():
		MC.crossing_now = MC.next_crossing(MC.crossing_now)
		save.call()
		refresh.call())
	if fx_group == null:
		box.add_child(mb)
		lab["m"] = _wrap_label("", 12, Color(0.62, 0.68, 0.75))
		box.add_child(lab["m"])
		box.add_child(cb)
		lab["c"] = _wrap_label("", 12, Color(0.62, 0.68, 0.75))
		box.add_child(lab["c"])
		# #149: the map of a campaign mission (point at a mission first). Default = the mission's own map.
		var pm := _button()
		pm.set_meta("mission_map_button", true)
		lab["pm"] = pm
		lab["pl"] = _wrap_label("", 12, Color(0.62, 0.68, 0.75))
		lab["sel"] = 0
		pm.pressed.connect(func():
			var lv: Dictionary = LevelsScript.get_level(int(lab["sel"]))
			if lv.is_empty():
				return
			MC.picks[int(lab["sel"])] = MC.next_pick(lv, MC.pick_of(int(lab["sel"])))
			preload("res://scripts/mission_memory.gd").put_pick(int(lab["sel"]), MC.pick_of(int(lab["sel"])))
			refresh.call())
		box.add_child(pm)
		box.add_child(lab["pl"])
	else:
		_fx_add("Display", mb, "map desert forest river terrain trees", "map_kind")
		_fx_add("Display", cb, "river crossing bridge ferry raft", "river_crossing")
		var wb := _button()   # #144
		var WaterS = preload("res://scripts/water.gd")
		wb.text = "Water effects: %s" % WaterS.mode()
		wb.tooltip_text = "Full: flowing river, waterfall, mist, sound, lakes. Simple: still water, no mist. Off: the old flat river. Forest + river map, next game."
		wb.pressed.connect(func():
			var wv: String = WaterS.next_mode(WaterS.mode())
			WaterS.set_mode_pref(wv)
			wb.text = "Water effects: %s" % wv
			_fx_now("water_mode", wv))
		_fx_add("Display", wb, "water effects river waterfall lake mist flowing simple off", "water_mode")
		_fx_now("water_mode", WaterS.mode())
	refresh.call()
	# #148: pointing at a campaign mission greys the map controls and says why; id 0 / leaving restores them.
	var note := func(id: int):
		if lab.is_empty() or id <= 0:
			return   # leaving a mission keeps it selected, so the Mission map button can be reached
		lab["sel"] = id
		refresh.call()
	return note


## Features screen (F4): one row per feature with Auto / Force on / Force off. Changes apply from the next game.
var speed_ui: Label


func set_speed_ui(v: float) -> void:
	if speed_ui != null:
		speed_ui.text = "Speed %sx" % str(v)


var title_hold := false   # Options / mission list opened from the title screen: the game waits until the player starts or closes it


## Deferred so a page swap or rebuild (close then open) does not resume the game in between.
func _release_title_hold() -> void:
	if title_hold and not any_side_page_open():
		title_hold = false
		if main != null and main.title != null and is_instance_valid(main.title) and not main.title._closing:
			main.title.resume()   # back to the beginning menu; the game stays paused behind it
			return
		G.paused = false
		if main != null and main.has_method("end_menu_backdrop"):
			main.end_menu_backdrop()


## F4 features panel, shown in the right panel (#102 step 3). Closing it returns the status cards.
func toggle_features_panel() -> void:
	if features_panel != null:
		_hide_features_page()
		return
	close_side_pages()   # one right-panel page at a time
	features_panel = PanelContainer.new()
	features_panel.custom_minimum_size = Vector2(SIDEBAR_W - 24, 0)
	features_panel.add_theme_stylebox_override("panel", _style(Color(0.08, 0.1, 0.14, 0.96)))
	var box := VBoxContainer.new()
	features_panel.add_child(box)
	var back := _button()
	back.text = "< Back (F4)"
	back.pressed.connect(_hide_features_page)
	box.add_child(back)
	box.add_child(_wrap_label("Features (F4 closes). Changes apply from the next game.", 16, Color(1.0, 0.95, 0.7)))
	box.add_child(_wrap_label(G.Features.notes_line(), 13, Color(0.7, 0.8, 0.9)))
	_fx_begin(box)
	var art_pin := _button()   # Tim flips this often during the art pass, so it is pinned at the top
	art_pin.text = "Art look: %s" % G.Features.art_look()
	art_pin.tooltip_text = "Classic: the original models. New: Canopus CC-BY models (Rocket Trooper stays classic). Applies to units built after the switch."
	art_pin.pressed.connect(func():
		var av: String = G.Features.next_art_look(G.Features.art_look())
		G.Features.set_art_look(av)
		art_pin.text = "Art look: %s" % av
		_fx_now("art_look", av))
	_fx_add("Pinned", art_pin, "art look graphics models skin look new classic canopus", "art_look")
	_fx_now("art_look", G.Features.art_look())
	var feel_pin := _button()   # #156 area 3
	feel_pin.text = "Game feel: %s" % G.Features.feel()
	feel_pin.tooltip_text = "Off, Light or Full. Camera shake, +$ floats, hit flashes and the selection pulse. Looks only; the game itself is unchanged."
	feel_pin.pressed.connect(func():
		var fv: String = G.Features.next_feel(G.Features.feel())
		G.Features.set_feel(fv)
		feel_pin.text = "Game feel: %s" % fv
		_fx_now("game_feel", fv))
	_fx_add("Pinned", feel_pin, "game feel shake float pulse feedback effects off light full", "game_feel")
	_fx_now("game_feel", G.Features.feel())
	var rp := _button()   # #120 step 2
	rp.text = "Reset all panels"
	rp.tooltip_text = "Put every dragged card back in the side panel and forget saved positions."
	rp.pressed.connect(func(): panel_layout.reset_all_saved())
	_fx_add("Panels and layouts", rp, "reset all panels cards position", "reset_panels")
	var lay_btn := _button()   # #126: named layouts
	lay_btn.text = "Layout: %s (click for next)" % panel_layout.active_name()
	lay_btn.tooltip_text = "Default / Classic (old right-hand column, next game) / My layout. Moving a card makes it My layout."
	lay_btn.pressed.connect(func():
		var n: Array = panel_layout.LAYOUT_NAMES
		panel_layout.choose_layout(n[(n.find(panel_layout.active_name()) + 1) % n.size()])
		lay_btn.text = "Layout: %s (click for next)" % panel_layout.active_name()
		_fx_now("layout", panel_layout.active_name()))
	_fx_add("Panels and layouts", lay_btn, "layout named default classic my layout", "layout")
	_fx_now("layout", panel_layout.active_name())
	var lay_reset := _button()
	lay_reset.text = "Reset to the chosen layout"
	lay_reset.pressed.connect(func(): panel_layout.reset_all_saved())
	_fx_add("Panels and layouts", lay_reset, "layout reset", "layout_reset")
	var lay_save := _button()
	lay_save.text = "Save current as My layout"
	lay_save.pressed.connect(func(): panel_layout.save_as_mine(); lay_btn.text = "Layout: %s (click for next)" % panel_layout.active_name())
	_fx_add("Panels and layouts", lay_save, "layout save mine", "layout_save")
	var lay_exp := _button()
	lay_exp.text = "Export my layout"
	lay_exp.tooltip_text = "Writes the layout JSON to ~/Shardfall-layout.json."
	lay_exp.pressed.connect(func():
		var d: String = panel_layout.export_layout()
		message("Layout exported to " + d, Color(0.7, 0.9, 1.0)))
	_fx_add("Panels and layouts", lay_exp, "layout export json share", "layout_export")
	var sp2 := _button()   # #120 step 4: way back for hidden cards
	sp2.text = "Show hidden panels"
	sp2.tooltip_text = "Bring back every card hidden with the header right-click menu."
	sp2.pressed.connect(func(): panel_layout.show_all())
	_fx_add("Panels and layouts", sp2, "show hidden panels cards", "show_hidden")
	var hs := _button()   # #121: hit arc size
	hs.text = "Hit arrow size: %s (click)" % G.HitArc.size_name()
	hs.tooltip_text = "Size of the red arrows that show where enemy fire comes from."
	hs.pressed.connect(func():
		hs.text = "Hit arrow size: %s (click)" % G.HitArc.cycle_size()
		_fx_now("hit_arrow_size", G.HitArc.size_name()))
	var mcb := _button()   # #154: colour-coded messages on / off
	mcb.text = "Message colours: %s (click)" % ("on" if MK.colours_on() else "off")
	mcb.tooltip_text = OptHelp.line("msg_colours")
	mcb.pressed.connect(func():
		MK.set_colours(not MK.colours_on())
		mcb.text = "Message colours: %s (click)" % ("on" if MK.colours_on() else "off")
		refresh_msg_colours()
		_fx_now("msg_colours", "on" if MK.colours_on() else "off"))
	_fx_add("Display", mcb, "message colours colors importance bar bold messages", "msg_colours")
	_fx_now("msg_colours", "on" if MK.colours_on() else "off")
	# #153: commander voices. On/off, Quiet - Noisy level (0-5), volume. Recorded radio lines, display only.
	var VoiceS = preload("res://scripts/voice.gd")
	var vob := _button()
	vob.text = "Voice responses: %s (click)" % ("on" if VoiceS.is_on() else "off")
	vob.pressed.connect(func():
		VoiceS.set_on(not VoiceS.is_on())
		vob.text = "Voice responses: %s (click)" % ("on" if VoiceS.is_on() else "off")
		_fx_now("voice_on", "on" if VoiceS.is_on() else "off"))
	_fx_add("Display", vob, "voice voices responses radio speech sound on off", "voice_on")
	_fx_now("voice_on", "on" if VoiceS.is_on() else "off")
	for spec in [["voice_level", "Quiet-Noisy", 0.0, 5.0, 1.0, float(VoiceS.level())], ["voice_vol", "Voice volume", 0.0, 1.0, 0.05, VoiceS.volume()], ["sfx_master", "Master volume", 0.0, 1.0, 0.05, G.sfx.master], ["sfx_effects", "Effects volume", 0.0, 1.0, 0.05, G.sfx.effects], ["sfx_ambient", "Ambient volume", 0.0, 1.0, 0.05, G.sfx.ambient]]:
		var vrow := HBoxContainer.new()
		var vlab := Label.new()
		vlab.custom_minimum_size = Vector2(110, 0)
		vlab.clip_text = true   # a long "Ambient volume: 50%" must not widen the panel
		var vsl := HSlider.new()
		vsl.scrollable = false   # Tim 2026-12-24: the wheel scrolls the panel, it must not turn the volume up
		vsl.min_value = spec[2]
		vsl.max_value = spec[3]
		vsl.step = spec[4]
		vsl.value = spec[5]
		vsl.custom_minimum_size = Vector2(60, 24)
		vsl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var upd := func(v: float):
			if spec[0] == "voice_level":
				vlab.text = "%s: %d" % [spec[1], int(v)]
				_fx_now("voice_level", VoiceS.LEVEL_NAMES[int(v)])
			else:
				vlab.text = "%s: %d%%" % [spec[1], roundi(v * 100.0)]
		upd.call(vsl.value)
		vsl.value_changed.connect(func(v: float):
			if spec[0] == "voice_level":
				VoiceS.set_level(int(v))
			elif spec[0] == "sfx_master" or spec[0] == "sfx_effects" or spec[0] == "sfx_ambient":
				G.sfx.set_level(spec[0], v)
				G.sfx.play("click")   # #156: hear the new loudness
			else:
				VoiceS.set_volume(v)
				if G.voice != null:
					G.voice.apply_volume()
			upd.call(v))
		vrow.add_child(vlab)
		vrow.add_child(vsl)
		_fx_add("Display", vrow, "voice level quiet noisy volume responses radio", spec[0])
		display_sliders[spec[0]] = vsl
	_fx_add("Display", hs, "hit arrow size red arrows damage direction", "hit_arrow_size")
	_fx_now("hit_arrow_size", G.HitArc.size_name())
	var lm := _button()   # #139: map label text
	lm.text = "Map order labels: %s (click)" % G.Labels.mode()
	lm.tooltip_text = "Text beside numbered rings on the map: all, selected (best + hovered), off."
	lm.pressed.connect(func():
		lm.text = "Map order labels: %s (click)" % G.Labels.cycle()
		_fx_now("label_mode", G.Labels.mode()))
	_fx_add("Display", lm, "map order labels text rings squad station suggestions", "label_mode")
	# #152: screenshot and movie settings (scripts/capture.gd). Each button cycles its choices and saves them.
	var CapS = preload("res://scripts/capture.gd")
	for spec in [["cap_scope", "scope", "Screenshot includes", "screenshot whole screen game view cards print", func(): return CapS.scope()],
		["cap_quality", "quality", "Movie quality", "movie video record quality low normal", func(): return CapS.quality()],
		["cap_size", "size", "Movie size", "movie video record size 720p native", func(): return CapS.size_mode()],
		["cap_limit", "limit", "Movie time limit", "movie video record limit minutes stop", func(): return "%d min" % CapS.limit_min()],
		["cap_audio", "audio", "Movie sound", "movie video record audio sound", func(): return "on" if CapS.audio() else "off"]]:
		var cb2 := _button()
		var getter: Callable = spec[4]
		cb2.text = "%s: %s (click)" % [spec[2], getter.call()]
		cb2.tooltip_text = OptHelp.line(spec[0])
		cb2.pressed.connect(func():
			var v: String = CapS.cycle(spec[1])
			cb2.text = "%s: %s (click)" % [spec[2], v]
			_fx_now(spec[0], v))
		_fx_add("Display", cb2, spec[3], spec[0])
		_fx_now(spec[0], getter.call())
	_add_map_rows(null, "Display")   # #143: Map and River crossing
	_fx_now("label_mode", G.Labels.mode())
	for spec in [["brightness", "Brightness", G.Display.MIN_B, G.Display.MAX_B, G.Display.brightness()],
			["contrast", "Contrast", G.Display.MIN_C, G.Display.MAX_C, G.Display.contrast()]]:   # #140
		var srow := HBoxContainer.new()
		var slab := Label.new()
		slab.text = "%s: %d%%" % [spec[1], roundi(spec[4] * 100.0)]
		slab.custom_minimum_size = Vector2(110, 0)
		var sl := HSlider.new()
		sl.scrollable = false   # the wheel scrolls the panel, not the slider
		sl.min_value = spec[2]
		sl.max_value = spec[3]
		sl.step = 0.01
		sl.value = spec[4]
		sl.custom_minimum_size = Vector2(60, 24)
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.value_changed.connect(func(v: float):
			if spec[0] == "brightness":
				G.Display.set_brightness(v)
			else:
				G.Display.set_contrast(v)
			G.Display.apply_live()
			slab.text = "%s: %d%%" % [spec[1], roundi(v * 100.0)])
		srow.add_child(slab)
		srow.add_child(sl)
		_fx_add("Display", srow, "%s %s dark bright light glare" % [spec[0], spec[1]], spec[0])
		display_sliders[spec[0]] = sl
	var drb := _button()
	drb.text = "Reset display"
	drb.pressed.connect(func():
		G.Display.reset()
		G.Display.apply_live()
		display_sliders["brightness"].value = 1.0
		display_sliders["contrast"].value = 1.0)
	_fx_add("Display", drb, "reset brightness contrast display", "display_reset")
	# Presets (#94): one click sets every switch; the button shows Custom once any switch is changed by hand.
	var prow := HBoxContainer.new()
	var pbtn := _button()
	pbtn.text = "Preset: %s (click for next)" % G.Features.preset_status().capitalize()
	pbtn.pressed.connect(_cycle_preset)
	prow.add_child(pbtn)
	_fx_add("Gameplay helpers", prow, "preset classic standard chaos events", "preset")
	_fx_now("preset", G.Features.preset_status())
	_fx_add("Gameplay helpers", _wrap_label(G.Features.preset_info(), 13, Color(0.7, 0.8, 0.9)), "preset classic standard chaos events")
	for r in G.Features.rows():
		# Name on one line, the three switches in a flow box so they wrap in the narrow page.
		var row := VBoxContainer.new()
		var txt := "%s - %s%s" % [r["name"], r["state"].to_upper(), " (switched off by steward)" if r["disabled"] and r["state"] == "auto" else ""]
		var lb := _wrap_label(txt, 13, Color.WHITE)
		lb.tooltip_text = "Last game: %s. %s" % [r["verdict"], r["why"]]
		row.add_child(lb)
		var flow := HFlowContainer.new()
		for st in ["auto", "on", "off"]:
			var b := _button()
			b.text = {"auto": "Auto", "on": "Force on", "off": "Force off"}[st]
			b.pressed.connect(_set_feature.bind(r["id"], st))
			flow.add_child(b)
		row.add_child(flow)
		_fx_add("Gameplay helpers", row, "%s %s %s" % [r["id"], r["name"], r["why"]], r["id"])
	_fx_finish()
	features_page.add_child(features_panel)
	features_page.visible = true
	side_cards.visible = false


## ---- F4 page search and folding (#132) ----
var fx_query := ""
var display_sliders := {}   # #140
var fx_groups := {}   # group name -> {"head": Button, "body": VBoxContainer, "items": Array of [Control, String]}
var fx_folded := {}   # group name -> bool, saved in user://fx_folds.cfg
var fx_search: LineEdit
var fx_empty: Label
var fx_show_help := true
var fx_tab := ""      # which group the tab bar shows ("" = all); saved in the fold file
var fx_tab_btns := {}
var fx_help := {}     # option id -> its grey explanation Label (#136)


func _fx_begin(box: VBoxContainer) -> void:
	fx_groups = {}
	fx_help = {}
	fx_folded = FxFilter.load_folds()
	fx_show_help = FxFilter.load_show_help()
	var sh := CheckButton.new()
	sh.text = "Show explanations"
	sh.tooltip_text = "Grey text under each option saying what it does and what the choices are. Turn off for a compact page."
	sh.button_pressed = fx_show_help
	sh.toggled.connect(func(v: bool):
		fx_show_help = v
		FxFilter.save_show_help(v)
		_fx_apply())
	box.add_child(sh)
	fx_tab = FxFilter.load_tab()
	fx_tab_btns = {}
	var tabs := HFlowContainer.new()
	for t in FxFilter.TABS:
		var tb := _button()
		tb.text = t[1]
		tb.toggle_mode = true
		tb.tooltip_text = "Show %s options only. Searching always looks at every tab." % t[1] if t[0] != "" else "Show every option group."
		tb.pressed.connect(func():
			fx_tab = t[0]
			FxFilter.save_tab(fx_tab)
			_fx_apply())
		_fit_button(tb)
		tabs.add_child(tb)
		fx_tab_btns[t[0]] = tb
	box.add_child(tabs)
	fx_search = LineEdit.new()
	fx_search.placeholder_text = "Search options... (Esc clears)"
	fx_search.clear_button_enabled = true
	fx_search.text = fx_query
	fx_search.text_changed.connect(func(t: String): fx_query = t; _fx_apply())
	fx_search.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			fx_search.text = ""
			fx_query = ""
			_fx_apply()
			fx_search.accept_event())
	box.add_child(fx_search)
	fx_empty = _wrap_label("No option matches. Try a shorter word.", 13, Color(1.0, 0.8, 0.5))
	box.add_child(fx_empty)
	for g in FxFilter.GROUPS:
		var head := _button()
		head.alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.pressed.connect(func():
			fx_folded[g] = not fx_folded.get(g, false)
			FxFilter.save_folds(fx_folded)
			_fx_apply())
		var body := VBoxContainer.new()
		box.add_child(head)
		box.add_child(body)
		var intro := _wrap_label(OptHelp.GROUP_INTRO.get(g, ""), 12, Color(0.62, 0.68, 0.75))
		body.add_child(intro)
		fx_groups[g] = {"head": head, "body": body, "items": [], "intro": intro}


func _fx_add(group: String, node: Control, kw: String, help_id: String = "") -> void:
	var g: Dictionary = fx_groups[group]
	g["body"].add_child(node)
	var hay := kw
	if node is Button:
		hay += " " + node.text
	var hl: Label = null
	if help_id != "":
		hl = _wrap_label(OptHelp.line(help_id), 12, Color(0.62, 0.68, 0.75))   # #136: plain-English explanation
		g["body"].add_child(hl)
		fx_help[help_id] = hl
		hay += " " + OptHelp.line(help_id)   # the search finds explanation words too
		if node is Button or node is VBoxContainer:
			node.tooltip_text = node.tooltip_text if node.tooltip_text != "" else OptHelp.tip(help_id)
	g["items"].append([node, hay, hl])


## The explanation line starts with the current choice, e.g. "Now: new. Picks the look...".
func _fx_now(help_id: String, choice: String) -> void:
	if fx_help.has(help_id):
		fx_help[help_id].text = "Now: %s. %s" % [choice, OptHelp.line(help_id)]


func _fx_finish() -> void:
	_fx_apply()
	fx_search.call_deferred("grab_focus")   # typing works at once; the text field eats letters, so hotkeys stay quiet


## Show the rows that match the search; headings stay visible. A folded group opens while a search is active.
func _fx_apply() -> void:
	var any_total := false
	for name in fx_groups:
		var g: Dictionary = fx_groups[name]
		var any := false
		for it in g["items"]:
			var vis: bool = FxFilter.matches(fx_query, it[1])
			it[0].visible = vis
			if it.size() > 2 and it[2] != null:
				it[2].visible = vis and fx_show_help
			any = any or vis
		any_total = any_total or any
		var in_tab: bool = fx_tab == "" or fx_tab == name or fx_query != ""
		var folded: bool = fx_folded.get(name, false) and fx_query == "" and fx_tab == ""
		g["body"].visible = any and not folded and in_tab
		g["intro"].visible = fx_show_help
		g["head"].visible = not g["items"].is_empty() and in_tab
		g["intro"].visible = fx_show_help and in_tab
		g["head"].text = "%s %s%s" % ["+" if folded else "-", name, "" if any or fx_query == "" else " (no match)"]
	fx_empty.visible = fx_query != "" and not any_total
	for k in fx_tab_btns:
		fx_tab_btns[k].set_pressed_no_signal(k == fx_tab)



## Label that wraps inside a narrow right-panel page.
func _wrap_label(t: String, sz: int, c: Color) -> Label:
	var l := _label(t, sz, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _hide_features_page() -> void:
	if features_panel != null:
		features_page.remove_child(features_panel)   # remove now, so a rebuild never stacks two panels
		features_panel.queue_free()
		features_panel = null
	features_page.visible = false
	call_deferred("_release_title_hold")
	_refresh_side_cards()


func _set_feature(id: String, st: String) -> void:
	G.Features.set_state(id, st)
	toggle_features_panel()
	toggle_features_panel()


## Preset button (#94): Classic -> Standard -> Chaos -> Classic. Rebuilds the panel to show the new state.
func _cycle_preset() -> void:
	G.Features.set_preset(G.Features.next_preset())
	toggle_features_panel()
	toggle_features_panel()


## Playtest checklist panel (F10, job change #79). Works / Broken / Clear per item, saved to user://,
## and Export writes reports/playtest-<date>.md. Keys 1/2 and notes are not built yet.
## Job change #102 step 6: the checklist is a right-panel page (narrow, wrapping), like help and the mission list.
func toggle_playtest_panel(pt) -> void:
	if playtest_panel != null:
		_hide_playtest_page()
		return
	close_side_pages()
	playtest_panel = PanelContainer.new()
	playtest_panel.custom_minimum_size = Vector2(0, 0)
	playtest_panel.add_theme_stylebox_override("panel", _style(Color(0.08, 0.1, 0.14, 0.96)))
	var outer := VBoxContainer.new()
	playtest_panel.add_child(outer)
	outer.add_child(_wrap(_label("Playtest checklist (F10 closes). Try each item, then press Works or Broken.", 16, Color(1.0, 0.95, 0.7))))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(SIDEBAR_W - 44, 360)   # panel padding adds ~20 px
	outer.add_child(scroll)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(SIDEBAR_W - 64, 0)
	scroll.add_child(box)
	for i in pt.ITEMS.size():
		var it = pt.ITEMS[i]
		var r: Dictionary = pt.results.get(it.id, {})
		var res: String = r.get("result", "")
		var status := "BROKEN" if res == "broken" else ("WORKS" if res == "works" else ("tried" if r.get("tried", false) else "untested"))
		var col := Color(1.0, 0.5, 0.45) if res == "broken" else (Color(0.6, 1.0, 0.6) if res == "works" else Color(0.85, 0.85, 0.9))
		var mark := "> " if i == playtest_focus else "  "
		box.add_child(_wrap(_label("%s[%s] %s (%s)" % [mark, status, it.title, it.commit], 14, col)))
		box.add_child(_wrap(_label("Try: " + it.how, 12, Color(0.75, 0.85, 0.95))))
		box.add_child(_wrap(_label("Expect: " + it.expect, 12, Color(0.6, 0.7, 0.8))))
		var row := HBoxContainer.new()
		for choice in [["works", "Works"], ["broken", "Broken"], ["", "Clear"]]:
			var b := _button()
			b.text = choice[1]
			_fit_button(b)
			b.pressed.connect(_playtest_set.bind(pt, it.id, choice[0]))
			row.add_child(b)
		box.add_child(row)
	var foot := HBoxContainer.new()
	var ex := _button()
	ex.text = "Export report"
	_fit_button(ex)
	ex.pressed.connect(_playtest_export.bind(pt))
	foot.add_child(ex)
	outer.add_child(foot)
	playtest_page.add_child(playtest_panel)
	playtest_page.visible = true
	_refresh_side_cards()


## Removes the checklist and its page (F10 again, another page opening, or Esc).
func _hide_playtest_page() -> void:
	if playtest_panel != null:
		playtest_panel.queue_free()
		playtest_panel = null
	playtest_page.visible = false
	_refresh_side_cards()


## Side-page buttons share the row width instead of keeping the 112 px HUD minimum.
func _fit_button(b: Button) -> void:
	b.custom_minimum_size = Vector2(0, 40)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Labels in the narrow side page wrap instead of pushing the sheet wider than the panel.
func _wrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Keys while the panel is open (called from main.gd): Up/Down move the focus, 1 = Works, 2 = Broken.
func playtest_key(pt, k: int) -> void:
	var n: int = pt.ITEMS.size()
	if k == KEY_UP:
		playtest_focus = maxi(0, playtest_focus - 1)
	elif k == KEY_DOWN:
		playtest_focus = mini(n - 1, playtest_focus + 1)
	elif k == KEY_1 or k == KEY_2:
		_playtest_set(pt, pt.ITEMS[playtest_focus].id, "works" if k == KEY_1 else "broken")
		return
	toggle_playtest_panel(pt)
	toggle_playtest_panel(pt)


func _playtest_set(pt, id: String, res: String) -> void:
	pt.set_result(id, res)
	pt.save_results()
	set_playtest_badge(pt.untested_ids().size())
	toggle_playtest_panel(pt)
	toggle_playtest_panel(pt)


func _playtest_export(pt) -> void:
	var path: String = pt.export_md()
	message("Playtest report written: " + path, Color(0.8, 0.95, 0.8))


func toggle_level_panel() -> void:
	if mission_page.visible:
		close_mission_page()
	else:
		open_mission_page()


## Job change #102 step 2: the mission panel opens inside the right panel (no centre overlay).
func open_mission_page() -> void:
	close_side_pages()   # one right-panel page at a time
	if level_panel.get_parent() != mission_page:
		level_panel.reparent(mission_page, false)
	level_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	level_panel.custom_minimum_size = Vector2(SIDEBAR_W - 24, 0)
	for c in level_panel.get_child(0).get_children():   # long notes wrap instead of widening the page
		if c is Label:
			c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	level_panel.visible = true
	side_cards.visible = false
	mission_page.visible = true
	if G.music != null:
		G.music.set_menu(true)


func close_mission_page() -> void:
	if G.music != null:
		G.music.set_menu(false)
	mission_page.visible = false
	level_panel.visible = false
	call_deferred("_release_title_hold")
	_refresh_side_cards()


## Picking a mission reloads the scene; main.gd reads LevelsScript.chosen at start.
func _pick_level(id: int) -> void:
	main.start_mission(id)


## Menu Load: reload the scene on the saved level, main.gd applies the slot on its first tick.
func _load_slot(slot: String) -> void:
	var d: Dictionary = preload("res://scripts/savegame.gd").read(slot)
	if d.is_empty():
		message("No usable save in '%s'." % slot, Color(1.0, 0.7, 0.4))
		return
	if int(d["level_id"]) > 0:   # #149: a mission save goes back to the map it was played on
		preload("res://scripts/map_choice.gd").apply_mission_tag(int(d["level_id"]), str(d.get("map_choice", "m:own")))
	LevelsScript.pending_load = slot
	_pick_level(int(d["level_id"]))


func toggle_help() -> void:
	var was_open: bool = help_panel.visible
	close_help_page()
	help_t = 0.0
	controls_open = false
	if not was_open:
		open_help_page()


## Job change #102 step 4: F1 help opens in the right panel. Only one right-panel page is open at a time.
func close_side_pages() -> void:
	_hide_features_page()
	close_mission_page()
	close_help_page()
	_hide_playtest_page()
	panel_hide()


## Job change #102 step 5: Esc asks this first, so it closes a right-panel page before it opens the pause menu.
func any_side_page_open() -> bool:
	return mission_page.visible or features_page.visible or help_page.visible or playtest_page.visible or result_page.visible


func open_help_page() -> void:
	close_side_pages()
	help_sheet.visible = true
	help_lbl.visible = false
	if help_panel.get_parent() != help_page:
		help_panel.reparent(help_page, false)
	help_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	help_panel.custom_minimum_size = Vector2(SIDEBAR_W - 24, 0)
	help_panel.visible = true
	help_page.visible = true
	_refresh_side_cards()


## Puts the help panel back on the map (the Controls screen floats there) and hides the page.
func close_help_page() -> void:
	if help_panel.get_parent() == help_page:
		help_page.remove_child(help_panel)
		add_child(help_panel)
		help_panel.position = Vector2(14, 150)
		help_panel.custom_minimum_size = Vector2.ZERO
	help_panel.visible = false
	help_page.visible = false
	_refresh_side_cards()


## The status cards come back only when no right-panel page is open.
func _refresh_side_cards() -> void:
	side_cards.visible = not any_side_page_open()



## Job change #97 part 2a: the pause menu's Controls button shows the full table from keymap.gd.
## Job change #97 part 2c: while this panel is open main.gd sends keys to the rebind cursor (KM.panel_key).
var controls_open := false

func show_controls() -> void:
	close_help_page()   # Controls stays a floating panel on the map
	help_lbl.text = preload("res://scripts/keymap.gd").text()
	help_sheet.visible = false
	help_lbl.visible = true
	help_panel.visible = true
	help_t = 0.0
	controls_open = true


## Job change #97 part 3: called on press (true) and release (false) of the overview key.
func show_overview(on: bool) -> void:
	if on:
		overview_lbl.text = preload("res://scripts/keymap.gd").overview_text()
	overview_panel.visible = on


func close_controls() -> void:
	controls_open = false
	help_panel.visible = false
	preload("res://scripts/keymap.gd").waiting = ""


func show_end(win: bool, details: String) -> void:
	close_help_page()
	end_lbl.text = "%s\n\n%s\n\nPress R to play again" % ["VICTORY" if win else "DEFEAT", details]
	end_lbl.add_theme_color_override("font_color", Color(0.5, 1.0, 0.6) if win else Color(1.0, 0.45, 0.4))
	end_panel.visible = true
	end_panel.offset_left = -260
	end_panel.offset_right = 260
	end_panel.offset_top = -110
	end_panel.offset_bottom = 110


## Scoreboard screen (Job change #54), shown instead of the plain end text.
## #105 step 1: it lives in the right panel (result_page), like the other side pages, not over the map.
func show_scoreboard(d: Dictionary) -> void:
	var id: int = d["level_id"]
	var next_ok: bool = d["win"] and LevelsScript.ids().has(id + 1)
	close_side_pages()
	if battle != null and battle.history.size() >= 2 and not d.has("graph"):
		# thin to ~60 points so the graph stays cheap to draw
		var hs: Array = battle.history
		var stp: int = maxi(1, hs.size() / 60)
		var gp := []
		for i in range(0, hs.size(), stp):
			gp.append(hs[i])
		d["graph"] = gp
	var panel := G.Scoreboard.build_panel(d, {
		"next_ok": next_ok,
		"continue": func(): _pick_level(id + 1 if next_ok else id),
		"replay": func(): _pick_level(id),
		"menu": func():
			panel_hide(); open_mission_page()})
	panel.name = "Scoreboard"
	panel.custom_minimum_size = Vector2(SIDEBAR_W - 24, 0)
	result_page.add_child(panel)
	result_page.visible = true
	_refresh_side_cards()


func panel_hide() -> void:
	var n := result_page.get_node_or_null("Scoreboard") if result_page != null else null
	if n != null:
		result_page.remove_child(n)   # detach now; queue_free alone keeps it in the tree until the frame ends
		n.queue_free()
	if result_page != null and result_page.visible:
		result_page.visible = false
		_refresh_side_cards()


## Campaign levels show only what their data unlocks (scripts/levels.gd). Skirmish (no level) shows everything.
func _apply_unlocks() -> void:
	# Feature switches (Job change #53): a switched-off feature has no button.
	for k in build_btns:
		build_btns[k].visible = G.Features.kind_on(k)
	for k in unit_btns:
		unit_btns[k].visible = G.Features.kind_on(k)
	if main.level.is_empty():
		return
	for k in build_btns:
		build_btns[k].visible = G.unlocked_for(0, k) and G.Features.kind_on(k)
	for k in unit_btns:
		unit_btns[k].visible = G.unlocked_for(0, k) and G.Features.kind_on(k)


func _train(k: String) -> void:
	if main.player_train(k):
		return
	if not G.can_train(0, k):
		message("Requires %s" % G.BUILDINGS[G.UNITS[k]["from"]]["name"], Color(1.0, 0.6, 0.4))
	else:
		message("Not enough credits", Color(1.0, 0.6, 0.4))


func _unit_btn_input(ev, k: String) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		if G.cancel_unit(0, k):
			message("%s cancelled" % G.UNITS[k]["name"])


## Job change #106 step 1: a side-panel section as a card (lighter panel, 1 px accent border,
## accent header with a thin bar under it). The body is the grid of buttons. Cards are listed in
## section_cards so the SHARDFALL_TEST=panelcards check can find them.
var section_cards: Array = []   # [title, PanelContainer]


## Job change #102 step 1: a small status word for the STATUS card.
func _badge() -> Label:
	var l := _label("", STATUS_FONT, Color(0.6, 0.65, 0.7))
	l.mouse_filter = Control.MOUSE_FILTER_PASS   # hover shows the tooltip
	return l


## Job change #102 step 1: badges follow mode, time of day, weather and idle count.
## Normal values are dim, abnormal ones bright, so a change catches the eye.
func _refresh_badges() -> void:
	if chip == null or badge_mode == null:
		return
	chip.visible = old_places   # the top-left chip is an old place now
	var mode := chip.text.split(":")[0].split(" - ")[0].strip_edges()
	var day_on: bool = Features.on("daynight")
	var wx_on: bool = Features.on("weather")
	var t_name: String = Daynight.phase_name() if day_on else ""
	var w_name: String = Weather.state_name() if wx_on else ""
	# Job change #102: truce/war badge and the weather forecast countdown (tooltip).
	var tr_txt := "War"
	if G.Truce.active:
		tr_txt = "Truce %ds" % int(maxf(0.0, G.Truce.end_at - G.time))
	var fc_txt := ""
	if wx_on and Weather.forecast_done and Weather.change_at < INF:
		fc_txt = "Forecast: %s in %ds" % [Weather.NAMES[Weather.next_state], int(maxf(0.0, Weather.change_at - G.time))]
	var key := "%s|%s|%s|%d|%s|%s" % [mode, t_name, w_name, _idle_last, tr_txt, fc_txt]
	if key == _badge_last:
		return
	_badge_last = key
	var dim := Color(0.6, 0.65, 0.7)
	var bright := Color(1.0, 0.75, 0.3)
	badge_mode.text = mode
	badge_mode.modulate = dim if mode == "STRATEGIC" else bright
	badge_mode.tooltip_text = "Control mode: " + chip.text
	badge_idle.text = "Idle %d" % _idle_last
	badge_idle.modulate = bright if _idle_last > 0 else dim
	badge_idle.tooltip_text = "Units waiting for orders. Press [.] to jump to them."
	badge_time.visible = day_on
	badge_time.text = t_name
	badge_time.modulate = dim if t_name == "Day" else bright
	badge_time.tooltip_text = "Time of day"
	badge_wx.visible = wx_on
	badge_wx.text = w_name
	badge_wx.modulate = dim if w_name == "Clear" else bright
	badge_wx.tooltip_text = "Weather" if fc_txt == "" else "Weather. " + fc_txt
	badge_truce.text = tr_txt
	badge_truce.modulate = bright if G.Truce.active else dim
	badge_truce.tooltip_text = "Truce: green frame, no attacks until it ends" if G.Truce.active else "War: no truce is running"


var _sel_was_empty := true


## #129 step 3: the SELECTED card hides itself when nothing is selected (menu switch turns that off).
## Show the commander panel while one squad (or units with an orders list) is selected, beside them.
func _place_commander() -> void:
	var q = squad_panel._squad_of(main.selected) if not main.selected.is_empty() else null
	commander_card.visible = q != null and commander_card.visible
	cmd_float.visible = not G.game_over and (q != null or orders_panel.shown)
	var bar_end: float = top_bar.get_global_rect().end.y + 8.0 if top_bar != null and top_bar.visible else 8.0
	cmd_strip.visible = not G.game_over
	cmd_strip.position = Vector2(8.0, bar_end + (obj_panel.size.y + 8.0 if obj_panel.visible else 0.0))
	if not cmd_float.visible or main.cam == null or main.cam.cam == null or main.selected.is_empty():
		return
	var lead = q.leader if q != null else main.selected[0]
	if lead == null or not is_instance_valid(lead):
		return
	cmd_float.reset_size()
	var view := get_viewport().get_visible_rect().size
	var sz: Vector2 = cmd_float.get_combined_minimum_size()
	var sp: Vector2 = main.cam.cam.unproject_position(G.lifted(lead.position))
	var right: float = view.x - side_width() - 6.0
	var x: float = sp.x + 70.0
	if x + sz.x > right:
		x = sp.x - 70.0 - sz.x   # no room on the right: sit on the other side of them
	cmd_float.position = Vector2(clampf(x, 6.0, maxf(6.0, right - sz.x)), clampf(sp.y - 60.0, bar_end, maxf(bar_end, view.y - sz.y - 6.0)))


## The single selection, or the first building when every selected thing is that kind of building.
func _one_building():
	if main.selected.is_empty() or not is_instance_valid(main.selected[0]):
		return null
	var first = main.selected[0]
	if main.selected.size() == 1:
		return first
	for e in main.selected:
		if not is_instance_valid(e) or not e.is_building or e.kind != first.kind:
			return null
	return first


func _update_sel_card() -> void:
	var empty: bool = main.selected.is_empty()
	sel_card.visible = not bld_panel.visible and not panel_layout.is_hidden("SELECTED") and (not empty or panel_layout.saved.has("showempty:SELECTED"))
	# #130 step 2: when the card is kept visible while empty, it folds with the selection and opens with it (switch in the card menu).
	if empty != _sel_was_empty:
		_sel_was_empty = empty
		if not panel_layout.saved.has("noautoopen:SELECTED"):
			if empty:
				set_card_folded("SELECTED", true)
			else:
				_begin_sel_overlay()
	if sel_overlay:
		_place_sel_overlay()


## #131 point 3: auto-opening SELECTED floats its body over the cards below (the card keeps its folded slot, nothing moves).
## Clicking the header (deliberate open) or an empty selection ends the overlay.
var sel_overlay := false
var _sel_bg: Panel


func _begin_sel_overlay() -> void:
	if not card_folded.get("SELECTED", false) or sel_overlay:
		set_card_folded("SELECTED", false)
		return
	var body: Control = card_bodies["SELECTED"]
	if _sel_bg == null:
		_sel_bg = Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.11, 0.14, 0.98)
		sb.set_corner_radius_all(5)
		sb.shadow_color = Color(0, 0, 0, 0.55)
		sb.shadow_size = 10
		_sel_bg.add_theme_stylebox_override("panel", sb)
		_sel_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sel_bg.show_behind_parent = true
		body.add_child(_sel_bg)
		body.move_child(_sel_bg, 0)
	_sel_bg.visible = true
	sel_overlay = true
	body.top_level = true
	body.z_index = 60
	body.visible = true
	card_heads["SELECTED"].text = _fold_mark("SELECTED", true)
	_place_sel_overlay()


func _place_sel_overlay() -> void:
	var body: Control = card_bodies["SELECTED"]
	var head: Control = card_heads["SELECTED"]
	var hr := head.get_global_rect()
	var win := get_viewport().get_visible_rect().size
	var sz := body.get_combined_minimum_size()
	body.size = Vector2(maxf(hr.size.x, sz.x), sz.y)
	var y := hr.end.y + 4.0
	if y + sz.y > win.y:   # no room below: grow upward from the header, inside the window
		y = maxf(0.0, hr.position.y - sz.y)
	body.global_position = Vector2(hr.position.x, y)
	_sel_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _end_sel_overlay() -> void:
	if not sel_overlay:
		return
	sel_overlay = false
	var body: Control = card_bodies["SELECTED"]
	body.top_level = false
	body.z_index = 0
	if _sel_bg != null:
		_sel_bg.visible = false


## #130 step 1: TO TEST card shows only with items to test (menu switch keeps it visible when empty).
func _update_pt_card() -> void:
	if pt_card == null:
		return
	pt_card.visible = G.Features.on("new_layout") and not panel_layout.is_hidden("TO TEST") and (pt_count > 0 or panel_layout.saved.has("showempty:TO TEST"))


## resize_min: smallest body size; Vector2.ZERO = no resize grip. use_h: the height can be dragged too.
func _card(title: String, accent: Color, body: Control, resize_min := Vector2.ZERO, use_h := false) -> PanelContainer:
	var card := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.12, 0.13, 0.16, 0.95)
	s.border_color = accent.darkened(0.35)
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", s)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 4)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(inner)
	# Job change #106 step 4: the header folds the card body (click). State is kept for this session only.
	var head := Button.new()
	head.flat = true
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.add_theme_font_size_override("font_size", 13)
	head.add_theme_color_override("font_color", accent.lightened(0.25))
	head.add_theme_color_override("font_hover_color", accent.lightened(0.5))
	head.text = _fold_mark(title, not card_folded.get(title, false))
	head.pressed.connect(_on_card_head.bind(title))
	head.tooltip_text = "Click: fold. Drag: move the card. Right-click: reset, opacity, hide."
	panel_layout.register(title, card, head)
	inner.add_child(head)
	var bar := ColorRect.new()   # thin accent rule under the header
	bar.color = accent
	bar.custom_minimum_size = Vector2(0, 2)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(bar)
	inner.add_child(body)
	body.visible = not card_folded.get(title, false)
	if resize_min != Vector2.ZERO:   # #120 step 3c: grip row at the bottom-right
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(sp)
		var grip := ColorRect.new()
		grip.color = accent.darkened(0.2)
		grip.custom_minimum_size = Vector2(16, 16)   # #128: big enough to hit
		grip.mouse_entered.connect(func(): grip.color = accent.lightened(0.4))
		grip.mouse_exited.connect(func(): grip.color = accent.darkened(0.2))
		grip.tooltip_text = "Drag to resize"
		row.add_child(grip)
		inner.add_child(row)
		panel_layout.register_resize(title, body, grip, resize_min, use_h, Vector2(body.custom_minimum_size))
		card_grips[title] = row
		row.visible = body.visible
	section_cards.append([title, card])
	card_heads[title] = head
	card_bodies[title] = body
	return card


## #130 step 2: MESSAGES size states. FOLDED (header only, counts new lines), NORMAL (saved size), EXPANDED (tall,
## about 20 lines). Click the log body to expand; it returns to NORMAL ~1 s after the mouse leaves unless pinned.
## Hover-to-expand is a card-menu switch (default off). Only changes the body's minimum height; never touches camera or focus.
const MSG_AWAY_SECS := 1.0
const MSG_HOVER_SECS := 0.4
var msg_expanded := false
var msg_pinned := false
var msg_overlay := false   # #131: transient expansion floats (true) instead of growing in place
var msg_spacer: Control
var test_mouse := Vector2(-1, -1)   # tests only: pretend the mouse is here (headless has no real pointer)
var msg_unread := 0
var msg_normal_h := 200.0
var _msg_away := 0.0
var _msg_hover := 0.0
var msg_pin_btn: Button


func _setup_msg_states() -> void:
	log_scroll.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			set_msg_expanded(true))
	msg_pin_btn = Button.new()
	msg_pin_btn.text = "pin"
	msg_pin_btn.flat = true
	msg_pin_btn.toggle_mode = true
	msg_pin_btn.focus_mode = Control.FOCUS_NONE
	msg_pin_btn.add_theme_font_size_override("font_size", 11)
	msg_pin_btn.tooltip_text = "Keep the message log expanded"
	msg_pin_btn.toggled.connect(func(on: bool): set_msg_pinned(on))
	var chips := HBoxContainer.new()   # #154: filter chips and the legend '?' sit left of the pin button
	chips.add_theme_constant_override("separation", 2)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_heads["MESSAGES"].add_child(chips)
	chips.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	chips.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	msg_imp_btn = _msg_chip("All", "Show all messages, or only the important ones (red and orange).")
	msg_imp_btn.pressed.connect(func(): set_msg_filter(2 if msg_filter_max == 5 else 5, msg_filter_cat))
	msg_cat_btn = _msg_chip("any", "Show one category only: combat, economy, intel, orders, staff, system.")
	msg_cat_btn.pressed.connect(func():
		var cats: Array = [""] + Array(MK.CATEGORIES)
		set_msg_filter(msg_filter_max, cats[(cats.find(msg_filter_cat) + 1) % cats.size()]))
	var help_btn := _msg_chip("?", "What the message colours mean.")
	help_btn.pressed.connect(func(): toggle_msg_legend())
	for b in [msg_imp_btn, msg_cat_btn, help_btn, msg_pin_btn]:
		if b.get_parent() != null:
			b.get_parent().remove_child(b)
		chips.add_child(b)
	msg_filter_max = MK.filter_max()
	msg_filter_cat = MK.filter_cat()
	_refresh_msg_chips()


var msg_filter_max := 5
var msg_filter_cat := ""
var msg_flash := 0.0
var msg_imp_btn: Button
var msg_cat_btn: Button
var msg_legend: PanelContainer
var _msg_bold: FontVariation


func _msg_chip(t: String, tip: String) -> Button:
	var b := Button.new()
	b.text = t
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 11)
	b.tooltip_text = tip
	return b


func _refresh_msg_chips() -> void:
	if msg_imp_btn != null:
		msg_imp_btn.text = "All" if msg_filter_max == 5 else "1-2"
		msg_cat_btn.text = msg_filter_cat if msg_filter_cat != "" else "any"


## #154: apply the filter to every line already in the log, remember it.
func set_msg_filter(max_imp: int, cat: String, save := true) -> void:
	msg_filter_max = 2 if max_imp == 2 else 5
	msg_filter_cat = cat
	if save:
		MK.set_filter(msg_filter_max, msg_filter_cat)
	_refresh_msg_chips()
	for l in log_box.get_children():
		if l.has_meta("imp"):
			l.visible = MK.passes(l.get_meta("imp"), l.get_meta("cat"), msg_filter_max, msg_filter_cat)


## Bar on the left (a coloured border), bold for importance 1-2. Plain when message colours are off.
func _style_msg_label(l: Label) -> void:
	var imp: int = l.get_meta("imp")
	var on := MK.colours_on()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	var w := MK.bar_width(imp) if on else 0
	sb.border_width_left = w
	sb.border_color = MK.bar_colour(imp, G.Features.colourblind())
	sb.content_margin_left = w + 4 if w > 0 else 0
	l.add_theme_stylebox_override("normal", sb)
	if on and MK.is_bold(imp):
		if _msg_bold == null:
			_msg_bold = FontVariation.new()
			_msg_bold.base_font = ThemeDB.fallback_font
			_msg_bold.variation_embolden = 0.8
		l.add_theme_font_override("font", _msg_bold)
	else:
		l.remove_theme_font_override("font")


## F4 "Message colours" switch: restyle the existing lines too.
func refresh_msg_colours() -> void:
	var on := MK.colours_on()
	var cb: bool = G.Features.colourblind()
	for l in log_box.get_children():
		if not l.has_meta("imp"):
			continue
		var imp: int = l.get_meta("imp")
		var ts := String(l.text)
		var pre := ts.substr(0, ts.find("  ") + 2)
		var body := String(l.get_meta("raw"))
		l.text = pre + (MK.symbol(imp) if on else "") + body
		l.add_theme_color_override("font_color", MK.text_colour(imp, l.get_meta("call_col"), cb) if on else l.get_meta("call_col"))
		_style_msg_label(l)


func toggle_msg_legend() -> void:
	if msg_legend != null and is_instance_valid(msg_legend):
		msg_legend.visible = not msg_legend.visible
		return
	msg_legend = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.1, 0.96)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.6, 0.8, 1.0, 0.8)
	sb.set_content_margin_all(8)
	msg_legend.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	msg_legend.add_child(v)
	var cb: bool = G.Features.colourblind()
	for row in MK.LEGEND:
		var r := HBoxContainer.new()
		var bar := ColorRect.new()
		bar.color = MK.bar_colour(row[0], cb)
		bar.custom_minimum_size = Vector2(8, 16)
		r.add_child(bar)
		var t := _label(row[2], 13, MK.text_colour(row[0], Color.WHITE, cb))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size = Vector2(260, 0)
		r.add_child(t)
		v.add_child(r)
	var close := _msg_chip("close", "Hide this key.")
	close.pressed.connect(func(): msg_legend.visible = false)
	v.add_child(close)
	msg_legend.top_level = true
	msg_legend.z_index = 80
	add_child(msg_legend)
	var head: Control = card_heads["MESSAGES"]
	msg_legend.global_position = head.global_position + Vector2(0, head.size.y)


func set_msg_pinned(on: bool) -> void:
	msg_pinned = on
	if msg_pin_btn != null and msg_pin_btn.button_pressed != on:
		msg_pin_btn.set_pressed_no_signal(on)
	if on:
		if msg_expanded and msg_overlay:   # transient overlay becomes a deliberate in-place expansion
			_end_msg_overlay()
			_grow_msg_in_place()
			msg_overlay = false
		else:
			set_msg_expanded(true)
	_msg_away = 0.0


func _msg_want_h() -> float:
	var win_h := get_viewport().get_visible_rect().size.y
	return maxf(clampf(win_h - 200.0, 200.0, 520.0), msg_normal_h + 120.0)


func _grow_msg_in_place() -> void:
	log_scroll.custom_minimum_size.y = _msg_want_h()


## #131: a transient (click/hover) expansion floats above the cards below it. A spacer keeps the card's NORMAL slot in
## the column, so no other card moves. Pinned expansion grows in place instead (and may push the cards below).
func _begin_msg_overlay() -> void:
	var parent := log_scroll.get_parent()
	msg_spacer = Control.new()
	msg_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	msg_spacer.custom_minimum_size = Vector2(0.0, msg_normal_h)   # #163: width 0, it only holds the height; a wide floating card left an 800 px spacer that blew up the docked column
	parent.add_child(msg_spacer)
	parent.move_child(msg_spacer, log_scroll.get_index())
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.11, 0.14, 0.98)
	sb.set_corner_radius_all(5)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 10
	sb.content_margin_left = 4.0
	sb.content_margin_right = 4.0
	log_scroll.add_theme_stylebox_override("panel", sb)
	log_scroll.top_level = true
	log_scroll.z_index = 60
	_place_msg_overlay()


## Anchor at the slot; grow down, or up when there is no room below, always inside the window.
func _place_msg_overlay() -> void:
	if msg_spacer == null or not is_instance_valid(msg_spacer):
		return
	var win_h := get_viewport().get_visible_rect().size.y
	var slot := msg_spacer.get_global_rect()
	var h := minf(_msg_want_h(), win_h)
	var y := slot.position.y
	if y + h > win_h:
		y = slot.end.y - h if slot.end.y - h >= 0.0 else win_h - h
	log_scroll.custom_minimum_size.y = msg_normal_h
	log_scroll.global_position = Vector2(slot.position.x, y)
	log_scroll.size = Vector2(slot.size.x, h)


func _end_msg_overlay() -> void:
	log_scroll.top_level = false
	log_scroll.z_index = 0
	log_scroll.remove_theme_stylebox_override("panel")
	log_scroll.custom_minimum_size.y = msg_normal_h
	if msg_spacer != null and is_instance_valid(msg_spacer):
		msg_spacer.get_parent().remove_child(msg_spacer)
		msg_spacer.queue_free()
	msg_spacer = null


func set_msg_expanded(on: bool) -> void:
	if on == msg_expanded or log_scroll == null:
		return
	if on:
		if card_folded.get("MESSAGES", false):
			set_card_folded("MESSAGES", false)
		msg_normal_h = log_scroll.custom_minimum_size.y
		msg_overlay = not msg_pinned
		if msg_overlay:
			_begin_msg_overlay()
		else:
			_grow_msg_in_place()
	else:
		if msg_overlay:
			_end_msg_overlay()
		else:
			log_scroll.custom_minimum_size.y = msg_normal_h
		msg_overlay = false
	msg_expanded = on
	_msg_away = 0.0


func _tick_msg_state(delta: float) -> void:
	if log_scroll == null:
		return
	if msg_unread > 0 and card_folded.get("MESSAGES", false):   # blink the header while lines wait
		card_heads["MESSAGES"].modulate = Color(1.0, 0.85, 0.4)   # steady amber, no blinking
	elif msg_flash > 0.0:   # #154: a critical line makes the header pulse for a moment (no pop-up, no focus)
		msg_flash -= delta
		card_heads["MESSAGES"].modulate = Color.WHITE if msg_flash <= 0.0 else Color(1.0, 0.6, 0.4)
	if msg_expanded and msg_overlay and (card_folded.get("MESSAGES", false) or not log_scroll.is_visible_in_tree()):
		set_msg_expanded(false)   # folded or hidden while floating
	elif msg_expanded and msg_overlay:
		_place_msg_overlay()   # follow the card while it moves or the window resizes
	var over := false
	if card_bodies["MESSAGES"].visible:
		var mp := get_viewport().get_mouse_position() if test_mouse.x < 0.0 else test_mouse
		over = card_bodies["MESSAGES"].get_global_rect().has_point(mp)
		if not over and msg_spacer != null and is_instance_valid(msg_spacer):   # the slot counts as "inside" too
			over = msg_spacer.get_global_rect().has_point(mp)
		if not over and msg_overlay and msg_expanded:   # the floating overlay itself counts as "inside"
			over = log_scroll.get_global_rect().has_point(mp)
	if msg_expanded:
		_msg_away = 0.0 if (over or msg_pinned or panel_layout.busy()) else _msg_away + delta
		if _msg_away >= MSG_AWAY_SECS:
			set_msg_expanded(false)
	elif over and panel_layout.saved.has("hoverexpand") and not panel_layout.busy():
		_msg_hover += delta
		if _msg_hover >= MSG_HOVER_SECS:
			set_msg_expanded(true)
	else:
		_msg_hover = 0.0


## Job change #106 step 4: fold/unfold a card. Titles stay in section_cards, so tests still find them.
var card_folded: Dictionary = {}   # title -> true when folded (session only, not saved)
var card_heads: Dictionary = {}    # title -> header Button
var card_bodies: Dictionary = {}   # title -> body Control
var card_grips: Dictionary = {}    # title -> grip row (hidden while the card is folded)


func _fold_mark(title: String, open: bool) -> String:
	return ("v  " if open else ">  ") + title


func _on_card_head(title: String) -> void:
	if panel_layout.consume_drag():
		return
	_toggle_card(title)


func _toggle_card(title: String) -> void:
	set_card_folded(title, not card_folded.get(title, false))


func set_card_folded(title: String, folded: bool) -> void:
	if not card_bodies.has(title):
		return
	if title == "SELECTED":
		_end_sel_overlay()
	card_folded[title] = folded
	card_bodies[title].visible = not folded
	if card_grips.has(title):
		card_grips[title].visible = not folded
	if title == "MESSAGES" and not folded:
		msg_unread = 0
		card_heads[title].modulate = Color.WHITE
	card_heads[title].text = _fold_mark(title, not folded) + (" (%d new)" % msg_unread if title == "MESSAGES" and folded and msg_unread > 0 else "")
	if title == "BATTLE" and battle != null:
		_battle_head_text()


## Flat box for the power bar (fill and background). Rounded so it matches the cards.
func _bar_box(c: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(4)
	return b


func _label(t: String, sz: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(112, 52)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	# Every HUD button gives the same soft tick (the "click" cue was unused before).
	b.pressed.connect(_button_click)
	b.mouse_entered.connect(_button_hover)
	# Job change #106 step 3: thin border, a clear hover, a visible disabled state.
	b.add_theme_stylebox_override("normal", _btn_box(Color(0.15, 0.17, 0.21), Color(0.3, 0.34, 0.42)))
	b.add_theme_stylebox_override("hover", _btn_box(Color(0.22, 0.26, 0.33), Color(0.6, 0.68, 0.8)))
	b.add_theme_stylebox_override("pressed", _btn_box(Color(0.1, 0.12, 0.15), Color(0.7, 0.78, 0.9)))
	b.add_theme_stylebox_override("focus", _btn_box(Color(0.15, 0.17, 0.21), Color(0.6, 0.68, 0.8)))
	b.add_theme_stylebox_override("disabled", _btn_box(Color(0.1, 0.11, 0.13), Color(0.2, 0.21, 0.24)))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.52, 0.56))
	return b


## Button box: flat fill, 1 px border, rounded like the cards.
func _btn_box(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(6)
	return s


## Art look "new": a small picture of the model on the build button (assets/ui/icons_new, made by tools/icons.gd).
## Classic look keeps text-only buttons.
var _icon_look := "classic"
var _icon_look_ms := -1000000
var _icon_tex := {}   # kind -> Texture2D or null, so _process never touches the disk


func _set_icon(b: Button, kind: String) -> void:
	var now := Time.get_ticks_msec()
	if now - _icon_look_ms >= 500:   # look changes rarely; no need to ask every frame
		_icon_look_ms = now
		var look: String = Models.art_look()
		if look != _icon_look:
			_icon_look = look
			_icon_tex.clear()
	var want: Texture2D = null
	if _icon_look == "new":
		if not _icon_tex.has(kind):
			var path := "res://assets/ui/icons_new/%s.png" % kind
			_icon_tex[kind] = load(path) if ResourceLoader.exists(path) else null
		want = _icon_tex[kind]
	if b.icon != want:
		b.icon = want
		b.expand_icon = false
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("icon_max_width", 36)


func _button_click() -> void:
	if G.sfx != null:
		G.sfx.play("click", null, -14.0)


func _button_hover() -> void:
	if G.sfx != null:
		G.sfx.play("click", null, -24.0)


func _style(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_content_margin_all(10)
	s.set_corner_radius_all(4)
	return s


func _mono() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["DejaVu Sans Mono", "Liberation Mono", "monospace"])
	return f

## Plain-words counter hint for a unit button, built from G.DAMAGE (no numbers in the text).
func _counter_hint(k: String) -> String:
	var s: Dictionary = G.UNITS[k]
	var w: String = s.get("weapon", "")
	if s.has("hint"):
		return "%s: %s" % [s["name"], s["hint"]]
	if w == "" or not G.DAMAGE.has(w):
		return "%s: does not attack" % s["name"]
	var good: Array = []
	var weak: Array = []
	for a in G.DAMAGE[w]:
		var m: float = G.DAMAGE[w][a]
		if m >= 1.0:
			good.append(a)
		elif m < 0.5:
			weak.append(a)
	var lines := ["%s (%s weapon)" % [s["name"], w]]
	lines.append("Strong vs: %s" % (_join(good) if good.size() > 0 else "none in particular"))
	lines.append("Weak vs: %s" % (_join(weak) if weak.size() > 0 else "nothing special"))
	return _join(lines, "\n")

func _join(a: Array, sep: String = ", ") -> String:
	var out := ""
	for i in a.size():
		out += ("" if i == 0 else sep) + str(a[i])
	return out


## #120 step 4: right-click on a card header opens reset / opacity / hide. Hidden cards come back from F4.
var _panel_menu: PopupMenu
var _panel_menu_title := ""


func _open_panel_menu(title: String) -> void:
	if _panel_menu == null:
		_panel_menu = PopupMenu.new()
		for t in OptHelp.card_labels():
			_panel_menu.add_item(t)
			_panel_menu.set_item_tooltip(_panel_menu.item_count - 1, OptHelp.card_tip(_panel_menu.item_count - 1) + "  (?)")
		_panel_menu.set_item_as_checkable(6, true)
		_panel_menu.set_item_as_checkable(8, true)
		for i in [10, 11, 12]:
			_panel_menu.set_item_as_checkable(i, true)
		_panel_menu.id_pressed.connect(_on_panel_menu)
		add_child(_panel_menu)
	_panel_menu_title = title
	_panel_menu.set_item_checked(6, panel_layout.scale_on(title))
	_panel_menu.set_item_disabled(8, title != "SELECTED" and title != "TO TEST")
	_panel_menu.set_item_text(8, "Hide when nothing to test" if title == "TO TEST" else "Hide when nothing is selected")
	_panel_menu.set_item_checked(8, not panel_layout.saved.has("showempty:" + title))
	_panel_menu.set_item_disabled(10, title != "MESSAGES")
	_panel_menu.set_item_disabled(11, title != "MESSAGES")
	_panel_menu.set_item_disabled(12, title != "SELECTED")
	_panel_menu.set_item_checked(10, msg_pinned)
	_panel_menu.set_item_checked(11, panel_layout.saved.has("hoverexpand"))
	_panel_menu.set_item_checked(12, not panel_layout.saved.has("noautoopen:SELECTED"))
	_panel_menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i.ZERO))


func _on_panel_menu(id: int) -> void:
	var t := _panel_menu_title
	if id == 0:
		panel_layout.reset_card(t)
		panel_layout.reset_look(t)
	elif id <= 4:
		panel_layout.set_opacity(t, panel_layout.OPACITIES[id - 1])
	elif id == 5:
		panel_layout.set_hidden(t, true)
	elif id == 6:
		panel_layout.set_scale_on(t, not panel_layout.scale_on(t))
	elif id == 9:
		panel_layout.fit_to_contents(t)
	elif id == 10:
		set_msg_pinned(not msg_pinned)
	elif id == 11 or id == 12:
		var k2 := "hoverexpand" if id == 11 else "noautoopen:SELECTED"
		if panel_layout.saved.has(k2):
			panel_layout.saved.erase(k2)
		else:
			panel_layout.saved[k2] = [1.0, 0.0]
		panel_layout.save_saved()
	elif id == 8:
		var key := "showempty:" + t
		if panel_layout.saved.has(key):
			panel_layout.saved.erase(key)
		else:
			panel_layout.saved[key] = [1.0, 0.0]
		panel_layout.save_saved()
	elif panel_layout.is_docked(t):
		panel_layout.float_card(t)
	else:
		panel_layout.dock_card(t)
