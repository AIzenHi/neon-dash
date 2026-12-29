extends RefCounted
# Neon Dash M1 — P1-1: two deterministic AI rivals racing alongside the player.
#
# Hard rules (deliberately narrow so the legacy 364 assertions stay untouched):
#  * Rivals are read-only consumers of the obstacle layout ([d, lane, type]); they never
#    write hits / tokens / distance / score and never touch the player.
#  * Every decision is a pure function of (seed, race_time, distance, layout): no RNG, no
#    wall-clock, so selftest can assert the exact numbers.
#  * Spawned in classic + endless; time trial stays solo; `rivals_on` switch (default true)
#    and `difficulty` (0 = 0.92 casual / 1 = 1.0 standard / 2 = 1.08 expert).
#  * Models reuse assets/heroes/*.glb of the two roster heroes other than the player's pick.

const Cfg = preload("res://scripts/game_config.gd")

const LANE_SMOOTH := 13.0
const RIVAL_LANES := 3


class Rival:
	var id: String = ""
	var hero: Dictionary = {}
	var glb: String = ""
	var lane: int = 1
	var target_lane: int = 1
	var x: float = 0.0
	var dist: float = 0.0
	var z: float = 0.0
	var speed: float = 13.0
	var seed_v: float = 0.0
	var wobble_period: float = 1.9
	var wobble_phase: float = 0.0
	var jump_action: int = -1
	var jump_t: float = -1.0
	var sliding: bool = false
	var slide_t: float = 0.0
	var finished: bool = false
	var finish_time: float = 0.0
	var last_overtake_t: float = -99.0
	var last_overtaken_t: float = -99.0
	var node: Node3D = null
	var model: Node3D = null
	var shadow: MeshInstance3D = null
	var aura: MeshInstance3D = null
	var run_phase: float = 0.0


var active: bool = false
var enabled_setting: bool = true
var difficulty: int = Cfg.RIVAL_DEFAULT_DIFFICULTY
var diff_mult: float = 1.0
var rivals: Array = []
var race_time: float = 0.0
var player_dist: float = 0.0
var prev_player_dist: float = 0.0
var track_length: float = Cfg.TRACK_LENGTH
var endless: bool = false
var root: Node3D = null
var _obs: Array = []          # sorted [{d, lane, type}] read-only layout (absolute distances)
var _laps_built: int = 0
# stats / events
var rank: int = 1
var best_rank: int = 1
var overtakes: int = 0
var overtaken_count: int = 0
var last_overtake_id: String = ""
var last_overtaken_id: String = ""


func configure(rivals_on: bool, difficulty_idx: int) -> void:
	enabled_setting = rivals_on
	difficulty = clampi(difficulty_idx, 0, Cfg.rival_difficulty_count() - 1)
	diff_mult = Cfg.rival_difficulty_mult(difficulty)


func should_spawn(mode_key: String, _mode_def: Dictionary) -> bool:
	# Time trial is always solo so its time baseline stays comparable.
	if mode_key == "time_trial":
		return false
	return enabled_setting


func spawn(parent: Node3D, player_hero_id: String, mode_key: String, mode_def: Dictionary, _obstacles: Array, track_len: float) -> void:
	despawn()
	race_time = 0.0
	player_dist = 0.0
	prev_player_dist = 0.0
	overtakes = 0
	overtaken_count = 0
	best_rank = 1
	rank = 1
	last_overtake_id = ""
	last_overtaken_id = ""
	endless = bool(mode_def.get("endless", false))
	track_length = track_len
	_obs.clear()
	_laps_built = 0
	_build_lap_rows(0.0, 0)
	_obs.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))
	if not should_spawn(mode_key, mode_def):
		active = false
		return
	active = true
	diff_mult = Cfg.rival_difficulty_mult(difficulty)
	root = Node3D.new()
	root.name = "RivalsRoot"
	parent.add_child(root)
	var ids: Array = Cfg.rival_ids_for_player(player_hero_id)
	for i in Cfg.RIVAL_COUNT:
		var hid: String = str(ids[i % ids.size()])
		var r := Rival.new()
		r.id = hid
		r.hero = Cfg.get_hero(hid)
		r.glb = str(Cfg.HERO_GLB.get(hid, Cfg.HERO_GLB[Cfg.HERO_DEFAULT]))
		r.seed_v = float(i + 1) * 1.37 + float(difficulty) * 0.11
		r.wobble_period = lerpf(Cfg.RIVAL_WOBBLE_PERIOD_MIN, Cfg.RIVAL_WOBBLE_PERIOD_MAX, fposmod(r.seed_v * 0.618, 1.0))
		r.wobble_phase = fposmod(r.seed_v * 2.1, TAU)
		r.lane = i % RIVAL_LANES
		r.target_lane = r.lane
		r.x = float(Cfg.LANES[r.lane])
		r.dist = max(0.0, float(Cfg.RIVAL_SPAWN_OFFSETS[i % Cfg.RIVAL_SPAWN_OFFSETS.size()]))
		r.z = -r.dist
		r.speed = _speed_for(r, r.dist)
		r.run_phase = float(i) * 1.7
		_build_visual(r)
		rivals.append(r)
	rank = compute_rank(player_dist)
	best_rank = rank


func despawn() -> void:
	# free() immediately (not queue_free) so the child count returns to the pre-spawn value
	# inside the same reset_race_state() call.
	for r in rivals:
		_release_visual(r)
	rivals.clear()
	if root != null:
		if is_instance_valid(root):
			if root.get_parent() != null:
				root.get_parent().remove_child(root)
			root.free()
	root = null
	active = false
	rank = 1
	best_rank = 1


func _build_lap_rows(lap_offset: float, tier: int) -> void:
	# Base rows (+ extra rows for endless laps from lap 3 onward) at an absolute offset.
	for row in Cfg.OBSTACLE_ROWS:
		var d: float = float(row["d"]) + lap_offset
		for pair in row["obs"]:
			_obs.append({"d": d, "lane": int(pair[0]), "type": str(pair[1])})
	if tier >= 1:
		for o in Cfg.build_endless_extra_rows(lap_offset, tier):
			_obs.append({"d": float(o["d"]), "lane": int(o["lane"]), "type": str(o["type"])})
	_laps_built += 1


func add_lap_rows(lap_offset: float, tier: int) -> void:
	# Called by main._extend_endless() whenever the endless track grows a lap.
	if not endless:
		return
	_build_lap_rows(lap_offset, tier)
	_obs.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))


func _build_visual(r: Rival) -> void:
	var holder := Node3D.new()
	holder.name = "Rival_" + r.id
	holder.position = Vector3(r.x, 0.0, r.z)
	root.add_child(holder)
	r.node = holder
	var acc: Color = r.hero.get("accent", Color(0.1, 0.85, 1.0))
	# Reuse the cached GLB template (never added to the tree) -> duplicate only.
	var owner_main: Node = _find_main(holder)
	if owner_main != null and owner_main.has_method("_load_glb"):
		var base: Node = owner_main._load_glb(r.glb)
		if base != null and base is Node3D:
			var inst := (base as Node).duplicate() as Node3D
			inst.name = "Model"
			inst.rotation = Vector3(0.0, PI, 0.0)
			holder.add_child(inst)
			r.model = inst
	# Soft blob shadow.
	var sh := MeshInstance3D.new()
	sh.name = "Shadow"
	var q := QuadMesh.new()
	q.size = Vector2(1.55, 1.55)
	sh.mesh = q
	sh.rotation.x = -PI * 0.5
	sh.position = Vector3(0.0, 0.022, 0.0)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.0, 0.0, 0.02, 0.60)
	sh.material_override = sm
	holder.add_child(sh)
	r.shadow = sh
	# Neon ring under the rival so it reads as an AI runner next to the player's aura.
	var au := MeshInstance3D.new()
	au.name = "Ring"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.50
	tm.outer_radius = 0.62
	tm.rings = 24
	tm.ring_segments = 8
	au.mesh = tm
	au.rotation.x = PI * 0.5
	au.position = Vector3(0.0, 0.04, 0.0)
	var am := StandardMaterial3D.new()
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	am.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	am.albedo_color = Color(acc.r, acc.g, acc.b, 0.50)
	au.material_override = am
	holder.add_child(au)
	r.aura = au


func _find_main(n: Node) -> Node:
	var cur: Node = n
	while cur != null:
		if cur.has_method("_load_glb"):
			return cur
		cur = cur.get_parent()
	return null


func _release_visual(r: Rival) -> void:
	r.node = null
	r.model = null
	r.shadow = null
	r.aura = null


func _row_at(d: float, tol: float = 0.02) -> Array:
	var out: Array = []
	for o in _obs:
		if abs(float(o["d"]) - d) <= tol:
			out.append(o)
	return out


func _next_row(d_from: float, lookahead: float) -> Dictionary:
	# First obstacle row at or ahead of d_from within lookahead. Returns {} when clear.
	var best_d: float = 1.0e12
	for o in _obs:
		var od: float = float(o["d"])
		if od < d_from - 0.6:
			continue
		if od - d_from > lookahead:
			break
		if od < best_d:
			best_d = od
	if best_d > 1.0e11:
		return {}
	return {"d": best_d, "obs": _row_at(best_d)}


func _lane_type_in_row(row_obs: Array, lane_i: int) -> String:
	for o in row_obs:
		if int(o["lane"]) == lane_i:
			return str(o["type"])
	return ""


func _lane_passable(row_obs: Array, lane_i: int) -> bool:
	var t: String = _lane_type_in_row(row_obs, lane_i)
	return t == "" or t == "low_bar"


func _pick_lane(row_obs: Array, cur_lane: int) -> int:
	# Prefer the current lane when passable, else the nearest passable lane.
	if _lane_passable(row_obs, cur_lane):
		return cur_lane
	var best: int = cur_lane
	var best_cost: int = 99
	for l in RIVAL_LANES:
		if _lane_passable(row_obs, l):
			var cost: int = abs(l - cur_lane)
			if cost < best_cost:
				best_cost = cost
				best = l
	return best


func _decide(r: Rival) -> void:
	# Lane choice is locked early enough to finish the smooth lane change; jump / slide are
	# armed by distance-to-row (same lead distances as the course contract).
	var look: float = Cfg.RIVAL_LANE_LOOKAHEAD
	var nxt: Dictionary = _next_row(r.dist, look)
	if nxt.is_empty():
		return
	var row_obs: Array = nxt["obs"]
	var nxt_d: float = float(nxt["d"])
	var gap: float = nxt_d - r.dist
	var want: int = _pick_lane(row_obs, r.target_lane)
	if want != r.target_lane:
		r.target_lane = want
	var cur_type: String = _lane_type_in_row(row_obs, r.target_lane)
	if cur_type == "low_bar" and gap <= Cfg.RIVAL_JUMP_LEAD and gap > 0.4 and r.jump_action < 0 and not r.sliding:
		r.jump_action = 0
		r.jump_t = 0.0
	elif cur_type == "slide_gate" and gap <= Cfg.RIVAL_SLIDE_LEAD and gap > 0.2 and not r.sliding and r.jump_action < 0:
		r.sliding = true
		r.slide_t = 0.0


func _speed_for(r: Rival, d: float) -> float:
	# speed = hero_speed_at(d) x difficulty x wobble(±1.8%, 1.7-2.3 s period) x rubber band(±6%)
	var base: float = Cfg.hero_speed_at(r.hero, d, false) * diff_mult
	if endless:
		base *= Cfg.endless_speed_mult(Cfg.endless_tier(d))
	var wob: float = 1.0 + Cfg.RIVAL_WOBBLE_AMP * sin(TAU * race_time / r.wobble_period + r.wobble_phase)
	var rb: float = 0.0
	if not endless:
		# Rubber band: rival behind the player speeds up, ahead slows down (max ±6%).
		rb = clamp((player_dist - d) / Cfg.RIVAL_RUBBER_RANGE, -1.0, 1.0) * Cfg.RIVAL_RUBBER_BAND
	return base * wob * (1.0 + rb)


func update(dt: float, p_dist: float) -> Dictionary:
	# Advance both rivals by dt. Returns events:
	#   {rank_before, rank_after, overtakes: [ids], overtaken: [ids], finished: [ids]}
	# Overtake = player moved ahead of a rival; overtaken = a rival moved ahead of the player.
	var ev: Dictionary = {"rank_before": rank, "rank_after": rank, "overtakes": [], "overtaken": [], "finished": []}
	if not active or rivals.is_empty():
		return ev
	race_time += dt
	player_dist = p_dist
	var prev_rank: int = rank
	# "Ahead" state is judged against the player's distance at the END of the previous step,
	# so a moving player does not create spurious flips (compare before vs after this step).
	var prev_ahead: Array = []
	for r in rivals:
		prev_ahead.append(r.finished or r.dist > prev_player_dist)
	for r in rivals:
		if r.finished:
			continue
		if r.sliding:
			r.slide_t += dt
			if r.slide_t >= Cfg.SLIDE_TIME:
				r.sliding = false
				r.slide_t = 0.0
		if r.jump_action >= 0:
			r.jump_t += dt
			if r.jump_t >= Cfg.JUMP_TIME:
				r.jump_action = -1
				r.jump_t = -1.0
		_decide(r)
		var spd: float = _speed_for(r, r.dist)
		r.speed = spd
		r.dist += spd * dt
		if not endless and r.dist >= track_length:
			# Interpolate over the finish line for an exact finish time.
			var over: float = r.dist - track_length
			r.dist = track_length
			r.finished = true
			r.finish_time = race_time - over / max(spd, 0.001)
			ev["finished"].append(r.id)
		r.z = -r.dist
		r.run_phase += dt * (3.5 + spd * 0.45)
		var tx: float = float(Cfg.LANES[r.target_lane])
		var kl: float = 1.0 - exp(-LANE_SMOOTH * dt)
		r.x = lerpf(r.x, tx, kl)
		if abs(r.x - tx) < 0.004:
			r.x = tx
	# Rank + overtake bookkeeping.
	var new_rank: int = compute_rank(player_dist)
	for i in rivals.size():
		var r: Rival = rivals[i]
		var was_ahead: bool = bool(prev_ahead[i])
		var is_ahead: bool = r.finished or r.dist > player_dist
		if was_ahead and not is_ahead and race_time - r.last_overtake_t > 0.9 and not r.finished:
			r.last_overtake_t = race_time
			ev["overtakes"].append(r.id)
			last_overtake_id = r.id
			overtakes += 1
		elif (not was_ahead) and is_ahead and race_time - r.last_overtaken_t > 0.9:
			r.last_overtaken_t = race_time
			ev["overtaken"].append(r.id)
			last_overtaken_id = r.id
			overtaken_count += 1
	rank = new_rank
	if rank < best_rank:
		best_rank = rank
	prev_player_dist = p_dist
	ev["rank_before"] = prev_rank
	ev["rank_after"] = rank
	return ev


func compute_rank(p_dist: float) -> int:
	var ahead: int = 0
	for r in rivals:
		if r.finished or r.dist > p_dist:
			ahead += 1
	return 1 + ahead


func total_racers() -> int:
	return 1 + rivals.size()


func results(p_time: float) -> Dictionary:
	# Finish table: player + rivals sorted by finish time (classic) or distance (endless).
	if not active or rivals.is_empty():
		return {"rank": 1, "rows": [], "total": 1, "overtakes": 0, "overtaken": 0, "best_rank": 1}
	var rows: Array = []
	rows.append({"id": "player", "name": "", "en": "", "time": p_time, "dist": player_dist, "is_player": true, "finished": true})
	for r in rivals:
		var t_use: float = r.finish_time if r.finished else _project_finish_time(r)
		rows.append({"id": r.id, "name": str(r.hero.get("cn", r.id)), "en": str(r.hero.get("en", r.id)), "time": t_use, "dist": r.dist, "is_player": false, "finished": r.finished})
	if endless:
		# Endless: whoever is furthest at the moment the run ended ranks first.
		rows.sort_custom(func(a, b):
			if abs(float(a["dist"]) - float(b["dist"])) < 1.0e-9:
				return bool(a["is_player"])
			return float(a["dist"]) > float(b["dist"]))
	else:
		rows.sort_custom(func(a, b):
			if abs(float(a["time"]) - float(b["time"])) < 1.0e-9:
				return bool(a["is_player"])
			return float(a["time"]) < float(b["time"]))
	var pr: int = 1
	for i in rows.size():
		rows[i]["place"] = i + 1
		if bool(rows[i]["is_player"]):
			pr = i + 1
		rows[i]["gap"] = float(rows[i]["time"]) - p_time
	return {"rank": pr, "rows": rows, "total": rows.size(), "overtakes": overtakes, "overtaken": overtaken_count, "best_rank": best_rank}


func name_for(id: String) -> String:
	if id == "player" or id == "":
		return ""
	var hd: Dictionary = Cfg.get_hero(id)
	return "%s %s" % [str(hd.get("cn", id)), str(hd.get("en", id))]


func _project_finish_time(r: Rival) -> float:
	# Rival still on course when the player finishes: project from its average pace so far.
	if race_time <= 0.001:
		return 0.0 if r.finished else track_length / max(Cfg.hero_speed_at(r.hero, track_length, false) * diff_mult, 0.001)
	var avg: float = max(r.dist, 0.001) / race_time
	return race_time + max(0.0, track_length - r.dist) / max(avg, 0.001)


func debug_place_at(base_d: float, offsets: Array = [], lanes: Array = []) -> void:
	# Shots/selftest helper: put rivals around the player's current distance.
	for i in rivals.size():
		var r: Rival = rivals[i]
		var off: float = float(offsets[i]) if i < offsets.size() else 0.0
		r.dist = max(0.0, base_d + off)
		r.z = -r.dist
		if i < lanes.size():
			r.lane = int(lanes[i])
			r.target_lane = r.lane
		r.x = float(Cfg.LANES[r.lane])
		r.finished = false
		r.jump_action = -1
		r.sliding = false
	player_dist = base_d
	prev_player_dist = base_d
	rank = compute_rank(base_d)


func visual_update(_dt: float = 0.0, _snap: bool = false, show: bool = true) -> void:
	if not active or root == null:
		return
	root.visible = show
	for r in rivals:
		if r.node == null or not is_instance_valid(r.node):
			continue
		var y: float = 0.0
		var ju: float = -1.0
		if r.jump_action >= 0:
			ju = clamp(r.jump_t / Cfg.JUMP_TIME, 0.0, 1.0)
			y = Cfg.hero_jump_height_at(r.hero, r.jump_t)
		var slide_u: float = clamp(r.slide_t / Cfg.SLIDE_TIME, 0.0, 1.0) if r.sliding else 0.0
		r.node.position = Vector3(r.x, 0.0, r.z)
		if r.model != null and is_instance_valid(r.model):
			var bob: float = abs(sin(r.run_phase)) * 0.05 * (1.0 - slide_u)
			r.model.position.y = y + bob
			var sy: float = lerp(1.0, 0.50, slide_u)
			var sxz: float = lerp(1.0, 1.08, slide_u)
			r.model.scale = Vector3(sxz, sy, sxz)
			var tilt: float = -0.55 * sin(PI * ju) if ju >= 0.0 else 0.0
			r.model.rotation = Vector3(tilt + slide_u * 0.5, PI, 0.0)
		if r.shadow != null and is_instance_valid(r.shadow):
			var air: float = clamp(y / 1.35, 0.0, 1.0)
			r.shadow.scale = Vector3.ONE * (1.0 - 0.40 * air)
		if r.aura != null and is_instance_valid(r.aura):
			r.aura.scale = Vector3.ONE * (1.0 + 0.12 * sin(r.run_phase))
