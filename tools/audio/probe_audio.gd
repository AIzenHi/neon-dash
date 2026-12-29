extends SceneTree
# Neon Dash M1 真机可听验收探针（只读：实例化 res://main.tscn 一次，读引擎内部状态，不写存档、不改档、不截图）。
#
# 用法（有真实声卡的机器 / 云机 WASAPI 均可）:
#   Godot_v4.8-stable_win64.exe --path <neon-dash> --resolution 640x360 -s tools/audio/probe_audio.gd
#   （无窗口 / 远程会话可用：--headless --audio-driver WASAPI --path <neon-dash> -s tools/audio/probe_audio.gd）
# 约 3 秒自退。输出 PROBE ... 行：
#   driver / mix_rate / buses / limiter
#   bgm.playing / playback position / volume_db / stream
#   peak_master_L / peak_master_R（播放 1 s 后的 Master 总线峰值，dBFS；P0 验收要求 >= -14 dBFS 且 driver=WASAPI）
#   play_sfx("jump") 后的音量与推进；Music / Sfx / Voice 三条总线的 send 与电平
# 退出码：0 = 全部探针条件满足；2 = 探测完成但数值不达标（打印 PROBE_RESULT: FAIL ...）。

var t0 := 0
var stage := 0
var ps: Node = null
var peak_bgm_l := -999.0
var peak_bgm_r := -999.0
var peak_after_jump_l := -999.0
var stage_t := 0


func _initialize() -> void:
	t0 = Time.get_ticks_msec()
	print("PROBE driver=", AudioServer.get_driver_name(), " mix_rate=", AudioServer.get_mix_rate(), " out=", AudioServer.output_device, " buses=", AudioServer.bus_count)
	for i in AudioServer.bus_count:
		print("PROBE bus ", i, " name=", AudioServer.get_bus_name(i), " db=", AudioServer.get_bus_volume_db(i), " mute=", AudioServer.is_bus_mute(i), " send=", AudioServer.get_bus_send(i))
	var ogg: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_file("res://audio/music/neon_dash_bgm.ogg")
	print("PROBE ogg_load_from_file=", str(ogg != null), " len=", (ogg.get_length() if ogg != null else -1.0))
	var wav: AudioStreamWAV = AudioStreamWAV.load_from_file("res://audio/sfx/jump.wav")
	print("PROBE wav_load_from_file=", str(wav != null), " len=", (wav.get_length() if wav != null else -1.0), " fmt=", (wav.format if wav != null else -1), " stereo=", (wav.stereo if wav != null else false), " rate=", (wav.mix_rate if wav != null else 0), " bytes=", (wav.data.size() if wav != null else 0))
	var scene: PackedScene = load("res://main.tscn")
	print("PROBE main_scene_loaded=", str(scene != null))
	if scene != null:
		ps = scene.instantiate()
		root.add_child(ps)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	var now: int = Time.get_ticks_msec()
	var el: float = float(now - t0) / 1000.0
	if stage == 0 and el > 1.5:
		stage = 1
		stage_t = now
		print("PROBE t=", el, " state=", ps.get("state"), " bgm_null=", str(ps.get("bgm") == null))
		var bgm = ps.get("bgm")
		if bgm != null:
			print("PROBE bgm.playing=", bgm.playing, " pos=", bgm.get_playback_position(), " db=", bgm.volume_db, " stream=", bgm.stream, " stream_paused=", bgm.stream_paused, " has_pb=", str(bgm.get_stream_playback() != null), " bus=", bgm.bus)
		print("PROBE bgm_active=", ps.get("bgm_active"), " bgm_sector=", ps.get("bgm_sector"), " music_on=", ps.get("music_on"), " music_level=", ps.get("music_level"), " sfx_on=", ps.get("sfx_on"), " sfx_level=", ps.get("sfx_level"), " master_level=", ps.get("master_level"), " voice_level=", ps.get("voice_level"), " selftest_mode=", ps.get("selftest_mode"))
		var mi: int = AudioServer.get_bus_index("Music")
		var si: int = AudioServer.get_bus_index("Sfx")
		var vi: int = AudioServer.get_bus_index("Voice")
		var master_i: int = AudioServer.get_bus_index("Master")
		var lim_desc: String = "none"
		for ei in AudioServer.get_bus_effect_count(master_i):
			var eff: AudioEffect = AudioServer.get_bus_effect(master_i, ei)
			if eff is AudioEffectLimiter:
				lim_desc = "%s(thr=%.1f,ceil=%.1f)" % [eff.get_class(), (eff as AudioEffectLimiter).threshold_db, (eff as AudioEffectLimiter).ceiling_db]
		print("PROBE music_bus_idx=", mi, " sfx_bus_idx=", si, " voice_bus_idx=", vi, " music_bus_db=", (AudioServer.get_bus_volume_db(mi) if mi >= 0 else 0.0), " limiter=", lim_desc)
		print("PROBE peak_master_L=", AudioServer.get_bus_peak_volume_left_db(0, 0), " peak_master_R=", AudioServer.get_bus_peak_volume_right_db(0, 0))
		print("PROBE sfx_count=", ps.get("sfx").size(), " sfx_new_count=", ps.get("sfx_new").size(), " sfx_jump_db=", ps.get("sfx")["jump"].volume_db, " rivals_active=", ps.get("rivals").active, " rivals_n=", ps.get("rivals").rivals.size(), " rivals_rank=", ps.get("rivals").rank)
	if stage == 1:
		# Phase 1: 1 s BGM-only window (already playing since _ready; the 1.5 s lead-in covers warm-up).
		var pl: float = AudioServer.get_bus_peak_volume_left_db(0, 0)
		var pr: float = AudioServer.get_bus_peak_volume_right_db(0, 0)
		if pl > peak_bgm_l:
			peak_bgm_l = pl
		if pr > peak_bgm_r:
			peak_bgm_r = pr
		if (now - stage_t) > 1000:
			stage = 2
			stage_t = now
			print("PROBE peak2_L=", AudioServer.get_bus_peak_volume_left_db(0, 0), " peak2_R=", AudioServer.get_bus_peak_volume_right_db(0, 0), " bgm2.playing=", ps.get("bgm").playing, " pos=", ps.get("bgm").get_playback_position())
			ps.call("play_sfx", "jump")
			var sfx2 = ps.get("sfx")
			if sfx2 != null and sfx2.has("jump"):
				print("PROBE after play_sfx jump: playing=", sfx2["jump"].playing, " last_sfx=", ps.get("last_sfx"), " db=", sfx2["jump"].volume_db)
			peak_after_jump_l = -999.0
	if stage == 2:
		# Phase 2: 0.15 s after play_sfx("jump"): the jump one-shot peak should appear on the Sfx bus / Master.
		var pl2: float = AudioServer.get_bus_peak_volume_left_db(0, 0)
		if pl2 > peak_after_jump_l:
			peak_after_jump_l = pl2
		if (now - stage_t) > 150:
			stage = 3
			print("PROBE peak3_L=", AudioServer.get_bus_peak_volume_left_db(0, 0), " peak3_R=", AudioServer.get_bus_peak_volume_right_db(0, 0))
			var sfx3 = ps.get("sfx")
			if sfx3 != null and sfx3.has("jump"):
				print("PROBE after 0.15s jump playing=", sfx3["jump"].playing, " pos=", sfx3["jump"].get_playback_position())
			print("PROBE peak_bgm_1s_L=", peak_bgm_l, " peak_bgm_1s_R=", peak_bgm_r, " peak_with_jump_L=", peak_after_jump_l)
			# voice cue smoke test: start a character line and confirm the Voice bus / duck engage.
			var vdur: float = ps.call("play_voice_cue", "nova", "start", true)
			var v = ps.get("voice")
			print("PROBE voice_cue dur=", vdur, " event=", v.current_event, " hero=", v.current_hero, " hold=", v.hold_left, " duck_db=", v.duck_db, " subtitle=", str(ps.ui.last_subtitle_text != ""))
			var ok: bool = AudioServer.get_driver_name() == "WASAPI" and ps.get("bgm").playing and peak_bgm_l >= -14.0 and peak_bgm_r >= -14.0 and vdur > 0.0
			print("PROBE_RESULT: %s driver=%s peak_master_L=%.2f peak_master_R=%.2f bgm.playing=%s peak_ok=%s voice_dur=%.2f" % ["PASS" if ok else "FAIL", AudioServer.get_driver_name(), peak_bgm_l, peak_bgm_r, str(ps.get("bgm").playing), str(peak_bgm_l >= -14.0), vdur])
			ps.call("_shutdown_audio")
			quit(0 if ok else 2)
