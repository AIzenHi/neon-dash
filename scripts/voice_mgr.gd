extends RefCounted
# Neon Dash M1 — P1-2: character voice director (single cue channel + priority + cooldown + duck + subtitles).
#
#  * 6 heroes x 8 events = 48 WAVs at res://audio/voice/<hero>/<event>.wav (48 kHz stereo 16-bit).
#  * One AudioStreamPlayer on the `Voice` bus: a higher-priority cue preempts the current one,
#    same-or-lower priority is blocked while `hold` (cue duration) is still open.
#  * Cooldown per event blocks identical spam (overtake / hit / perfect ...).
#  * While a cue plays, the Music bus is ducked by VOICE_DUCK_DB with 0.10 s in / 0.22 s out
#    (driven in tick(dt); the rising volume returns to the base bus volume when the hold ends).
#  * Subtitle callback: owner.on_subtitle(hero_cn, hero_en, text, accent, dur) -> UI strip.
#  * Lazily loaded + cached; missing file simply returns 0.0 (silent, no error).

const Cfg = preload("res://scripts/game_config.gd")

var player: AudioStreamPlayer = null
var voice_enabled: bool = true
var subtitles_on: bool = true
var cache: Dictionary = {}
var current_hero: String = ""
var current_event: String = ""
var current_prio: int = 99
var current_dur: float = 0.0
var hold_left: float = 0.0
var cooldown: Dictionary = {}
var history: Array = []            # last cues: [{hero, event, prio, t}] (selftest / debugging)
var duck_db: float = 0.0           # current duck offset applied to Music bus (<= 0)
var duck_target: float = 0.0
var _duck_release_t: float = 0.0
var _duck_active: bool = false
var _duck_in: float = Cfg.VOICE_DUCK_IN
var _duck_out: float = Cfg.VOICE_DUCK_OUT
var _duck_hold: float = 0.0
var stats_played: int = 0
var stats_blocked_prio: int = 0
var stats_blocked_cooldown: int = 0
var stats_missing: int = 0
var stats_duck_events: int = 0
var _clock: float = 0.0
var _last_sub: Dictionary = {}


func setup(parent: Node) -> void:
	if player != null and is_instance_valid(player):
		player.queue_free()
	player = AudioStreamPlayer.new()
	player.name = "VoiceCue"
	player.bus = "Voice"
	parent.add_child(player)
	reset_session()


func reset_session() -> void:
	cooldown.clear()
	history.clear()
	hold_left = 0.0
	current_hero = ""
	current_event = ""
	current_prio = 99
	current_dur = 0.0
	duck_db = 0.0
	duck_target = 0.0
	_duck_active = false
	_duck_hold = 0.0
	_duck_release_t = 0.0
	if player != null and is_instance_valid(player):
		player.stop()
		player.stream_paused = false


func set_voice_enabled(on: bool) -> void:
	voice_enabled = on
	if not on:
		stop()


func set_subtitles_on(on: bool) -> void:
	subtitles_on = on


func stop() -> void:
	if player != null and is_instance_valid(player):
		player.stop()
	hold_left = 0.0
	current_hero = ""
	current_event = ""
	current_prio = 99
	current_dur = 0.0


func pause() -> void:
	# Pause keeps the cue where it is (stream_paused), matching the BGM pause semantic.
	if player != null and is_instance_valid(player) and player.playing:
		player.stream_paused = true


func unpause() -> void:
	if player != null and is_instance_valid(player) and player.stream_paused:
		player.stream_paused = false


func load_stream(hero_id: String, event: String) -> AudioStream:
	var key: String = "%s/%s" % [hero_id, event]
	if cache.has(key):
		return cache[key]
	var st: AudioStreamWAV = null
	var path: String = Cfg.voice_rel_path(hero_id, event)
	if FileAccess.file_exists(path):
		st = AudioStreamWAV.load_from_file(path)
	if st == null and ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is AudioStreamWAV:
			st = res as AudioStreamWAV
	if st == null:
		push_error("Neon Dash: failed to load voice %s" % path)
	cache[key] = st
	return st


func is_playing() -> bool:
	return player != null and is_instance_valid(player) and player.playing


func is_blocked_by_priority(prio: int) -> bool:
	return hold_left > 0.0 and prio <= current_prio and is_playing()


func play_cue(hero_id: String, event: String, force: bool = false, from_select: bool = false) -> float:
	# Returns cue duration (seconds) when the cue started, 0.0 when blocked/missing/disabled.
	if not voice_enabled:
		return 0.0
	var line: String = Cfg.voice_line(hero_id, event)
	if line == "":
		stats_missing += 1
		return 0.0
	var prio: int = Cfg.voice_prio(event)
	var cd: float = Cfg.voice_cooldown(event)
	var last_t: float = float(cooldown.get(event, -999.0))
	if not force and _clock - last_t < cd:
		stats_blocked_cooldown += 1
		return 0.0
	if not force and is_blocked_by_priority(prio):
		stats_blocked_prio += 1
		return 0.0
	var st: AudioStream = load_stream(hero_id, event)
	if st == null:
		stats_missing += 1
		return 0.0
	var dur: float = st.get_length()
	if dur <= 0.0:
		dur = 1.2
	player.stop()
	player.stream = st
	player.volume_db = 0.0
	player.stream_paused = false
	player.play()
	current_hero = hero_id
	current_event = event
	current_prio = prio
	current_dur = dur
	hold_left = dur
	cooldown[event] = _clock
	stats_played += 1
	history.append({"hero": hero_id, "event": event, "prio": prio, "t": _clock, "dur": dur, "line": line})
	if history.size() > 64:
		history.pop_front()
	_start_duck(dur)
	_last_sub = {"hero": hero_id, "event": event, "line": line, "dur": dur, "t": _clock, "select": from_select}
	return dur


func _start_duck(hold: float) -> void:
	# Duck Music bus: 0.10 s ramp in, hold (cue duration), 0.22 s ramp out.
	_duck_active = true
	_duck_hold = max(hold, 0.05)
	_duck_release_t = 0.0
	stats_duck_events += 1


func _step_duck(dt: float) -> void:
	if not _duck_active:
		duck_db = 0.0
		return
	# Timeline: ramp-in (VOICE_DUCK_IN) -> hold (duck hold) -> ramp-out (VOICE_DUCK_OUT).
	var total_in: float = _duck_in
	if _duck_release_t <= 0.0 and duck_db > Cfg.VOICE_DUCK_DB + 0.01:
		duck_db = move_toward(duck_db, Cfg.VOICE_DUCK_DB, (abs(Cfg.VOICE_DUCK_DB) / max(total_in, 0.001)) * dt)
		# account the ramp-in time against the hold window
		_duck_hold = max(0.0, _duck_hold - dt)
		if _duck_hold <= 0.0:
			_duck_release_t = _duck_out
		return
	if _duck_hold > 0.0:
		duck_db = Cfg.VOICE_DUCK_DB
		_duck_hold = max(0.0, _duck_hold - dt)
		if _duck_hold <= 0.0:
			_duck_release_t = _duck_out
		return
	_duck_release_t = max(0.0, _duck_release_t - dt)
	duck_db = move_toward(duck_db, 0.0, (abs(Cfg.VOICE_DUCK_DB) / max(_duck_out, 0.001)) * dt)
	if _duck_release_t <= 0.0 and duck_db >= -0.01:
		duck_db = 0.0
		_duck_active = false


func tick(dt: float) -> void:
	_clock += dt
	if hold_left > 0.0:
		hold_left = max(0.0, hold_left - dt)
	_step_duck(dt)


func last_subtitle() -> Dictionary:
	return _last_sub


func is_ducking() -> bool:
	return _duck_active
