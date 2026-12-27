class_name Unit
extends "res://scripts/entity.gd"
## A moving unit: infantry, vehicles and harvesters.

const Models = preload("res://scripts/models.gd")
const WreckScript = preload("res://scripts/wreck.gd")
## Scrap: how far an otherwise idle harvester will travel for a pile, and the load size worth a message.
const SCRAP_IDLE_RANGE := 90.0
const BIG_SALVAGE := 100.0
const CAP := 500.0
const RETREAT_HP := 0.35   # below this share of max HP a hurt unit pulls back (change #10); 0 = never
const REPAIR_RATE := 0.03  # share of max HP per second recovered by an idle unit next to its home base
const COVER_RANGE := 12.0  # change #11: a hurt unit steps behind a friendly unit at most this far away
const COVER_COOLDOWN := 2.0  # seconds between cover moves (stops jitter)

var speed := 5.0
var weapon := ""
var reach := 10.0
var sight := 15.0
var _chevron: Label3D = null  # high-ground marker, created on first use
const INFANTRY_SCALE := 1.5   # Tim 2026-12-24: troopers were too small to see; looks only, no rule changes
var _lead_mark: Node3D = null   # gold ring + star + name over the player's squad leaders
var _sick_mark: Label3D = null  # green "+" while sick (#86), created on first use
var dmg := 10.0
var sick_until := -1.0      # illness (#86): game time the troopers recover; -1 = healthy
var rof := 1.0
var cooldown := 0.0
## Change #44 sniper: seconds left before it may fire again after it last moved (moving resets it to 1 s).
var aim_t := 0.0
var _prev_pos := Vector3.ZERO
var turn_rate := 7.0
var body: Node3D
var turret: Node3D
var muzzle: Node3D
var cargo_vis: Node3D

var order := "idle"          # idle, move, attack, amove, harvest
var min_reach := 0.0         # change #15: artillery cannot fire at targets closer than this
var deployed := false        # change #13: sensor deployed (sees farther, cannot move)
var target = null
var goal := Vector3.ZERO
var _uidx := -1   # last index in G.units (see Morale._value_without_bunker)
var guard := Vector3.ZERO
var plan: Array = []              # Job change #187: the orders list (OrdersList entries), top = first
var plan_i := 0                   # index of the entry being worked
var plan_phase := ""              # "" (start it) | "go" | "there"
var plan_t := 0.0                 # game time the current phase began
var plan_tries := 0
var posting := false           # Job change #185: the current move is an order, its end becomes the new post
var post_away_t := 0.0              # Job change #185: seconds spent idle away from the post
var returning := false         # Job change #185: walking back to the post (the post does not move on arrival)
var chasing := false
var path := PackedVector3Array()
var path_i := 0
## Change #48 step 4: set while aboard a ferry (ferry.gd); ferry_goal = {p, f, dock} while waiting for one.
var riding = null
var ferry_goal = null
var repath_t := 0.0
## Change #23: the plateau plan this siege unit is shelling (scripts/levelling.gd), or null.
var level_job = null
var think_t := 0.0
var stuck_t := 0.0
var stuck_n := 0          # job #166: consecutive blocked seconds
var last_rot := 0.0
var near_t := 0.0         # job #166: seconds spent close to the final point of a leg
var blocked_t := 0.0
var hk_mission := "auto"   # change #19 hunter-killer: target type it prefers (see hunters.gd)
var hk_pick = null          # the target the hunter chose itself (a different target = a player order)
var hk_fleeing := false
var hk_prowl_t := 0.0
var home_t := -1.0       # medics.gd: when this medic, the last of his squad, was sent home (-1 = not)
var lure_unseen := 0.0   # change #46: seconds a chased lure has been out of sight
var back_t := 0.0
var wait_t := 0.0   # seconds spent waiting for a vehicle in front (head-on jam breaker)
var side_t := 0.0   # >0: sidestepping to get out of a jam
var side_dir := Vector3.ZERO
var stall_log_cd := 0.0   # harvest-stall message at most once per 10 s per unit
var last_pos := Vector3.ZERO
var supply := 100.0          # 0-100, see supply.gd
var march_t := 0.0           # seconds on the move since supply.gd last looked
var moving := false
var anim_t := 0.0
var smoke_t := 0.0
var unload_sum := 0.0   # display only: credits shown in the +$ float
var dust_t := 0.0
var patrol: Array = []         # Job change #82: patrol route points (empty = no patrol)
var patrol_loop := true        # closed loop (true) or back-and-forth (false)
var patrol_i := 0
var patrol_dir := 1
var waypoints: Array = []   # queued legs after the current move/attack-move: {"p": Vector3, "a": bool}

# harvester state
var cargo := 0.0
var salvaged := 0.0   # scrap part of the current load (for the "big salvage" message)
var hstate := ""
var crystal = null
var refinery = null
var htimer := 0.0
# stall watchdog for to_ref / to_field (job change #2)
var hwatch_state := ""
var hwatch_d := 1e9
var hwatch_t := 0.0
var hwatch_pi := 0

# Survival (change #10): a hurt unit with no attack order pulls back to base.
var squad = null             # squad.gd object this unit belongs to (Job change #35), null if none
var hold_ground := false     # G key: never retreat
var phantom_stop := 0.0      # Job change #81 step 6: a night false alarm freezes the unit for a few seconds
var surrendered := false     # Job change #90: gave up (dropped its weapon, stands still, not a fighting target)
var garrison := false        # Change #57 step 3b: fixed hill guard; AI waves and squads never move it
var outranged_t := 0.0       # #119 step 2: seconds shot by something out of our reach
var rr_cool := 0.0           # #119 step 2: cooldown between ranged reactions
var rr_mode := ""            # #119 step 2: last reaction (charge / hide), tests and debug
var ranged_reacts := 0
var retreating := false      # true while a retreat leg is active (a player order clears it)
var last_order_t := -999.0   # game time of the last player order via G.issue (Job change #74 idle rules)
# Reactive move (job change #71): a plain move that is shot at stops, fights the shooter, then resumes.
# react_resume holds the interrupted leg {goal, wp}; order "react" is the fight state.
# Job change #82: kinds that never patrol (harvesters have their own loop; the rest are not fighters).
const PATROL_KINDS_OFF := ["hunter", "harvester", "bomber", "spy", "lure", "sensor", "medic", "scout", "airscout"]

const REACT_KINDS_OFF := ["hunter", "harvester", "medic", "scout", "airscout", "spy", "bomber", "lure", "sensor"]
const REACT_LEASH := 14.0    # m: stop chasing the attacker this far from where the fight began
const REACT_CALM := 3.0      # s with no visible attacker before the move resumes
var react_resume = null
var react_anchor := Vector3.ZERO
var react_t := 0.0
var hurt_t := 0.0            # seconds since the last hit (counts down in _think)
var threat = null            # last unit that hit us (change #11 cover)
var cover_t := 0.0           # cooldown after a cover move (counts down in _think)
var cover_moves := 0         # how many cover moves this unit made (tests / debug)
var scout_wait := 0.0        # seconds the scout leaves itself alone after a player order (change #20)
var scout_threats := []      # recent danger spots: {"p": Vector3, "t": game time}
var scout_told := {}         # enemy building ids already reported
var scout_msg_t := 0.0
var auto_told := false       # "heading out" message shown (#113)
var flying := false          # change #40: air units ignore terrain, units and buildings on the ground
var scout_fled := 0          # flee legs made (tests / debug)
var cover_resume = null      # amove goal to resume after a cover move (null = none)
var hill_post := -1          # Job change #174: index in G.hills of the plateau this man garrisons (-1 = none)
var convalescing := false    # badly hurt, away being healed (wounded.gd)
var away_from = null         # the squad this commander will come back to once healed (wounded.gd)
var loose_t := 0.0           # s this unit has stood idle with no squad (stragglers.gd)
var auto_guard := false      # Job change #171: this guard post was given by the game (harvester_guard.gd), not by the player
var guard_of = null          # Job change #83: friendly unit or building this unit guards (null = none)
var guard_pt := Vector3.ZERO # Job change #83: fixed post next to a guarded building
var guard_bearing := 0.0     # Job change #115: side of a guarded unit this guard stands on (radians)
var guard_moving := false    # Job change #83: true while walking to follow a guarded unit


func init(k: String, t: int) -> void:
	kind = k
	team = t
	stats = G.UNITS[k]
	max_hp = stats["hp"]
	hp = max_hp
	speed = stats["speed"]
	weapon = stats["weapon"]
	reach = stats["range"]
	min_reach = stats.get("minrange", 0.0)
	sight = stats["sight"]
	dmg = stats["dmg"]
	rof = stats["rof"]
	radius = stats["radius"]
	armor = stats["armor"]
	flying = stats.get("air", false)
	height = 1.9 if armor == "infantry" else 2.2
	turn_rate = 10.0 if armor == "infantry" else 4.0
	var parts = Models.build_unit(self, k, G.TEAM_COLORS[t])
	body = parts["body"]
	if armor == "infantry" and G.UNITS[k]["from"] == "barracks":
		body.scale = Vector3.ONE * INFANTRY_SCALE
	turret = parts.get("turret")
	muzzle = parts.get("muzzle")
	cargo_vis = parts.get("cargo")
	setup_ring()
	think_t = G.grng.randf() * 0.25
	guard = position
	last_pos = position


func _physics_process(delta: float) -> void:
	if G.paused:
		return
	delta *= G.sim_speed
	if not alive or G.game_over:
		return
	if surrendered:   # Job change #90: prisoners stand still
		return
	if riding != null:   # aboard a ferry: the raft moves us
		return
	if phantom_stop > 0.0:   # frozen by a phantom sound: order is kept, then resumes
		phantom_stop -= delta
		return
	cooldown -= delta
	# Change #44: a sniper that moved this frame must stand still for a second before it fires.
	if kind == "sniper":
		if position.distance_to(_prev_pos) > 0.02:
			aim_t = 1.0
		aim_t = maxf(0.0, aim_t - delta)
		_prev_pos = position
	think_t -= delta
	if think_t <= 0.0:
		think_t = 0.25
		_think()
	match order:
		"move":
			_do_move(delta)
		"attack":
			_do_attack(delta)
		"amove":
			_do_amove(delta)
		"react":
			_do_react(delta)
		"harvest":
			_do_harvest(delta)
		_:
			_do_idle(delta)
	_separate(delta)
	if moving:
		march_t += delta   # before _effects, which clears `moving`
	_effects(delta)


# ---------------------------------------------------------------- orders

func cmd_move(p: Vector3, append := false) -> void:
	if deployed:
		return
	scout_wait = 8.0
	retreating = false
	cover_resume = null
	react_resume = null
	if append and order in ["move", "amove"]:
		waypoints.append({"p": p, "a": false})
		return
	waypoints.clear()
	_begin(p, false)
	posting = true


func cmd_attack(t) -> void:
	retreating = false
	cover_resume = null
	waypoints.clear()
	if weapon == "":
		cmd_move(t.position)
		return
	order = "attack"
	target = t
	chasing = false
	repath_t = 0.0


func cmd_amove(p: Vector3, append := false) -> void:
	scout_wait = 8.0
	retreating = false
	cover_resume = null
	if weapon == "":
		cmd_move(p, append)
		return
	if append and order in ["move", "amove"]:
		waypoints.append({"p": p, "a": true})
		return
	waypoints.clear()
	_begin(p, true)
	posting = true


## Starts a move (or attack-move) to p without touching the waypoint queue.
func _begin(p: Vector3, amove: bool) -> void:
	returning = false
	order = "amove" if amove else "move"
	target = null
	chasing = false
	hstate = ""
	goal = p
	stuck_n = 0
	near_t = 0.0
	_set_path(p)


## Called when the current leg is reached: start the next queued waypoint, or go idle.
func _next_waypoint() -> void:
	if waypoints.is_empty():
		if cover_resume != null:
			var r = cover_resume
			cover_resume = null
			_begin(r, true)
			return
		# Job change #82: a patrol continues while the unit is fit; a hurt unit drops the patrol (survival first).
		if not patrol.is_empty():
			if hp >= max_hp * RETREAT_HP and _patrol_next():
				return
			patrol.clear()
		order = "idle"
		# #185: only a real order (cmd_move / cmd_amove) makes a new post; a cover step, ranged-react step or
		# retreat ends away from the post, and the unit walks back to it afterwards.
		if posting:
			guard = position
		posting = false
		returning = false
		htimer = 1.0
		return
	var w: Dictionary = waypoints.pop_front()
	_begin(w["p"], w["a"])


## Job change #82: a unit can take a patrol order if it can fight and is not a special unit.
func can_patrol() -> bool:
	return weapon != "" and not kind in PATROL_KINDS_OFF


## Job change #82: starts a patrol over the points (at least 2). The unit walks them in order, then
## either loops back to the first or turns around (back-and-forth). Legs are
## attack-moves (#167): the unit engages anything it sees, then carries on with the route.
func cmd_patrol(pts: Array, loop: bool) -> void:
	if deployed or pts.size() < 2:
		return
	patrol = pts.duplicate()
	patrol_loop = loop
	patrol_i = 0
	patrol_dir = 1
	scout_wait = 8.0
	retreating = false
	cover_resume = null
	react_resume = null
	waypoints.clear()
	_begin(patrol[0], true)


## Job change #82: moves to the next patrol point. Returns false when no patrol is active.
func _patrol_next() -> bool:
	var n := patrol.size()
	if n < 2:
		return false
	if patrol_loop:
		patrol_i = (patrol_i + 1) % n
	else:
		if patrol_i + patrol_dir >= n or patrol_i + patrol_dir < 0:
			patrol_dir = -patrol_dir
		patrol_i += patrol_dir
	_begin(patrol[patrol_i], true)
	return true


## Job change #83: kinds that never guard (harvesters run their own loop; the rest are not fighters or are special).
const GUARD_KINDS_OFF := ["hunter", "harvester", "bomber", "spy", "lure", "sensor", "scout", "airscout"]
const POST_LEASH := 12.0           # m (6 cells): an idle unit gives up a chase this far from its post (#185)
const POST_WAIT := 3.0             # s an idle unit away from its post waits before walking back (#185)
const POST_SLACK := 4.0            # m (2 cells): farther than this from its post and an idle unit walks back (#185)
const GUARD_HOLD_UNIT := 2.5       # m: a guard this close to its post stays put
# Job change #115: guards keep a standoff ring so a harvester has room to work.
const GUARD_RING_HARVESTER := 10.0 # m: guards of a harvester stand this far off it
const GUARD_RING_UNIT := 5.0       # m: guards of a mobile unit keep a smaller gap
const GUARD_HOLD_BLDG := 5.0       # m: post next to a guarded building


## Job change #83: a unit can take a guard order if it can fight and is not a special unit.
func can_guard() -> bool:
	return weapon != "" and not deployed and not kind in GUARD_KINDS_OFF


## Job change #83: guard a friendly unit (follows it, fights anything near it) or a friendly building
## (stands at a post beside it). Orders win: any other order clears the guard (G.issue).
func cmd_guard(e) -> void:
	if not can_guard() or e == null or not is_instance_valid(e) or not e.alive or e.team != team or e == self:
		return
	guard_of = e
	auto_guard = false
	if e.is_building:
		var away: Vector3 = position - e.position
		away.y = 0.0
		guard_pt = e.position + (away.normalized() if away.length() > 0.1 else Vector3.BACK) * GUARD_HOLD_BLDG
	else:
		guard_bearing = _guard_bearing_for(e)
	patrol.clear()
	retreating = false
	cover_resume = null
	react_resume = null
	waypoints.clear()
	target = null
	guard_moving = false
	order = "idle"


## Job change #115: pick the side of a unit this guard stands on. Guards already on that unit are spread
## about 50 degrees apart, and a harvester's refinery side is kept free so its trips are not blocked.
func _guard_bearing_for(e) -> float:
	var v: Vector3 = position - e.position
	v.y = 0.0
	var b := atan2(v.x, v.z) if v.length() > 0.1 else 0.0
	var k := 0
	for u in G.units:
		if u != self and u.guard_of == e:
			k += 1
	b += k * 0.9
	if e.kind == "harvester" and e.refinery != null and is_instance_valid(e.refinery):
		var toward := Vector3(e.refinery.position.x - e.position.x, 0.0, e.refinery.position.z - e.position.z)
		if Vector3(sin(b), 0.0, cos(b)).dot(toward) > 0.3 * toward.length():
			b += PI
	return b


## Job change #83: where a guard should stand: beside a building, or at a standoff ring round the unit it guards
## (Job change #115: a ring, not on top of it, so a harvester can work).
func _guard_anchor() -> Vector3:
	if guard_of.is_building:
		return guard_pt
	var ring: float = GUARD_RING_HARVESTER if guard_of.kind == "harvester" else GUARD_RING_UNIT
	return guard_of.position + Vector3(sin(guard_bearing), 0.0, cos(guard_bearing)) * ring


## Job change #83: keeps the guard post. Runs at the end of _think, so a fight picked this tick wins.
## A guard that is not fighting walks back to its post or follows the guarded unit; a fight pulls it
## only as far as the normal idle leash (guard = anchor). A dead or lost guarded thing ends the guard.
func _guard_think() -> void:
	if guard_of == null:
		return
	if not is_instance_valid(guard_of) or not guard_of.alive or guard_of.team != team:
		_guard_end()
		return
	if retreating or cover_resume != null or react_resume != null or target != null or G.Truce.active:
		return
	if order != "idle" and not (order == "move" and guard_moving):
		return
	var anchor := _guard_anchor()
	guard = anchor
	var hold: float = GUARD_HOLD_BLDG if guard_of.is_building else GUARD_HOLD_UNIT
	var d := position.distance_to(anchor)
	if order == "idle":
		guard_moving = false
		if d <= hold:
			return
		guard_moving = true
		_begin(anchor, false)
	elif goal.distance_to(anchor) > 3.0 and d > hold:
		_begin(anchor, false)


## Job change #193: free for a leader's job. Idle, or only walking to / standing at a post the game gave it
## (harvester_guard.gd), which leaders may re-task at once. A guard the player ordered never counts.
func is_free_for_staff() -> bool:
	if order == "idle":
		return true
	return auto_guard and guard_of != null and order == "move" and guard_moving and target == null and not retreating


## Job change #83: the guarded thing died or changed side: the guard goes idle where it stands.
func _guard_end() -> void:
	guard_of = null
	guard_moving = false
	if order == "move" or order == "idle":
		order = "idle"
		guard = position


## Job change #71: the planned path as the player sees it: the current goal (if moving), then each
## queued leg. The overlay draws these as numbered dots, so the test checks the same list.
func path_points() -> Array:
	var pts: Array = []
	if order == "move" or order == "amove":
		pts.append(goal)
	for w in waypoints:
		pts.append(w["p"])
	return pts


## Job change #71: X clears the queued legs. The current leg keeps going.
func clear_waypoints() -> void:
	waypoints.clear()


func cmd_stop() -> void:
	scout_wait = 8.0
	patrol.clear()
	guard_of = null
	retreating = false
	cover_resume = null
	react_resume = null
	waypoints.clear()
	order = "idle"
	target = null
	path = PackedVector3Array()
	path_i = 0
	guard = position
	htimer = 3.0


func cmd_return(r) -> void:
	retreating = false
	cover_resume = null
	waypoints.clear()
	if kind != "harvester":
		cmd_move(r.position)
		return
	order = "harvest"
	refinery = r
	hstate = "to_ref"
	_set_path(r.dock_point())


func start_harvest(c) -> void:
	retreating = false
	cover_resume = null
	waypoints.clear()
	if kind != "harvester":
		if c != null:
			cmd_move(c.position)
		return
	order = "harvest"
	target = null
	crystal = c if c != null else _find_crystal(position, 1e9)
	if crystal == null:
		if cargo > 0.0:
			_go_return()
		else:
			order = "idle"
			htimer = 4.0
		return
	hstate = "to_field"
	_set_path(crystal.position)


# ---------------------------------------------------------------- behaviour

func _can_see(t) -> bool:
	if G.FAIR_UNITS:   # lab only: both teams lose a target the same way (own team's eyes, no fog-texture or omniscient AI)
		return G.side_sees(team, t.position, t.radius)
	if team != G.PLAYER:
		return true
	return t.seen if t.is_building else t.visible


## Reach against a target: standing above it gives HIGH_GROUND_RANGE more reach.
func reach_to(t) -> float:
	return reach * G.HIGH_GROUND_RANGE if G.level_at(position) > G.level_at(t.position) else reach


func in_reach(t) -> bool:
	var d: float = t.edge_dist(position)
	return d <= reach_to(t) and d >= min_reach


## Sight, extended on raised ground (any level above 0).
func sight_now() -> float:
	var s := sight * (G.SENSOR_DEPLOY_SIGHT if deployed else 1.0) * G.Daynight.sight_mult(kind) * G.Weather.sight_mult(kind)  # #81 night, weather
	return s * G.HIGH_GROUND_SIGHT if G.level_at(position) > 0 else s

## Change #13: a deployed sensor stands still and sees farther. Moving orders are refused while deployed.
func set_deployed(on: bool) -> void:
	deployed = on
	speed = 0.0 if on else float(stats["speed"])
	if on:
		order = "idle"
		path = PackedVector3Array()
		path_i = 0
		target = null


## Gold ring on the ground plus a star and name, so the player can find squad leaders at any zoom.
## How hurt a commander is, in words and colour (map name and COMMANDERS card).
static func lead_condition(frac: float) -> Array:
	if frac >= 0.9:
		return ["OK", Color(1.0, 0.82, 0.1)]
	if frac >= 0.5:
		return ["HURT", Color(1.0, 0.55, 0.1)]
	return ["BADLY HURT", Color(1.0, 0.2, 0.15)]


func _update_lead_mark() -> void:
	var lead: bool = team == G.PLAYER and squad != null and squad.leader == self
	if lead and _lead_mark == null:
		_lead_mark = Node3D.new()
		add_child(_lead_mark)
		var gold := Color(1.0, 0.82, 0.1)
		var m := StandardMaterial3D.new()
		m.albedo_color = gold
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.85
		torus.outer_radius = 1.15
		ring.mesh = torus
		ring.material_override = m
		ring.position.y = 0.1
		_lead_mark.add_child(ring)
		var tag := Label3D.new()
		tag.name = "Tag"
		tag.font_size = 40
		tag.fixed_size = true   # same size on screen however far the camera is
		tag.pixel_size = 0.0005   # Tim 2026-12-24: 0.0009 was far too big
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = true
		tag.outline_size = 14
		tag.outline_modulate = Color(0.05, 0.05, 0.08, 0.95)
		tag.modulate = gold
		tag.position.y = 4.2
		_lead_mark.add_child(tag)
		var full: Label3D = tag.duplicate()   # Tim 2026-12-24: green star = this officer has a full squad
		full.name = "Full"
		full.text = "\u2605"
		full.font_size = 64
		full.modulate = Color(0.25, 1.0, 0.35)
		_lead_mark.add_child(full)
		var job: Label3D = tag.duplicate()   # Tim 2026-12-27: his orders, right under the name
		job.name = "Job"
		job.font_size = 30
		job.outline_size = 12
		job.modulate = Color(0.95, 0.97, 1.0)
		_lead_mark.add_child(job)
	if _lead_mark != null:
		_lead_mark.visible = lead
		if lead:
			var who: String = squad.officer if squad.officer != "" else "Leader"
			var full: bool = G.Company.foot(squad.living()) >= G.Company.INFANTRY_CAP   # no more men can join
			var names: bool = preload("res://scripts/labels.gd").names_on   # Alt+N: the gold ring stays
			_lead_mark.get_node("Full").visible = full and names
			_lead_mark.get_node("Tag").visible = names
			_lead_mark.get_node("Job").visible = names
			_lead_mark.get_node("Job").text = preload("res://scripts/order_text.gd").of(squad)
			_lead_mark.get_node("Tag").text = ("" if full else "\u2605 ") + ("Acting for " + who if squad.away != null else who)
			var state := lead_condition(hp / max_hp)
			var tag3 = _lead_mark.get_node("Tag")
			if state[0] != "OK":
				tag3.text += "  %s %d%%" % [state[0], roundi(100.0 * hp / max_hp)]
			tag3.modulate = state[1]
			# stack names of leaders standing together so they stay readable
			if squad.name != "":
				_lead_mark.get_node("Tag").offset.y = NAME_STEP * _names_below()
				_lead_mark.get_node("Job").offset.y = _lead_mark.get_node("Tag").offset.y - 44.0   # just under it
				_lead_mark.get_node("Full").offset.y = _lead_mark.get_node("Tag").offset.y + 50.0   # just above the name


const NAME_STEP := 130.0   # a name with the star above it and the orders under it
const NAME_NEAR := 14.0    # m: leaders closer than this get their names stacked


## How many earlier officers of this side stand so close that their names would cover this one.
func _names_below() -> int:
	var n := 0
	for q in G.squads[team]:
		if q == squad:
			break
		if q.leader != null and is_instance_valid(q.leader) and q.leader.position.distance_to(position) < NAME_NEAR:
			n += 1
	return n


## Small "^" above units on raised ground, so the bonus is readable.
func _update_chevron() -> void:
	var on_high := G.level_at(position) > 0
	if on_high and _chevron == null:
		_chevron = Label3D.new()
		_chevron.text = "^"
		_chevron.font_size = 64
		_chevron.pixel_size = 0.012
		_chevron.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_chevron.no_depth_test = true
		_chevron.outline_size = 14   # #139: dark edge, readable on sand
		_chevron.outline_modulate = Color(0.05, 0.05, 0.08, 0.95)
		_chevron.modulate = Color(0.95, 0.85, 0.35)
		_chevron.position = Vector3(0.0, 3.2, 0.0)
		add_child(_chevron)
	if _chevron != null:
		_chevron.visible = on_high


## Job change #86 slice 2: a small green "+" beside sick troopers, so the player can see the outbreak.
func _update_sick_mark() -> void:
	var sick := sick_until > 0.0
	if sick and _sick_mark == null:
		_sick_mark = Label3D.new()
		_sick_mark.text = "+"
		_sick_mark.font_size = 64
		_sick_mark.pixel_size = 0.012
		_sick_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_sick_mark.no_depth_test = true
		_sick_mark.outline_size = 14   # #139: dark edge, readable on sand
		_sick_mark.outline_modulate = Color(0.05, 0.05, 0.08, 0.95)
		_sick_mark.modulate = Color(0.45, 1.0, 0.45)
		_sick_mark.position = Vector3(0.6, 2.4, 0.0)
		add_child(_sick_mark)
	if _sick_mark != null:
		_sick_mark.visible = sick


func sick_mark_visible() -> bool:
	return _sick_mark != null and _sick_mark.visible


func _think() -> void:
	hurt_t -= 0.25
	G.Rank.think(self)
	G.Morale.think_unit(self)
	if retreating and order != "move":
		retreating = false
	if kind == "scout" or kind == "airscout":
		_scout_think()
		return
	if kind == "bomber":
		_bomber_think()
		return
	if kind == "hunter":
		G.Hunters.think(self)
		return
	if kind == "spy":
		G.Spies.think(self)
	if kind == "medic":
		G.Medics.think(self)
	if _should_retreat():
		_retreat()
		return
	if _auto_repair():
		return
	cover_t -= 0.25
	if cover_t <= 0.0 and hurt_t > 0.0 and weapon != "" and alive and not retreating \
			and (order == "idle" or order == "amove"):
		_take_cover()
	G.RangedReact.think(self)
	if weapon != "" and order == "idle" and hp < max_hp and hurt_t <= 0.0:
		var hb = _home_base()
		if hb != null and position.distance_to(hb.position) <= 9.0:
			hp = minf(max_hp, hp + max_hp * REPAIR_RATE * 0.25)
	# Change #46 lure leash: a lure keeps being chased for G.LURE_LEASH seconds after it drops out of sight.
	var lost: bool = target != null and (not is_instance_valid(target) or not target.alive or not _can_see(target))
	if target != null and is_instance_valid(target) and target.alive and target.kind == "lure":
		lure_unseen = lure_unseen + 0.25 if lost else 0.0
		lost = lost and lure_unseen >= G.LURE_LEASH
	if not lost and order != "attack" and target != null and G.bridge_spared(team, target):
		lost = true   # whoever crossed it is gone: only an order shoots down an empty bridge
	if lost:
		target = null
		lure_unseen = 0.0
		if order == "attack":
			order = "idle"
			guard = position
	# Change #46 lure: an AI fighter that can see a lure switches to it, even while it has another target.
	if weapon != "" and team != G.PLAYER and (order == "idle" or order == "amove") \
			and (target == null or target.kind != "lure"):
		var lu = G.lure_in_sight(self)
		if lu != null:
			target = lu
	if weapon != "" and target == null and (order == "idle" or order == "amove"):
		# Change #13 shared vision: player units also pick up enemies that any friendly eye sees, out to SHARED_REACH.
		var reach := sight_now()
		if team == G.PLAYER or G.FAIR_UNITS:   # FAIR_UNITS (lab): shared reach is team-neutral
			reach = maxf(reach, G.SHARED_REACH)
		if min_reach > 0.0:
			# Artillery picks anything its team can see out to full range (player: fog; AI: a friendly unit's eyes).
			reach = G.UNITS[kind]["range"]
			target = G.find_enemy(team, position, reach, team == G.PLAYER or G.FAIR_UNITS)
			if target != null and team != G.PLAYER and not G.team_sees(team, target.position):
				target = null
		else:
			target = G.find_enemy(team, position, reach, team == G.PLAYER or G.FAIR_UNITS)
	_return_to_post()
	_guard_think()
	if not plan.is_empty():
		G.OrdersList.tick(self)   # Job change #187   # Job change #83: last, so a fight picked above wins over the follow


## Job change #185: an idle fighter that drifted from its post (it chased something that has since died or
## gone out of sight) walks back. A move order ends in a post; only a player order, a retreat or a guard moves it.
func _return_to_post() -> void:
	if weapon == "" or order != "idle" or target != null or retreating or hurt_t > 0.0 or guard_of != null \
			or kind == "harvester" or deployed or hp < max_hp * RETREAT_HP:
		return
	if position.distance_to(guard) <= POST_SLACK:
		post_away_t = 0.0
		return
	post_away_t += 0.25   # wait a moment: the unit that made it step aside may still be passing
	if post_away_t >= POST_WAIT:
		post_away_t = 0.0
		_go_back()


## Walks back to the post. The post itself does not move when the walk ends (no drift in steps).
func _go_back() -> void:
	_begin(guard, false)
	returning = true


## Change #20 auto-scout. Never fights. Hurt: goes home and heals. Enemy near: runs away (out of sight,
## remembers the spot and avoids it for a while). Otherwise: walks to the longest-unseen part of the map.
## Any player order pauses this for a few seconds (orders win).
## Nearest enemy UNIT with a weapon within r (edge distance). Used by air scouts, which ignore unarmed units.
func _nearest_armed_foe(r: float):
	var best = null
	var bd := INF
	for u in G.units_near(position, r + 2.0):
		if u.team == team or not u.alive or u.get("weapon") in [null, ""]:
			continue
		var d: float = u.edge_dist(position)
		if d <= r and d < bd:
			bd = d
			best = u
	return best


func _scout_think() -> void:
	scout_wait -= 0.25
	scout_msg_t -= 0.25
	if not auto_told and team == G.PLAYER and G.hud != null and G.time > 0.5:
		auto_told = true
		G.hud.message("Scout heading out", Color(0.6, 0.9, 1.0))
	hurt_t -= 0.25
	if retreating and order != "move":
		retreating = false
	var hb = _home_base()
	if hp < max_hp * 0.8:
		if hb != null and position.distance_to(hb.position) > 9.0:
			if not retreating:
				_retreat()
		elif order == "idle" and hurt_t <= 0.0:
			hp = minf(max_hp, hp + max_hp * REPAIR_RATE * 0.25 * 3.0)
		return
	_scout_report()
	if scout_wait > 0.0:
		return
	# An air scout fears only ARMED units. find_enemy returns the nearest unit only, so an unarmed harvester
	# standing closer used to hide an armed trooper behind it (airscout test, seed 1): search for armed foes instead.
	var foe = _nearest_armed_foe(SCOUT_FEAR) if flying else G.find_enemy(team, position, SCOUT_FEAR, false)
	if foe != null:
		scout_threats.append({"p": foe.position, "t": G.time})
		if scout_threats.size() > 8:
			scout_threats.pop_front()
		var away: Vector3 = position - foe.position
		away.y = 0.0
		if away.length() < 0.1:
			away = Vector3(1.0, 0.0, 0.0)
		var goal: Vector3 = position + away.normalized() * 30.0
		goal.x = clampf(goal.x, 4.0, G.MAP - 4.0)
		goal.z = clampf(goal.z, 4.0, G.MAP - 4.0)
		scout_fled += 1
		_begin(goal, false)
		return
	if order == "idle":
		_begin(_scout_pick(), false)


## Change #42 suicide bomber. Hunts the nearest enemy (sight-limited for the player) and detonates when
## within BOMB_TRIGGER of it. A player walk order clears `target`, so the bomber then just walks.
## Note: _begin() clears `target`, so the target is set AFTER calling it.
func _bomber_think() -> void:
	if G.Weather.bombers_grounded():   # #81 weather: rain and storm keep bombers on the ground
		return
	if is_instance_valid(target) and target.alive:
		if target.edge_dist(position) <= G.BOMB_TRIGGER:
			die()
			return
		if order == "idle":
			var foe = target
			_begin(foe.position, false)
			target = foe
		return
	if order == "attack":
		order = "idle"   # its ordered target is gone: go back to hunting
	if order == "idle" or order == "amove":
		var foe = G.find_enemy(team, position, 30.0, team == G.PLAYER or G.FAIR_UNITS)
		if foe != null:
			_begin(foe.position, false)
			target = foe


## Blast on death (so every kill of a bomber is a detonation). Hits every unit and building near it,
## friend or foe, with the same falloff as the mortar splash; buildings take extra damage.
func _bomb_blast() -> void:
	var r: float = G.BOMB_SPLASH
	var dmg_: float = float(stats["dmg"])
	for u in G.units.duplicate():
		if is_instance_valid(u) and u.alive and u != self:
			var d: float = u.edge_dist(position)
			if d <= r:
				u.take_damage(dmg_ * lerpf(1.0, 0.4, d / r), "mortar", self)
	for b in G.buildings.duplicate():
		if is_instance_valid(b) and b.alive and b.edge_dist(position) <= r:
			b.take_damage(dmg_ * 2.0, "mortar", self)
	G.fx.explosion(position, 1.0, false)
	G.sfx.play("boom", position, -4.0)


const SCOUT_FEAR := 20.0
const SCOUT_MEMORY := 40.0

## Picks the coarse map cell that was seen longest ago (never = oldest), minus a distance cost, skipping danger spots.
func _scout_pick() -> Vector3:
	var best := position
	var best_s := -INF
	for cz in G.XC:
		for cx in G.XC:
			var c := Vector3((cx + 0.5) * G.XCELL, 0.0, (cz + 0.5) * G.XCELL)
			if not _walkable(c):
				continue
			# Change #47b part 2: an air scout cannot see under canopy, so do not send it to explore there.
			if kind == "airscout" and G.in_canopy(c):
				continue
			var bad := false
			for th in scout_threats:
				if G.time - float(th["t"]) < SCOUT_MEMORY and c.distance_to(th["p"]) < SCOUT_FEAR + 12.0:
					bad = true
			if bad:
				continue
			var seen_t: float = G.explored[cz * G.XC + cx] if G.explored.size() == G.XC * G.XC else -1.0
			var age: float = 600.0 if seen_t < 0.0 else G.time - seen_t
			var s: float = minf(age, 600.0) - c.distance_to(position) * 0.4 + G.grng.randf() * 8.0
			if s > best_s:
				best_s = s
				best = c
	return best


## Short messages for the player's scouts: enemy buildings (once each) and enemy groups (rate limited).
func _scout_report() -> void:
	if team != G.PLAYER or G.hud == null:
		return
	for b in G.buildings:
		if b.team != team and b.alive and not scout_told.has(b.get_instance_id()) \
				and b.edge_dist(position) <= sight_now():
			scout_told[b.get_instance_id()] = true
			G.hud.message("Scout: enemy %s spotted in the %s" % [b.stats["name"], _compass(b.position)], Color(0.6, 0.9, 1.0))
			G.hud.ping_minimap(b.position)
			return
	if scout_msg_t > 0.0:
		return
	var n := 0
	var at := Vector3.ZERO
	for u in G.units_near(position, sight_now()):
		if u.team != team and u.alive and u.weapon != "":
			n += 1
			at = u.position
	if n >= 2:
		scout_msg_t = 25.0
		G.hud.message("Scout: %d enemy units in the %s" % [n, _compass(at)], Color(0.6, 0.9, 1.0))
		G.hud.ping_minimap(at)


func _compass(p: Vector3) -> String:
	var ns := "north" if p.z < G.MAP * 0.38 else ("south" if p.z > G.MAP * 0.62 else "")
	var ew := "west" if p.x < G.MAP * 0.38 else ("east" if p.x > G.MAP * 0.62 else "")
	if ns == "" and ew == "":
		return "centre"
	return ns + ("-" if ns != "" and ew != "" else "") + ew


func _do_idle(delta: float) -> void:
	if kind == "harvester":
		htimer -= delta
		if htimer <= 0.0:
			start_harvest(null)
		return
	if target == null:
		return
	if in_reach(target):
		_fire_at(delta)
	elif _holds_high(target):
		target = null
	elif position.distance_to(guard) < G.Discipline.leash_of(self):
		_chase(delta)
	else:
		target = null
		_go_back()


## Tim 2026-12-24: a unit on high ground does not walk down after an enemy. It shoots what it can reach from up there;
## only an order moves it off.
func _holds_high(t) -> bool:
	return G.level_at(position) > G.level_at(t.position)


func _do_move(delta: float) -> void:
	if _follow(delta):
		_next_waypoint()


func _do_attack(delta: float) -> void:
	if target == null:
		order = "idle"
		guard = position
		return
	if in_reach(target):
		_fire_at(delta)
	else:
		_chase(delta)


func _do_amove(delta: float) -> void:
	if target != null:
		if in_reach(target):
			_fire_at(delta)
			return
		if target.edge_dist(position) <= sight_now() + 6.0:
			_chase(delta)
			return
		target = null
	if chasing:
		chasing = false
		_set_path(goal)
	if _follow(delta):
		_next_waypoint()


func _chase(delta: float) -> void:
	chasing = true
	if min_reach > 0.0 and target.edge_dist(position) < min_reach:
		# Too close for artillery: back away until the target is inside the firing band again.
		var away: Vector3 = position - target.position
		away.y = 0.0
		if away.length() < 0.1:
			away = Vector3(1.0, 0.0, 0.0)
		repath_t -= delta
		if repath_t <= 0.0:
			repath_t = 0.7
			_set_path(position + away.normalized() * (min_reach + 4.0))
		_follow(delta)
		return
	repath_t -= delta
	if repath_t <= 0.0 or path_i >= path.size():
		repath_t = 0.7
		_set_path(target.position)
	_follow(delta)


func _fire_at(delta: float) -> void:
	if G.Truce.active:
		target = null   # truce: hold fire
		return
	path = PackedVector3Array()
	path_i = 0
	var to: Vector3 = target.position - position
	var want := atan2(to.x, to.z)
	var aimed := false
	if turret != null:
		turret.rotation.y = lerp_angle(turret.rotation.y, want - rotation.y, minf(1.0, 7.0 * delta))
		aimed = absf(wrapf(want - rotation.y - turret.rotation.y, -PI, PI)) < 0.2
	else:
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, turn_rate * delta))
		aimed = absf(wrapf(want - rotation.y, -PI, PI)) < 0.3
	if aimed and cooldown <= 0.0 and aim_t <= 0.0:
		cooldown = rof * G.grng.randf_range(0.9, 1.1) * G.Rank.reload_mult(self) * G.Morale.reload_mult(self) * G.Supply.reload_mult(self)
		G.Supply.fired(self, rof)
		G.fx.fire(weapon, shot_origin(target.position), target, dmg * G.Illness.dmg_mult(self) * G.Rank.dmg_mult(self), self)


func _on_damaged(attacker) -> void:
	hurt_t = 3.0
	threat = attacker
	if not G.Truce.active and weapon != "" and target == null and (order == "idle" or order == "amove") and attacker.alive:
		target = attacker
	_maybe_react(attacker)


## Reactive move (job change #71). A combat unit on a plain move that is shot at by an enemy its team can
## see stops, fights that attacker, and resumes the move once the attacker is gone. Harvesters, medics,
## scouts and the like keep moving as before. Works the same for both teams (team-neutral rule).
func _maybe_react(attacker) -> void:
	if (order != "move" and order != "react") or retreating or not G.Features.on("reactive_move"):
		return
	if G.Truce.active or weapon == "" or kind in REACT_KINDS_OFF or hold_ground or deployed:
		return
	if hp < max_hp * RETREAT_HP:   # hurt: the survival rules (retreat, cover) decide instead
		return
	if attacker == null or not is_instance_valid(attacker) or not attacker.alive or attacker.team == team:
		return
	if not G.team_sees(team, attacker.position):   # an unseen shooter (mortar, far sniper) does not stop us
		return
	if order == "move":
		react_resume = {"goal": goal, "wp": waypoints.duplicate()}
		react_anchor = position
		order = "react"
		path = PackedVector3Array()
		path_i = 0
	target = attacker
	react_t = REACT_CALM


## Fight state of a reactive move: shoot or chase the attacker while it is visible and near the fight spot,
## otherwise wait REACT_CALM seconds and resume the interrupted move.
func _do_react(delta: float) -> void:
	if react_resume == null or G.Truce.active or hp < max_hp * RETREAT_HP:
		_end_react(false)   # hurt or truce: drop the move, the normal survival rules take over
		return
	var seen: bool = target != null and is_instance_valid(target) and target.alive and _can_see(target) \
		and target.position.distance_to(react_anchor) <= REACT_LEASH
	if seen:
		react_t = REACT_CALM
		if in_reach(target):
			_fire_at(delta)
		elif not _holds_high(target):
			_chase(delta)
		return
	target = null
	react_t -= delta
	if react_t <= 0.0:
		_end_react(true)


## Leaves the fight state. resume = true puts the interrupted move and its waypoint queue back.
func _end_react(resume: bool) -> void:
	var r = react_resume
	react_resume = null
	target = null
	chasing = false
	if resume and r != null:
		waypoints = r["wp"]
		_begin(r["goal"], false)
	else:
		waypoints.clear()
		order = "idle"
		guard = position


## Hurt, not told what to do, and not on hold ground: go back to repair (see _retreat).
func _should_retreat() -> bool:
	return alive and weapon != "" and not hold_ground and not retreating and hurt_t > 0.0 \
		and hp < max_hp * G.Morale.retreat_hp(self, RETREAT_HP) and (order == "idle" or order == "amove")


## Nearest own War Factory, else Command Center, else null. Retreat and repair both use it.
func _home_base():
	var b = G.nearest_building(team, "factory", position)
	if b == null:
		b = G.nearest_building(team, "hq", position)
	return b


## Walks to the nearest own War Factory (else Command Center, else any building) and stops just outside it.
func _retreat() -> void:
	var base = _home_base()
	if base == null:
		return
	var away: Vector3 = position - base.position
	away.y = 0.0
	if away.length() < 0.1:
		return
	target = null
	retreating = true
	_begin(base.position + away.normalized() * 6.0, false)


## Job change #77 auto-repair: an idle unit below AUTO_FIX_HP that is not under fire walks to the nearest
## War Factory (its repair point) and, once healed, goes back to where it stood. Any order or a hit cancels it.
const AUTO_FIX_HP := 0.7
const AUTO_FIX_TIME := 120.0   # give up after this long (the walk may be blocked)
var auto_fixing := false
var auto_fix_home := Vector3.ZERO
var auto_fix_t := 0.0


func _auto_repair() -> bool:
	if not alive or weapon == "" or not G.Features.on("autorepair"):
		return false
	if auto_fixing:
		auto_fix_t -= 0.25
		# A player order (not a retreat leg), a hit, or the time limit ends the run; normal rules take over.
		if hurt_t > 0.0 or auto_fix_t <= 0.0 or (order != "idle" and not retreating):
			auto_fixing = false
			return false
		if retreating or hp < max_hp * 0.98:
			return true   # walking there, or parked at the base where the factory and self-heal work
		auto_fixing = false
		if auto_fix_home.distance_to(position) > 2.0:
			cmd_move(auto_fix_home)
		return true
	if hold_ground or order != "idle" or retreating or hurt_t > 0.0 or hp >= max_hp * AUTO_FIX_HP \
			or G.Discipline.is_posted(self):   # #188: a posted unit keeps its post; only the retreat rule moves it
		return false
	var hb = _home_base()
	if hb == null or position.distance_to(hb.position) <= 9.0:
		return false
	auto_fixing = true
	auto_fix_home = position
	auto_fix_t = AUTO_FIX_TIME
	_retreat()
	if not retreating:
		auto_fixing = false
		return false
	return true


## Change #11 cover. A hurt unit with nothing between it and its attacker steps to the far side of the
## nearest friendly unit that can shield it. Heavier units (bigger radius) are preferred as shields.
## Ranged units therefore end up behind tanks. Cheap: runs at most every 0.25 s, only while hurt.
func _take_cover() -> void:
	if threat == null or not is_instance_valid(threat) or not threat.alive:
		return
	var from: Vector3 = threat.position
	for s in G.units:
		if s != self and s != threat and is_instance_valid(s) and s.alive and s.team == team and _shields_line(from, s):
			return  # already covered
	for b in G.buildings:
		if is_instance_valid(b) and b.alive and b.team == team and _shields_line(from, b, 3.0):
			return
	var best = null
	for s in G.units:
		if s == self or s == threat or not is_instance_valid(s) or not s.alive or s.team != team:
			continue
		if s.position.distance_to(position) > COVER_RANGE or s.position.distance_to(from) >= position.distance_to(from):
			continue
		if best == null or s.radius > best.radius + 0.01:
			best = s
	if best == null:
		return
	var away: Vector3 = best.position - from
	away.y = 0.0
	if away.length() < 0.1:
		return
	var cp: Vector3 = best.position + away.normalized() * (best.radius + radius + 0.8)
	cover_moves += 1
	cover_t = COVER_COOLDOWN
	if order == "amove":
		cover_resume = goal
	_begin(cp, false)


## True if the shield s (a unit, or a building with its own radius) sits on the line from `from` to this unit.
func _shields_line(from: Vector3, s, min_r := 0.0) -> bool:
	var r: Vector2 = _seg_dist(from, position, s.position)
	return r.x < maxf(s.radius, min_r) + 0.5 and r.y > 0.02 and r.y < 0.98


## Returns Vector2(distance in the ground plane from p to segment a-b, position of the closest point 0..1).
func _seg_dist(a: Vector3, b: Vector3, p: Vector3) -> Vector2:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ap := Vector2(p.x - a.x, p.z - a.z)
	var l2 := ab.length_squared()
	var t := 0.0 if l2 < 0.0001 else clampf(ap.dot(ab) / l2, 0.0, 1.0)
	return Vector2(ap.distance_to(ab * t), t)


## Job change #90 slice 1: the unit gives up. It drops its weapon (armed-foe searches skip units with no
## weapon), leaves its squad and stops. Slice 2: G.take_prisoners() moves the ones that fit into holding.
func surrender() -> void:
	surrendered = true
	weapon = ""
	cmd_stop()


func _on_die() -> void:
	G.units.erase(self)
	if kind == "bomber":
		_bomb_blast()
	if visible:
		G.fx.explosion(center(), 0.5 if armor == "infantry" else 1.3, armor != "infantry")
	if armor == "vehicle":
		# Leaves a hull worth part of its price (plus any spilled cargo) for salvage.
		WreckScript.make(body, float(stats["cost"]) * G.SALVAGE + cargo * 0.5, position)


# ---------------------------------------------------------------- movement

func _set_path(p: Vector3) -> void:
	if flying:
		path = PackedVector3Array([Vector3(clampf(p.x, 0.5, G.MAP - 0.5), 0.0, clampf(p.z, 0.5, G.MAP - 0.5))])
		back_t = 0.0
		blocked_t = 0.0
		path_i = 0
		stuck_t = 0.0
		last_pos = position
		return
	path = G.find_path(position, p, minf(radius, 1.2))
	ferry_goal = null
	if not G.ferries.is_empty() and not G.has_route(position, p):
		# No land route: a ferry across the river may take us (change #48 step 4).
		for f in G.ferries:
			var i: int = f.dock_for(position, p)
			if i >= 0:
				ferry_goal = {"p": p, "f": f, "dock": i}
				path = G.find_path(position, f.docks[i], minf(radius, 1.2))
				break
	back_t = 0.0
	blocked_t = 0.0
	path_i = 0
	stuck_t = 0.0
	last_pos = position
	last_rot = rotation.y


func _follow(delta: float) -> bool:
	if path_i >= path.size():
		return true
	var wp := path[path_i]
	var to := wp - position
	to.y = 0.0
	var d := to.length()
	var is_last := path_i == path.size() - 1
	if d < (0.4 if is_last else 1.3):
		path_i += 1
		return path_i >= path.size()
	var dir := to / d
	var want := atan2(dir.x, dir.z)
	var step := speed * delta * G.RoadBuild.speed_mult(position, armor != "infantry") * G.Illness.speed_mult(self) * G.Morale.speed_mult(self)
	if armor == "infantry" or d < 2.5:
		# People (and any unit doing its final small adjustment) walk straight at the point.
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, turn_rate * delta))
		_try_move(dir * minf(step, d))
	elif back_t > 0.0:
		# Blocked: reverse a little while swinging the nose toward the way out.
		back_t -= delta
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, turn_rate * 0.6 * delta))
		_try_move(-_forward() * step * 0.5)
		if back_t <= 0.0:
			_set_path(path[path.size() - 1])
		return false
	else:
		# Vehicles drive where they point: turn first, then go.
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, turn_rate * delta))
		var f := cos(wrapf(want - rotation.y, -PI, PI)) * _room_ahead()
		if side_t > 0.0:
			# Jam breaker: slide sideways for a moment, then _follow re-paths from the new spot.
			side_t -= delta
			_try_move(side_dir * step * 0.8)
			if side_t <= 0.0:
				_set_path(path[path.size() - 1])
			return false
		if f > 0.35:
			wait_t = maxf(0.0, wait_t - delta)
			if _try_move(_forward() * minf(step * f, d), false):
				blocked_t = 0.0
			else:
				blocked_t += delta
				if blocked_t > 0.3:
					blocked_t = 0.0
					back_t = 0.7
		else:
			moving = true   # turning in place
			if _room_ahead() < 0.35:
				# Head-on with another vehicle that is not going to move: both wait forever
				# unless one side steps aside (the harvester stalls seen in the player base).
				wait_t += delta
				if wait_t > 3.0:
					wait_t = 0.0
					var fw := _forward()
					side_dir = Vector3(fw.z, 0.0, -fw.x) * (1.0 if G.grng.randf() < 0.5 else -1.0)
					if not _walkable(position + side_dir * 2.0):
						side_dir = -side_dir
					side_t = 1.0
	# Job #166: a crowd of vehicles can shuffle near their slots for ages without ever being "stuck";
	# once close to the final point, a few seconds are enough to call it arrived.
	var fin_d := position.distance_to(path[path.size() - 1]) if not is_last else d
	if fin_d < 3.0 + radius * 4.0:
		near_t += delta
		if near_t > NEAR_GIVE_UP:
			path_i = path.size()
			return true
	stuck_t += delta
	if stuck_t > 1.0:
		# Turning in place (vehicles) is not stuck: only a unit that neither moved nor turned counts.
		var turned := absf(angle_difference(rotation.y, last_rot)) > 0.25
		if position.distance_to(last_pos) < 0.5 and not turned:
			stuck_n += 1
			var fin := path[path.size() - 1]
			var dfin := position.distance_to(fin)
			# Job #166: "close enough" only when the spot is really taken (a crowd at the waypoint) or after
			# several failed re-paths; before, a tank that waited 1 s within ~8 m of its slot gave up.
			if dfin < 1.5 + radius * 2.0 or (dfin < 3.0 + radius * 4.0 and (_spot_taken(fin) or stuck_n >= STUCK_GIVE_UP)):
				path_i = path.size()
				return true
			_set_path(fin)
		else:
			stuck_n = 0
		stuck_t = 0.0
		last_pos = position
		last_rot = rotation.y
	return false


# Scratch lists for G.units_near_into, one per call site so they can never overlap (shared by all units: the sim is single-threaded).
static var _nb_spot: Array[Unit] = []
static var _nb_room: Array[Unit] = []
static var _nb_sep: Array[Unit] = []
const NEAR_GIVE_UP := 6.0  # seconds near the final point before a crowded unit stops
const STUCK_GIVE_UP := 6   # blocked seconds in a row before a unit near its goal calls it arrived


## True when another ground unit already stands on (or right next to) the point.
func _spot_taken(p: Vector3) -> bool:
	G.units_near_into(p, radius + 3.0, _nb_spot)
	for o in _nb_spot:
		if o != self and not o.flying and o.position.distance_to(p) < radius + o.radius + 0.6:
			return true
	return false


## 1.0 when the road ahead is clear, down to 0.0 when another vehicle is right in front
## (we wait behind it rather than shoving through).
func _room_ahead() -> float:
	var fw := _forward()
	var room := 1.0
	var pos := position
	var rad := radius
	G.units_near_into(pos, rad + 4.0, _nb_room)
	for o in _nb_room:
		if o == self or o.armor == "infantry":
			continue
		var off: Vector3 = o.position - pos
		off.y = 0.0
		var ahead := off.dot(fw)
		var sum_r: float = rad + o.radius
		if ahead <= 0.0 or absf(off.cross(fw).y) > sum_r:
			continue
		var gap: float = ahead - rad - o.radius
		room = minf(room, clampf(gap / 2.0, 0.0, 1.0))
		if gap < 1.0 and o.team == team and o.order == "idle":
			# A parked friend is in the way: ask it to pull over to one side.
			var side := Vector3(fw.z, 0.0, -fw.x)
			if off.dot(side) < 0.0:
				side = -side
			var keep_post: Vector3 = o.guard
			o.cmd_move(o.position + side * (radius + o.radius + 1.5) + fw * 1.0)
			o.posting = false   # #185: a step aside is not a new post; it walks back later (after POST_WAIT)
			o.guard = keep_post
	if room < 0.4:
		blocked_t += get_physics_process_delta_time() * 0.25
	return room


func _forward() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y))


## The center and (for bigger units) points around the hull must be on open ground.
func _walkable(p: Vector3) -> bool:
	var lim: float = G.MAP - 0.5
	if flying:
		return p.x > 0.5 and p.z > 0.5 and p.x < lim and p.z < lim
	if p.x < 0.5 or p.z < 0.5 or p.x > lim or p.z > lim:
		return false
	var n: int = G.N
	var sm: PackedByteArray = G.solid_map
	var cx := clampi(floori(p.x / G.CELL), 0, n - 1)
	var cz := clampi(floori(p.z / G.CELL), 0, n - 1)
	if sm[cz * n + cx] != 0:
		return false
	var r := radius * 0.5
	if r < 0.4:
		return true
	# Four probe points around the hull (same order as before: +x, -x, +z, -z).
	if sm[cz * n + clampi(floori((p.x + r) / G.CELL), 0, n - 1)] != 0:
		return false
	if sm[cz * n + clampi(floori((p.x - r) / G.CELL), 0, n - 1)] != 0:
		return false
	if sm[clampi(floori((p.z + r) / G.CELL), 0, n - 1) * n + cx] != 0:
		return false
	if sm[clampi(floori((p.z - r) / G.CELL), 0, n - 1) * n + cx] != 0:
		return false
	return true


## Moves by v if possible. With slide, a blocked move slides along the wall; without it,
## only a near-parallel graze slides, so vehicles stop and back up instead of scraping.
func _try_move(v: Vector3, slide: bool = true) -> bool:
	var stuck_inside: bool = not G.is_open(G.cell_of(position))
	# Already brushing a wall (e.g. parked tight at a dock): any step onto open ground is allowed so it can get free.
	var wedged: bool = not stuck_inside and not _walkable(position) and G.is_open(G.cell_of(position + v))
	var mv := Vector3.ZERO
	if stuck_inside or wedged or _walkable(position + v):
		mv = v
	else:
		var vx := Vector3(v.x, 0.0, 0.0)
		var vz := Vector3(0.0, 0.0, v.z)
		var lim := 0.0 if slide else v.length() * 0.75
		if absf(v.x) >= absf(v.z):
			if absf(v.x) > lim and _walkable(position + vx):
				mv = vx
			elif absf(v.z) > lim and _walkable(position + vz):
				mv = vz
		else:
			if absf(v.z) > lim and _walkable(position + vz):
				mv = vz
			elif absf(v.x) > lim and _walkable(position + vx):
				mv = vx
		if mv == Vector3.ZERO:
			return false
	position += mv
	position.x = clampf(position.x, 0.5, G.MAP - 0.5)
	position.z = clampf(position.z, 0.5, G.MAP - 0.5)
	moving = true
	return true


func _separate(delta: float) -> void:
	if flying:
		return
	var push := Vector3.ZERO
	var pos := position   # locals: member reads are slower in this per-unit hot loop
	var rad := radius
	G.units_near_into(pos, rad + 2.0, _nb_sep)
	for o in _nb_sep:
		if o == self or o.flying:
			continue
		var off: Vector3 = pos - o.position
		off.y = 0.0
		var min_d: float = rad + o.radius
		var dd := off.length_squared()
		if dd >= min_d * min_d:
			continue
		var dist := sqrt(dd)
		if dist < 0.01:
			off = Vector3(G.grng.randf() - 0.5, 0.0, G.grng.randf() - 0.5)
			dist = maxf(off.length(), 0.01)
		push += off / dist * (min_d - dist)
	if push != Vector3.ZERO:
		var lim := maxf(2.0, speed) if armor == "infantry" else 1.2
		_try_move(push.limit_length(lim * delta))


func _effects(delta: float) -> void:
	anim_t += delta
	_update_chevron()
	_update_lead_mark()
	_update_sick_mark()
	if armor == "infantry":
		body.position.y = (5.0 + sin(anim_t * 3.0) * 0.4) if flying else (absf(sin(anim_t * 9.0)) * 0.12 if moving else 0.0)
	if turret != null and target == null:
		turret.rotation.y = lerp_angle(turret.rotation.y, 0.0, minf(1.0, 3.0 * delta))
	if cargo_vis != null:
		cargo_vis.visible = cargo > 1.0
		cargo_vis.scale = Vector3(1.0, clampf(cargo / CAP, 0.1, 1.0), 1.0)
	if moving and armor != "infantry" and visible:
		# Job visual: light dust puff under moving vehicles, rate-limited (no per-frame nodes).
		dust_t -= delta
		if dust_t <= 0.0:
			dust_t = 0.35
			G.fx.puff(Vector3(position.x, 0.3, position.z), 0.35, Color(0.52, 0.46, 0.36, 0.3), 0.8)
	if hp < max_hp * 0.35 and armor != "infantry" and visible:
		smoke_t -= delta
		if smoke_t <= 0.0:
			smoke_t = 0.25
			G.fx.puff(position + Vector3(0, 1.8, 0), 0.4, Color(0.15, 0.15, 0.15, 0.6), 1.2)
	moving = false


# ---------------------------------------------------------------- harvesting

## Nearest crystal field (or scrap pile, if scrap_cap > 0 and within that many metres). Scrap counts a
## little closer than it is, but a field right next to you still wins (crystals stay the priority).
func _find_crystal(p: Vector3, maxd: float, scrap_cap := 40.0):
	var best = null
	var bd := maxd * maxd
	var route: bool = kind == "harvester" and G.Features.on("harvester_routing")
	var others: Array = G.HarvesterRouting.team_harvesters(team) if route else []
	var bs := INF
	if not G.Features.on("harvester_scrap"):
		scrap_cap = 0.0
	for c in G.crystals:
		if c.amount < 30.0:
			continue
		var d := p.distance_squared_to(c.position)
		if c.is_wreck:
			if scrap_cap <= 0.0 or d > scrap_cap * scrap_cap:
				continue
			d *= 0.8
		if route:
			if d > maxd * maxd:
				continue
			var s: float = G.HarvesterRouting.field_score(self, c, sqrt(d), others)
			if s < bs:
				bs = s
				best = c
		elif d < bd:
			bd = d
			best = c
	return best


func _crystal_ok() -> bool:
	return crystal != null and is_instance_valid(crystal) and crystal.amount >= 5.0


func _next_crystal() -> void:
	var c = _find_crystal(position, 24.0)
	if c == null:
		if cargo > 50.0:
			_go_return()
			return
		c = _find_crystal(position, 1e9, 0.0)   # any crystal field first
		if c == null:
			c = _find_crystal(position, 1e9, SCRAP_IDLE_RANGE)   # nothing to mine: go and scavenge
	if c == null:
		if cargo > 0.0:
			_go_return()
		else:
			order = "idle"
			htimer = 4.0
		return
	crystal = c
	hstate = "to_field"
	_set_path(c.position)


func _go_return() -> void:
	if kind == "harvester" and G.Features.on("harvester_routing"):
		refinery = G.HarvesterRouting.pick_refinery(self, G.HarvesterRouting.team_harvesters(team))
	else:
		refinery = G.nearest_building(team, "refinery", position)
	if refinery == null:
		order = "idle"
		htimer = 4.0
		return
	order = "harvest"
	hstate = "to_ref"
	_set_path(refinery.dock_point())


func _do_harvest(delta: float) -> void:
	# Stall watchdog (job change #2): if a harvester heading to the refinery or a crystal
	# gets no closer for 6 s, re-route it once and log the case.
	stall_log_cd -= delta
	if hstate != hwatch_state:
		hwatch_state = hstate
		hwatch_d = 1e9
		hwatch_t = 0.0
	if hstate == "to_ref" or hstate == "to_field":
		var tgt := position
		if hstate == "to_ref" and refinery != null and is_instance_valid(refinery):
			tgt = refinery.dock_point()
		elif hstate == "to_field" and crystal != null and is_instance_valid(crystal):
			tgt = crystal.position
		var dist := position.distance_to(tgt)
		# progress = getting closer, or reaching the next waypoint (detours around walls are not a stall)
		var progressed := dist < hwatch_d - 1.0 or path_i != hwatch_pi
		hwatch_pi = path_i
		if progressed:
			hwatch_d = dist
			hwatch_t = 0.0
		else:
			hwatch_t += delta
			if hwatch_t > 6.0:
				hwatch_t = 0.0
				hwatch_d = 1e9
				var dock_open := G.is_open(G.cell_of(tgt))
				if stall_log_cd <= 0.0:
					stall_log_cd = 10.0
					print("[harvest-stall] team %d %s at (%.0f,%.0f) dock_open=%s, re-routing" % [team, hstate, position.x, position.z, str(dock_open)])
				if hstate == "to_ref":
					_go_return()
				else:
					_next_crystal()
				# Re-pathing alone picks the same route into the same jam (the loop seen in change10_play.log).
				# Back out for a moment first; _follow re-paths from the new spot when back_t runs out.
				back_t = 1.5
				return
	match hstate:
		"to_field":
			if not _crystal_ok():
				_next_crystal()
				return
			if position.distance_to(crystal.position) < 2.4 or _follow(delta):
				hstate = "mining"
				htimer = 0.5
		"mining":
			if not _crystal_ok():
				_next_crystal()
				return
			var to: Vector3 = crystal.position - position
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), minf(1.0, 3.0 * delta))
			htimer -= delta
			if htimer <= 0.0:
				htimer = 0.3
				var take: float = minf(20.0, crystal.amount)
				if crystal.is_wreck:
					salvaged += take
				crystal.take(take)
				cargo += take
				if visible:
					G.fx.sparkle(crystal.position)
				if cargo >= CAP:
					_go_return()
		"to_ref":
			if refinery == null or not is_instance_valid(refinery) or not refinery.alive:
				_go_return()
				return
			if position.distance_to(refinery.dock_point()) < 2.0 or _follow(delta):
				hstate = "unload"
				htimer = 0.5
		"unload":
			htimer -= delta
			if htimer <= 0.0:
				htimer = 0.15
				var amt := minf(40.0, cargo)
				cargo -= amt
				G.money[team] += G.Fatigue.income(team, amt)
				G.earned[team] += int(amt)
				unload_sum += amt
				if cargo <= 0.5:
					cargo = 0.0
					if team == G.PLAYER and visible and G.fx != null:
						G.fx.money_float(position, int(unload_sum))
					unload_sum = 0.0
					if salvaged >= BIG_SALVAGE and team == G.PLAYER and G.hud != null:
						G.hud.message("Harvester salvaged %d credits of scrap" % int(salvaged), Color(0.85, 0.7, 0.4))
					salvaged = 0.0
					start_harvest(null)
		_:
			start_harvest(null)
