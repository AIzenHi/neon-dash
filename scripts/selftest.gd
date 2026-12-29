extends RefCounted
# Headless logic self-test for Neon Dash: `Godot --headless --path . -- --selftest`
# All tests run synchronously inside main._ready() with a fixed 1/60 s step.

const Cfg = preload("res://scripts/game_config.gd")
const Fonts = preload("res://scripts/fonts.gd")

const ST_TITLE := 0
const ST_RACE := 1
const ST_PAUSED := 2
const ST_RESULT := 3
const ST_SELECT := 4
const ST_MODESELECT := 5

static var _pass: int = 0
static var _fail: int = 0


static func _ok(name: String, cond: bool, detail: String = "") -> void:
	if cond:
		_pass += 1
		print("PASS  %s" % name)
	else:
		_fail += 1
		print("FAIL  %s  %s" % [name, detail])


static func _sim(g, seconds: float) -> void:
	var n: int = int(round(seconds * 60.0))
	for i in n:
		g.advance(1.0 / 60.0)


static func _sim_until(g, target_dist: float) -> int:
	var steps: int = 0
	while g.distance < target_dist and g.state == ST_RACE and steps < 1500:
		g.advance(1.0 / 60.0)
		steps += 1
	return steps


static func _find_obs(g, d: float, lane_i: int) -> Dictionary:
	for o in g.obstacles:
		if abs(float(o["d"]) - d) < 0.01 and int(o["lane"]) == lane_i:
			return o
	return {}


static func _autopilot_step(g) -> void:
	# Finds the next unresolved obstacle row and either jumps (low_bar),
	# slides (slide_gate) or switches away (high_wall). Stays in its lane
	# otherwise. Used to prove the whole deterministic course is passable.
	var next_d: float = 1.0e9
	for o in g.obstacles:
		if bool(o["resolved"]):
			continue
		var od: float = float(o["d"])
		if od < g.distance - 0.5:
			continue
		if od < next_d:
			next_d = od
	if next_d > 1.0e8:
		return
	var dist_to: float = next_d - g.distance
	var row_obs: Array = []
	for o in g.obstacles:
		if not bool(o["resolved"]) and abs(float(o["d"]) - next_d) < 0.01:
			row_obs.append(o)
	var cur: Dictionary = {}
	for o in row_obs:
		if int(o["lane"]) == g.target_lane:
			cur = o
	if cur.is_empty():
		return
	var t: String = str(cur["type"])
	if t == "high_wall":
		var want: int = -1
		for l in [0, 1, 2]:
			var blocked: bool = false
			for o in row_obs:
				if int(o["lane"]) == l and str(o["type"]) == "high_wall":
					blocked = true
			if not blocked and l != g.target_lane:
				if want < 0 or abs(l - g.target_lane) < abs(want - g.target_lane):
					want = l
		if want >= 0:
			if want < g.target_lane:
				g.change_lane(-1)
			elif want > g.target_lane:
				g.change_lane(1)
	elif t == "low_bar":
		if not g.is_jumping and dist_to <= 3.4 and dist_to >= 2.7:
			g.try_jump()
	elif t == "slide_gate":
		if not g.is_sliding and dist_to <= 2.4 and dist_to >= 1.5:
			g.try_slide()


static func run(g) -> void:
	_pass = 0
	_fail = 0
	print("SELFTEST BEGIN")
	# Baseline: every legacy check runs with the default hero (nova, no mods).
	g.debug_set_hero(Cfg.HERO_DEFAULT, false)

	# ---------- 1. assets & audio ----------
	var all_glb: bool = true
	for nm in ["hero", "coin", "crystal", "low_bar", "slide_gate", "high_wall"]:
		var p: String = "res://assets/%s.glb" % nm
		if not g._asset_cache.has(p) or g._asset_cache[p] == null:
			all_glb = false
	_ok("assets_glb_all_loaded", all_glb)
	_ok("assets_hero_used", g.player_rig.has_hero_asset == true)
	_ok("assets_obstacle_count", g.obstacles.size() == 28, str(g.obstacles.size()))
	_ok("assets_coin_count", g.coins.size() == 94, str(g.coins.size()))
	_ok("assets_crystals_present", g.crystals.size() >= 10, str(g.crystals.size()))
	var audio_ok: bool = g.bgm != null and g.bgm.stream != null
	_ok("audio_bgm_loaded", audio_ok)
	_ok("audio_bgm_loop_enabled", g.bgm != null and g.bgm.stream is AudioStreamOggVorbis and (g.bgm.stream as AudioStreamOggVorbis).loop == true)
	# P0 (M1): the old assertion required bgm.volume_db <= -9 dB (quiet == "safe"); now the default
	# mid level must sit at the raised -3 dB target and never exceed 0 dB.
	_ok("audio_bgm_volume_safe", g.bgm != null and abs(g.bgm.volume_db - (-3.0)) <= 0.5 and g.bgm.volume_db <= 0.0, str(g.bgm.volume_db if g.bgm != null else 0.0))
	var sfx_names: Array = ["jump", "coin", "hit", "slide", "start", "dash", "finish"]
	var sfx_ok: bool = g.sfx.size() == 7
	for n in sfx_names:
		var pl: AudioStreamPlayer = g.sfx.get(n)
		if pl == null or pl.stream == null:
			sfx_ok = false
	_ok("audio_sfx_7_loaded", sfx_ok)
	for n in sfx_names:
		g.play_sfx(n)
	_ok("audio_sfx_play_headless_no_error", true)
	g.bgm.play()
	_ok("audio_bgm_play_headless_no_error", g.bgm.stream != null)

	# ---------- 2. signals connected once ----------
	for sig_nm in ["start_requested", "resume_requested", "restart_requested", "quit_requested", "title_requested"]:
		_ok("signal_single_connection_" + sig_nm, g.ui.get_signal_connection_list(sig_nm).size() == 1, str(g.ui.get_signal_connection_list(sig_nm).size()))

	# ---------- 3. deterministic layout ----------
	_ok("layout_rows_at_least_6", Cfg.OBSTACLE_ROWS.size() >= 6, str(Cfg.OBSTACLE_ROWS.size()))
	var every_row_free: bool = true
	var lanes_unique: bool = true
	var types_seen: Dictionary = {}
	var prev_d: float = 0.0
	var rows_sorted: bool = true
	for row in Cfg.OBSTACLE_ROWS:
		if Cfg.row_free_lanes(row).is_empty():
			every_row_free = false
		var seen: Dictionary = {}
		for pair in row["obs"]:
			var l: int = int(pair[0])
			if seen.has(l):
				lanes_unique = false
			seen[l] = true
			types_seen[str(pair[1])] = true
		var rd: float = float(row["d"])
		if rd <= prev_d or rd >= Cfg.TRACK_LENGTH:
			rows_sorted = false
		prev_d = rd
	_ok("layout_every_row_has_free_lane", every_row_free)
	_ok("layout_rows_unique_lanes", lanes_unique)
	_ok("layout_rows_sorted_in_track", rows_sorted)
	_ok("layout_all_three_obstacle_types", types_seen.has("low_bar") and types_seen.has("slide_gate") and types_seen.has("high_wall"))
	var arc_ys: Array = []
	for c in g.coins:
		if str(c["kind"]) == "arc":
			arc_ys.append(float(c["y"]))
	var arcs_ok: bool = arc_ys.size() == 25 and arc_ys.min() > 1.4 and arc_ys.max() > 2.1
	_ok("layout_coin_arcs_jump_height", arcs_ok, "n=%d min=%.2f max=%.2f" % [arc_ys.size(), arc_ys.min() if arc_ys.size() > 0 else 0.0, arc_ys.max() if arc_ys.size() > 0 else 0.0])
	_ok("layout_obstacles_cover_track", float(g.obstacles[0]["d"]) > 30.0 and float(g.obstacles[g.obstacles.size() - 1]["d"]) < 590.0)

	# ---------- 4. title -> start -> race ----------
	g._enter_title(true)
	_ok("title_state", g.state == ST_TITLE)
	_ok("title_ui_visible", g.ui.title_root.visible and not g.ui.hud_root.visible and not g.ui.pause_root.visible and not g.ui.result_root.visible)
	g.ui.start_requested.emit()
	_ok("signal_start_enters_race", g.state == ST_RACE)
	_ok("race_ui_visible", g.ui.hud_root.visible and not g.ui.title_root.visible)
	_ok("race_initial_values", g.race_time == 0.0 and g.distance == 0.0 and g.tokens == 0 and g.hits == 0 and abs(g.player_x) < 0.001)
	_ok("race_intro_camera_armed", g.intro_cam_t > 0.0)
	# title -> race with Esc/Enter is handled in _input_key; direct call check
	g.restart_race()
	g.ui.title_requested.emit()
	_ok("signal_title_returns_to_title", g.state == ST_TITLE and g.ui.title_root.visible)
	g.start_from_title()

	# ---------- 5. lane changes ----------
	g.restart_race()
	g.change_lane(1)
	_ok("lane_target_right", g.target_lane == 2)
	g.change_lane(1)
	_ok("lane_clamped_right", g.target_lane == 2)
	g.advance(1.0 / 60.0)
	_ok("lane_change_is_smooth", g.player_x > 0.05 and g.player_x < 1.0, str(g.player_x))
	_sim(g, 1.0)
	_ok("lane_reaches_right_x", abs(g.player_x - 2.2) < 0.03, str(g.player_x))
	g.change_lane(-1)
	g.change_lane(-1)
	g.change_lane(-1)
	_ok("lane_clamped_left", g.target_lane == 0)
	_sim(g, 1.0)
	_ok("lane_reaches_left_x", abs(g.player_x + 2.2) < 0.03, str(g.player_x))
	_ok("lane_no_obstacle_hit_early", g.hits == 0)

	# ---------- 6. jump arc ----------
	_ok("jump_parabola_midpoint", abs(Cfg.jump_height_at(0.275) - 1.35) < 0.0001, str(Cfg.jump_height_at(0.275)))
	_ok("jump_parabola_ends_zero", abs(Cfg.jump_height_at(0.0)) < 0.0001 and abs(Cfg.jump_height_at(0.55)) < 0.0001)
	g.debug_place_race(2.0, 1)
	g.try_jump()
	_ok("jump_starts", g.is_jumping and g.jump_t == 0.0)
	g.try_jump()
	g.try_slide()
	_ok("jump_no_double_and_no_slide_midair", g.is_jumping and not g.is_sliding)
	var max_y: float = 0.0
	var jump_elapsed: float = 0.0
	var jsteps: int = 0
	while g.is_jumping and jsteps < 100:
		g.advance(1.0 / 60.0)
		if g.player_y > max_y:
			max_y = g.player_y
		jump_elapsed += 1.0 / 60.0
		jsteps += 1
	_ok("jump_peak_height", max_y > 1.25 and max_y <= 1.36, str(max_y))
	_ok("jump_duration_approx_055", abs(jump_elapsed - 0.55) < 0.03, str(jump_elapsed))
	_ok("jump_lands_at_zero", not g.is_jumping and g.player_y == 0.0)

	# ---------- 7. slide ----------
	g.debug_place_race(2.0, 1)
	g.try_slide()
	_ok("slide_starts", g.is_sliding and g.player_y == 0.0)
	g.try_jump()
	_ok("jump_cancels_slide", g.is_jumping and not g.is_sliding)
	g.debug_place_race(2.0, 1)
	g.try_slide()
	var slide_elapsed: float = 0.0
	var ssteps: int = 0
	while g.is_sliding and ssteps < 100:
		g.advance(1.0 / 60.0)
		slide_elapsed += 1.0 / 60.0
		ssteps += 1
	_ok("slide_duration_approx_055", abs(slide_elapsed - 0.55) < 0.03, str(slide_elapsed))
	_ok("slide_stays_on_ground", g.player_y == 0.0)
	g.debug_place_race(2.0, 1)
	g.try_slide()
	g.try_slide()
	_ok("slide_no_restart", g.is_sliding)

	# ---------- 8. low_bar ----------
	g.debug_place_race(50.0, 1)
	g.try_jump()
	_sim_until(g, 58.0)
	_ok("low_bar_jump_clears", g.hits == 0, "hits=%d" % g.hits)
	var ob_lb: Dictionary = _find_obs(g, 55.0, 1)
	_ok("low_bar_jump_obstacle_resolved", not ob_lb.is_empty() and bool(ob_lb["resolved"]))
	g.debug_place_race(50.0, 1)
	_sim_until(g, 56.8)
	_ok("low_bar_standing_hits", g.hits == 1, "hits=%d" % g.hits)
	_ok("hit_starts_invuln", g.invuln_t > 0.0 and g.invuln_t <= Cfg.INVULN_TIME, str(g.invuln_t))
	_ok("hit_starts_stumble", g.stumble_t > 0.0 and g.stumble_t <= Cfg.STUMBLE_TIME, str(g.stumble_t))
	var expect_hit_score: int = max(0, int(floor(g.distance * Cfg.DIST_SCORE_SCALE)) + g.tokens * Cfg.TOKEN_SCORE - g.hits * Cfg.HIT_PENALTY)
	_ok("hit_score_penalty", g.compute_score() == expect_hit_score and g.compute_score() < int(floor(g.distance * Cfg.DIST_SCORE_SCALE)), "%d vs %d" % [g.compute_score(), expect_hit_score])

	# ---------- 9. invulnerability & stumble ----------
	g.debug_place_race(10.0, 1)
	var d_base0: float = g.distance
	g.advance(0.1)
	var delta_normal: float = g.distance - d_base0
	_ok("base_speed_about_13", delta_normal > 1.15 and delta_normal < 1.45, str(delta_normal))
	g.hits = 0
	g.invuln_t = 0.0
	g.stumble_t = 0.0
	var h1: bool = g.register_hit(null)
	_ok("hit_registered", h1 and g.hits == 1 and abs(g.invuln_t - 0.8) < 0.001 and abs(g.stumble_t - 0.6) < 0.001, "inv=%.2f stub=%.2f" % [g.invuln_t, g.stumble_t])
	var h2: bool = g.register_hit(null)
	_ok("invuln_blocks_second_hit", not h2 and g.hits == 1)
	var d_slow0: float = g.distance
	g.advance(0.1)
	var delta_slow: float = g.distance - d_slow0
	_ok("stumble_reduces_speed", delta_slow < delta_normal * 0.55, "%f vs %f" % [delta_slow, delta_normal])
	g.advance(0.35)
	_ok("invuln_still_active_midway", g.invuln_t > 0.0 and not g.register_hit(null))
	g.advance(0.42)
	_ok("invuln_expires_after_08s", g.invuln_t == 0.0, str(g.invuln_t))
	_ok("hit_possible_after_invuln", g.register_hit(null) and g.hits == 2)

	# ---------- 10. slide_gate ----------
	g.debug_place_race(131.0, 1)
	g.try_slide()
	_sim_until(g, 137.5)
	_ok("slide_gate_slide_clears", g.hits == 0, "hits=%d" % g.hits)
	var ob_sg: Dictionary = _find_obs(g, 135.0, 1)
	_ok("slide_gate_obstacle_resolved", not ob_sg.is_empty() and bool(ob_sg["resolved"]))
	_ok("slide_gate_coins_collected", g.tokens == 3, str(g.tokens))
	g.debug_place_race(131.0, 1)
	_sim_until(g, 137.0)
	_ok("slide_gate_standing_hits", g.hits == 1, "hits=%d" % g.hits)
	g.debug_place_race(131.0, 1)
	g.try_jump()
	_sim_until(g, 137.0)
	_ok("slide_gate_jump_still_hits", g.hits == 1, "hits=%d" % g.hits)

	# ---------- 11. high_wall ----------
	g.debug_place_race(91.0, 0)
	_sim_until(g, 99.0)
	_ok("high_wall_in_lane_hits", g.hits == 1, "hits=%d" % g.hits)
	g.debug_place_race(91.0, 1)
	_sim_until(g, 99.0)
	_ok("high_wall_free_lane_clears", g.hits == 0, "hits=%d" % g.hits)
	g.debug_place_race(91.0, 0)
	g.try_jump()
	_sim_until(g, 99.0)
	_ok("high_wall_jump_does_not_clear", g.hits == 1, "hits=%d" % g.hits)
	g.debug_place_race(88.0, 0)
	g.change_lane(1)
	_sim_until(g, 99.0)
	_ok("high_wall_lane_change_clears", g.hits == 0 and abs(g.player_x) < 0.05, "hits=%d x=%.2f" % [g.hits, g.player_x])
	g.debug_place_race(94.99, 0)
	g.player_x = -1.40
	g.target_lane = 0
	g.advance(1.0 / 60.0)
	_ok("high_wall_partial_overlap_hits", g.hits == 1, "hits=%d x=%.2f" % [g.hits, g.player_x])

	# ---------- 12. coins ----------
	g.debug_place_race(15.0, 1)
	_sim_until(g, 29.0)
	_ok("straight_line_coins_collected", g.tokens == 4, str(g.tokens))
	_ok("straight_line_coin_hidden", g.coins[0]["node"] != null and not (g.coins[0]["node"] as Node3D).visible)
	var exp_c: int = int(floor(g.distance * Cfg.DIST_SCORE_SCALE)) + 4 * Cfg.TOKEN_SCORE
	_ok("coin_adds_score", g.compute_score() == exp_c, "%d vs %d" % [g.compute_score(), exp_c])
	g.debug_place_race(50.0, 1)
	_sim_until(g, 59.0)
	_ok("arc_coins_not_collected_without_jump", g.tokens == 0, str(g.tokens))
	_ok("arc_low_bar_hits_without_jump", g.hits == 1, str(g.hits))
	g.debug_place_race(51.8, 1)
	g.try_jump()
	_sim_until(g, 59.5)
	_ok("arc_coins_collected_with_jump", g.tokens == 5, str(g.tokens))
	_ok("arc_jump_clears_low_bar", g.hits == 0, str(g.hits))

	# ---------- 13. full autopilot race -> finish -> result -> save ----------
	var da: DirAccess = DirAccess.open("user://")
	if da != null and da.file_exists("neon_dash_selftest_save.cfg"):
		da.remove("neon_dash_selftest_save.cfg")
	g.best_data = g.default_best()
	g.ui.set_title_best(g.best_data)
	g.restart_race()
	var steps: int = 0
	while g.state == ST_RACE and steps < 3600:
		_autopilot_step(g)
		g.advance(1.0 / 60.0)
		steps += 1
	_ok("autopilot_reaches_result", g.state == ST_RESULT, "state=%d steps=%d dist=%.1f" % [g.state, steps, g.distance])
	_ok("autopilot_clean_run_no_hits", g.hits == 0, "hits=%d dist=%.1f" % [g.hits, g.distance])
	_ok("autopilot_collects_tokens", g.tokens >= 20, str(g.tokens))
	_ok("autopilot_finish_distance_600", abs(g.distance - 600.0) < 0.001, str(g.distance))
	_ok("autopilot_time_reasonable", g.finish_time > 33.0 and g.finish_time < 50.0, str(g.finish_time))
	_ok("result_state_ui", g.ui.result_root.visible and not g.ui.hud_root.visible)
	var res: Dictionary = g.result_data
	var exp_score: int = 1200 + g.tokens * Cfg.TOKEN_SCORE - g.hits * Cfg.HIT_PENALTY
	_ok("result_score_formula", int(res.get("score", -1)) == exp_score, "%s vs %d" % [str(res.get("score", -1)), exp_score])
	_ok("result_grade_consistent", str(res.get("grade", "?")) == Cfg.grade_for(int(res.get("score", 0)), g.hits))
	_ok("result_first_run_new_record", bool(res.get("new_record", false)) == true and int(g.best_data["best_score"]) == exp_score)
	_ok("save_file_written", FileAccess.file_exists(g.save_path))
	var loaded: Dictionary = g.load_best()
	_ok("save_roundtrip", int(loaded["best_score"]) == exp_score and str(loaded["best_grade"]) == str(res["grade"]) and abs(float(loaded["best_time"]) - float(res["time"])) < 0.01, str(loaded))
	print("  autopilot run: time=%.2fs tokens=%d hits=%d score=%d grade=%s" % [g.finish_time, g.tokens, g.hits, exp_score, str(res["grade"])])

	# ---------- 14. best record protection ----------
	var saved_best: int = int(g.best_data["best_score"])
	g.restart_race()
	g.debug_place_race(598.0, 1)
	g.tokens = 0
	g.hits = 2
	_sim_until(g, 600.0)
	_ok("low_run_reaches_result", g.state == ST_RESULT)
	_ok("low_run_score_1000", int(g.result_data.get("score", -1)) == 1000, str(g.result_data.get("score", -1)))
	_ok("low_run_grade_c", str(g.result_data.get("grade", "?")) == "C")
	_ok("lower_score_not_new_record", g.new_record == false and int(g.best_data["best_score"]) == saved_best, "best=%d saved=%d" % [int(g.best_data["best_score"]), saved_best])
	_ok("result_page_controls_exist", g.ui.result_root.visible)
	# synthetic S run that sets a new record
	g.best_data = {"best_score": 2000, "best_time": 45.0, "best_tokens": 40, "best_grade": "B", "best_hits": 0}
	g.save_best(g.best_data)
	g.restart_race()
	g.debug_place_race(598.0, 1)
	g.tokens = 80
	g.hits = 0
	_sim_until(g, 600.0)
	_ok("s_run_score_3200", int(g.result_data.get("score", -1)) == 3200, str(g.result_data.get("score", -1)))
	_ok("s_run_grade_s", str(g.result_data.get("grade", "?")) == "S")
	_ok("s_run_new_record", g.new_record == true and int(g.best_data["best_score"]) == 3200)
	var loaded2: Dictionary = g.load_best()
	_ok("s_run_persisted", int(loaded2["best_score"]) == 3200 and str(loaded2["best_grade"]) == "S")
	# Esc on result -> back to title
	g._input_key(KEY_ESCAPE)
	_ok("result_esc_returns_title", g.state == ST_TITLE and g.ui.title_root.visible and not g.ui.result_root.visible)
	# Enter on title -> race
	g._input_key(KEY_ENTER)
	_ok("title_enter_starts_race", g.state == ST_RACE)

	# ---------- 15. pause / resume ----------
	g.restart_race()
	_sim(g, 1.0)
	var d_pause0: float = g.distance
	var t_pause0: float = g.race_time
	g._input_key(KEY_ESCAPE)
	_ok("esc_opens_pause", g.state == ST_PAUSED and g.ui.pause_root.visible and g.ui.hud_root.visible)
	g.advance(0.5)
	g._process(0.5)
	_ok("pause_freezes_sim", g.distance == d_pause0 and g.race_time == t_pause0, "d=%.2f/%.2f t=%.2f/%.2f" % [g.distance, d_pause0, g.race_time, t_pause0])
	g.ui.resume_requested.emit()
	_ok("pause_resume_signal", g.state == ST_RACE and g.ui.hud_root.visible and not g.ui.pause_root.visible)
	_sim(g, 0.2)
	_ok("resume_advances_sim", g.distance > d_pause0 + 2.0, "d=%.2f" % g.distance)
	g.toggle_pause()
	g.ui.restart_requested.emit()
	_ok("pause_restart_signal_resets", g.state == ST_RACE and g.distance == 0.0 and g.race_time == 0.0 and not g.ui.pause_root.visible)
	g._input_key(KEY_ESCAPE)
	g._input_key(KEY_R)
	_ok("pause_r_restarts", g.state == ST_RACE and g.race_time == 0.0)
	g._input_key(KEY_ESCAPE)
	g._input_key(KEY_ESCAPE)
	_ok("pause_esc_resumes", g.state == ST_RACE and not g.ui.pause_root.visible)

	# ---------- 16. restart leaves no residue ----------
	var child_count_before: int = g.get_child_count()
	g.restart_race()
	g.restart_race()
	g.restart_race()
	_ok("restart_enters_race", g.state == ST_RACE)
	_ok("restart_zeroes_values", g.race_time == 0.0 and g.distance == 0.0 and g.tokens == 0 and g.hits == 0 and g.invuln_t == 0.0 and g.stumble_t == 0.0 and g.is_jumping == false and g.is_sliding == false and abs(g.player_x) < 0.001 and abs(g.player_z) < 0.001)
	_ok("restart_ui_clean", g.ui.hud_root.visible and not g.ui.title_root.visible and not g.ui.pause_root.visible and not g.ui.result_root.visible)
	var all_unresolved: bool = true
	for o in g.obstacles:
		if bool(o["resolved"]):
			all_unresolved = false
	_ok("restart_obstacles_reset", all_unresolved)
	var all_coins_reset: bool = true
	for c in g.coins:
		if bool(c["collected"]) or c["node"] == null or not (c["node"] as Node3D).visible:
			all_coins_reset = false
	_ok("restart_coins_reset", all_coins_reset)
	_ok("restart_no_new_nodes", g.get_child_count() == child_count_before, "%d vs %d" % [g.get_child_count(), child_count_before])
	for sig_nm in ["start_requested", "resume_requested", "restart_requested", "quit_requested", "title_requested"]:
		_ok("restart_signal_still_once_" + sig_nm, g.ui.get_signal_connection_list(sig_nm).size() == 1)
	_ok("restart_sfx_players_single_set", g.sfx.size() == 7 and _count_prefixed(g, "SFX_") == 7, str(_count_prefixed(g, "SFX_")))
	_ok("restart_bgm_single", _count_prefixed(g, "BGM") == 1)

	# ---------- 17. score / grade / time helpers ----------
	_ok("grade_s_requires_zero_hits", Cfg.grade_for(2800, 0) == "S" and Cfg.grade_for(2800, 1) == "A")
	_ok("grade_a_thresholds", Cfg.grade_for(2099, 0) == "B" and Cfg.grade_for(2100, 0) == "A")
	_ok("grade_b_thresholds", Cfg.grade_for(1499, 0) == "C" and Cfg.grade_for(1500, 0) == "B")
	_ok("fmt_time_examples", Cfg.fmt_time(41.23) == "00:41.23" and Cfg.fmt_time(0.0) == "00:00.00" and Cfg.fmt_time(125.5) == "02:05.50", Cfg.fmt_time(41.23))
	g.debug_place_race(1.0, 1)
	g.hits = 5
	g.tokens = 0
	_ok("score_clamped_to_zero", g.compute_score() == 0, str(g.compute_score()))

	# ---------- 18. roster data, assets, fonts ----------
	_ok("roster_six_heroes", Cfg.HERO_IDS.size() == 6 and Cfg.ROSTER.size() == 6, "%d/%d" % [Cfg.HERO_IDS.size(), Cfg.ROSTER.size()])
	var fields_ok: bool = true
	var glb_paths: Dictionary = {}
	for id in Cfg.HERO_IDS:
		var hd: Dictionary = Cfg.ROSTER.get(id, {})
		if hd.is_empty():
			fields_ok = false
			continue
		for fkey in ["id", "cn", "en", "title", "tagline", "trait"]:
			if not hd.has(fkey) or str(hd[fkey]) == "":
				fields_ok = false
		if str(hd.get("id", "")) != str(id):
			fields_ok = false
		if not (hd.get("color", null) is Color) or not (hd.get("accent", null) is Color):
			fields_ok = false
		if not (hd.get("mods", null) is Dictionary):
			fields_ok = false
		var gr: Dictionary = hd.get("grades", {})
		var br: Dictionary = hd.get("bars", {})
		for sk in Cfg.STAT_KEYS:
			if not gr.has(sk) or str(gr[sk]) == "":
				fields_ok = false
			if not br.has(sk) or int(br[sk]) < 1 or int(br[sk]) > 5:
				fields_ok = false
		glb_paths[str(Cfg.HERO_GLB.get(id, ""))] = true
	_ok("roster_fields_complete", fields_ok)
	_ok("roster_default_nova_no_mods", Cfg.HERO_DEFAULT == "nova" and Cfg.get_hero("nova")["mods"].is_empty())
	_ok("roster_helper_cycle", Cfg.hero_id_at(0) == "nova" and Cfg.hero_id_at(1) == "mira" and Cfg.hero_id_at(6) == "nova" and Cfg.hero_id_at(-1) == "echo")
	_ok("roster_helper_index", Cfg.hero_index("volt") == 4 and Cfg.hero_index("luna") == 3 and Cfg.hero_index("nope") == 0 and Cfg.get_hero("nope")["id"] == "nova")
	_ok("roster_glb_six_distinct_paths", glb_paths.size() == 6 and not glb_paths.has(""), str(glb_paths.size()))
	var glbs_ok: bool = true
	for id in Cfg.HERO_IDS:
		var gp: String = str(Cfg.HERO_GLB.get(id, ""))
		if not FileAccess.file_exists(gp) or g._load_glb(gp) == null:
			glbs_ok = false
	_ok("roster_glb_files_loadable_6", glbs_ok)
	var portraits_ok: bool = true
	for id in Cfg.HERO_IDS:
		var pp: String = Cfg.hero_portrait_path(id)
		if not FileAccess.file_exists(pp):
			portraits_ok = false
			continue
		var pimg: Image = Image.load_from_file(ProjectSettings.globalize_path(pp))
		if pimg == null or pimg.is_empty() or pimg.get_width() < 64 or pimg.get_height() < 64:
			portraits_ok = false
	_ok("roster_portraits_exist_6", portraits_ok)
	_ok("fonts_custom_cn_loaded", Fonts.is_custom_cn())
	_ok("fonts_custom_num_loaded", Fonts.is_custom_num())
	_ok("fonts_ui_uses_orbitron_and_zcool", g.ui.font_regular is FontFile and g.ui.font_bold is FontFile and g.ui.font_num is FontFile)

	# ---------- 19. hero select screen flow ----------
	for sig_nm in ["roster_requested", "hero_preview_requested", "hero_confirmed", "roster_cancelled"]:
		_ok("signal_single_connection_" + sig_nm, g.ui.get_signal_connection_list(sig_nm).size() == 1, str(g.ui.get_signal_connection_list(sig_nm).size()))
	_ok("roster_ui_six_cards", g.ui._sel_cards.size() == 6 and g.ui.select_root.get_node_or_null("Card_nova") != null and g.ui.select_root.get_node_or_null("Card_echo") != null, str(g.ui._sel_cards.size()))
	_ok("roster_ui_portraits_loaded", g.ui._sel_big_portrait.texture != null and (g.ui._sel_cards[0]["portrait"] as TextureRect).texture != null)
	_ok("roster_ui_stat_rows_5_segments", g.ui._sel_stat_rows.size() == 4 and (g.ui._sel_stat_rows[0]["segs"] as Array).size() == 5)
	g.debug_set_hero("nova", false)
	g._enter_title(true)
	var children_before_select: int = g.get_child_count()
	g._input_key(KEY_C)
	_ok("select_enter_from_title", g.state == ST_SELECT and g.ui.select_root.visible and not g.ui.title_root.visible and not g.ui.hud_root.visible)
	_ok("select_starts_on_saved_hero", g.ui.get_selected_hero_id() == "nova" and g.select_index == 0)
	g._input_key(KEY_RIGHT)
	_ok("select_right_steps_to_mira", g.ui.get_selected_hero_id() == "mira" and g.hero_id == "mira" and g.ui._sel_cn.text == "米拉", "%s/%s" % [g.ui.get_selected_hero_id(), g.hero_id])
	_ok("select_preview_swaps_rig_model", g.player_rig.has_hero_asset and g.player_rig.model_root.get_child_count() == 1 and g.player_rig.hero != null)
	_ok("select_preview_lights_hero_accent", g.player_rig.light.light_color.is_equal_approx(Cfg.get_hero("mira")["accent"]), str(g.player_rig.light.light_color))
	_ok("select_preview_no_node_leak", g.get_child_count() == children_before_select and g.player_rig.get_child_count() == 4, "%d/%d" % [g.get_child_count(), g.player_rig.get_child_count()])
	g._input_key(KEY_LEFT)
	_ok("select_left_back_to_nova", g.ui.get_selected_hero_id() == "nova" and g.hero_id == "nova")
	g._input_key(KEY_A)
	_ok("select_wraps_to_last_hero", g.ui.get_selected_hero_id() == "echo" and g.select_index == 5, "%s/%d" % [g.ui.get_selected_hero_id(), g.select_index])
	g._input_key(KEY_ESCAPE)
	_ok("select_cancel_returns_title", g.state == ST_TITLE and g.ui.title_root.visible and not g.ui.select_root.visible and g.hero_id == "nova", "state=%d hero=%s" % [g.state, g.hero_id])
	# click path: title button -> card click (preview) -> confirm
	g.ui.roster_requested.emit()
	_ok("select_roster_signal_enters", g.state == ST_SELECT and g.ui.select_root.visible)
	g.ui.hero_preview_requested.emit("luna")
	_ok("select_click_previews_hero", g.hero_id == "luna" and g.ui.get_selected_hero_id() == "luna" and g.ui._sel_cn.text == "露娜")
	g.ui.hero_confirmed.emit("luna")
	_ok("select_confirm_returns_title", g.state == ST_TITLE and g.ui.title_root.visible and g.hero_id == "luna" and g._saved_hero_id == "luna")
	_ok("select_confirm_updates_title_card", g.ui._title_hero_name.text == "露娜 LUNA", g.ui._title_hero_name.text)
	var scfg := ConfigFile.new()
	var serr: int = scfg.load(g.save_path)
	_ok("select_hero_saved_to_file", serr == OK and str(scfg.get_value("hero", "id", "")) == "luna", "err=%d id=%s" % [serr, str(scfg.get_value("hero", "id", ""))])
	_ok("select_confirm_keeps_best_record", int(scfg.get_value("record", "best_score", 0)) == 3200, str(scfg.get_value("record", "best_score", 0)))
	# simulate restart: force another hero in memory, reload from disk
	g.debug_set_hero("nova", false)
	var loaded_hero: Dictionary = g.load_best()
	_ok("select_save_roundtrip_reload", g.hero_id == "luna" and g._saved_hero_id == "luna" and int(loaded_hero["best_score"]) == 3200, "%s" % g.hero_id)
	g._enter_title(true)
	_ok("select_reloaded_title_shows_hero", g.ui._title_hero_name.text == "露娜 LUNA" and g.player_rig.light.light_color.is_equal_approx(Cfg.get_hero("luna")["accent"]))

	# ---------- 20. hero mods: static formulas ----------
	var nova_h: Dictionary = Cfg.get_hero("nova")
	_ok("mods_nova_formula_baseline", abs(Cfg.hero_base_speed(nova_h) - 13.0) < 0.0001 and abs(Cfg.hero_max_speed(nova_h) - 18.0) < 0.0001 and abs(Cfg.hero_ramp_pow(nova_h) - 1.1) < 0.0001 and abs(Cfg.hero_jump_height(nova_h) - 1.35) < 0.0001 and Cfg.hero_token_score(nova_h) == 25 and abs(Cfg.hero_stumble_time(nova_h) - 0.6) < 0.0001 and Cfg.hero_hit_penalty(nova_h) == 100)
	var mira_h: Dictionary = Cfg.get_hero("mira")
	_ok("mods_mira_jump_height_1_16", abs(Cfg.hero_jump_height(mira_h) - 1.35 * 1.16) < 0.0001 and abs(Cfg.hero_jump_height_at(mira_h, Cfg.JUMP_TIME * 0.5) - 1.35 * 1.16) < 0.0001, str(Cfg.hero_jump_height(mira_h)))
	var blaze_h: Dictionary = Cfg.get_hero("blaze")
	_ok("mods_blaze_speed_and_jump", abs(Cfg.hero_base_speed(blaze_h) - 14.0) < 0.0001 and abs(Cfg.hero_max_speed(blaze_h) - 19.2) < 0.0001 and abs(Cfg.hero_jump_height(blaze_h) - 1.35 * 0.96) < 0.0001)
	var luna_h: Dictionary = Cfg.get_hero("luna")
	_ok("mods_luna_token_score_40", Cfg.hero_token_score(luna_h) == 40 and Cfg.hero_base_speed(luna_h) == 13.0)
	var volt_h: Dictionary = Cfg.get_hero("volt")
	_ok("mods_volt_speed_ramp_082", abs(Cfg.hero_base_speed(volt_h) - 14.6) < 0.0001 and abs(Cfg.hero_max_speed(volt_h) - 18.2) < 0.0001 and abs(Cfg.hero_ramp_pow(volt_h) - 0.82) < 0.0001)
	var echo_h: Dictionary = Cfg.get_hero("echo")
	_ok("mods_echo_stumble_035_penalty_60", abs(Cfg.hero_stumble_time(echo_h) - 0.35) < 0.0001 and Cfg.hero_hit_penalty(echo_h) == 60)

	# ---------- 21. hero mods: live gameplay ----------
	# blaze: base speed 14.0 (+1.0) and higher top speed
	g.debug_set_hero("blaze", false)
	g.restart_race()
	_ok("runtime_blaze_reset_speed_14", abs(g.speed - 14.0) < 0.0001, str(g.speed))
	var d_b0: float = g.distance
	g.advance(0.1)
	var delta_blaze: float = g.distance - d_b0
	_ok("runtime_blaze_advances_faster", delta_blaze > 1.36 and delta_blaze < 1.46, str(delta_blaze))
	g.debug_place_race(600.0, 1)
	_ok("runtime_blaze_speed_uses_19_2", abs(g.speed - Cfg.hero_speed_at(blaze_h, 600.0, true)) < 0.0001 and g.speed > 19.0, str(g.speed))
	# mira: higher jump peak, still clears low_bar
	g.debug_set_hero("mira", false)
	g.debug_place_race(2.0, 1)
	g.try_jump()
	var peak_mira: float = 0.0
	var jm: int = 0
	var jump_t_mira: float = 0.0
	while g.is_jumping and jm < 100:
		g.advance(1.0 / 60.0)
		if g.player_y > peak_mira:
			peak_mira = g.player_y
		jump_t_mira += 1.0 / 60.0
		jm += 1
	_ok("runtime_mira_jump_peak_higher", abs(peak_mira - 1.35 * 1.16) < 0.05 and peak_mira > 1.50, str(peak_mira))
	_ok("runtime_mira_jump_duration_same", abs(jump_t_mira - 0.55) < 0.03, str(jump_t_mira))
	g.debug_place_race(50.0, 1)
	g.try_jump()
	_sim_until(g, 58.0)
	_ok("runtime_mira_low_bar_clears", g.hits == 0, "hits=%d" % g.hits)
	# luna: each Token worth 40
	g.debug_set_hero("luna", false)
	g.debug_place_race(15.0, 1)
	_sim_until(g, 29.0)
	_ok("runtime_luna_collects_4", g.tokens == 4, str(g.tokens))
	var exp_luna: int = int(floor(g.distance * Cfg.DIST_SCORE_SCALE)) + 4 * 40
	_ok("runtime_luna_token_score_40", g.compute_score() == exp_luna and g.compute_score() == int(floor(g.distance * Cfg.DIST_SCORE_SCALE)) + 4 * Cfg.TOKEN_SCORE + 60, "%d vs %d" % [g.compute_score(), exp_luna])
	# echo: shorter stumble (0.35s) and smaller hit penalty (60)
	g.debug_set_hero("echo", false)
	g.debug_place_race(10.0, 1)
	var d_e0: float = g.distance
	g.advance(0.1)
	var delta_echo_normal: float = g.distance - d_e0
	g.hits = 0
	g.invuln_t = 0.0
	g.stumble_t = 0.0
	var echo_hit: bool = g.register_hit(null)
	_ok("runtime_echo_stumble_035", echo_hit and abs(g.stumble_t - 0.35) < 0.001 and g.hits == 1, str(g.stumble_t))
	var exp_echo: int = max(0, int(floor(g.distance * Cfg.DIST_SCORE_SCALE)) - 60)
	_ok("runtime_echo_hit_penalty_60", g.compute_score() == exp_echo, "%d vs %d" % [g.compute_score(), exp_echo])
	var d_e1: float = g.distance
	g.advance(0.1)
	var delta_echo_slow: float = g.distance - d_e1
	_ok("runtime_echo_stumble_slows_speed", delta_echo_slow < delta_echo_normal * 0.55, "%f vs %f" % [delta_echo_slow, delta_echo_normal])
	g.advance(0.28)
	_ok("runtime_echo_stumble_ends_earlier", g.stumble_t == 0.0, str(g.stumble_t))
	# volt: base 14.6, steeper ramp curve, faster than nova at 200 m
	g.debug_set_hero("volt", false)
	g.restart_race()
	_ok("runtime_volt_reset_speed_14_6", abs(g.speed - 14.6) < 0.0001, str(g.speed))
	g.debug_place_race(200.0, 1)
	var exp_volt_speed: float = 14.6 + (18.2 - 14.6) * pow(200.0 / 600.0, 0.82)
	var nova_at_200: float = 13.0 + (18.0 - 13.0) * pow(200.0 / 600.0, 1.1)
	_ok("runtime_volt_ramp_curve_082", abs(g.speed - exp_volt_speed) < 0.0001 and g.speed > nova_at_200, "%.3f vs %.3f (nova %.3f)" % [g.speed, exp_volt_speed, nova_at_200])

	# ---------- 22. every hero can finish the course cleanly (autopilot) ----------
	for id in Cfg.HERO_IDS:
		g.debug_set_hero(id, false)
		g.best_data = g.default_best()
		g.restart_race()
		var hsteps: int = 0
		while g.state == ST_RACE and hsteps < 3600:
			_autopilot_step(g)
			g.advance(1.0 / 60.0)
			hsteps += 1
		_ok("hero_autopilot_clean_" + str(id), g.state == ST_RESULT and g.hits == 0 and abs(g.distance - 600.0) < 0.001, "state=%d hits=%d dist=%.1f t=%.2f steps=%d" % [g.state, g.hits, g.distance, g.finish_time, hsteps])
		print("  hero %s autopilot: time=%.2fs tokens=%d hits=%d score=%d grade=%s" % [id, g.finish_time, g.tokens, g.hits, int(g.result_data.get("score", 0)), str(g.result_data.get("grade", "?"))])
	# restore default hero before round-2 sections
	g.debug_set_hero("nova", false)

	# ---------- 23. items: layout, pickup, effects ----------
	g.debug_set_hero("nova", false)
	g.debug_set_mode("classic", false)
	g.restart_race()
	_ok("items_layout_13", g.items.size() == 13 and Cfg.ITEM_LAYOUT.size() == 13 and g.items.size() == Cfg.ITEM_LAYOUT.size(), str(g.items.size()))
	var it_types: Dictionary = {}
	var it_distinct: bool = true
	var it_legacy_safe: bool = true
	var prev_id: float = -1.0
	for it in g.items:
		it_types[str(it["type"])] = true
		var idv: float = float(it["d"])
		if idv <= prev_id:
			it_distinct = false
		prev_id = idv
		if idv >= 596.0 or (idv >= 15.0 and idv <= 29.0) or (idv >= 50.0 and idv <= 60.0) or (idv >= 131.0 and idv <= 137.5):
			it_legacy_safe = false
	_ok("items_all_four_types", it_types.size() == 4 and it_types.has("magnet") and it_types.has("shield") and it_types.has("boost") and it_types.has("double_jump"), str(it_types.size()))
	_ok("items_sorted_unique_legacy_safe", it_distinct and it_legacy_safe)
	_ok("items_have_visible_nodes", g.items[0]["node"] != null and g.items[0]["node"].visible and g.items[0]["taken"] == false)
	# pickup magnet at 70 m (lane 1)
	g.debug_place_race(67.0, 1)
	_sim_until(g, 72.0)
	_ok("items_magnet_pickup", g.magnet_t > 0.0 and g.magnet_t <= Cfg.MAGNET_TIME and bool(g.items[0]["taken"]) and not (g.items[0]["node"] as Node3D).visible, "magnet_t=%.2f" % g.magnet_t)
	_ok("items_buff_text_magnet", g._buffs_text().contains("磁铁"), g._buffs_text())
	# magnet pulls coins from an adjacent lane (radius 3.5 m)
	g.debug_place_race(86.0, 0)
	g.magnet_t = Cfg.MAGNET_TIME
	_sim_until(g, 92.0)
	_ok("items_magnet_pulls_adjacent_lane_coins", g.tokens >= 2, "tokens=%d" % g.tokens)
	# shield absorbs one obstacle hit without penalty
	g.debug_place_race(50.0, 1)
	g.shield_active = 1
	_sim_until(g, 56.5)
	_ok("items_shield_absorbs_hit", g.hits == 0 and g.shield_active == 0 and g.combo == 0, "hits=%d shield=%d" % [g.hits, g.shield_active])
	_ok("items_shield_no_penalty", g.compute_score() == int(floor(g.distance * Cfg.DIST_SCORE_SCALE)), "%d vs %d" % [g.compute_score(), int(floor(g.distance * Cfg.DIST_SCORE_SCALE))])
	_ok("items_shield_break_feedback", g.shield_break_t > 0.0 and g.invuln_t > 0.0, "break=%.2f inv=%.2f" % [g.shield_break_t, g.invuln_t])
	# boost: +25 % speed and smashes low barriers
	g.debug_place_race(10.0, 1)
	g.boost_t = Cfg.BOOST_TIME
	var d_bst0: float = g.distance
	g.advance(0.1)
	var delta_boost: float = g.distance - d_bst0
	var exp_boost_speed: float = Cfg.hero_speed_at(Cfg.get_hero("nova"), 10.0, false) * Cfg.BOOST_MUL
	_ok("items_boost_speed_x125", delta_boost > 1.58 and delta_boost < 1.68 and abs(g.speed - exp_boost_speed) < 0.01 and abs(delta_boost - exp_boost_speed * 0.1) < 0.01, "delta=%.3f speed=%.3f exp=%.3f" % [delta_boost, g.speed, exp_boost_speed])
	g.debug_place_race(50.0, 1)
	g.boost_t = Cfg.BOOST_TIME
	_sim_until(g, 56.5)
	var ob_lb_boost: Dictionary = _find_obs(g, 55.0, 1)
	_ok("items_boost_smashes_low_bar", g.hits == 0 and bool(ob_lb_boost.get("smashed", false)), "hits=%d smashed=%s" % [g.hits, str(ob_lb_boost.get("smashed", false))])
	_ok("items_boost_smashed_node_hidden", ob_lb_boost["node"] != null and not (ob_lb_boost["node"] as Node3D).visible)
	# double jump: one extra mid-air jump, ignored when out of charges, refreshed on landing
	g.debug_place_race(2.0, 1)
	g.double_jump_t = Cfg.DOUBLE_JUMP_TIME
	g.air_jumps_left = 1
	g.try_jump()
	for i in 10:
		g.advance(1.0 / 60.0)
	g.try_jump()
	_ok("items_double_jump_midair_allowed", g.is_jumping and g.jump_t == 0.0 and g.air_jumps_left == 0, "air=%d" % g.air_jumps_left)
	g.advance(1.0 / 60.0)
	var jt_before: float = g.jump_t
	g.try_jump()
	_ok("items_double_jump_third_rejected", g.air_jumps_left == 0 and abs(g.jump_t - jt_before) < 0.0001, "jt=%.3f/%.3f" % [g.jump_t, jt_before])
	var peak_dj: float = g.player_y
	var dj_steps: int = 0
	while g.is_jumping and dj_steps < 200:
		g.advance(1.0 / 60.0)
		dj_steps += 1
		if g.player_y > peak_dj:
			peak_dj = g.player_y
	_ok("items_double_jump_peak_higher", peak_dj > 2.1, "peak=%.2f" % peak_dj)
	_ok("items_double_jump_land_resets", not g.is_jumping and g.player_y == 0.0 and g.air_jumps_left == 1, "air=%d" % g.air_jumps_left)
	g.try_jump()
	for i in 8:
		g.advance(1.0 / 60.0)
	g.try_jump()
	_ok("items_double_jump_available_next_jump", g.is_jumping and g.air_jumps_left == 0 and g.jump_t == 0.0)
	# item pickup + restart resets every buff
	g.debug_set_mode("classic", false)
	g.debug_place_race(69.0, 1)
	_sim_until(g, 71.5)
	_ok("items_pickup_before_restart", bool(g.items[0]["taken"]) and g.magnet_t > 0.0)
	g.restart_race()
	_ok("items_reset_on_restart", g.magnet_t == 0.0 and g.shield_active == 0 and g.boost_t == 0.0 and g.double_jump_t == 0.0 and g.combo == 0 and g.bonus_score == 0 and not bool(g.items[0]["taken"]) and (g.items[0]["node"] as Node3D).visible)

	# ---------- 24. combo scoring / perfect judgement ----------
	g.debug_set_hero("nova", false)
	g.debug_set_mode("classic", false)
	g.debug_place_race(2.0, 1)
	for i in 5:
		g.debug_collect_coin(i)
	_ok("combo_classic_counts_no_score", g.tokens == 5 and g.combo == 5 and g.combo_max == 5 and g.combo_t > 0.0 and g.combo_bonus_total == 50 and g.bonus_score == 0, "combo=%d bonus=%d" % [g.combo, g.bonus_score])
	_ok("combo_classic_score_legacy_formula", g.compute_score() == int(floor(g.distance * Cfg.DIST_SCORE_SCALE)) + 5 * Cfg.TOKEN_SCORE, str(g.compute_score()))
	# luna (Token x1.6) + combo bonus 80 in time_trial: multiplier stacks
	g.debug_set_hero("luna", false)
	g.debug_set_mode("time_trial", false)
	g.debug_place_race(2.0, 1)
	for i in 5:
		g.debug_collect_coin(i)
	var exp_luna_combo: int = int(floor(g.distance * Cfg.DIST_SCORE_SCALE)) + 5 * 40 + 80
	_ok("combo_luna_bonus_80_stacks", g.combo_bonus_total == 80 and g.bonus_score == 80 and g.compute_score() == exp_luna_combo, "bonus=%d score=%d exp=%d" % [g.bonus_score, g.compute_score(), exp_luna_combo])
	for i in range(5, 10):
		g.debug_collect_coin(i)
	_ok("combo_every_5_adds_bonus", g.combo == 10 and g.combo_bonus_total == 160 and g.bonus_score == 160 and g.compute_score() == int(floor(g.distance * Cfg.DIST_SCORE_SCALE)) + 10 * 40 + 160, "combo=%d bonus=%d" % [g.combo, g.bonus_score])
	# combo window expiry
	g.debug_place_race(2.0, 1)
	g.combo = 4
	g.combo_t = 0.05
	g.advance(0.1)
	_ok("combo_timer_expires", g.combo == 0 and g.combo_t == 0.0)
	# hit clears combo
	g.debug_set_mode("time_trial", false)
	g.debug_place_race(2.0, 1)
	for i in 5:
		g.debug_collect_coin(i)
	g.register_hit(null)
	_ok("combo_hit_clears", g.combo == 0 and g.combo_t == 0.0 and g.hits == 1)
	# perfect jump in window -> PERFECT + 75 and 5 arc coins trigger a +50 combo bonus
	g.debug_set_hero("nova", false)
	g.debug_set_mode("time_trial", false)
	g.debug_place_race(50.0, 1)
	g.try_jump()
	_sim_until(g, 57.0)
	_ok("perfect_jump_detected", g.hits == 0 and bool(g.perfect_done["jump"]) and g.perfect_count == 1, "hits=%d pj=%s" % [g.hits, str(g.perfect_done["jump"])])
	_ok("perfect_jump_bonus_75", g.perfect_bonus_total == 75 and g.combo_bonus_total == 50 and g.bonus_score == 125 and g.tokens == 5, "bonus=%d perfect=%d combo=%d tokens=%d" % [g.bonus_score, g.perfect_bonus_total, g.combo_bonus_total, g.tokens])
	_ok("perfect_popup_shown", g.ui._lbl_perfect.text.contains("PERFECT") and g.ui._lbl_perfect.visible, g.ui._lbl_perfect.text)
	# same run: jump at the 175 m low_bar in lane 0 -> perfect jump only once per race
	for o in g.obstacles:
		if float(o["d"]) < 169.5:
			o["resolved"] = true
	g.player_z = -170.0
	g.distance = 170.0
	g.player_x = float(Cfg.LANES[0])
	g.target_lane = 0
	g.lane = 0
	g.is_jumping = false
	g.jump_t = 0.0
	g.player_y = 0.0
	g.try_jump()
	_sim_until(g, 177.0)
	# 175 m lane 0 also has a 5-coin arc, so a second combo milestone (+50) lands but no second perfect bonus
	_ok("perfect_jump_only_once_per_race", g.hits == 0 and bool(g.perfect_done["jump"]) and g.perfect_count == 1 and g.perfect_bonus_total == 75 and g.combo_bonus_total == 100 and g.bonus_score == 175, "hits=%d bonus=%d perfect=%d combo=%d count=%d" % [g.hits, g.bonus_score, g.perfect_bonus_total, g.combo_bonus_total, g.perfect_count])
	# perfect slide (gap 6 m -> slide_gate at 135)
	g.debug_place_race(129.0, 1)
	g.try_slide()
	_sim_until(g, 138.0)
	_ok("perfect_slide_detected", g.hits == 0 and bool(g.perfect_done["slide"]) and g.perfect_bonus_total == 75 and g.bonus_score == 75, "hits=%d slide=%s bonus=%d" % [g.hits, str(g.perfect_done["slide"]), g.bonus_score])
	# perfect lane change (gap 6 m -> high_wall at 95 in lane 0)
	g.debug_place_race(89.0, 0)
	g.change_lane(1)
	_ok("perfect_lane_armed", g.pending_lane_d > 0.0 and g.target_lane == 1)
	_sim_until(g, 99.0)
	_ok("perfect_lane_detected", g.hits == 0 and bool(g.perfect_done["lane"]) and g.bonus_score == 60 and g.perfect_bonus_total == 60, "hits=%d lane=%s bonus=%d" % [g.hits, str(g.perfect_done["lane"]), g.bonus_score])
	# jump outside the window (too late, gap 1.7 m) clears but is not PERFECT
	g.debug_place_race(53.3, 1)
	g.try_jump()
	_sim_until(g, 58.5)
	_ok("perfect_window_too_late_no_award", g.hits == 0 and not bool(g.perfect_done["jump"]) and g.bonus_score == 0, "hits=%d bonus=%d" % [g.hits, g.bonus_score])
	# classic: PERFECT popup still shows but legacy score is unchanged
	g.debug_set_mode("classic", false)
	g.debug_place_race(50.0, 1)
	g.try_jump()
	_sim_until(g, 57.0)
	_ok("perfect_classic_popup_without_score", bool(g.perfect_done["jump"]) and g.bonus_score == 0 and g.compute_score() == int(floor(g.distance * Cfg.DIST_SCORE_SCALE)) + g.tokens * Cfg.TOKEN_SCORE, "bonus=%d score=%d" % [g.bonus_score, g.compute_score()])

	# ---------- 25. ghost recording / storage / playback ----------
	var gda: DirAccess = DirAccess.open("user://")
	if gda != null and gda.file_exists(g.ghost_path.get_file()):
		gda.remove(g.ghost_path.get_file())
	g.debug_set_hero("nova", false)
	g.debug_set_mode("classic", false)
	g.debug_place_race(10.0, 1)
	_sim(g, 1.0)
	_ok("ghost_records_keyframes", g.ghost_keys.size() >= 10 * Cfg.GHOST_STRIDE and g.ghost_keys.size() % Cfg.GHOST_STRIDE == 0, "floats=%d" % g.ghost_keys.size())
	var test_keys := PackedFloat32Array()
	for i in 30:
		test_keys.append(float(i) * 0.1)
		test_keys.append(0.0)
		test_keys.append(0.0)
		test_keys.append(-float(i) * 1.7)
		test_keys.append(1.0 if i % 10 == 5 else 0.0)
	var gerr: int = g.save_ghost("classic", "nova", 2.9, 1234, 51.0, test_keys)
	var gld: Dictionary = g.load_ghost("classic")
	_ok("ghost_save_load_roundtrip", gerr == OK and not gld.is_empty() and int(gld["count"]) == 30 and str(gld["hero"]) == "nova" and int(gld["ver"]) == Cfg.GHOST_VERSION, "err=%d" % gerr)
	var gkeys: PackedFloat32Array = gld.get("keys", PackedFloat32Array())
	_ok("ghost_loaded_keys_match", gkeys.size() == 150 and abs(gkeys[8] - (-1.7)) < 0.001 and abs(gkeys[29] - 1.0) < 0.001, "size=%d" % gkeys.size())
	_ok("ghost_mode_isolation", g.load_ghost("time_trial").is_empty() and g.load_ghost("endless").is_empty())
	var big_keys := PackedFloat32Array()
	for i in 3200:
		big_keys.append(float(i) * 0.1)
		big_keys.append(0.0)
		big_keys.append(0.0)
		big_keys.append(-float(i))
		big_keys.append(0.0)
	g.save_ghost("endless", "nova", 320.0, 0, 3200.0, big_keys)
	var gbig: Dictionary = g.load_ghost("endless")
	_ok("ghost_size_capped", not gbig.is_empty() and int(gbig["count"]) == Cfg.GHOST_MAX_FRAMES, "count=%d" % int(gbig.get("count", -1)))
	var fbad := FileAccess.open(g.ghost_path, FileAccess.WRITE)
	fbad.store_string("<<< not a config file >>>")
	fbad.close()
	_ok("ghost_corrupt_file_ignored", g.load_ghost("classic").is_empty())
	var cbad := ConfigFile.new()
	cbad.set_value("classic", "ver", 999)
	cbad.set_value("classic", "keys", test_keys)
	cbad.save(g.ghost_path)
	_ok("ghost_wrong_version_ignored", g.load_ghost("classic").is_empty())
	var codd := ConfigFile.new()
	codd.set_value("classic", "ver", Cfg.GHOST_VERSION)
	codd.set_value("classic", "keys", PackedFloat32Array([0.0, 0.0, 0.0]))
	codd.save(g.ghost_path)
	_ok("ghost_bad_stride_ignored", g.load_ghost("classic").is_empty())
	# valid ghost restored; playback picks the frame and the slide pose
	g.save_ghost("classic", "nova", 2.9, 1234, 51.0, test_keys)
	g.debug_set_mode("classic", false)
	g.debug_place_race(20.0, 0)
	g.race_time = 0.5
	g.refresh_visuals(0.0, true)
	_ok("ghost_playback_visible", g.ghost_root.visible and g.ghost_model != null)
	_ok("ghost_playback_position", abs(g.ghost_root.position.z - (-8.5)) < 0.05 and abs(g.ghost_root.position.x) < 0.01, "pos=%s" % str(g.ghost_root.position))
	_ok("ghost_playback_slide_pose", g.ghost_model != null and abs(g.ghost_model.scale.y - 0.55) < 0.01, str(g.ghost_model.scale.y if g.ghost_model != null else 0.0))
	g.ghost_enabled = false
	g.refresh_visuals(0.0, true)
	_ok("ghost_toggle_hides", not g.ghost_root.visible)
	g.toggle_ghost()
	_ok("ghost_toggle_persists", g.ghost_enabled == true and g.ui._btn_pause_ghost.text.contains("开"), g.ui._btn_pause_ghost.text)
	# finishing a better classic run auto-saves its ghost
	g.debug_place_race(560.0, 0)
	g.tokens = 10
	g.hits = 0
	_sim_until(g, 600.0)
	var gauto: Dictionary = g.load_ghost("classic")
	_ok("ghost_autosaved_on_finish", g.state == ST_RESULT and not gauto.is_empty() and int(gauto["score"]) == int(g.result_data["score"]) and int(gauto["count"]) > 10, "score=%d count=%d" % [int(gauto.get("score", -1)), int(gauto.get("count", -1))])

	# ---------- 26. modes data / UI / save ----------
	_ok("modes_three_defined", Cfg.MODE_IDS.size() == 3 and Cfg.MODES.size() == 3 and Cfg.MODE_DEFAULT == "classic")
	var modes_fields_ok: bool = true
	for id in Cfg.MODE_IDS:
		var md: Dictionary = Cfg.MODES.get(id, {})
		if md.is_empty():
			modes_fields_ok = false
			continue
		for k in ["id", "cn", "en", "tagline", "desc", "rule1", "rule2", "rule3", "color"]:
			if not md.has(k) or str(md[k]) == "":
				modes_fields_ok = false
	_ok("modes_fields_complete", modes_fields_ok)
	var mc0: Dictionary = Cfg.get_mode("classic")
	var mt0: Dictionary = Cfg.get_mode("time_trial")
	var me0: Dictionary = Cfg.get_mode("endless")
	_ok("modes_rules_flags", mc0["endless"] == false and mc0["combo_bonus"] == false and mc0["perfect_bonus"] == false and abs(float(mt0["target_time"]) - 36.0) < 0.001 and mt0["combo_bonus"] == true and me0["endless"] == true and int(me0["max_hits"]) == 3)
	_ok("modes_helpers", Cfg.mode_id_at(0) == "classic" and Cfg.mode_id_at(2) == "endless" and Cfg.mode_id_at(3) == "classic" and Cfg.mode_id_at(-1) == "endless" and Cfg.mode_index("time_trial") == 1 and Cfg.mode_index("nope") == 0 and Cfg.get_mode("nope")["id"] == "classic")
	for sig_nm in ["mode_screen_requested", "mode_preview_requested", "mode_confirmed", "mode_cancelled", "ghost_toggle_requested", "end_race_requested"]:
		_ok("signal_single_connection_" + sig_nm, g.ui.get_signal_connection_list(sig_nm).size() == 1, str(g.ui.get_signal_connection_list(sig_nm).size()))
	_ok("modes_ui_three_cards", g.ui._mode_cards.size() == 3 and g.ui.mode_root.get_node_or_null("ModeCard_classic") != null and g.ui.mode_root.get_node_or_null("ModeCard_endless") != null)
	g.debug_set_mode("classic", false)
	g.debug_set_hero("nova", false)
	g._enter_title(true)
	g._input_key(KEY_M)
	_ok("mode_select_enter", g.state == ST_MODESELECT and g.ui.mode_root.visible and not g.ui.title_root.visible, "state=%d" % g.state)
	_ok("mode_select_starts_current", g.ui.get_selected_mode_id() == "classic" and g.mode_select_index == 0)
	g._input_key(KEY_RIGHT)
	_ok("mode_select_right_to_tt", g.ui.get_selected_mode_id() == "time_trial" and g.mode_id == "time_trial" and g.mode["cn"] == "计时挑战")
	g.ui.mode_preview_requested.emit("endless")
	_ok("mode_click_preview_endless", g.ui.get_selected_mode_id() == "endless" and g.mode_id == "endless")
	g.ui.mode_confirmed.emit("endless")
	_ok("mode_confirm_returns_title", g.state == ST_TITLE and g.mode_id == "endless" and g.ui.title_root.visible)
	var mcfg := ConfigFile.new()
	var merr: int = mcfg.load(g.save_path)
	_ok("mode_saved_to_file", merr == OK and str(mcfg.get_value("mode", "id", "")) == "endless")
	g._input_key(KEY_M)
	g._input_key(KEY_LEFT)
	_ok("mode_preview_changed", g.mode_id == "time_trial")
	g._input_key(KEY_ESCAPE)
	_ok("mode_cancel_reverts", g.state == ST_TITLE and g.mode_id == "endless")

	# ---------- 27. time trial mode ----------
	_ok("time_trial_grade_boundaries", Cfg.time_trial_grade(35.0) == "S" and Cfg.time_trial_grade(36.0) == "S" and Cfg.time_trial_grade(36.01) == "A" and Cfg.time_trial_grade(39.0) == "A" and Cfg.time_trial_grade(39.01) == "B" and Cfg.time_trial_grade(43.0) == "B" and Cfg.time_trial_grade(43.01) == "C")
	g.debug_set_hero("nova", false)
	g.debug_set_mode("time_trial", false)
	g.tt_best_time = 0.0
	g.tt_best_grade = "-"
	g.restart_race()
	_ok("time_trial_starts_race", g.state == ST_RACE and g.mode_id == "time_trial")
	g.debug_place_race(599.9, 1)
	g.race_time = 35.0
	g.tokens = 20
	g.advance(1.0 / 60.0)
	_ok("time_trial_finish_reached", g.state == ST_RESULT, "state=%d d=%.2f" % [g.state, g.distance])
	var tt_t: float = 35.0 + 1.0 / 60.0
	_ok("time_trial_s_grade", str(g.result_data.get("grade", "?")) == "S" and abs(float(g.result_data.get("time", 0.0)) - tt_t) < 0.02, "grade=%s time=%.3f" % [str(g.result_data.get("grade", "?")), float(g.result_data.get("time", 0.0))])
	_ok("time_trial_target_hit_flag", bool(g.result_data.get("target_hit", false)) == true and abs(float(g.result_data.get("target_time", 0.0)) - 36.0) < 0.001)
	_ok("time_trial_new_record", g.new_record == true and abs(g.tt_best_time - tt_t) < 0.02 and g.tt_best_grade == "S")
	var tcfg := ConfigFile.new()
	var terr: int = tcfg.load(g.save_path)
	_ok("time_trial_best_persisted", terr == OK and abs(float(tcfg.get_value("time_trial", "best_time", 0.0)) - g.tt_best_time) < 0.001 and str(tcfg.get_value("time_trial", "best_grade", "")) == "S")
	_ok("time_trial_result_ui_target", g.ui._lbl_res_sub.text.contains("目标") and g.ui._lbl_res_sub.text.contains("达成"), g.ui._lbl_res_sub.text)
	g.debug_place_race(599.9, 1)
	g.race_time = 40.0
	g.advance(1.0 / 60.0)
	_ok("time_trial_slower_run_b_grade", g.state == ST_RESULT and str(g.result_data.get("grade", "?")) == "B" and bool(g.result_data.get("target_hit", true)) == false and g.new_record == false, "grade=%s" % str(g.result_data.get("grade", "?")))
	_ok("time_trial_best_not_overwritten", abs(g.tt_best_time - tt_t) < 0.02 and g.tt_best_grade == "S")

	# ---------- 28. endless mode ----------
	_ok("endless_grade_boundaries", Cfg.endless_grade(599.0) == "C" and Cfg.endless_grade(600.0) == "B" and Cfg.endless_grade(900.0) == "A" and Cfg.endless_grade(1200.0) == "S")
	g.debug_set_hero("nova", false)
	g.debug_set_mode("endless", false)
	g.endless_best_dist = 0.0
	g.endless_best_grade = "-"
	g.restart_race()
	_ok("endless_starts_race", g.state == ST_RACE and g.mode_id == "endless" and g.obstacles.size() == 28 and g.coins.size() == 94 and g.items.size() == 13, "%d/%d/%d" % [g.obstacles.size(), g.coins.size(), g.items.size()])
	var esteps: int = 0
	while g.distance < 760.0 and g.state == ST_RACE and esteps < 6000:
		_autopilot_step(g)
		g.advance(1.0 / 60.0)
		esteps += 1
	_ok("endless_continues_past_600", g.state == ST_RACE and g.distance >= 760.0 and g.hits == 0, "state=%d dist=%.1f hits=%d steps=%d" % [g.state, g.distance, g.hits, esteps])
	_ok("endless_extends_layout", g.obstacles.size() > 28 and g.coins.size() > 94 and g.items.size() > 13, "obs=%d coins=%d items=%d" % [g.obstacles.size(), g.coins.size(), g.items.size()])
	_ok("endless_lap2_offsets", g.obstacles.size() >= 56 and float(g.obstacles[28]["d"]) >= 655.0 and float(g.obstacles[28]["d"]) <= 700.0, "d=%.1f" % float(g.obstacles[28]["d"]) if g.obstacles.size() > 28 else "short")
	g.debug_place_race(50.0, 1)
	g.hits = 2
	_sim_until(g, 57.0)
	_ok("endless_ends_at_3_hits", g.state == ST_RESULT and str(g.result_data.get("mode", "")) == "endless" and g.hits == 3, "state=%d hits=%d" % [g.state, g.hits])
	var end_dist: float = float(g.result_data.get("distance", 0.0))
	_ok("endless_result_distance_grade", end_dist >= 55.0 and end_dist < 58.0 and str(g.result_data.get("grade", "")) == Cfg.endless_grade(end_dist), "dist=%.2f grade=%s" % [end_dist, str(g.result_data.get("grade", ""))])
	_ok("endless_best_dist_saved", abs(g.endless_best_dist - end_dist) < 0.01 and g.endless_best_grade == str(g.result_data.get("grade", "")))
	g.restart_race()
	_ok("endless_restart_trims_nodes", g.state == ST_RACE and g.obstacles.size() == 28 and g.coins.size() == 94 and g.items.size() == 13, "%d/%d/%d" % [g.obstacles.size(), g.coins.size(), g.items.size()])
	g.debug_place_race(120.0, 1)
	g.toggle_pause()
	_ok("endless_pause_has_end_button", g.state == ST_PAUSED and g.ui._btn_pause_end.visible)
	g._input_key(KEY_E)
	_ok("endless_manual_end_from_pause", g.state == ST_RESULT and str(g.result_data.get("mode", "")) == "endless" and str(g.result_data.get("ended_by", "")) == "manual" and abs(float(g.result_data.get("distance", 0.0)) - 120.0) < 2.0, "state=%d by=%s" % [g.state, str(g.result_data.get("ended_by", ""))])
	_ok("endless_best_updated_manual", g.endless_best_dist >= 120.0)

	# ---------- 29. save compatibility & roundtrip ----------
	var legacy := ConfigFile.new()
	legacy.set_value("record", "best_score", 2100)
	legacy.set_value("record", "best_time", 39.0)
	legacy.set_value("record", "best_tokens", 30)
	legacy.set_value("record", "best_grade", "A")
	legacy.set_value("record", "best_hits", 1)
	legacy.save(g.save_path)
	var leg: Dictionary = g.load_best()
	_ok("save_legacy_defaults", int(leg["best_score"]) == 2100 and g.mode_id == "classic" and g.ghost_enabled == true and g.tt_best_time == 0.0 and g.endless_best_dist == 0.0 and g.hero_id == "nova")
	g.debug_set_hero("echo", false)
	g.mode_id = "endless"
	g.tt_best_time = 35.5
	g.tt_best_grade = "S"
	g.endless_best_dist = 888.0
	g.endless_best_grade = "B"
	g.ghost_enabled = false
	g.save_mode("endless")
	var wout := ConfigFile.new()
	wout.load(g.save_path)
	_ok("save_writes_all_sections", str(wout.get_value("mode", "id", "")) == "endless" and str(wout.get_value("hero", "id", "")) == "echo" and int(wout.get_value("record", "best_score", 0)) == 2100 and abs(float(wout.get_value("time_trial", "best_time", 0.0)) - 35.5) < 0.001 and abs(float(wout.get_value("endless", "best_dist", 0.0)) - 888.0) < 0.001 and bool(wout.get_value("settings", "ghost", true)) == false)
	g.mode_id = "classic"
	g.ghost_enabled = true
	g.tt_best_time = 0.0
	g.endless_best_dist = 0.0
	g.load_best()
	_ok("save_full_roundtrip_reload", g.mode_id == "endless" and g.hero_id == "echo" and g.ghost_enabled == false and abs(g.tt_best_time - 35.5) < 0.001 and abs(g.endless_best_dist - 888.0) < 0.001 and int(g.best_data["best_score"]) == 2100)
	var badcfg := ConfigFile.new()
	badcfg.set_value("hero", "id", "ghost_user")
	badcfg.set_value("mode", "id", "nightmare")
	badcfg.set_value("record", "best_score", 100)
	badcfg.save(g.save_path)
	g.load_best()
	_ok("save_invalid_ids_fallback", g.hero_id == "nova" and g.mode_id == "classic" and g.mode["id"] == "classic")

	# ---------- 30. audio: 15 wav, 3 bgm sectors, settings, hooks ----------
	var wav_names: Array = ["jump", "coin", "hit", "slide", "start", "dash", "finish", "magnet", "shield_break", "boost", "double_jump", "perfect", "ghost", "mode_switch", "record"]
	var wav_all_exist: bool = true
	var wav_hdr_ok: bool = true
	var wav_dur_ok: bool = true
	var wav_size_ok: bool = true
	var wav_loaded: Array = []
	for wn in wav_names:
		var wp: String = "res://audio/sfx/%s.wav" % str(wn)
		if not FileAccess.file_exists(wp):
			wav_all_exist = false
			continue
		var wstream: AudioStreamWAV = AudioStreamWAV.load_from_file(wp)
		if wstream == null:
			wav_hdr_ok = false
			continue
		wav_loaded.append(wstream)
		var wlen: float = wstream.get_length()
		if wstream.format != AudioStreamWAV.FORMAT_16_BITS or not wstream.stereo or wstream.mix_rate != 48000 or wstream.data.size() < 10000:
			wav_hdr_ok = false
		if wlen <= 0.2 or wlen > 2.0:
			wav_dur_ok = false
		var fwf := FileAccess.open(wp, FileAccess.READ)
		var fsz: int = 0 if fwf == null else fwf.get_length()
		if fwf != null:
			fwf.close()
		if fsz < 50000 or fsz > 600000:
			wav_size_ok = false
	_ok("audio_wav_15_files_exist", wav_all_exist and wav_loaded.size() == 15, "%d" % wav_loaded.size())
	_ok("audio_wav_headers_48k_stereo_16bit", wav_hdr_ok)
	_ok("audio_wav_durations_under_2s", wav_dur_ok)
	_ok("audio_wav_sizes_reasonable", wav_size_ok)
	_ok("audio_original_7_players_kept", g.sfx.size() == 7)
	var w_new_names: Array = ["magnet", "shield_break", "boost", "double_jump", "perfect", "ghost", "mode_switch", "record"]
	var new_loaded_ok: bool = g.sfx_new.size() == 8
	for wn2 in w_new_names:
		var pl2: AudioStreamPlayer = g.sfx_new.get(wn2)
		if pl2 == null or pl2.stream == null:
			new_loaded_ok = false
	_ok("audio_new_8_players_loaded", new_loaded_ok)
	_ok("audio_player_node_counts", _count_prefixed(g, "SFX_") == 7 and _count_prefixed(g, "SFX2_") == 8 and _count_prefixed(g, "BGM") == 1, "%d/%d/%d" % [_count_prefixed(g, "SFX_"), _count_prefixed(g, "SFX2_"), _count_prefixed(g, "BGM")])
	var bgm_files_ok: bool = true
	var bgm_loop_ok: bool = true
	var bgm_len_ok: bool = true
	for key in ["sector1", "sector2", "sector3"]:
		if not g._bgm_streams.has(key):
			bgm_files_ok = false
			continue
		var bs: AudioStreamOggVorbis = g._bgm_streams[key]
		if bs == null:
			bgm_files_ok = false
			continue
		if not bs.loop:
			bgm_loop_ok = false
		var bl: float = bs.get_length()
		if bl < 26.0 or bl > 30.0:
			bgm_len_ok = false
	_ok("audio_bgm_three_streams_loaded", bgm_files_ok and g._bgm_streams.size() == 3)
	_ok("audio_bgm_all_loop_enabled", bgm_loop_ok)
	_ok("audio_bgm_durations_about_28s", bgm_len_ok)
	var bgm_sizes_ok: bool = true
	for bfile in ["neon_dash_bgm.ogg", "neon_dash_bgm_sector2.ogg", "neon_dash_bgm_sector3.ogg"]:
		var bpath: String = "res://audio/music/%s" % str(bfile)
		if not FileAccess.file_exists(bpath):
			bgm_sizes_ok = false
			continue
		var bf := FileAccess.open(bpath, FileAccess.READ)
		if bf == null:
			bgm_sizes_ok = false
			continue
		var bsz: int = bf.get_length()
		bf.close()
		if bsz < 300000 or bsz > 1500000:
			bgm_sizes_ok = false
	_ok("audio_bgm_ogg_sizes_reasonable", bgm_sizes_ok)
	# sector mapping
	g.debug_set_mode("classic", false)
	_ok("audio_bgm_sector_mapping", g._bgm_sector_for_distance(0.0) == "sector1" and g._bgm_sector_for_distance(199.0) == "sector1" and g._bgm_sector_for_distance(200.0) == "sector2" and g._bgm_sector_for_distance(399.0) == "sector2" and g._bgm_sector_for_distance(400.0) == "sector3" and g._bgm_sector_for_distance(599.0) == "sector3")
	g.debug_set_mode("endless", false)
	_ok("audio_bgm_sector_mapping_endless_wrap", g._bgm_sector_for_distance(830.0) == "sector2" and g._bgm_sector_for_distance(1230.0) == "sector1" and g._bgm_sector_for_distance(1400.0) == "sector2")
	# switching / fade / pause / stop / resume
	g.debug_set_mode("classic", false)
	g.debug_set_hero("nova", false)
	g._enter_title(true)
	_ok("audio_bgm_title_sector1_active", g.bgm_sector == "sector1" and g.bgm.stream == g._bgm_streams["sector1"] and g.bgm_paused == false and g.bgm_active == true)
	g.restart_race()
	_ok("audio_bgm_race_starts_sector1", g.bgm_sector == "sector1" and g.bgm_active == true and g.bgm.stream != null)
	g.debug_place_race(260.0, 1)
	for i in 30:
		g.advance(1.0 / 60.0)
	_ok("audio_bgm_fades_to_sector2", g.bgm_sector == "sector2" and g._bgm_streams.has("sector2") and g._bgm_pending == "", "sector=%s" % g.bgm_sector)
	# P1-3 (M1): dual-player crossfade -> up to 2 BGM players, but only one audible at a time.
	_ok("audio_bgm_single_player_no_overlap", g.bgm_audible_count() == 1 and _count_prefixed(g, "BGM") == 1 and g._bgm_players.size() == 2, "audible=%d players=%d" % [g.bgm_audible_count(), g._bgm_players.size()])
	g.debug_place_race(450.0, 1)
	g.advance(1.0 / 60.0)
	_ok("audio_bgm_switch_fades_out_first", g.bgm_sector == "sector2" and g._bgm_pending == "sector3" and g.bgm.volume_db < g._music_target_db() - 0.3, "sector=%s pending=%s db=%.2f" % [g.bgm_sector, g._bgm_pending, g.bgm.volume_db])
	for i in 26:
		g.advance(1.0 / 60.0)
	_ok("audio_bgm_fades_to_sector3", g.bgm_sector == "sector3" and g._bgm_pending == "", "sector=%s" % g.bgm_sector)
	g.debug_place_race(240.0, 1)
	g.toggle_pause()
	_ok("audio_bgm_pause_sets_stream_paused", g.state == ST_PAUSED and g.bgm_paused == true)
	g.resume()
	_ok("audio_bgm_resume_clears_paused", g.state == ST_RACE and g.bgm_paused == false)
	g.debug_place_race(599.9, 1)
	g.advance(1.0 / 60.0)
	_ok("audio_bgm_stops_on_result", g.state == ST_RESULT and g.bgm_active == false and g.bgm_paused == false and g._bgm_pending == "", "state=%d active=%s" % [g.state, str(g.bgm_active)])
	g.restart_race()
	_ok("audio_bgm_restart_resumes_sector1", g.bgm_active == true and g.bgm_sector == "sector1" and g.bgm_paused == false)
	# settings defaults / mute / levels / ui
	g._enter_title(true)
	_ok("audio_defaults_on_mid", g.music_on == true and g.music_level == 2 and g.sfx_on == true and g.sfx_level == 2)
	_ok("audio_panel_nodes_exist", g.ui.audio_root != null and g.ui._audio_panel != null and g.ui._audio_music_btns.size() == 4 and g.ui._audio_sfx_btns.size() == 4 and not g.ui.is_audio_panel_open())
	g.set_music_level(0)
	_ok("audio_music_level0_mutes", g.music_level == 0 and g.bgm.volume_db <= -70.0, "db=%.1f" % g.bgm.volume_db)
	g.set_music_level(1)
	var db_low: float = g.bgm.volume_db
	g.set_music_level(2)
	var db_mid: float = g.bgm.volume_db
	g.set_music_level(3)
	var db_high: float = g.bgm.volume_db
	# P0 (M1): raised mix levels: low -8 / mid -3 / high +1 dB (relative steps stay -8/-3/+1).
	_ok("audio_music_levels_low_mid_high", abs(db_low - (-8.0)) < 1.0 and abs(db_mid - (-3.0)) < 1.0 and abs(db_high - (1.0)) < 1.0 and db_low < db_mid and db_mid < db_high, "%.1f/%.1f/%.1f" % [db_low, db_mid, db_high])
	g.set_music_level(2)
	g.set_music_on(false)
	_ok("audio_music_off_mutes", g.music_on == false and g.bgm.volume_db <= -70.0 and g.ui._audio_music_toggle_btn.text == "关", "db=%.1f" % g.bgm.volume_db)
	g.set_music_on(true)
	_ok("audio_music_on_restores", g.music_on == true and abs(g.bgm.volume_db - (-3.0)) < 1.0 and g.ui._audio_music_toggle_btn.text == "开", "db=%.1f" % g.bgm.volume_db)
	g.set_sfx_level(3)
	g.play_sfx("coin")
	var coin_p: AudioStreamPlayer = g.sfx["coin"]
	var coin_base: float = float(g.sfx_base_volumes["coin"])
	_ok("audio_sfx_level_high_boosts", abs(coin_p.volume_db - (coin_base + 4.0)) < 0.01, "db=%.1f" % coin_p.volume_db)
	g.set_sfx_level(1)
	g.play_sfx("magnet")
	var mag_p: AudioStreamPlayer = g.sfx_new["magnet"]
	_ok("audio_sfx_level_low_attenuates", abs(mag_p.volume_db - (float(g.sfx_base_volumes["magnet"]) - 9.0)) < 0.01, "db=%.1f" % mag_p.volume_db)
	g.set_sfx_level(0)
	var perf_p: AudioStreamPlayer = g.sfx_new["perfect"]
	perf_p.stop()
	var pf_cnt0: int = int(g.sfx_counts.get("perfect", 0))
	g.play_sfx("perfect")
	_ok("audio_sfx_mute_blocks_play", not perf_p.playing and int(g.sfx_counts.get("perfect", 0)) == pf_cnt0)
	g.set_sfx_level(2)
	g.set_sfx_on(false)
	var boost_p: AudioStreamPlayer = g.sfx_new["boost"]
	boost_p.stop()
	var bo_cnt0: int = int(g.sfx_counts.get("boost", 0))
	g.play_sfx("boost")
	_ok("audio_sfx_off_blocks_play", not boost_p.playing and int(g.sfx_counts.get("boost", 0)) == bo_cnt0 and g.ui._audio_sfx_toggle_btn.text == "关")
	g.set_sfx_on(true)
	# save roundtrip + legacy defaults
	g.set_music_on(false)
	g.set_music_level(1)
	g.set_sfx_on(false)
	g.set_sfx_level(3)
	var acfg := ConfigFile.new()
	var aerr: int = acfg.load(g.save_path)
	_ok("audio_settings_saved_to_file", aerr == OK and bool(acfg.get_value("audio", "music_on", true)) == false and int(acfg.get_value("audio", "music_level", -1)) == 1 and bool(acfg.get_value("audio", "sfx_on", true)) == false and int(acfg.get_value("audio", "sfx_level", -1)) == 3)
	g.music_on = true
	g.music_level = 2
	g.sfx_on = true
	g.sfx_level = 2
	g.load_best()
	_ok("audio_settings_roundtrip_reload", g.music_on == false and g.music_level == 1 and g.sfx_on == false and g.sfx_level == 3)
	var legac2 := ConfigFile.new()
	legac2.set_value("record", "best_score", 10)
	legac2.save(g.save_path)
	g.load_best()
	_ok("audio_legacy_save_defaults", g.music_on == true and g.music_level == 2 and g.sfx_on == true and g.sfx_level == 2)
	# UI audio panel keyboard flow
	g.debug_set_mode("classic", false)
	g.debug_set_hero("nova", false)
	g._enter_title(true)
	g._input_key(KEY_A)
	_ok("audio_panel_opens_from_title", g.ui.is_audio_panel_open() and g.ui.audio_root.visible and g.state == ST_TITLE)
	g._input_key(KEY_1)
	_ok("audio_panel_key1_toggles_music_off", g.music_on == false and g.ui._audio_music_toggle_btn.text == "关")
	g._input_key(KEY_1)
	_ok("audio_panel_key1_toggles_music_on", g.music_on == true and g.ui._audio_music_toggle_btn.text == "开")
	g._input_key(KEY_2)
	_ok("audio_panel_key2_toggles_sfx_off", g.sfx_on == false and g.ui._audio_sfx_toggle_btn.text == "关")
	g._input_key(KEY_2)
	var lv_before: int = g.music_level
	g._input_key(KEY_RIGHT)
	_ok("audio_panel_right_changes_music_level", g.music_level == (lv_before + 1) % 4, "%d->%d" % [lv_before, g.music_level])
	g._input_key(KEY_LEFT)
	g._input_key(KEY_UP)
	_ok("audio_panel_up_changes_sfx_level", g.sfx_level == 3, str(g.sfx_level))
	g._input_key(KEY_DOWN)
	g._input_key(KEY_ESCAPE)
	_ok("audio_panel_esc_closes", not g.ui.is_audio_panel_open() and g.state == ST_TITLE)
	g.restart_race()
	g.toggle_pause()
	g._input_key(KEY_A)
	_ok("audio_panel_opens_from_pause", g.ui.is_audio_panel_open() and g.state == ST_PAUSED)
	g._input_key(KEY_ESCAPE)
	_ok("audio_panel_close_keeps_pause", not g.ui.is_audio_panel_open() and g.state == ST_PAUSED)
	g._input_key(KEY_ESCAPE)
	_ok("pause_resumes_after_audio_panel", g.state == ST_RACE)
	# event hooks: each new event triggers its sfx
	g.debug_set_mode("classic", false)
	g.restart_race()
	var c_mag0: int = int(g.sfx_counts.get("magnet", 0))
	g.debug_place_race(67.0, 1)
	_sim_until(g, 72.0)
	_ok("audio_event_item_magnet", int(g.sfx_counts.get("magnet", 0)) == c_mag0 + 1)
	var c_boost0: int = int(g.sfx_counts.get("boost", 0))
	g.debug_place_race(148.0, 2)
	_sim_until(g, 152.5)
	_ok("audio_event_item_boost", int(g.sfx_counts.get("boost", 0)) >= c_boost0 + 1)
	var c_dj0: int = int(g.sfx_counts.get("double_jump", 0))
	g.debug_place_race(188.0, 1)
	_sim_until(g, 192.0)
	_ok("audio_event_item_double_jump", int(g.sfx_counts.get("double_jump", 0)) == c_dj0 + 1)
	g.debug_place_race(2.0, 1)
	g.double_jump_t = Cfg.DOUBLE_JUMP_TIME
	g.air_jumps_left = 1
	g.try_jump()
	for i in 8:
		g.advance(1.0 / 60.0)
	var c_dj1: int = int(g.sfx_counts.get("double_jump", 0))
	g.try_jump()
	_ok("audio_event_double_jump_action", int(g.sfx_counts.get("double_jump", 0)) == c_dj1 + 1)
	g.debug_place_race(50.0, 1)
	g.shield_active = 1
	var c_sb0: int = int(g.sfx_counts.get("shield_break", 0))
	_sim_until(g, 56.5)
	_ok("audio_event_shield_break", g.hits == 0 and int(g.sfx_counts.get("shield_break", 0)) == c_sb0 + 1)
	g.debug_set_mode("time_trial", false)
	g.debug_place_race(50.0, 1)
	g.try_jump()
	var c_pf0: int = int(g.sfx_counts.get("perfect", 0))
	_sim_until(g, 57.0)
	_ok("audio_event_perfect", bool(g.perfect_done["jump"]) and int(g.sfx_counts.get("perfect", 0)) == c_pf0 + 1)
	g.debug_set_mode("classic", false)
	g.ghost_enabled = true
	var had_ghost: bool = not g.load_ghost("classic").is_empty()
	if not had_ghost:
		g.save_ghost("classic", "nova", 2.0, 100, 10.0, PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.1, 0.0, 0.0, -1.7, 0.0]))
	var c_gh0: int = int(g.sfx_counts.get("ghost", 0))
	g.restart_race()
	_ok("audio_event_ghost_appear", int(g.sfx_counts.get("ghost", 0)) == c_gh0 + 1 and not g.ghost_data.is_empty(), "count=%d" % int(g.sfx_counts.get("ghost", 0)))
	g._enter_title(true)
	var c_ms0: int = int(g.sfx_counts.get("mode_switch", 0))
	g._input_key(KEY_M)
	_ok("audio_event_mode_switch", g.state == ST_MODESELECT and int(g.sfx_counts.get("mode_switch", 0)) >= c_ms0 + 1)
	g._input_key(KEY_ESCAPE)
	g.debug_set_mode("classic", false)
	g.best_data = {"best_score": 0, "best_time": 0.0, "best_tokens": 0, "best_grade": "-", "best_hits": 0}
	var c_rec0: int = int(g.sfx_counts.get("record", 0))
	g.restart_race()
	g.debug_place_race(598.0, 1)
	g.tokens = 4
	g.hits = 0
	_sim_until(g, 600.0)
	_ok("audio_event_record_new", g.state == ST_RESULT and g.new_record == true and int(g.sfx_counts.get("record", 0)) == c_rec0 + 1, "new=%s rec=%d" % [str(g.new_record), int(g.sfx_counts.get("record", 0)) - c_rec0])
	var c_rec1: int = int(g.sfx_counts.get("record", 0))
	g.debug_place_race(598.0, 1)
	g.tokens = 0
	g.hits = 0
	_sim_until(g, 600.0)
	_ok("audio_event_record_not_on_lower", g.new_record == false and int(g.sfx_counts.get("record", 0)) == c_rec1, "new=%s" % str(g.new_record))

	# ---------- 31. round 4 polish: title framing / buff widgets / endless ramp / ghost extra ----------
	g.debug_set_mode("classic", false)
	g.debug_set_hero("nova", false)
	g._enter_title(true)
	g.refresh_visuals(0.0, true)
	g.camera.force_update_transform()
	var c_bot: Vector2 = g.camera.unproject_position(Vector3(0.0, 0.0, 0.0))
	var c_top: Vector2 = g.camera.unproject_position(Vector3(0.0, 1.55, 0.0))
	var c_l: Vector2 = g.camera.unproject_position(Vector3(-0.45, 0.8, 0.0))
	var c_r: Vector2 = g.camera.unproject_position(Vector3(0.45, 0.8, 0.0))
	var hx0: float = min(c_l.x, c_r.x)
	var hx1: float = max(c_l.x, c_r.x)
	var hy0: float = min(c_bot.y, c_top.y)
	var hy1: float = max(c_bot.y, c_top.y)
	var hero_rect := Rect2(hx0, hy0, hx1 - hx0, hy1 - hy0)
	var prompt_rect := Rect2(g.ui._start_panel.position, g.ui._start_panel.size)
	_ok("title_hero_framed_right", hx0 > 820.0 and hx1 < 1270.0 and c_bot.x > 820.0 and c_top.y < 720.0, "x=%.0f..%.0f y=%.0f..%.0f" % [hx0, hx1, hy0, hy1])
	_ok("title_hero_clear_of_start_button", not hero_rect.intersects(prompt_rect), "hero=%s prompt=%s" % [str(hero_rect), str(prompt_rect)])
	_ok("title_hero_below_title_text", hy0 > 228.0, "top=%.1f" % hy0)
	_ok("title_hero_above_hint_bar", hy1 < 640.0 and hy1 > 380.0, "bottom=%.1f" % hy1)
	# buff widgets
	_ok("buff_widgets_4_exist", g.ui._buff_widgets.size() == 4 and g.ui._buff_widgets.has("magnet") and g.ui._buff_widgets.has("shield") and g.ui._buff_widgets.has("boost") and g.ui._buff_widgets.has("double_jump"))
	_ok("buff_widgets_hidden_by_default", not (g.ui._buff_widgets["magnet"]["panel"] as Panel).visible and not (g.ui._buff_widgets["shield"]["panel"] as Panel).visible)
	g.debug_place_race(20.0, 1)
	g.magnet_t = 4.2
	g.shield_active = 1
	g.boost_t = 2.5
	g.double_jump_t = 9.0
	g.refresh_visuals(0.0, true)
	var bw_mag: Dictionary = g.ui._buff_widgets["magnet"]
	var bw_sh: Dictionary = g.ui._buff_widgets["shield"]
	var bw_boost: Dictionary = g.ui._buff_widgets["boost"]
	var bw_dj: Dictionary = g.ui._buff_widgets["double_jump"]
	_ok("buff_widgets_all_visible_when_active", (bw_mag["panel"] as Panel).visible and (bw_sh["panel"] as Panel).visible and (bw_boost["panel"] as Panel).visible and (bw_dj["panel"] as Panel).visible)
	var bmag_bar: ProgressBar = bw_mag["bar"]
	var bboost_bar: ProgressBar = bw_boost["bar"]
	var bdj_bar: ProgressBar = bw_dj["bar"]
	_ok("buff_widgets_bars_track_time", abs(bmag_bar.value - 4.2) < 0.05 and abs(bmag_bar.max_value - Cfg.MAGNET_TIME) < 0.001 and abs(bboost_bar.value - 2.5) < 0.05 and abs(bdj_bar.value - 9.0) < 0.05 and abs(bdj_bar.max_value - Cfg.DOUBLE_JUMP_TIME) < 0.001, "mag=%.2f dj=%.2f" % [bmag_bar.value, bdj_bar.value])
	_ok("buff_widgets_labels_readable", (bw_mag["val"] as Label).text.contains("4.2") and (bw_sh["val"] as Label).text == "就绪" and (bw_dj["val"] as Label).text.contains("9.0"), "%s / %s" % [(bw_mag["val"] as Label).text, (bw_sh["val"] as Label).text])
	g.magnet_t = 0.0
	g.refresh_visuals(0.0, true)
	_ok("buff_widget_hides_when_expired", not (bw_mag["panel"] as Panel).visible and (bw_sh["panel"] as Panel).visible)
	# endless difficulty ramp
	_ok("endless_tier_steps_by_lap", Cfg.endless_tier(0.0) == 0 and Cfg.endless_tier(599.0) == 0 and Cfg.endless_tier(600.0) == 1 and Cfg.endless_tier(1250.0) == 2 and Cfg.endless_tier(1850.0) == 3 and Cfg.endless_tier(5000.0) == 3)
	_ok("endless_speed_mult_monotonic_capped", abs(Cfg.endless_speed_mult(0) - 1.0) < 0.0001 and Cfg.endless_speed_mult(1) > Cfg.endless_speed_mult(0) and Cfg.endless_speed_mult(2) > Cfg.endless_speed_mult(1) and Cfg.endless_speed_mult(3) > Cfg.endless_speed_mult(2) and abs(Cfg.endless_speed_mult(3) - Cfg.ENDLESS_TIER_SPEED_CAP) < 0.0001 and abs(Cfg.endless_speed_mult(9) - Cfg.endless_speed_mult(3)) < 0.0001)
	var extra_ok: bool = Cfg.ENDLESS_EXTRA_ROWS.size() == 13 and Cfg.endless_extra_row_count(0) == 0 and Cfg.endless_extra_row_count(1) == 0 and Cfg.endless_extra_row_count(2) == 7 and Cfg.endless_extra_row_count(3) == 13
	for er in Cfg.ENDLESS_EXTRA_ROWS:
		if Cfg.row_free_lanes(er).is_empty():
			extra_ok = false
		var ed: float = float(er["d"])
		for br in Cfg.OBSTACLE_ROWS:
			if abs(float(br["d"]) - ed) < 12.0:
				extra_ok = false
	_ok("endless_extra_rows_solvable_spaced", extra_ok)
	g.debug_set_mode("endless", false)
	g.reset_race_state()
	g.state = 1
	g.ui.show_screen("race")
	var ch_before_ext: int = g.get_child_count()
	g.distance = 1250.0
	g.player_z = -1250.0
	g._extend_endless()
	_ok("endless_lap3_extends_extra_rows", g.obstacles.size() == 98 and g.coins.size() > 150 and g.items.size() > 30, "%d/%d/%d" % [g.obstacles.size(), g.coins.size(), g.items.size()])
	_ok("endless_lap_visuals_generated", g._endless_vis_nodes.size() > 100 and g.get_child_count() > ch_before_ext + 100, "vis=%d children=%d" % [g._endless_vis_nodes.size(), g.get_child_count() - ch_before_ext])
	var extra_n: int = 0
	for o in g.obstacles:
		if bool(o.get("extra", false)):
			extra_n += 1
	_ok("endless_lap3_extra_obstacles_14", extra_n == 14, str(extra_n))
	g.final_dash_done = true
	g.advance(1.0 / 60.0)
	var exp_sp2: float = Cfg.hero_speed_at(Cfg.get_hero("nova"), 1250.0, true) * Cfg.endless_speed_mult(2)
	_ok("endless_tier_speed_applied", abs(g.speed - exp_sp2) < 0.02 and g.speed > Cfg.hero_speed_at(Cfg.get_hero("nova"), 1250.0, true), "speed=%.3f exp=%.3f" % [g.speed, exp_sp2])
	g.refresh_visuals(0.0, true)
	_ok("endless_hud_lap_and_tier", g.ui._lbl_sector.text.contains("难度 3/4") and g.ui._lbl_dist.text.contains("第 3 圈"), "%s | %s" % [g.ui._lbl_sector.text, g.ui._lbl_dist.text])
	g.debug_place_race(620.0, 1)
	var lap_steps: int = 0
	while g.distance < 1300.0 and g.state == ST_RACE and lap_steps < 6000:
		_autopilot_step(g)
		g.advance(1.0 / 60.0)
		lap_steps += 1
	_ok("endless_lap3_autopilot_clean", g.state == ST_RACE and g.distance >= 1300.0 and g.hits == 0, "state=%d dist=%.1f hits=%d steps=%d" % [g.state, g.distance, g.hits, lap_steps])
	g.reset_race_state()
	_ok("endless_visuals_trim_restore", g.get_child_count() == ch_before_ext and g._endless_vis_nodes.is_empty() and g.obstacles.size() == 28, "children=%d/%d vis=%d obs=%d" % [g.get_child_count(), ch_before_ext, g._endless_vis_nodes.size(), g.obstacles.size()])
	# ghost extra channel (jump phase) with legacy compatibility
	g.debug_set_mode("classic", false)
	var gx_keys := PackedFloat32Array()
	var gx_jump := PackedFloat32Array()
	for i in 12:
		gx_keys.append(float(i) * 0.1)
		gx_keys.append(0.0)
		gx_keys.append(1.0 if i == 5 or i == 6 else 0.0)
		gx_keys.append(-float(i) * 2.0)
		gx_keys.append(1.0 if i == 3 else 0.0)
		gx_jump.append(0.5 if i == 5 or i == 6 else -1.0)
	g.save_ghost("classic", "nova", 1.1, 100, 22.0, gx_keys, gx_jump)
	var gex: Dictionary = g.load_ghost("classic")
	var gex_jump: PackedFloat32Array = gex.get("jump", PackedFloat32Array()) if not gex.is_empty() else PackedFloat32Array()
	_ok("ghost_jump_extra_roundtrip", not gex.is_empty() and int(gex["count"]) == 12 and gex_jump.size() == 12 and abs(gex_jump[5] - 0.5) < 0.001 and abs(gex_jump[2] - (-1.0)) < 0.001, "j=%d" % gex_jump.size())
	g.save_ghost("time_trial", "nova", 1.1, 100, 22.0, gx_keys)
	var gleg: Dictionary = g.load_ghost("time_trial")
	var gleg_jump: PackedFloat32Array = gleg.get("jump", PackedFloat32Array()) if not gleg.is_empty() else PackedFloat32Array()
	_ok("ghost_legacy_without_jump_loads", not gleg.is_empty() and int(gleg["count"]) == 12 and gleg_jump.is_empty())
	g.debug_place_race(10.0, 1)
	g.try_jump()
	for i in 20:
		g.advance(1.0 / 60.0)
	_ok("ghost_recording_tracks_jump_phase", g.ghost_extra.size() == g.ghost_keys.size() / Cfg.GHOST_STRIDE and g.ghost_extra.size() > 0, "extra=%d frames=%d" % [g.ghost_extra.size(), g.ghost_keys.size() / Cfg.GHOST_STRIDE])
	var has_jump_phase: bool = false
	for jv in g.ghost_extra:
		if float(jv) >= 0.0 and float(jv) <= 1.0:
			has_jump_phase = true
			break
	_ok("ghost_recording_has_air_phase_values", has_jump_phase)
	g.debug_place_race(20.0, 0)
	g.race_time = 0.55
	g.refresh_visuals(0.0, true)
	_ok("ghost_playback_air_tilt", g.ghost_root.visible and g.ghost_model != null and g.ghost_model.rotation.x < -0.2, "rx=%.2f" % (g.ghost_model.rotation.x if g.ghost_model != null else 0.0))
	g.race_time = 0.32
	g.refresh_visuals(0.0, true)
	_ok("ghost_playback_slide_marker", g.ghost_slide_ring != null and g.ghost_slide_ring.visible and g.ghost_model != null and abs(g.ghost_model.scale.y - 0.64) < 0.03, "ring=%s sy=%.2f" % [str(g.ghost_slide_ring.visible if g.ghost_slide_ring != null else false), g.ghost_model.scale.y if g.ghost_model != null else 0.0])
	g.race_time = 0.05
	g.refresh_visuals(0.0, true)
	_ok("ghost_slide_marker_hidden_when_running", g.ghost_slide_ring != null and not g.ghost_slide_ring.visible and g.ghost_model != null and abs(g.ghost_model.rotation.x) < 0.01, "rx=%.2f" % (g.ghost_model.rotation.x if g.ghost_model != null else 0.0))

	# ---------- 32. round 5 (M1): audio buses / limiter / loudness probe ----------
	g.debug_set_mode("classic", false)
	g.debug_set_hero("nova", false)
	g.set_master_level(2)
	g.set_music_level(2)
	g.set_sfx_level(2)
	g.set_voice_level(2)
	g.set_music_on(true)
	g.set_sfx_on(true)
	g.set_voice_on(true)
	g.set_master_on(true)
	g._enter_title(true)
	_ok("audio_buses_music_sfx_voice_exist", AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("Sfx") >= 0 and AudioServer.get_bus_index("Voice") >= 0, "buses=%d" % AudioServer.bus_count)
	_ok("audio_buses_send_to_master", AudioServer.get_bus_send(AudioServer.get_bus_index("Music")) == "Master" and AudioServer.get_bus_send(AudioServer.get_bus_index("Sfx")) == "Master" and AudioServer.get_bus_send(AudioServer.get_bus_index("Voice")) == "Master")
	var s1_bus_ok: bool = true
	for sn in sfx_names:
		var sp: AudioStreamPlayer = g.sfx.get(sn)
		if sp == null or sp.bus != "Sfx":
			s1_bus_ok = false
	for sn2 in w_new_names:
		var sp2: AudioStreamPlayer = g.sfx_new.get(sn2)
		if sp2 == null or sp2.bus != "Sfx":
			s1_bus_ok = false
	_ok("audio_sfx_players_on_sfx_bus", s1_bus_ok)
	_ok("audio_bgm_players_on_music_bus", g.bgm.bus == "Music" and g.bgm_b != null and g.bgm_b.bus == "Music")
	_ok("voice_player_on_voice_bus", g.voice != null and g.voice.player != null and g.voice.player.bus == "Voice")
	var master_i: int = AudioServer.get_bus_index("Master")
	var lim_found: AudioEffectLimiter = null
	for ei in AudioServer.get_bus_effect_count(master_i):
		var eff: AudioEffect = AudioServer.get_bus_effect(master_i, ei)
		if eff is AudioEffectLimiter:
			lim_found = eff as AudioEffectLimiter
	_ok("audio_master_limiter_present", lim_found != null and abs(lim_found.threshold_db - (-3.0)) < 0.01 and abs(lim_found.ceiling_db - (-0.5)) < 0.01, "thr=%.2f ceil=%.2f" % [lim_found.threshold_db if lim_found != null else 0.0, lim_found.ceiling_db if lim_found != null else 0.0])
	_ok("audio_music_db_table", abs(g.AUDIO_MUSIC_DB[0] - (-80.0)) < 0.001 and abs(g.AUDIO_MUSIC_DB[1] - (-8.0)) < 0.001 and abs(g.AUDIO_MUSIC_DB[2] - (-3.0)) < 0.001 and abs(g.AUDIO_MUSIC_DB[3] - (1.0)) < 0.001)
	_ok("audio_sfx_base_levels_raised", abs(float(g.sfx_base_volumes["jump"]) - (-2.0)) < 0.001 and abs(float(g.sfx_base_volumes["coin"]) - (-4.0)) < 0.001 and abs(float(g.sfx_base_volumes["hit"]) - (-1.0)) < 0.001 and abs(float(g.sfx_base_volumes["record"]) - (0.0)) < 0.001 and abs(float(g.sfx_base_volumes["magnet"]) - (-3.0)) < 0.001 and abs(float(g.sfx_base_volumes["ghost"]) - (-3.0)) < 0.001, str(g.sfx_base_volumes))
	# real-time numeric loudness: let ONLY the BGM play for 1 s (sfx players stopped first so the
	# measurement is the music layer alone) and read the Master bus peak. Works on Dummy and WASAPI.
	g._enter_title(true)
	for kk in g.sfx.keys():
		g.sfx[kk].stop()
	for kk2 in g.sfx_new.keys():
		g.sfx_new[kk2].stop()
	if g.voice != null:
		g.voice.stop()
	# Let the audio thread drain any residual tail before measuring the BGM layer alone.
	var t_drain0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_drain0 < 150:
		await g.get_tree().process_frame
	if g.bgm.stream != null and not g.bgm.playing:
		g.bgm.play()
	var peak_l: float = -999.0
	var peak_r: float = -999.0
	var t_probe0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_probe0 < 1200:
		await g.get_tree().process_frame
		var pl: float = AudioServer.get_bus_peak_volume_left_db(0, 0)
		var pr: float = AudioServer.get_bus_peak_volume_right_db(0, 0)
		if pl > peak_l:
			peak_l = pl
		if pr > peak_r:
			peak_r = pr
	g.bgm.stop()
	_ok("audio_master_peak_after_1s_gte_minus14", peak_l >= -14.0 and peak_r >= -14.0 and peak_l <= 0.0 and peak_r <= 0.0, "peakL=%.2f peakR=%.2f" % [peak_l, peak_r])
	print("  loudness probe: peak_master_L=%.2f dBFS peak_master_R=%.2f dBFS (BGM only, mid level, driver=%s)" % [peak_l, peak_r, AudioServer.get_driver_name()])

	# ---------- 33. round 5 (M1): dual-player BGM crossfade ----------
	g.debug_set_mode("classic", false)
	g.debug_set_hero("nova", false)
	g.set_music_level(2)
	g.set_music_on(true)
	g._enter_title(true)
	_ok("bgm_crossfade_two_players_exist", g._bgm_players.size() == 2 and g.bgm == g._bgm_players[g._bgm_active] and g.bgm_b == g._bgm_players[1 - g._bgm_active])
	g.restart_race()
	var slot0: int = g._bgm_active
	g.debug_place_race(260.0, 1)
	for i in 30:
		g.advance(1.0 / 60.0)
	_ok("bgm_crossfade_swaps_slot_on_sector_change", g.bgm_sector == "sector2" and g._bgm_active != slot0 and g.bgm == g._bgm_players[g._bgm_active] and g.bgm.stream == g._bgm_streams["sector2"], "slot=%d->%d sector=%s" % [slot0, g._bgm_active, g.bgm_sector])
	var old_p: AudioStreamPlayer = g._bgm_players[1 - g._bgm_active]
	_ok("bgm_crossfade_old_player_stopped_or_silent", (not old_p.playing) or old_p.volume_db <= -60.0)
	_ok("bgm_crossfade_single_audible", g.bgm_audible_count() == 1)
	# fade-out phase: pending sector makes the active player ramp down (old assertion semantics kept)
	g.debug_place_race(450.0, 1)
	g.advance(1.0 / 60.0)
	_ok("bgm_crossfade_pending_ramps_down", g._bgm_pending == "sector3" and g.bgm.volume_db < g._music_target_db() - 0.3, "db=%.2f" % g.bgm.volume_db)
	for i in 40:
		g.advance(1.0 / 60.0)
	_ok("bgm_crossfade_ramps_up_to_target", g.bgm_sector == "sector3" and g._bgm_pending == "" and abs(g.bgm.volume_db - g._music_target_db()) < 0.05, "db=%.2f target=%.2f" % [g.bgm.volume_db, g._music_target_db()])
	_ok("bgm_crossfade_no_silent_gap_after_handoff", g.bgm_audible_count() == 1 and g.bgm.stream == g._bgm_streams["sector3"])

	# ---------- 34. round 5 (M1): AI rivals ----------
	_ok("rivals_constants", Cfg.RIVAL_COUNT == 2 and Cfg.RIVAL_DIFFICULTIES.size() == 3 and abs(Cfg.RIVAL_DIFFICULTIES[0] - 0.92) < 0.0001 and abs(Cfg.RIVAL_DIFFICULTIES[1] - 1.0) < 0.0001 and abs(Cfg.RIVAL_DIFFICULTIES[2] - 1.08) < 0.0001 and Cfg.RIVAL_DEFAULT_DIFFICULTY == 1)
	_ok("rivals_default_on_standard", g.rivals_on == true and g.rival_difficulty == 1 and g.rivals.enabled_setting == true and g.rivals.difficulty == 1)
	var rv_ids: Array = Cfg.rival_ids_for_player("nova")
	_ok("rivals_use_other_two_roster_glbs", rv_ids.size() == 2 and rv_ids[0] != "nova" and rv_ids[1] != "nova" and rv_ids[0] != rv_ids[1] and Cfg.HERO_GLB.has(rv_ids[0]) and Cfg.HERO_GLB.has(rv_ids[1]), str(rv_ids))
	# spawn on classic run
	g.debug_set_mode("classic", false)
	g.debug_set_hero("nova", false)
	g.restart_race()
	_ok("rivals_spawn_classic_two", g.rivals.active and g.rivals.rivals.size() == 2 and g.rivals.total_racers() == 3, "n=%d" % g.rivals.rivals.size())
	var rv_nodes_ok: bool = true
	for rr in g.rivals.rivals:
		if rr.model == null or rr.node == null or rr.glb == "res://assets/hero.glb":
			rv_nodes_ok = false
	_ok("rivals_models_spawned_from_heroes_glb", rv_nodes_ok)
	_ok("rivals_start_rank_consistent", g.rivals.rank == 1 + int(g.rivals.rivals[0].dist > 0.0) + int(g.rivals.rivals[1].dist > 0.0) and g.rivals.rank == g.rivals.compute_rank(g.distance))
	var ch_after_spawn: int = g.get_child_count()
	g.restart_race()
	_ok("rivals_restart_no_node_leak", g.get_child_count() == ch_after_spawn and g.rivals.rivals.size() == 2 and g.rivals.active, "%d vs %d" % [g.get_child_count(), ch_after_spawn])
	# time trial: never spawned
	g.debug_set_mode("time_trial", false)
	g.restart_race()
	_ok("rivals_time_trial_not_spawned", not g.rivals.active and g.rivals.rivals.size() == 0 and g.rivals.total_racers() == 1)
	g.debug_set_mode("classic", false)
	g.rivals_on = false
	g.rivals.configure(false, 1)
	g.restart_race()
	_ok("rivals_switch_off_spawns_none", not g.rivals.active and g.rivals.rivals.size() == 0)
	g.rivals_on = true
	g.rivals.configure(true, 1)
	# difficulty tiers: same seed, different speeds; expert > standard > casual
	var tier_speeds: Array = []
	for di in 3:
		g.debug_set_rival_state(di, true)
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g.restart_race()
		g.rivals.debug_place_at(100.0, [0.0, 0.0], [0, 2])
		tier_speeds.append(float(g.rivals.rivals[0].speed))
	_ok("rivals_difficulty_three_tiers_speed_order", tier_speeds[0] < tier_speeds[1] and tier_speeds[1] < tier_speeds[2] and abs(tier_speeds[1] / tier_speeds[0] - (1.0 / 0.92)) < 0.02 and abs(tier_speeds[2] / tier_speeds[1] - 1.08) < 0.02, "%.3f/%.3f/%.3f" % [tier_speeds[0], tier_speeds[1], tier_speeds[2]])
	_ok("rivals_difficulty_mult_values", abs(Cfg.rival_difficulty_mult(0) - 0.92) < 0.0001 and abs(Cfg.rival_difficulty_mult(1) - 1.0) < 0.0001 and abs(Cfg.rival_difficulty_mult(2) - 1.08) < 0.0001)
	# difficulty is persisted
	g.set_rival_difficulty(2)
	var rcfg := ConfigFile.new()
	var rerr: int = rcfg.load(g.save_path)
	_ok("rivals_difficulty_saved", rerr == OK and int(rcfg.get_value("race", "difficulty", -1)) == 2 and bool(rcfg.get_value("race", "rivals", false)) == true, "err=%d diff=%d" % [rerr, int(rcfg.get_value("race", "difficulty", -1))])
	g.rival_difficulty = 1
	g.load_best()
	_ok("rivals_difficulty_roundtrip_reload", g.rival_difficulty == 2 and g.rivals.difficulty == 2 and g.rivals_on == true)
	g.set_rival_difficulty(1)
	# overtake / overtaken + rank monotonic
	g.debug_set_mode("classic", false)
	g.debug_set_hero("nova", false)
	g.restart_race()
	g.rivals.debug_place_at(100.0, [6.0, -6.0], [0, 2])
	# player 6 m behind rival 0 and 6 m ahead of rival 1 -> rank 2
	g.distance = 100.0
	g.player_z = -100.0
	_ok("rivals_rank_math_middle", g.rivals.compute_rank(100.0) == 2)
	g.distance = 200.0
	_ok("rivals_rank_math_first", g.rivals.compute_rank(200.0) == 1)
	g.distance = 50.0
	_ok("rivals_rank_math_last", g.rivals.compute_rank(50.0) == 3)
	g.rivals.debug_place_at(100.0, [1.5, -6.0], [0, 2])
	g.rivals.rank = 2
	g.state = ST_RACE
	g.race_time = 5.0
	g.distance = 100.0
	g.player_z = -100.0
	g.final_dash_done = true
	g.zone2_toast_done = true
	g.finish_toast_done = false
	g.boost_t = 4.0
	g.is_jumping = false
	g.is_sliding = false
	g.invuln_t = 0.0
	g.stumble_t = 0.0
	g.target_lane = 1
	g.lane = 1
	g.player_x = 0.0
	g.voice.reset_session()
	var otk0: int = g.rivals.overtakes
	for i in 45:
		g.advance(1.0 / 60.0)
	_ok("rivals_player_overtake_detected", g.rivals.overtakes >= otk0 + 1 and g.rivals.rank == 1 and g.rivals.last_overtake_id != "", "otk=%d rank=%d id=%s d=%.2f r0=%.2f" % [g.rivals.overtakes, g.rivals.rank, g.rivals.last_overtake_id, g.distance, g.rivals.rivals[0].dist])
	_ok("rivals_overtake_voice_cue", g.voice.history.size() > 0 and str(g.voice.history[g.voice.history.size() - 1]["event"]) == "overtake" and g.ui.last_subtitle_text == Cfg.voice_line("nova", "overtake"), "last=%s sub=%s" % [str(g.voice.last_subtitle()["event"]), g.ui.last_subtitle_text])
	# now let the player stop and get re-overtaken: freeze player by placing far behind and stepping
	g.rivals.debug_place_at(100.0, [2.0, -0.3], [0, 2])
	g.rivals.race_time = 0.0
	var otn0: int = g.rivals.overtaken_count
	for i in 12:
		g.rivals.update(1.0 / 60.0, 100.0)
	_ok("rivals_rival_overtakes_player_detected", g.rivals.overtaken_count >= otn0 + 1 and g.rivals.rank == 3, "otn=%d rank=%d r0=%.2f r1=%.2f" % [g.rivals.overtaken_count, g.rivals.rank, g.rivals.rivals[0].dist, g.rivals.rivals[1].dist])
	# rivals never write player state: run a full autopilot race and verify legacy formula still holds
	g.debug_set_rival_state(1, true)
	g.debug_set_mode("classic", false)
	g.debug_set_hero("nova", false)
	g.best_data = g.default_best()
	g.restart_race()
	var rsteps: int = 0
	while g.state == ST_RACE and rsteps < 3600:
		_autopilot_step(g)
		g.advance(1.0 / 60.0)
		rsteps += 1
	_ok("rivals_full_race_finishes_with_table", g.state == ST_RESULT and g.result_data.has("rank") and (g.result_data["rivals"] as Array).size() == 3 and int(g.result_data["total_racers"]) == 3, "state=%d rank=%s rows=%d" % [g.state, str(g.result_data.get("rank", -1)), (g.result_data.get("rivals", []) as Array).size()])
	var exp_r: int = 1200 + g.tokens * Cfg.TOKEN_SCORE - g.hits * Cfg.HIT_PENALTY
	_ok("rivals_do_not_change_score", int(g.result_data["score"]) == exp_r and g.hits == 0)
	var rrows: Array = g.result_data["rivals"]
	_ok("rivals_result_rows_sorted_and_have_gap", rrows.size() == 3 and bool(rrows[0]["is_player"] == false or rrows[0]["is_player"] == true) and float(rrows[0]["time"]) <= float(rrows[1]["time"]) and float(rrows[1]["time"]) <= float(rrows[2]["time"]) and rrows[2].has("gap"))
	var rk_res: int = int(g.result_data["rank"])
	_ok("rivals_result_rank_matches_row", int(rrows[rk_res - 1]["is_player"]) == 1 and int(rrows[0]["place"]) == 1 and int(rrows[2]["place"]) == 3)
	_ok("rivals_finish_voice_and_subtitle", g.voice.last_subtitle().get("event", "") == ("finish_win" if rk_res == 1 else "finish_lose") and g.ui.last_subtitle_text == Cfg.voice_line("nova", "finish_win" if rk_res == 1 else "finish_lose"), "rank=%d sub=%s" % [rk_res, str(g.voice.last_subtitle().get("event", ""))])
	var rt2: String = (g.ui._rank_rows[2] as Label).text
	var rt3: String = (g.ui._rank_rows[3] as Label).text
	var rt_names_ok: bool = (rt2.contains("米拉 MIRA") or rt3.contains("米拉 MIRA")) and (rt2.contains("布雷兹 BLAZE") or rt3.contains("布雷兹 BLAZE"))
	_ok("rivals_result_rank_table_ui", g.ui._rank_panel.visible and (g.ui._rank_rows[0] as Label).text.contains("第 %d/3 名" % rk_res) and (g.ui._rank_rows[1] as Label).text.contains(".") and rt2.contains(".") and rt3.contains(".") and (g.ui._rank_rows[1] as Label).text.contains("◀ 你") and rt_names_ok, "%s | %s | %s | %s" % [(g.ui._rank_rows[0] as Label).text, (g.ui._rank_rows[1] as Label).text, rt2, rt3])
	# endless: rivals also spawn and wrap rows
	g.debug_set_mode("endless", false)
	g.restart_race()
	_ok("rivals_spawn_endless_two", g.rivals.active and g.rivals.rivals.size() == 2 and g.rivals.endless == true)
	# HUD rank pill (in-race) + title difficulty buttons
	g.debug_set_mode("classic", false)
	g.restart_race()
	g.race_time = 3.0
	g.distance = 30.0
	g.player_z = -30.0
	g.rivals.debug_place_at(30.0, [4.0, -4.0], [0, 2])
	g.refresh_visuals(0.0, true)
	_ok("rivals_hud_rank_pill", g.ui._rank_pill.visible and (g.ui._lbl_rank as Label).text.contains("名次 2/3") and (g.ui._lbl_rank as Label).text.contains("标准"), (g.ui._lbl_rank as Label).text)
	g._enter_title(true)
	_ok("rivals_title_difficulty_buttons_3", g.ui._title_diff_btns.size() == 3)
	g._input_key(KEY_R)
	_ok("rivals_title_key_r_cycles_difficulty", g.rival_difficulty == 2 and g.rivals.difficulty == 2, "diff=%d" % g.rival_difficulty)
	g._input_key(KEY_R)
	_ok("rivals_title_key_r_wraps", g.rival_difficulty == 0 and g.rivals.difficulty == 0, "diff=%d" % g.rival_difficulty)
	g.set_rival_difficulty(1)
	# rivals deterministic: same seed & same player distance -> identical distances after 3 s
	g.debug_set_mode("classic", false)
	g.restart_race()
	var d_run_a: Array = []
	for i in 180:
		g.rivals.update(1.0 / 60.0, 50.0)
	d_run_a.append(g.rivals.rivals[0].dist)
	d_run_a.append(g.rivals.rivals[1].dist)
	g.restart_race()
	g.rivals.update(1.0 / 60.0, 50.0)
	g.restart_race()
	for i in 180:
		g.rivals.update(1.0 / 60.0, 50.0)
	_ok("rivals_deterministic_same_inputs", abs(float(g.rivals.rivals[0].dist) - float(d_run_a[0])) < 0.0001 and abs(float(g.rivals.rivals[1].dist) - float(d_run_a[1])) < 0.0001, "%.4f/%.4f vs %.4f/%.4f" % [g.rivals.rivals[0].dist, g.rivals.rivals[1].dist, d_run_a[0], d_run_a[1]])
	g.rivals.player_dist = 100.0
	var rr0 = g.rivals.rivals[0]
	var wob_lo: float = 1.0 - Cfg.RIVAL_WOBBLE_AMP - 0.0001
	var wob_hi: float = 1.0 + Cfg.RIVAL_WOBBLE_AMP + 0.0001
	var s_behind: float = g.rivals._speed_for(rr0, 0.0) / max(Cfg.hero_speed_at(rr0.hero, 0.0, false) * g.rivals.diff_mult, 0.001)
	var s_ahead: float = g.rivals._speed_for(rr0, 200.0) / max(Cfg.hero_speed_at(rr0.hero, 200.0, false) * g.rivals.diff_mult, 0.001)
	var s_far: float = g.rivals._speed_for(rr0, 1000.0) / max(Cfg.hero_speed_at(rr0.hero, 1000.0, false) * g.rivals.diff_mult, 0.001)
	var rb_ok: bool = s_behind >= (1.0 + Cfg.RIVAL_RUBBER_BAND) * wob_lo and s_behind <= (1.0 + Cfg.RIVAL_RUBBER_BAND) * wob_hi and s_ahead >= (1.0 - Cfg.RIVAL_RUBBER_BAND) * wob_lo and s_ahead <= (1.0 - Cfg.RIVAL_RUBBER_BAND) * wob_hi and abs(s_far - s_ahead) < 0.0001
	_ok("rivals_rubber_band_clamped", rb_ok, "behind=%.4f ahead=%.4f far=%.4f" % [s_behind, s_ahead, s_far])
	# rival model rare: node counts unchanged after quest
	g._enter_title(true)

	# ---------- 35. round 5 (M1): character voices 6 x 8 = 48 ----------
	_ok("voice_bank_6x8_48_lines", Cfg.VOICE_LINES.size() == 6 and Cfg.VOICE_EVENTS.size() == 8, "%d/%d" % [Cfg.VOICE_LINES.size(), Cfg.VOICE_EVENTS.size()])
	var bank_complete: bool = true
	var voice_files_ok: bool = true
	var voice_hdr_ok: bool = true
	var voice_dur_ok: bool = true
	var voice_peak_ok: bool = true
	var voice_len_ok: bool = true
	var voice_count: int = 0
	var voice_load_ok: bool = true
	for hid in Cfg.HERO_IDS:
		if not Cfg.VOICE_LINES.has(hid):
			bank_complete = false
			continue
		for evn in Cfg.VOICE_EVENTS:
			var ln: String = Cfg.voice_line(hid, evn)
			if ln == "":
				bank_complete = false
			var vp: String = Cfg.voice_rel_path(hid, evn)
			if not FileAccess.file_exists(vp):
				voice_files_ok = false
				continue
			voice_count += 1
			if voice_load_ok:
				var vs: AudioStreamWAV = g.voice.load_stream(hid, evn)
				if vs == null:
					voice_load_ok = false
					continue
				if vs.format != AudioStreamWAV.FORMAT_16_BITS or not vs.stereo or vs.mix_rate != 48000:
					voice_hdr_ok = false
				var vlen: float = vs.get_length()
				if vlen < 0.35 or vlen > 5.0:
					voice_dur_ok = false
				var f := FileAccess.open(vp, FileAccess.READ)
				if f == null:
					voice_len_ok = false
				else:
					var sz: int = f.get_length()
					f.close()
					if sz < 30000 or sz > 1000000:
						voice_len_ok = false
	_ok("voice_files_48_present", voice_files_ok and voice_count == 48, "count=%d" % voice_count)
	_ok("voice_files_loadable_48", voice_load_ok)
	_ok("voice_files_48k_stereo_16bit", voice_hdr_ok)
	_ok("voice_files_duration_0_35_to_5s", voice_dur_ok)
	_ok("voice_files_sizes_reasonable", voice_len_ok)
	_ok("voice_bank_all_lines_nonempty", bank_complete)
	_ok("voice_hero_to_voice_mapping", Cfg.voice_voice_id("nova") == "gw_gpt" and Cfg.voice_voice_id("mira") == "gw_gemini" and Cfg.voice_voice_id("blaze") == "gw_ds" and Cfg.voice_voice_id("luna") == "gw_kimi" and Cfg.voice_voice_id("volt") == "gw_glm" and Cfg.voice_voice_id("echo") == "gw_claude")
	_ok("voice_events_8", Cfg.voice_events().size() == 8 and Cfg.voice_events().has("start") and Cfg.voice_events().has("overtake") and Cfg.voice_events().has("overtaken") and Cfg.voice_events().has("hit") and Cfg.voice_events().has("perfect") and Cfg.voice_events().has("finish_win") and Cfg.voice_events().has("finish_lose") and Cfg.voice_events().has("select"))
	_ok("voice_priority_order", Cfg.voice_prio("hit") > Cfg.voice_prio("start") and Cfg.voice_prio("finish_win") > Cfg.voice_prio("overtake") and Cfg.voice_prio("overtake") > Cfg.voice_prio("select") and Cfg.voice_prio("perfect") > Cfg.voice_prio("overtaken"))
	# playback: cue starts, duration > 0, hold/duck active
	g.debug_set_mode("classic", false)
	g.debug_set_hero("nova", false)
	g.set_voice_on(true)
	g.set_voice_level(2)
	g.set_subtitles_on(true)
	g._enter_title(true)
	g.voice.reset_session()
	var d_start: float = g.play_voice_cue("nova", "start", true)
	_ok("voice_cue_plays_returns_duration", d_start > 0.3 and g.voice.current_event == "start" and g.voice.current_hero == "nova" and g.voice.is_playing(), "dur=%.3f" % d_start)
	_ok("voice_cue_sets_hold_and_subtitle", g.voice.hold_left > 0.0 and g.ui.is_subtitle_visible() and g.ui.last_subtitle_text == Cfg.voice_line("nova", "start") and g.ui.last_subtitle_speaker == "诺瓦 NOVA", "%s | %s" % [g.ui.last_subtitle_speaker, g.ui.last_subtitle_text])
	_ok("voice_cue_duck_starts", g.voice.is_ducking() and g.voice.stats_duck_events >= 1)
	# advance the duck timeline: within 0.15s duck_db approaches -6 dB; Music bus reflects it
	for i in 9:
		g._tick_voice(1.0 / 60.0)
	var music_i: int = AudioServer.get_bus_index("Music")
	_ok("voice_duck_ramps_to_minus6", abs(g.voice.duck_db - (-6.0)) < 0.05 and abs(AudioServer.get_bus_volume_db(music_i) - (-6.0)) < 0.05, "duck=%.2f bus=%.2f" % [g.voice.duck_db, AudioServer.get_bus_volume_db(music_i)])
	# priority: same-or-lower priority blocked while hold is open
	var blocked_low: float = g.play_voice_cue("nova", "overtake")
	_ok("voice_priority_blocks_lower", blocked_low == 0.0 and g.voice.current_event == "start" and g.voice.stats_blocked_prio >= 1, "ret=%.2f" % blocked_low)
	# higher priority preempts
	var d_hit: float = g.play_voice_cue("nova", "hit")
	_ok("voice_priority_preempts_higher", d_hit > 0.1 and g.voice.current_event == "hit" and g.voice.current_prio == Cfg.voice_prio("hit"), "event=%s" % g.voice.current_event)
	# cooldown: same event blocked right after
	var cd_block: float = g.voice.play_cue("nova", "hit", false)
	_ok("voice_cooldown_blocks_repeat", cd_block == 0.0 and g.voice.stats_blocked_cooldown >= 1)
	# force bypasses cooldown+priority
	var d_force: float = g.play_voice_cue("nova", "select", true)
	_ok("voice_force_bypasses_gates", d_force > 0.3 and g.voice.current_event == "select")
	# duck release: advance past hold + out -> duck back to 0
	var duck_steps: int = int((g.voice._duck_hold + Cfg.VOICE_DUCK_OUT + 0.15) * 60.0)
	for i in duck_steps:
		g._tick_voice(1.0 / 60.0)
	_ok("voice_duck_releases_to_zero", (not g.voice.is_ducking()) and abs(g.voice.duck_db) < 0.01 and abs(AudioServer.get_bus_volume_db(music_i)) < 0.01, "duck=%.3f active=%s" % [g.voice.duck_db, str(g.voice.is_ducking())])
	# subtitle auto-fade
	for i in int((Cfg.VOICE_SUBTITLE_TIME + 0.3) * 60.0):
		g.ui.tick(1.0 / 60.0)
	_ok("voice_subtitle_autofades", not g.ui.is_subtitle_visible())
	# subtitles off -> cue plays but no subtitle
	g.set_subtitles_on(false)
	g.voice.reset_session()
	g.ui.hide_subtitle()
	var d_nosub: float = g.play_voice_cue("mira", "select", true)
	_ok("voice_subtitles_off_hides_strip", d_nosub > 0.3 and not g.ui.is_subtitle_visible() and g.voice.current_hero == "mira")
	g.set_subtitles_on(true)
	# voice off -> no playback
	g.set_voice_on(false)
	g.voice.reset_session()
	var d_off: float = g.play_voice_cue("mira", "start", true)
	_ok("voice_off_blocks_cue", d_off == 0.0 and not g.voice.is_playing() and AudioServer.is_bus_mute(AudioServer.get_bus_index("Voice")))
	g.set_voice_on(true)
	_ok("voice_on_restores_bus", not AudioServer.is_bus_mute(AudioServer.get_bus_index("Voice")))
	# select screen audition: entering select plays hero select line + subtitle
	g.voice.reset_session()
	g._enter_title(true)
	g.enter_select()
	_ok("voice_select_enter_auditions", g.state == ST_SELECT and g.voice.current_event == "select" and g.voice.current_hero == "nova" and g.ui.is_subtitle_visible() and g.ui.last_subtitle_text == Cfg.voice_line("nova", "select"))
	g.select_step(1)
	_ok("voice_select_step_auditions_hero", g.hero_id == "mira" and g.voice.current_hero == "mira" and g.voice.current_event == "select" and g.ui.last_subtitle_text == Cfg.voice_line("mira", "select"), "%s | %s" % [g.voice.current_hero, g.ui.last_subtitle_text])
	var hist0: int = g.voice.history.size()
	g._input_key(KEY_V)
	_ok("voice_select_v_replays", g.voice.history.size() == hist0 + 1 and g.voice.current_hero == "mira" and g.voice.current_event == "select")
	g._input_key(KEY_ESCAPE)
	# event hooks: perfect / hit / start / overtake / overtaken / finish (each hero has its own line)
	g.voice.reset_session()
	g.debug_set_mode("time_trial", false)
	g.debug_set_hero("volt", false)
	g._enter_title(true)
	g.start_from_title()
	_ok("voice_hook_start", g.voice.current_event == "start" and g.voice.current_hero == "volt" and g.ui.last_subtitle_text == Cfg.voice_line("volt", "start"))
	g.voice.reset_session()
	g.debug_place_race(50.0, 1)
	g.try_jump()
	_sim_until(g, 57.0)
	_ok("voice_hook_perfect", g.voice.current_event == "perfect" and g.ui.last_subtitle_text == Cfg.voice_line("volt", "perfect") and g.ui.last_subtitle_speaker == "伏特 VOLT", "%s | %s" % [g.voice.current_event, g.ui.last_subtitle_text])
	g.voice.reset_session()
	g.register_hit(null)
	_ok("voice_hook_hit", g.voice.current_event == "hit" and g.ui.last_subtitle_text == Cfg.voice_line("volt", "hit"))
	g.voice.reset_session()
	g.debug_set_mode("classic", false)
	g.debug_set_hero("echo", false)
	g.restart_race()
	_ok("voice_hook_start_classic_echo", g.voice.current_event == "start" and g.voice.current_hero == "echo" and g.ui.last_subtitle_text == Cfg.voice_line("echo", "start"))
	# every hero's event line is unique to that hero (subtitle == voice bank text, no cross-hero copy)
	var all_lines: Dictionary = {}
	var dup: bool = false
	for hid2 in Cfg.HERO_IDS:
		for ev2 in Cfg.VOICE_EVENTS:
			var t2: String = Cfg.voice_line(hid2, ev2)
			if all_lines.has(t2):
				dup = true
			all_lines[t2] = hid2 + "/" + ev2
	_ok("voice_lines_all_distinct_48", all_lines.size() == 48 and not dup, "%d" % all_lines.size())
	# pause: voice stream_paused semantics (not in selftest logic mode) checked via pause/unpause methods
	g.voice.reset_session()
	g.play_voice_cue("echo", "start", true)
	g.voice.pause()
	_ok("voice_pause_sets_stream_paused", g.voice.player.stream_paused == true)
	g.voice.unpause()
	_ok("voice_unpause_clears_stream_paused", g.voice.player.stream_paused == false)
	# legacy save without new keys -> defaults
	var legc := ConfigFile.new()
	legc.set_value("audio", "music_on", true)
	legc.set_value("audio", "music_level", 2)
	legc.set_value("audio", "sfx_on", true)
	legc.set_value("audio", "sfx_level", 2)
	g.set_master_on(false)
	g.set_voice_on(false)
	g.set_subtitles_on(false)
	g.set_rival_difficulty(2)
	legc.save(g.save_path)
	g.load_best()
	_ok("voice_legacy_save_defaults_newkeys", g.master_on == true and g.master_level == 2 and g.voice_on == true and g.voice_level == 2 and g.subtitles_on == true and g.rivals_on == true and g.rival_difficulty == 1)

	# ---------- 36. round 5 (M1): 4-way audio panel ----------
	g.set_master_on(true)
	g.set_master_level(2)
	g.set_voice_on(true)
	g.set_voice_level(2)
	g.set_subtitles_on(true)
	g.set_music_level(2)
	g.set_sfx_level(2)
	g._enter_title(true)
	_ok("audio_panel_4_rows_nodes", g.ui._audio_master_btns.size() == 4 and g.ui._audio_music_btns.size() == 4 and g.ui._audio_sfx_btns.size() == 4 and g.ui._audio_voice_btns.size() == 4 and g.ui._audio_master_toggle_btn != null and g.ui._audio_voice_toggle_btn != null and g.ui._audio_sub_btn != null and g.ui._audio_audition_btn != null)
	_ok("audio_panel_level_bars_4", g.ui._audio_level_bars.size() == 4 and g.ui._audio_level_bars.has("master") and g.ui._audio_level_bars.has("music") and g.ui._audio_level_bars.has("sfx") and g.ui._audio_level_bars.has("voice"))
	g.open_audio_panel()
	_ok("audio_panel_opens_4_rows", g.ui.is_audio_panel_open())
	# master level applies to the Master bus; mute at 0
	g.set_master_level(1)
	var mi_bus: int = AudioServer.get_bus_index("Master")
	_ok("audio_master_level_low_applies_bus", abs(AudioServer.get_bus_volume_db(mi_bus) - (-8.0)) < 0.01 and not AudioServer.is_bus_mute(mi_bus), "db=%.2f" % AudioServer.get_bus_volume_db(mi_bus))
	g.set_master_level(0)
	_ok("audio_master_level0_mutes_bus", AudioServer.is_bus_mute(mi_bus) or AudioServer.get_bus_volume_db(mi_bus) <= -70.0)
	g.set_master_level(2)
	_ok("audio_master_level_mid_restores", abs(AudioServer.get_bus_volume_db(mi_bus)) < 0.01 and not AudioServer.is_bus_mute(mi_bus), "db=%.2f" % AudioServer.get_bus_volume_db(mi_bus))
	g.set_master_level(3)
	_ok("audio_master_level_high_plus3", abs(AudioServer.get_bus_volume_db(mi_bus) - 3.0) < 0.01 and not AudioServer.is_bus_mute(mi_bus), "db=%.2f" % AudioServer.get_bus_volume_db(mi_bus))
	g.set_master_level(2)
	g.set_master_on(false)
	_ok("audio_master_off_mutes_bus", AudioServer.is_bus_mute(mi_bus) and g.ui._audio_master_toggle_btn.text == "关")
	g.set_master_on(true)
	_ok("audio_master_on_restores_bus", not AudioServer.is_bus_mute(mi_bus) and g.ui._audio_master_toggle_btn.text == "开")
	# voice level applies to Voice bus
	g.set_voice_level(3)
	var vi_bus: int = AudioServer.get_bus_index("Voice")
	_ok("audio_voice_level_high_applies_bus", abs(AudioServer.get_bus_volume_db(vi_bus) - 1.0) < 0.01 and not AudioServer.is_bus_mute(vi_bus), "db=%.2f" % AudioServer.get_bus_volume_db(vi_bus))
	g.set_voice_level(1)
	_ok("audio_voice_level_low_applies_bus", abs(AudioServer.get_bus_volume_db(vi_bus) - (-8.0)) < 0.01)
	g.set_voice_level(0)
	_ok("audio_voice_level0_mutes_bus", AudioServer.is_bus_mute(vi_bus) or AudioServer.get_bus_volume_db(vi_bus) <= -70.0)
	g.set_voice_level(2)
	# keyboard: 3 toggles voice, 4 toggles subtitles, PgUp/PgDn master, [ ] voice
	var v_before: bool = g.voice_on
	g._input_key(KEY_3)
	_ok("audio_panel_key3_toggles_voice", g.voice_on != v_before and g.ui._audio_voice_toggle_btn.text == ("开" if g.voice_on else "关"))
	g._input_key(KEY_3)
	var sub_before: bool = g.subtitles_on
	g._input_key(KEY_4)
	_ok("audio_panel_key4_toggles_subtitles", g.subtitles_on != sub_before and g.ui._audio_sub_btn.text == ("开" if g.subtitles_on else "关"))
	g._input_key(KEY_4)
	g.set_master_level(2)
	g._input_key(KEY_PAGEUP)
	_ok("audio_panel_pgup_raises_master", g.master_level == 3, str(g.master_level))
	g._input_key(KEY_PAGEDOWN)
	g._input_key(KEY_PAGEDOWN)
	_ok("audio_panel_pgdn_lowers_master", g.master_level == 1, str(g.master_level))
	g._input_key(KEY_PAGEUP)
	g.set_voice_level(2)
	g._input_key(KEY_BRACKETRIGHT)
	_ok("audio_panel_bracket_right_raises_voice", g.voice_level == 3, str(g.voice_level))
	g._input_key(KEY_BRACKETLEFT)
	g._input_key(KEY_BRACKETLEFT)
	_ok("audio_panel_bracket_left_lowers_voice", g.voice_level == 1, str(g.voice_level))
	g._input_key(KEY_BRACKETRIGHT)
	var vh0: int = g.voice.history.size()
	g._input_key(KEY_V)
	_ok("audio_panel_v_auditions_voice", g.voice.history.size() == vh0 + 1 and g.ui.is_subtitle_visible())
	g._input_key(KEY_ESCAPE)
	_ok("audio_panel_esc_closes_after_m1", not g.ui.is_audio_panel_open())
	# persistence of the 4 new keys
	g.set_master_level(1)
	g.set_voice_level(3)
	g.set_subtitles_on(false)
	g.set_master_on(false)
	g.set_voice_on(false)
	var pcfg := ConfigFile.new()
	var perr: int = pcfg.load(g.save_path)
	_ok("audio_panel_4way_saved_to_file", perr == OK and bool(pcfg.get_value("audio", "master_on", true)) == false and int(pcfg.get_value("audio", "master_level", -1)) == 1 and bool(pcfg.get_value("audio", "voice_on", true)) == false and int(pcfg.get_value("audio", "voice_level", -1)) == 3 and bool(pcfg.get_value("audio", "subtitles", true)) == false, "err=%d" % perr)
	# reload from disk before resetting in-memory state (setters persist, so load first)
	g.load_best()
	_ok("audio_panel_4way_roundtrip_reload", g.master_on == false and g.master_level == 1 and g.voice_on == false and g.voice_level == 3 and g.subtitles_on == false, "m=%s/%d v=%s/%d sub=%s" % [str(g.master_on), g.master_level, str(g.voice_on), g.voice_level, str(g.subtitles_on)])
	g.set_master_on(true)
	g.set_voice_on(true)
	g.set_subtitles_on(true)
	g.set_master_level(2)
	g.set_voice_level(2)
	g.save_settings()
	# level bars respond to bus output (set a bar value from a simulated peak)
	g.open_audio_panel()
	g.play_sfx("hit")
	var t_bar0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_bar0 < 120:
		await g.get_tree().process_frame
	g.ui.tick(1.0 / 60.0)
	var sfx_bar: ProgressBar = g.ui._audio_level_bars["sfx"]["bar"]
	_ok("audio_panel_level_bar_tracks_output", sfx_bar.value > 0.05, "bar=%.3f" % sfx_bar.value)
	g.ui.hide_audio_panel()
	g.set_music_on(true)
	g.set_sfx_on(true)
	g.set_music_level(2)
	g.set_sfx_level(2)

	# cleanup
	var da2: DirAccess = DirAccess.open("user://")
	if da2 != null and da2.file_exists("neon_dash_selftest_save.cfg"):
		da2.remove("neon_dash_selftest_save.cfg")
	if da2 != null and da2.file_exists("neon_dash_selftest_ghost.cfg"):
		da2.remove("neon_dash_selftest_ghost.cfg")
	# Stop headless audio, then print and quit.
	g._shutdown_audio()
	print("SELFTEST SUMMARY: PASS=%d FAIL=%d" % [_pass, _fail])
	print("SELFTEST RESULT: %s" % ("PASS" if _fail == 0 else "FAIL"))
	# Wait one frame so quit() lands after this frame's deferred _ready callback, then exit.
	await g.get_tree().process_frame
	g.get_tree().quit(0 if _fail == 0 else 1)


static func _count_prefixed(node: Node, prefix: String) -> int:
	var n: int = 0
	for c in node.get_children():
		if str(c.name).begins_with(prefix):
			n += 1
	return n
