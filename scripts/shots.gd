extends RefCounted
# Headful screenshot driver: `Godot --rendering-driver vulkan --resolution 1280x720 --path . -- --shots`
# Poses the live scene (real nodes, materials, UI) at each required stage and
# saves the PNGs into res://shots/ (20 legacy + 4 M1 shots = 24). Optionally
# `-- --shots --shot-only=N` captures a single shot for quick debugging (1..23).

const Cfg = preload("res://scripts/game_config.gd")

const ST_RACE := 1
const ST_PAUSED := 2
const ST_RESULT := 3


static func _clear_ghost(g) -> void:
	var da: DirAccess = DirAccess.open("user://")
	if da != null and da.file_exists(g.ghost_path.get_file()):
		da.remove(g.ghost_path.get_file())
	g.ghost_data = {}
	g.ghost_enabled = false
	if g.ghost_root != null:
		g.ghost_root.visible = false


static func run(g) -> void:
	var t0: int = Time.get_ticks_msec()
	g.shots_mode = true
	g.save_path = "user://neon_dash_shots_save.cfg"
	var only: int = -1
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--shot-only="):
			only = int(str(a).split("=")[1])
	var out_dir: String = ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	# Force a 1280x720 drawing surface regardless of the remote desktop size.
	var win: Window = g.get_window()
	print("WINDOW before size=%s mode=%d screen=%s usable=%s scale=%.2f viewport=%s" % [str(win.size), win.mode, str(DisplayServer.screen_get_size()), str(DisplayServer.screen_get_usable_rect()), DisplayServer.screen_get_scale(), str(g.get_viewport().get_visible_rect().size)])
	win.borderless = true
	win.size = Vector2i(1280, 720)
	print("WINDOW after size=%s viewport=%s" % [str(win.size), str(g.get_viewport().get_visible_rect().size)])
	var vp: Viewport = g.get_viewport()
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = false
	vp.use_debanding = false
	print("SHOTS BEGIN out_dir=%s only=%d uptime_ms=%d" % [out_dir, only, Time.get_ticks_msec()])

	_clear_ghost(g)
	g.best_data = {"best_score": 2480, "best_time": 42.6, "best_tokens": 58, "best_grade": "B", "best_hits": 1}
	g.save_best(g.best_data)
	g.tt_best_time = 0.0
	g.tt_best_grade = "-"
	g.endless_best_dist = 0.0
	g.endless_best_grade = "-"
	# M1 shots (and the legacy race shots) must not leave the title-page rivals around
	g.rivals_on = true
	g.rival_difficulty = 1
	if g.rivals != null:
		g.rivals.configure(true, 1)
		g.rivals.despawn()
	g.set_subtitles_on(true)
	g.set_master_on(true)
	g.set_master_level(2)
	g.set_voice_on(true)
	g.set_voice_level(2)
	var ok_count: int = 0

	# 01 — title screen (default hero nova, classic mode)
	if only < 0 or only == 1:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g._enter_title(true)
		g.title_time = 0.75
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("01_title.png"), 1, t0):
			ok_count += 1

	# 08 (file 01b) — character select roster screen, mira previewed live on the track
	if only < 0 or only == 8:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g._enter_title(true)
		g.title_time = 0.45
		g.enter_select()
		g.select_step(1)
		g.title_time = 0.75
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("01b_roster.png"), 1, t0):
			ok_count += 1

	# 02 — early race: sprinting toward the first obstacle row, coins ahead
	if only < 0 or only == 2:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g.debug_set_race_state(38.0, 1, 0.0, false, false, 4, 0, 6.6)
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("02_race_early.png"), 1, t0):
			ok_count += 1

	# 03 — mid race: sliding into slide_gate at 335 m (purple/pink zone)
	if only < 0 or only == 3:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g.debug_set_race_state(333.2, 1, 0.0, false, true, 28, 0, 23.2)
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("03_race_mid.png"), 1, t0):
			ok_count += 1

	# 04 — late race: over low_bar at 495 m (gold/orange zone)
	if only < 0 or only == 4:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g.debug_set_race_state(493.0, 0, 0.16, true, false, 46, 1, 31.8)
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("04_race_late.png"), 1, t0):
			ok_count += 1

	# 05 — finish approach: 585 m, glowing finish gate + remaining coin line
	if only < 0 or only == 5:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g.debug_set_race_state(585.0, 1, 0.0, false, false, 63, 0, 36.9)
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("05_finish.png"), 1, t0):
			ok_count += 1

	# 06 — result page (A grade, new record over previous best 2480)
	if only < 0 or only == 6:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g.debug_set_race_state(600.0, 1, 0.0, false, false, 63, 0, 37.76)
		g.finish_time = 37.76
		g.state = ST_RESULT
		var final_score: int = 1200 + 63 * Cfg.TOKEN_SCORE - 0 * Cfg.HIT_PENALTY
		var grade: String = Cfg.grade_for(final_score, 0)
		g.best_data = {"best_score": final_score, "best_time": 37.76, "best_tokens": 63, "best_grade": grade, "best_hits": 0}
		g.save_best(g.best_data)
		g.new_record = true
		g.result_data = {
			"time": 37.76, "tokens": 63, "hits": 0, "score": final_score, "grade": grade,
			"prev_best": 2480, "best": g.best_data.duplicate(), "new_record": true,
			"hero_id": "nova", "hero_cn": "诺瓦", "hero_en": "NOVA",
			"mode": "classic", "mode_cn": "经典竞速", "mode_en": "CLASSIC", "distance": 600.0,
		}
		g.ui.update_flash(0.0)
		g.ui.show_result(g.result_data)
		g.ui.show_screen("result")
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("06_result.png"), 1, t0):
			ok_count += 1

	# 07 — pause overlay mid-run at 240 m
	if only < 0 or only == 7:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g.debug_set_race_state(240.0, 1, 0.0, false, false, 18, 0, 16.4)
		g.state = ST_PAUSED
		g.ui.set_pause_stats(240.0, g.compute_score(), 18, 0)
		g.ui.set_pause_mode(g.mode, false)
		g.ui.show_screen("pause")
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("07_pause.png"), 1, t0):
			ok_count += 1

	# 09 (file 08) — mira in the cyan zone: high jump (jump_mul 1.16) over the 55 m low_bar
	if only < 0 or only == 9:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("mira", false)
		g.debug_set_race_state(51.4, 1, 0.22, true, false, 6, 0, 4.35)
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("08_race_mira.png"), 1, t0):
			ok_count += 1

	# 10 (file 09) — blaze in the gold zone: turbo speed 19 m/s+, header chip lit red/orange
	if only < 0 or only == 10:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("blaze", false)
		g.debug_set_race_state(406.0, 2, 0.0, false, false, 50, 0, 27.0)
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("09_race_blaze.png"), 1, t0):
			ok_count += 1

	# 11 (file 10) — mode select screen, time_trial highlighted
	if only < 0 or only == 11:
		g.debug_set_hero("nova", false)
		g._enter_title(true)
		g.title_time = 0.4
		g.enter_mode_select()
		g.mode_step(1)
		g.title_time = 0.7
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("10_mode_select.png"), 1, t0):
			ok_count += 1

	# 12 (file 11) — magnet buff: coins pulled across lanes, shield pickup ahead, combo x7 HUD
	if only < 0 or only == 12:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g.debug_set_race_state(86.5, 0, 0.0, false, false, 10, 0, 6.2)
		g.magnet_t = 4.2
		g.combo = 7
		g.combo_t = 1.7
		g.combo_max = 7
		g.tokens = 12
		for c in g.coins:
			var cd: float = float(c["d"])
			if abs(cd - 88.5) < 0.1:
				c["pulling"] = true
				c["px"] = -1.25
				c["py"] = 1.30
				c["pz"] = -88.0
			elif abs(cd - 92.0) < 0.1:
				c["pulling"] = true
				c["px"] = -0.55
				c["py"] = 1.62
				c["pz"] = -89.3
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("11_items_magnet.png"), 1, t0):
			ok_count += 1

	# 13 (file 12) — time_trial: PERFECT popup + combo x12 + shield/boost buffs, mid jump over 55 m low_bar
	if only < 0 or only == 13:
		g.debug_set_mode("time_trial", false)
		g.debug_set_hero("nova", false)
		g.debug_set_race_state(52.0, 1, 0.24, true, false, 24, 0, 13.4)
		g.bonus_score = 175
		g.combo_bonus_total = 100
		g.perfect_bonus_total = 75
		g.perfect_count = 1
		g.perfect_done["jump"] = true
		g.combo = 12
		g.combo_t = 1.5
		g.combo_max = 12
		g.shield_active = 1
		g.boost_t = 3.0
		g.refresh_visuals(0.0, true)
		g.ui.show_perfect("PERFECT · 完美跳跃  +75")
		if await _capture(g, out_dir.path_join("12_combo_perfect.png"), 1, t0):
			ok_count += 1

	# 14 (file 13) — endless mode at 300 m with a semi-transparent ghost (luna) from an earlier run
	if only < 0 or only == 14:
		var gkeys := PackedFloat32Array()
		for i in 400:
			gkeys.append(float(i) * 0.1)
			gkeys.append(0.0)
			gkeys.append(0.0)
			gkeys.append(-float(i) * 0.1 * 17.0)
			gkeys.append(0.0)
		g.save_ghost("endless", "luna", 60.0, 4000, 1020.0, gkeys)
		g.ghost_enabled = true
		g.debug_set_mode("endless", false)
		g.debug_set_hero("nova", false)
		g.debug_set_race_state(303.0, 2, 0.0, false, false, 32, 1, 18.0)
		g.shield_active = 1
		g.double_jump_t = 8.4
		g.combo = 9
		g.combo_t = 1.2
		g.combo_max = 9
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("13_ghost_endless.png"), 1, t0):
			ok_count += 1
		g.ghost_enabled = false
		g.ghost_data = {}
		g.ghost_root.visible = false

	# 15 (file 14) — time trial result page: luna S grade at 35.42 s (target 36.00 s hit)
	if only < 0 or only == 15:
		g.debug_set_mode("time_trial", false)
		g.debug_set_hero("luna", false)
		g.debug_set_race_state(600.0, 1, 0.0, false, false, 48, 0, 35.42)
		g.finish_time = 35.42
		g.state = ST_RESULT
		g.ui.update_flash(0.0)
		g.result_data = {
			"time": 35.42, "tokens": 48, "hits": 0, "score": 4050, "grade": "S",
			"prev_best": 0, "best": g.best_data.duplicate(), "new_record": true,
			"hero_id": "luna", "hero_cn": "露娜", "hero_en": "LUNA",
			"mode": "time_trial", "mode_cn": "计时挑战", "mode_en": "TIME TRIAL",
			"distance": 600.0, "combo_max": 48, "perfect_count": 3,
			"bonus_score": 930, "combo_bonus": 720, "perfect_bonus": 210,
			"target_time": 36.0, "target_hit": true, "prev_best_time": 0.0,
			"best_time": 35.42, "best_grade": "S",
		}
		g.ui.show_result(g.result_data)
		g.ui.show_screen("result")
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("14_time_trial_result.png"), 1, t0):
			ok_count += 1

	# 16 (file 15) — audio settings panel over the title screen: 4 rows (master/music/sfx/voice) + level bars + subtitles switch
	if only < 0 or only == 16:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g.music_on = true
		g.music_level = 2
		g.sfx_on = true
		g.sfx_level = 2
		g.set_master_on(true)
		g.set_master_level(2)
		g.set_voice_on(true)
		g.set_voice_level(2)
		g.set_subtitles_on(true)
		g._enter_title(true)
		g.title_time = 0.75
		g.refresh_visuals(0.0, true)
		g.open_audio_panel()
		# make the meters show life: hold a BGM peak + a voice cue subtitle behind the panel
		g.ui._audio_level_bars["music"]["bar"].value = 0.62
		g.ui._audio_level_bars["sfx"]["bar"].value = 0.34
		g.ui._audio_level_bars["voice"]["bar"].value = 0.48
		g.ui._audio_level_bars["master"]["bar"].value = 0.71
		if await _capture(g, out_dir.path_join("15_audio_settings.png"), 1, t0):
			ok_count += 1
		g.ui.hide_audio_panel()

	# 17 (file 16) — time_trial luna sliding: PERFECT popup + shield-break flash/toast + boost buff + combo x14
	if only < 0 or only == 17:
		g.debug_set_mode("time_trial", false)
		g.debug_set_hero("luna", false)
		g.debug_set_race_state(133.0, 1, 0.0, false, true, 36, 0, 17.5)
		g.bonus_score = 635
		g.combo_bonus_total = 560
		g.perfect_bonus_total = 75
		g.perfect_count = 1
		g.perfect_done["slide"] = true
		g.combo = 14
		g.combo_t = 1.3
		g.combo_max = 14
		g.boost_t = 2.8
		g.shield_active = 0
		g.refresh_visuals(0.0, true)
		g.ui.update_shield_flash(0.55)
		g.ui.show_toast("护盾抵挡 · 破盾抵消本次受击", 1.2)
		g.ui.show_perfect("PERFECT · 完美滑铲  +75")
		if await _capture(g, out_dir.path_join("16_audio_fx.png"), 1, t0):
			ok_count += 1

	# 17 (file 17) — fixed title framing: hero on the right, clear of the start button
	if only < 0 or only == 17:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g._enter_title(true)
		g.title_time = 1.15
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("17_title_final.png"), 1, t0):
			ok_count += 1

	# 18 (file 18) — endless lap 3 (tier 2, 难度 3/4): extra rows, 4 BUFF icon pills, airborne/slide ghost
	if only < 0 or only == 18:
		var gkeys2 := PackedFloat32Array()
		var gjump2 := PackedFloat32Array()
		for i in 800:
			var modi: int = i % 40
			var is_slide_frame: bool = modi >= 34
			var is_jump_frame: bool = modi >= 10 and modi <= 22
			gkeys2.append(float(i) * 0.1)
			gkeys2.append(0.0)
			gkeys2.append(0.9 if is_jump_frame else 0.0)
			gkeys2.append(-float(i) * 0.1 * 17.3)
			gkeys2.append(1.0 if is_slide_frame else 0.0)
			gjump2.append((float(modi - 10) / 12.0) if is_jump_frame else -1.0)
		g.save_ghost("endless", "luna", 80.0, 5200, 1384.0, gkeys2, gjump2)
		g.ghost_enabled = true
		g.debug_set_mode("endless", false)
		g.debug_set_hero("nova", false)
		g.debug_set_race_state(1250.0, 1, 0.0, false, false, 128, 1, 73.4)
		g._extend_endless()
		g.magnet_t = 4.2
		g.shield_active = 1
		g.boost_t = 2.9
		g.double_jump_t = 7.6
		g.combo = 18
		g.combo_t = 1.6
		g.combo_max = 18
		g.tokens = 128
		g.hits = 1
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("18_buffs_endless.png"), 1, t0):
			ok_count += 1
		g.ghost_enabled = false
		g.ghost_data = {}
		g.ghost_root.visible = false

	# 19 (file 19) — classic result: luna Token x1.6 reaches S grade (3280)
	if only < 0 or only == 19:
		g.debug_set_mode("classic", false)
		g.reset_race_state()
		g.debug_set_hero("luna", false)
		g.debug_set_race_state(600.0, 1, 0.0, false, false, 52, 0, 36.4)
		g.finish_time = 36.4
		g.state = ST_RESULT
		g.ui.update_flash(0.0)
		var lscore: int = 1200 + 52 * 40
		var lgrade: String = Cfg.grade_for(lscore, 0)
		g.best_data = {"best_score": lscore, "best_time": 36.4, "best_tokens": 52, "best_grade": lgrade, "best_hits": 0}
		g.new_record = true
		g.result_data = {
			"time": 36.4, "tokens": 52, "hits": 0, "score": lscore, "grade": lgrade,
			"prev_best": 2480, "best": g.best_data.duplicate(), "new_record": true,
			"hero_id": "luna", "hero_cn": "露娜", "hero_en": "LUNA",
			"mode": "classic", "mode_cn": "经典竞速", "mode_en": "CLASSIC", "distance": 600.0,
			"combo_max": 52, "perfect_count": 3, "bonus_score": 0, "combo_bonus": 560, "perfect_bonus": 0,
		}
		g.ui.show_result(g.result_data)
		g.ui.show_screen("result")
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("19_luna_s_result.png"), 1, t0):
			ok_count += 1

	# 20 — classic race with 2 AI rivals: rank pill + overtake toast + subtitle strip (voice cue)
	if only < 0 or only == 20:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g.debug_set_rival_state(1, true)
		g.ghost_enabled = false
		g.ghost_data = {}
		g.ghost_root.visible = false
		g.debug_set_race_state(184.0, 1, 0.0, false, false, 22, 0, 11.6)
		g.rivals.debug_place_at(184.0, [-3.4, 6.5], [0, 2])
		g.rivals.rank = 2
		g.final_dash_done = false
		g.refresh_visuals(0.0, true)
		g.ui.update_hud({
			"time": 11.6, "score": 3268, "tokens": 22, "hits": 0, "distance": 184.0, "best_time": 42.6,
			"accent": Cfg.theme_primary(184.0), "hero_accent": g._hero_accent(), "near_finish": false, "mode": "classic",
			"max_hits": 0, "target_time": 0.0, "combo": 6, "combo_t": 1.8, "combo_max": 8, "buffs": "", "buffs_detail": {},
			"endless_tier": 0, "endless_lap": 1, "rank": 2, "racers": 3, "difficulty_cn": "标准",
		})
		g.ui.show_toast("超车！名次上升至 第 2 名", 1.2)
		g.play_voice_cue("nova", "overtake", true)
		g.ui._subtitle_panel.visible = true
		g.ui._subtitle_panel.modulate.a = 1.0
		if await _capture(g, out_dir.path_join("20_rivals_race.png"), 1, t0):
			ok_count += 1

	# 21 — classic result with rank table (player 2nd of 3, rivals finish above/below)
	if only < 0 or only == 21:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g.debug_set_rival_state(1, true)
		g.reset_race_state()
		g.restart_race()
		g.rivals.debug_place_at(600.0, [0.0, 0.0], [0, 2])
		g.rivals.rivals[0].finished = true
		g.rivals.rivals[0].dist = 600.0
		g.rivals.rivals[0].finish_time = 36.93
		g.rivals.rivals[1].finished = true
		g.rivals.rivals[1].dist = 600.0
		g.rivals.rivals[1].finish_time = 39.52
		g.rivals.race_time = 38.0
		g.distance = 600.0
		g.player_z = -600.0
		g.finish_time = 38.0
		g.race_time = 38.0
		var rtable: Dictionary = g.rivals.results(38.0)
		g.rivals.active = false
		var r_score: int = 1200 + 54 * Cfg.TOKEN_SCORE
		var r_grade: String = Cfg.grade_for(r_score, 1)
		g.result_data = {
			"time": 38.0, "tokens": 54, "hits": 1, "score": r_score, "grade": r_grade,
			"prev_best": 2480, "best": {"best_score": 2480, "best_time": 42.6, "best_tokens": 58, "best_grade": "B", "best_hits": 1}, "new_record": false,
			"hero_id": "nova", "hero_cn": "诺瓦", "hero_en": "NOVA", "mode": "classic", "mode_cn": "经典竞速", "mode_en": "CLASSIC", "distance": 600.0,
			"rank": int(rtable["rank"]), "total_racers": int(rtable["total"]), "rivals": rtable["rows"], "overtakes": 2, "overtaken": 3,
		}
		g.state = ST_RESULT
		g.ui.update_flash(0.0)
		g.ui.show_result(g.result_data)
		g.ui.show_screen("result")
		g.ui.show_subtitle("诺瓦 NOVA", Cfg.voice_line("nova", "finish_lose"), Cfg.get_hero("nova")["accent"], 2.0)
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("21_rivals_result.png"), 1, t0):
			ok_count += 1

	# 22 — character select with voice subtitle strip (audition line, V replays)
	if only < 0 or only == 22:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g.set_subtitles_on(true)
		g._enter_title(true)
		g.title_time = 0.45
		g.enter_select()
		g.select_step(1)
		g.title_time = 0.75
		g.voice.reset_session()
		g.play_voice_cue("mira", "select", true, true)
		g.ui._subtitle_panel.visible = true
		g.ui._subtitle_panel.modulate.a = 1.0
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("22_select_voice.png"), 1, t0):
			ok_count += 1

	# 23 — title with rival difficulty row (3 tiers, 标准 active) + subtitle left hidden
	if only < 0 or only == 23:
		g.debug_set_mode("classic", false)
		g.debug_set_hero("nova", false)
		g.debug_set_rival_state(1, true)
		g._enter_title(true)
		g.title_time = 1.15
		g.refresh_visuals(0.0, true)
		if await _capture(g, out_dir.path_join("23_title_rivals.png"), 1, t0):
			ok_count += 1

	_clear_ghost(g)
	var da: DirAccess = DirAccess.open("user://")
	if da != null:
		if da.file_exists("neon_dash_shots_save.cfg"):
			da.remove("neon_dash_shots_save.cfg")
		if da.file_exists("neon_dash_shots_ghost.cfg"):
			da.remove("neon_dash_shots_ghost.cfg")
	var elapsed: int = Time.get_ticks_msec() - t0
	var want: int = 24 if only < 0 else 1
	print("SHOTS SUMMARY: saved=%d/%d elapsed_ms=%d" % [ok_count, want, elapsed])
	print("SHOTS RESULT: %s" % ("PASS" if ok_count == want else "FAIL"))
	g.get_tree().quit(0 if ok_count == want else 1)


static func _capture(g, path: String, frames: int, t0: int) -> bool:
	var draw_t0: int = Time.get_ticks_msec()
	var stamps: Array = []
	for i in frames:
		await RenderingServer.frame_post_draw
		stamps.append(Time.get_ticks_msec() - draw_t0)
	var draw_ms: int = Time.get_ticks_msec() - draw_t0
	var tex: ViewportTexture = g.get_viewport().get_texture()
	var img: Image = tex.get_image()
	if img == null:
		print("SHOT_FAIL %s null image" % path)
		return false
	var err: int = img.save_png(path)
	print("SHOT %s %dx%d err=%d frames=%d draw_ms=%d frame_stamps=%s elapsed_ms=%d" % [path.get_file(), img.get_width(), img.get_height(), err, frames, draw_ms, str(stamps), Time.get_ticks_msec() - t0])
	return err == OK
