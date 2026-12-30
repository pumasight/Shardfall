# Shardfall - GPL-3.0-or-later
## Tim 2026-12-26 (docs/design/OFFICERS-6-10.md): the player steers his first three squads; officers 4-10 choose their
## own jobs from how the battle is going. First match wins: escort a harvester that was hit, high ground when the
## army we can see is clearly larger, else a forward post. Helping an attacked base is officers_lead.gd's part.
## They never attack. A squad the player ordered (auto_job "") is left alone until Enter hands it back.
extends RefCounted

const HIT_SECS := 15.0      # a harvester hit this recently wants an escort
const OUTNUMBERED := 1.25   # visible enemy fighters per fighter of ours
const STEADY := 10.0        # a job must be wanted this long before anyone marches for it
const MOVE_GAP := 60.0      # and one squad marches at most this often
const FORWARD := 0.4        # forward post: this far along the way to the enemy
const KEEP_OFF := 0.5       # a hill nearer to the enemy than this share of the way is not a forward post
const LINE := 30.0          # m in front of the Command Center: the second line
const LANE := 16.0          # m between neighbouring squads
const LANES := [0, 1, -1, 2, -2]
const SHARED := 8.0         # a post this close to another squad's is taken
const FRONT_MOVED := 30.0   # the forward post moves on once the nearest enemy building is this far from the old one
const MIN_MEN := 2

var team: int
var _hits := {}    # harvester -> game time it was last seen under fire
var _want := {}    # squad -> {"job", "since"}
var _front := {}   # squad -> where the enemy was when it took its forward post


func _init(t: int) -> void:
	team = t


## Once a second. `busy`: the base is under attack or squads are still out for it, so nobody gets a new job.
func think(busy: bool, called: Dictionary) -> void:
	_watch()
	if busy:
		return
	var outnumbered := _outnumbered()
	var posts := _home_posts(called)
	for sq in G.squads[team]:
		if not _free(sq, called):
			_want.erase(sq)
			continue
		var harv = _harvester_for(sq)
		var job := "escort" if harv != null else ("high" if outnumbered else "forward")
		if sq == posts[0]:
			job = "base"
		elif sq == posts[1] and harv == null:
			job = "harvester"
		if job == sq.auto_job and not _outdated(sq, job, harv):
			_want.erase(sq)
			continue
		if not _want.has(sq) or _want[sq]["job"] != job:
			_want[sq] = {"job": job, "since": G.time}
		var urgent: bool = job == "escort" and sq.auto_job != "escort"   # a raid does not wait
		if not urgent and (G.time - _want[sq]["since"] < STEADY or G.time - sq.auto_t < MOVE_GAP):
			continue
		_want.erase(sq)
		_send(sq, job, harv)


## One commander: [the squad that stays at the base, the one that stays with the harvesters], null = nobody. They keep it
## as long as they can. A harvester guard only from the third squad on, so that somebody can join the player's attack.
func _home_posts(called: Dictionary) -> Array:
	if not G.Features.on("one_commander"):
		return [null, null]
	var able: Array = G.squads[team].filter(func(q): return q.is_automatic() and not q.locked and not q.yours \
		and q.living().size() >= MIN_MEN and G.Company.kind_of(q.living()) != "support")
	var base = _keeper(able, "base", null, called)
	return [base, _keeper(able, "harvester", base, called) if able.size() >= 3 and not G.units_of(team, "harvester").is_empty() else null]


func _keeper(able: Array, job: String, not_him, called: Dictionary):
	for q in able:
		if q.auto_job == job and q != not_him:
			return q
	for q in able:
		if q != not_him and q.auto_job != "escort" and not called.has(q):
			return q
	return null


func _free(sq, called: Dictionary) -> bool:
	if sq.auto_job == "" or not sq.is_automatic() or sq.locked or sq.yours or sq.healing or sq.patrolling \
			or not sq.sortie.is_empty() or not sq.post.is_empty() or called.has(sq):
		return false
	var men: Array = sq.living()
	return men.size() >= MIN_MEN and G.Company.kind_of(men) != "support" \
		and not men.any(func(m): return m.target != null or m.retreating or m.auto_fixing)


func _watch() -> void:
	for u in G.units_of(team):
		if u.alive and u.kind == "harvester" and u.hurt_t > 0.0:
			_hits[u] = G.time
	for h in _hits.keys():
		if not is_instance_valid(h) or not h.alive or G.time - _hits[h] > HIT_SECS:
			_hits.erase(h)


## The nearest harvester in trouble that no other squad escorts, or null.
func _harvester_for(sq):
	var best = null
	var bd := INF
	for h in _hits:
		if G.squads[team].any(func(q): return q != sq and q.role == "escort" and q.escort_pref == h and not q.living().is_empty()):
			continue
		var d: float = h.position.distance_to(sq._centre())
		if d < bd:
			bd = d
			best = h
	return best


## Only what the player can see counts, so the officers give nothing away.
func _outnumbered() -> bool:
	var ours: int = G.units_of(team).filter(func(u): return u.alive and u.weapon != "").size()
	var foes: int = G.units_of(G.ENEMY).filter(func(u): return u.alive and u.weapon != "" and u.visible).size()
	return foes > ours * OUTNUMBERED


## Same job, but its place is no longer right: another harvester, or the front moved on.
func _outdated(sq, job: String, harv) -> bool:
	if job == "escort":
		return sq.escort_pref != harv
	if job == "base":
		return sq.role != "defense"
	if job == "harvester":
		return sq.role != "escort"
	if not sq.holding:
		return true   # a save made while he was out helping the base
	if job != "forward":
		return false
	var foe := _enemy_at(sq._home())
	return foe.distance_to(_front.get_or_add(sq, foe)) > FRONT_MOVED


## Where the enemy is, as far as the player knows: his nearest known building, else the middle of the map.
func _enemy_at(home: Vector3) -> Vector3:
	var best := Vector3(G.MAP * 0.5, 0.0, G.MAP * 0.5)
	var bd := INF
	for b in G.buildings_of(G.ENEMY):
		if b.alive and b.seen and b.kind != "bridge":
			var d: float = b.position.distance_to(home)
			if d < bd:
				bd = d
				best = b.position
	return best


## A point `ahead` metres from home toward the enemy, in this squad's own lane.
func _lane(sq, home: Vector3, foe: Vector3, ahead: float) -> Vector3:
	var dir := (foe - home) * Vector3(1.0, 0.0, 1.0)
	dir = dir.normalized() if dir.length() > 1.0 else Vector3(1.0, 0.0, 0.0)
	var slot: int = G.squads[team].find(sq) - sq.PLAYER_OFFICERS
	var p: Vector3 = home + dir * ahead + dir.cross(Vector3.UP) * LANE * float(LANES[posmod(slot, LANES.size())])
	p = p.clamp(Vector3(4.0, 0.0, 4.0), Vector3(G.MAP - 4.0, 0.0, G.MAP - 4.0))
	return G.cell_center(G.nearest_open(G.cell_of(p)))


## The best hill near p that nobody holds, or p itself.
func _hill_or(sq, p: Vector3, foe: Vector3, keep: float) -> Vector3:
	var hill: Vector3 = sq._find_high_ground(p)
	if G.level_at(hill) <= 0 or hill.distance_to(foe) < keep:
		return p
	for q in G.squads[team]:
		if q != sq and q.holding and not q.living().is_empty() and q.hold_pos.distance_to(hill) < SHARED:
			return p
	return hill


func _forward_spot(sq) -> Vector3:
	var home: Vector3 = sq._home()
	var foe := _enemy_at(home)
	var way := home.distance_to(foe)
	return _hill_or(sq, _lane(sq, home, foe, way * FORWARD), foe, way * KEEP_OFF)


func _send(sq, job: String, harv) -> void:
	var said := ""
	sq.set_role("none")
	match job:
		"escort":
			sq.set_role("escort")
			sq.escort_pref = harv
			said = "escorting the harvester that was hit"
		"base":
			sq.set_role("defense")
			said = "guarding the base"
		"harvester":
			sq.set_role("escort")
			said = "staying with the harvesters"
		"high":
			var home: Vector3 = sq._home()
			var foe := _enemy_at(home)
			var spot := _hill_or(sq, _lane(sq, home, foe, LINE), foe, 0.0)
			sq._go_hold(spot)
			said = "they outnumber us, taking the high ground" if G.level_at(spot) > 0 else "they outnumber us, forming a second line"
		"forward":
			sq._go_hold(_forward_spot(sq))
			_front[sq] = _enemy_at(sq._home())
			said = "moving up to a forward post"
	sq.auto_job = job   # last: the orders above clear it
	sq.auto_t = G.time
	G.hud.message("%s: %s." % [sq.name, said], Color(0.7, 0.9, 1.0))
