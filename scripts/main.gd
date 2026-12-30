extends Node3D
# Neon Dash — 3D neon parkour runner (Godot 4.8, Forward+).
# Everything in the scene is built procedurally in GDScript; hero/obstacles/
# coins/crystals use the GLB assets and the audio uses WAV/OGG streams loaded
# at runtime (no editor import step required).

const Cfg = preload("res://scripts/game_config.gd")
const Fonts = preload("res://scripts/fonts.gd")
const PlayerRigScript = preload("res://scripts/player_rig.gd")
const UIScript = preload("res://scripts/ui.gd")
const SelfTestScript = preload("res://scripts/selftest.gd")
const ShotsScript = preload("res://scripts/shots.gd")
const RivalsScript = preload("res://scripts/rivals.gd")
const VoiceMgrScript = preload("res://scripts/voice_mgr.gd")

# SELECT is appended at the end so TITLE=0 RACE=1 PAUSED=2 RESULT=3 stay stable.
# SELECT=4 and MODESELECT=5 are appended so TITLE..RESULT keep their old values.
enum GameState { TITLE, RACE, PAUSED, RESULT, SELECT, MODESELECT }

const Z_TOP := 28.0
const Z_BOTTOM := -662.0
const ARCH_DS := [30.0, 85.0, 140.0, 195.0, 250.0, 305.0, 360.0, 415.0, 470.0, 525.0, 580.0]
const SAVE_DEFAULT := "user://neon_dash_save.cfg"
const SAVE_SELFTEST := "user://neon_dash_selftest_save.cfg"
const SAVE_SHOTS := "user://neon_dash_shots_save.cfg"
const GHOST_DEFAULT := "user://neon_dash_ghost.cfg"
const GHOST_SELFTEST := "user://neon_dash_selftest_ghost.cfg"
const GHOST_SHOTS := "user://neon_dash_shots_ghost.cfg"
const ENDLESS_SEGMENT := 600.0

# ---- state
var selftest_mode := false
var shots_mode := false
var state: int = GameState.TITLE
var best_data: Dictionary = {}
var result_data: Dictionary = {}
var new_record := false
var save_path: String = SAVE_DEFAULT

# ---- hero roster
var hero_id: String = "nova"
var hero: Dictionary = {}
var _saved_hero_id: String = "nova"
var select_index: int = 0

# ---- modes
var mode_id: String = "classic"
var mode: Dictionary = {}
var _saved_mode_id: String = "classic"
var mode_select_index: int = 0
var tt_best_time := 0.0
var tt_best_grade := "-"
var endless_best_dist := 0.0
var endless_best_grade := "-"

# ---- items / buffs
var items: Array = []
var magnet_t := 0.0
var shield_active := 0
var shield_break_t := 0.0
var boost_t := 0.0
var double_jump_t := 0.0
var air_jumps_left := 0
var jump_base_y := 0.0

# ---- combo / perfect
var combo := 0
var combo_t := 0.0
var combo_max := 0
var combo_bonus_total := 0
var perfect_bonus_total := 0
var bonus_score := 0
var perfect_count := 0
var perfect_done: Dictionary = {"jump": false, "slide": false, "lane": false}
var pending_jump_d := -1.0
var pending_slide_d := -1.0
var pending_lane_d := -1.0

# ---- ghost
var ghost_path: String = GHOST_DEFAULT
var ghost_data: Dictionary = {}
var ghost_enabled := true
var ghost_keys: PackedFloat32Array = PackedFloat32Array()
var ghost_extra: PackedFloat32Array = PackedFloat32Array()
var ghost_last_t := -1.0
var ghost_root: Node3D
var ghost_model: Node3D
var ghost_slide_ring: MeshInstance3D
var ghost_hero_id: String = ""

# ---- audio settings / bgm state
const AUDIO_MUSIC_DB := [-80.0, -8.0, -3.0, 1.0]
const AUDIO_SFX_OFFSET_DB := [-80.0, -9.0, 0.0, 4.0]
const AUDIO_BUS_NAMES := ["Music", "Sfx", "Voice"]
const AUDIO_MASTER_DB := [-80.0, -8.0, 0.0, 3.0]    # mute / low / mid(default, unity) / high on the Master bus
const AUDIO_BUS_MUSIC_DB := [-80.0, -8.0, -3.0, 1.0]  # reported by _music_target_db()
const AUDIO_VOICE_DB := [-80.0, -8.0, -3.0, 1.0]
const AUDIO_LIMITER_THRESHOLD_DB := -3.0
const AUDIO_LIMITER_CEILING_DB := -0.5
const BGM_XFADE_OUT := 0.25
const BGM_XFADE_IN := 0.30
const BGM_FADE_IN_FROM_DB := -18.0
const SFX_NEW_NAMES := ["magnet", "shield_break", "boost", "double_jump", "perfect", "ghost", "mode_switch", "record"]
const BGM_SECTORS := ["sector1", "sector2", "sector3"]
var music_on := true
var music_level := 2
var sfx_on := true
var sfx_level := 2
var sfx_new: Dictionary = {}
var sfx_base_volumes: Dictionary = {}
var voice: VoiceMgrScript = null
var master_on := true
var master_level := 2
var voice_on := true
var voice_level := 2
var subtitles_on := true
var rivals: RivalsScript = null
var rivals_on := true
var rival_difficulty := Cfg.RIVAL_DEFAULT_DIFFICULTY
var sfx_counts: Dictionary = {}
var last_sfx: String = ""
var _bgm_streams: Dictionary = {}
var bgm_sector: String = "sector1"
var _bgm_pending: String = ""
var _bgm_fade: float = 1.0
var bgm_active: bool = false
var bgm_paused: bool = false
var _bgm_last_db: float = -999.0

# ---- endless generation
var endless_lap := 1
var endless_built_to := 600.0
var _base_obstacle_n := 0
var _base_coin_n := 0
var _base_item_n := 0
var _endless_vis_nodes: Array = []

# ---- gameplay
var race_time := 0.0
var distance := 0.0
var player_x := 0.0
var player_y := 0.0
var player_z := 0.0
var lane := 1
var target_lane := 1
var is_jumping := false
var jump_t := 0.0
var is_sliding := false
var slide_t := 0.0
var slide_vis := 0.0
var invuln_t := 0.0
var stumble_t := 0.0
var hit_flash_t := 0.0
var hits := 0
var tokens := 0
var speed := 13.0
var run_phase := 0.0
var final_dash_done := false
var zone2_toast_done := false
var finish_toast_done := false
var finish_time := 0.0

# ---- presentation
var title_time := 0.0
var anim_time := 0.0
var fov_kick := 0.0
var cam_shake_t := 0.0
var intro_cam_t := 0.0
var intro_from_pos := Vector3.ZERO
var intro_from_look := Vector3.ZERO
var cam_pos := Vector3.ZERO
var cam_look := Vector3.ZERO
var cam_fov := 68.0
var cam_snap_next := true

# ---- nodes
var world_env: Environment
var camera: Camera3D
var sun: DirectionalLight3D
var fill_light: DirectionalLight3D
var player_rig: Node3D
var ui: CanvasLayer
var bgm: AudioStreamPlayer
var bgm_b: AudioStreamPlayer
var _bgm_players: Array = []
var _bgm_active: int = 0
var _bgm_player_db: Array = [-80.0, -80.0]
var sfx: Dictionary = {}
var obstacles: Array = []
var coins: Array = []
var crystals: Array = []

var _asset_cache: Dictionary = {}
var _display_font: Font
var _zone_mats_primary: Array = []
var _zone_mats_secondary: Array = []
var _strip_mat_white: StandardMaterial3D
var _strip_mat_soft: StandardMaterial3D


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for a in args:
		if a == "--selftest":
			selftest_mode = true
		elif a == "--shots":
			shots_mode = true
	if selftest_mode:
		save_path = SAVE_SELFTEST
		ghost_path = GHOST_SELFTEST
	elif shots_mode:
		save_path = SAVE_SHOTS
		ghost_path = GHOST_SHOTS
	else:
		save_path = SAVE_DEFAULT
		ghost_path = GHOST_DEFAULT
	if shots_mode:
		print("READY_BEGIN uptime_ms=%d" % Time.get_ticks_msec())
	load_best()
	_build_world()
	_setup_ui()
	_setup_audio()
	if shots_mode:
		print("READY_END uptime_ms=%d" % Time.get_ticks_msec())
	_enter_title(true)
	_audio_selfcheck()
	if selftest_mode:
		call_deferred("_run_selftest_mode")
		return
	if shots_mode:
		call_deferred("_run_shots_mode")
		return
	_start_bgm()


func _run_selftest_mode() -> void:
	SelfTestScript.run(self)


func _run_shots_mode() -> void:
	ShotsScript.run(self)


func _process(delta: float) -> void:
	if selftest_mode or shots_mode:
		return
	var dt: float = min(delta, 0.05)
	match state:
		GameState.TITLE:
			title_time += dt
			ui.update_title_anim(title_time)
			_tick_voice(dt)
			ui.tick(dt)
			_request_bgm_sector("sector1")
			_tick_bgm(dt)
			refresh_visuals(dt, false)
		GameState.RACE:
			advance(dt)
		GameState.SELECT:
			title_time += dt
			_tick_voice(dt)
			ui.tick(dt)
			_request_bgm_sector("sector1")
			_tick_bgm(dt)
			refresh_visuals(dt, false)
		GameState.MODESELECT:
			title_time += dt
			_tick_voice(dt)
			ui.tick(dt)
			_request_bgm_sector("sector1")
			_tick_bgm(dt)
			refresh_visuals(dt, false)
		GameState.PAUSED:
			_tick_voice(dt)
			ui.tick(dt)
		GameState.RESULT:
			ui.tick(dt)
			refresh_visuals(dt, false)


func _exit_tree() -> void:
	_shutdown_audio()
	# Free the cached GLB template scenes (never added to the tree) so the
	# engine does not report leaked RIDs / ObjectDB instances at shutdown.
	for k in _asset_cache.keys():
		var n = _asset_cache[k]
		if n != null and n is Node and is_instance_valid(n):
			(n as Node).free()
	_asset_cache.clear()


# ============================================================ world building

func _load_glb(path: String) -> Node:
	if _asset_cache.has(path):
		return _asset_cache[path]
	var scene: Node = null
	var err: int = ERR_FILE_NOT_FOUND
	# Desktop: read the raw .glb at runtime (no import step needed).
	# Web / exported PCK: the raw .glb is not in the pack — use the imported scene.
	if FileAccess.file_exists(path):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		err = doc.append_from_file(path, st)
		if err == OK:
			scene = doc.generate_scene(st)
	if scene == null and ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is PackedScene:
			var inst: Node = (res as PackedScene).instantiate()
			if inst != null:
				inst.name = path.get_file().get_basename()
				scene = inst
	if scene == null:
		push_error("Neon Dash: failed to load GLB %s (err=%d)" % [path, err])
		_asset_cache[path] = null
		return null
	_asset_cache[path] = scene
	return scene


func _spawn_glb(path: String, parent: Node = null) -> Node3D:
	var base: Node = _load_glb(path)
	if base == null:
		return null
	var inst: Node = base.duplicate()
	if parent == null:
		parent = self
	parent.add_child(inst)
	return inst as Node3D


func _make_neon(col: Color, energy: float = 2.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r * 0.35, col.g * 0.35, col.b * 0.35, 1.0)
	m.roughness = 0.32
	m.metallic = 0.0
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _make_dark(col: Color, metallic: float = 0.45, rough: float = 0.42) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = rough
	return m


func _radial_tex(stops: Array, size: int = 128) -> GradientTexture2D:
	var g := Gradient.new()
	var cols := PackedColorArray()
	var offs := PackedFloat32Array()
	for s in stops:
		offs.append(float(s[0]))
		cols.append(s[1])
	g.offsets = offs
	g.colors = cols
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = size
	t.height = size
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


func _make_road_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var v: float = 0.20
			v += 0.05 * float((x * 3 + y * 5) % 7) / 7.0
			if y % 16 == 0:
				v += 0.26
			if x == 0 or x == 32:
				v += 0.08
			if y % 16 == 8 and (x % 8 == 0):
				v += 0.42
			img.set_pixel(x, y, Color(minf(1.0, v * 0.62), minf(1.0, v * 0.88), minf(1.0, v * 1.25), 1.0))
	return ImageTexture.create_from_image(img)


func _build_world() -> void:
	_display_font = Fonts.num()

	for i in 3:
		_zone_mats_primary.append(_make_neon(Cfg.ZONE_PRIMARY[i], 2.2))
		_zone_mats_secondary.append(_make_neon(Cfg.ZONE_SECONDARY[i], 1.6))
	_strip_mat_white = _make_neon(Color(0.72, 0.92, 1.0), 1.3)
	_strip_mat_soft = _make_neon(Color(0.45, 0.65, 1.0), 0.9)

	_setup_environment()
	_setup_lights()
	_build_track()
	_build_decor()
	_build_obstacles()
	_build_coins()
	_base_obstacle_n = obstacles.size()
	_base_coin_n = coins.size()
	_build_items()
	_build_player()
	_build_ghost()
	_build_camera()


func _setup_environment() -> void:
	world_env = Environment.new()
	var sky := Sky.new()
	var sky_shader: Shader = load("res://shaders/sky.gdshader")
	if sky_shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = sky_shader
		sky.sky_material = sm
	else:
		var psm := ProceduralSkyMaterial.new()
		psm.sky_top_color = Color(0.02, 0.02, 0.08)
		psm.sky_horizon_color = Color(0.20, 0.06, 0.30)
		psm.ground_bottom_color = Color(0.01, 0.01, 0.02)
		psm.ground_horizon_color = Color(0.15, 0.05, 0.2)
		sky.sky_material = psm
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	world_env.sky = sky
	world_env.background_mode = Environment.BG_SKY
	world_env.background_energy_multiplier = 1.0
	world_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world_env.ambient_light_color = Cfg.theme_ambient(0.0)
	world_env.ambient_light_energy = 0.55
	world_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	world_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	world_env.tonemap_exposure = 1.0
	world_env.glow_enabled = true
	world_env.glow_intensity = 0.65
	world_env.glow_strength = 1.0
	world_env.glow_bloom = 0.03
	world_env.glow_hdr_threshold = 1.0
	world_env.glow_hdr_scale = 1.5
	world_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	world_env.set("glow_levels/1", 0.0)
	world_env.set("glow_levels/2", 0.0)
	world_env.set("glow_levels/3", 1.0)
	world_env.set("glow_levels/4", 0.0)
	world_env.set("glow_levels/5", 0.0)
	world_env.set("glow_levels/6", 0.0)
	world_env.set("glow_levels/7", 0.0)
	world_env.fog_enabled = true
	world_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	world_env.fog_light_color = Cfg.theme_fog(0.0)
	world_env.fog_light_energy = 0.85
	world_env.fog_density = 0.0072
	world_env.fog_sky_affect = 0.25
	world_env.fog_aerial_perspective = 0.15
	world_env.adjustment_enabled = true
	world_env.adjustment_brightness = 1.0
	world_env.adjustment_contrast = 1.06
	world_env.adjustment_saturation = 1.12

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = world_env
	add_child(we)


func _setup_lights() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "KeyLight"
	sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	sun.light_color = Color(0.72, 0.80, 1.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	add_child(sun)

	fill_light = DirectionalLight3D.new()
	fill_light.name = "FillLight"
	fill_light.rotation_degrees = Vector3(-28.0, -150.0, 0.0)
	fill_light.light_color = Color(1.0, 0.35, 0.80)
	fill_light.light_energy = 0.55
	fill_light.shadow_enabled = false
	add_child(fill_light)


func _add_mi(parent: Node, mesh: Mesh, mat: Material, pos: Vector3, node_name: String = "Mesh") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_box(parent: Node, pos: Vector3, size: Vector3, mat: Material, node_name: String = "Box") -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _add_mi(parent, bm, mat, pos, node_name)


func _make_strip_mesh(strips: Array, y: float, mat: Material, node_name: String = "Strips") -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in strips:
		var xc: float = float(s[0])
		var w: float = float(s[1])
		var za: float = float(s[2])
		var zb: float = float(s[3])
		var x0: float = xc - w * 0.5
		var x1: float = xc + w * 0.5
		var pts: Array = [
			[Vector3(x0, y, za), Vector2(0, 0)],
			[Vector3(x0, y, zb), Vector2(0, 1)],
			[Vector3(x1, y, zb), Vector2(1, 1)],
			[Vector3(x0, y, za), Vector2(0, 0)],
			[Vector3(x1, y, zb), Vector2(1, 1)],
			[Vector3(x1, y, za), Vector2(1, 0)],
		]
		for pt in pts:
			st.set_normal(Vector3.UP)
			st.set_uv(pt[1])
			st.add_vertex(pt[0])
	var mesh: ArrayMesh = st.commit()
	return _add_mi(self, mesh, mat, Vector3.ZERO, node_name)


func _build_track() -> void:
	# Dark plaza ground under and around the road.
	var ground_mat := _make_dark(Color(0.014, 0.017, 0.038), 0.05, 0.9)
	var gp := PlaneMesh.new()
	gp.size = Vector2(260.0, 820.0)
	_add_mi(self, gp, ground_mat, Vector3(0.0, -0.08, -310.0), "GroundPlane")

	# Road surface with generated neon-grid texture, tinted per theme sector.
	var zone_ranges: Array = [[Z_TOP, -200.0], [-200.0, -400.0], [-400.0, Z_BOTTOM]]
	var road_emission: Array = [Color(0.32, 0.60, 1.0), Color(1.0, 0.28, 0.86), Color(1.0, 0.52, 0.14)]
	var road_albedo: Array = [Color(0.70, 0.80, 1.0), Color(0.98, 0.72, 0.95), Color(1.0, 0.82, 0.60)]
	var rt := _make_road_texture()
	for zi in 3:
		var zr_a: float = float(zone_ranges[zi][0])
		var zr_b: float = float(zone_ranges[zi][1])
		var rmat := StandardMaterial3D.new()
		rmat.albedo_texture = rt
		rmat.albedo_color = road_albedo[zi]
		rmat.metallic = 0.25
		rmat.roughness = 0.42
		rmat.emission_enabled = true
		rmat.emission = road_emission[zi]
		rmat.emission_texture = rt
		rmat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		rmat.emission_energy_multiplier = 0.9
		rmat.uv1_scale = Vector3(1.0, (zr_a - zr_b) / 12.5, 1.0)
		var rp := PlaneMesh.new()
		rp.size = Vector2(8.0, zr_a - zr_b)
		_add_mi(self, rp, rmat, Vector3(0.0, 0.0, (zr_a + zr_b) * 0.5), "RoadPlane%d" % zi)

	# Glowing edge lines split by theme zone.
	for zi in 3:
		var za: float = zone_ranges[zi][0]
		var zb: float = zone_ranges[zi][1]
		var strips: Array = [
			[-3.80, 0.16, za, zb],
			[3.80, 0.16, za, zb],
			[-4.02, 0.05, za, zb],
			[4.02, 0.05, za, zb],
		]
		_make_strip_mesh(strips, 0.012, _zone_mats_primary[zi], "EdgeStrips%d" % zi)

	# Lane divider dashes at x = -1.1 / +1.1.
	var dashes: Array = []
	for xd in [-1.1, 1.1]:
		var z: float = 24.0
		while z > -640.0:
			dashes.append([xd, 0.09, z, z - 2.6])
			z -= 5.4
	_make_strip_mesh(dashes, 0.013, _strip_mat_white, "LaneDashes")

	# Start line, sector lines and checker finish line.
	_make_strip_mesh([[0.0, 7.6, 1.0, 0.78]], 0.016, _strip_mat_white, "StartLine")
	_make_strip_mesh([[-1.1, 1.75, -199.85, -200.15], [1.1, 1.75, -199.85, -200.15]], 0.016, _zone_mats_primary[1], "SectorLine2")
	_make_strip_mesh([[-1.1, 1.75, -399.85, -400.15], [1.1, 1.75, -399.85, -400.15]], 0.016, _zone_mats_primary[2], "SectorLine3")
	var finish_white: Array = []
	var finish_gold: Array = []
	for ci in 8:
		var xc: float = -3.5 + float(ci)
		var strip: Array = [xc, 0.98, -599.72, -600.28]
		if ci % 2 == 0:
			finish_gold.append(strip)
		else:
			finish_white.append(strip)
	_make_strip_mesh(finish_gold, 0.018, _make_neon(Color(1.0, 0.62, 0.10), 3.0), "FinishCheckerGold")
	_make_strip_mesh(finish_white, 0.018, _strip_mat_white, "FinishCheckerWhite")

	# Side barriers with per-zone neon cap rails.
	var wall_mat := _make_dark(Color(0.045, 0.05, 0.105), 0.5, 0.4)
	var wall_len: float = Z_TOP - Z_BOTTOM
	var wall_zc: float = (Z_TOP + Z_BOTTOM) * 0.5
	var rail_ranges := [[Z_TOP, -200.0, -86.0, 228.0], [-200.0, -400.0, -300.0, 200.0], [-400.0, Z_BOTTOM, -531.0, 262.0]]
	for side in [-1.0, 1.0]:
		var sd: float = side
		_add_box(self, Vector3(sd * 4.40, 0.27, wall_zc), Vector3(0.24, 0.54, wall_len), wall_mat, "SideWall")
		for zi in 3:
			var zc: float = float(rail_ranges[zi][2])
			var zl: float = float(rail_ranges[zi][3])
			_add_box(self, Vector3(sd * 4.26, 0.58, zc), Vector3(0.09, 0.09, zl), _zone_mats_primary[zi], "RailNeon%d" % zi)
			_add_box(self, Vector3(sd * 4.14, 0.22, zc), Vector3(0.05, 0.05, zl), _zone_mats_secondary[zi], "RailNeonLow%d" % zi)

	# Lamp posts every 30 m, alternating sides, skipped near arches.
	var pole_mesh := BoxMesh.new()
	pole_mesh.size = Vector3(0.16, 3.4, 0.16)
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(0.85, 0.09, 0.11)
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.52, 0.11, 0.34)
	var pole_dark := _make_dark(Color(0.055, 0.06, 0.12), 0.6, 0.32)
	for k in 20:
		var pd: float = 15.0 + float(k) * 30.0
		var skip := false
		for ad in ARCH_DS:
			if abs(pd - float(ad)) < 4.0:
				skip = true
		if skip:
			continue
		var side: float = -1.0 if k % 2 == 0 else 1.0
		var zi: int = Cfg.zone_index(pd)
		var root := Node3D.new()
		root.name = "Post%d" % k
		root.position = Vector3(0.0, 0.0, -pd)
		add_child(root)
		_add_mi(root, pole_mesh, pole_dark, Vector3(side * 5.35, 1.70, 0.0), "Pole")
		_add_mi(root, arm_mesh, pole_dark, Vector3(side * 4.97, 3.36, 0.0), "Arm")
		_add_mi(root, head_mesh, _zone_mats_primary[zi], Vector3(side * 4.55, 3.29, 0.0), "LampHead")


func _build_decor() -> void:
	var arch_dark := _make_dark(Color(0.045, 0.05, 0.10), 0.55, 0.35)
	var pillar_mesh := BoxMesh.new()
	pillar_mesh.size = Vector3(0.30, 4.6, 0.30)
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(9.3, 0.36, 0.44)
	var tube_mesh := BoxMesh.new()
	tube_mesh.size = Vector3(0.10, 4.15, 0.10)
	var lip_mesh := BoxMesh.new()
	lip_mesh.size = Vector3(8.2, 0.09, 0.14)

	for i in ARCH_DS.size():
		var d: float = float(ARCH_DS[i])
		var zi: int = Cfg.zone_index(d)
		var root := Node3D.new()
		root.name = "Arch%d" % i
		root.position = Vector3(0.0, 0.0, -d)
		add_child(root)
		_add_mi(root, pillar_mesh, arch_dark, Vector3(-4.35, 2.30, 0.0), "PillarL")
		_add_mi(root, pillar_mesh, arch_dark, Vector3(4.35, 2.30, 0.0), "PillarR")
		_add_mi(root, beam_mesh, arch_dark, Vector3(0.0, 4.78, 0.0), "Beam")
		_add_mi(root, tube_mesh, _zone_mats_primary[zi], Vector3(-4.16, 2.22, 0.17), "TubeL")
		_add_mi(root, tube_mesh, _zone_mats_primary[zi], Vector3(4.16, 2.22, 0.17), "TubeR")
		_add_mi(root, lip_mesh, _zone_mats_secondary[zi], Vector3(0.0, 4.94, 0.22), "Lip")
		_add_mi(root, lip_mesh, _zone_mats_primary[zi], Vector3(0.0, 4.60, 0.24), "LipLow")

	# Start / title gate behind the player (z = +10), label faces the title camera.
	var gate_root := Node3D.new()
	gate_root.name = "TitleGate"
	gate_root.position = Vector3(0.0, 0.0, 10.0)
	add_child(gate_root)
	var gp_mesh := BoxMesh.new()
	gp_mesh.size = Vector3(0.36, 5.2, 0.36)
	var gb_mesh := BoxMesh.new()
	gb_mesh.size = Vector3(9.8, 0.44, 0.52)
	var gt_mesh := BoxMesh.new()
	gt_mesh.size = Vector3(0.12, 4.75, 0.12)
	var gl_mesh := BoxMesh.new()
	gl_mesh.size = Vector3(8.7, 0.10, 0.16)
	_add_mi(gate_root, gp_mesh, arch_dark, Vector3(-4.45, 2.6, 0.0), "PillarL")
	_add_mi(gate_root, gp_mesh, arch_dark, Vector3(4.45, 2.6, 0.0), "PillarR")
	_add_mi(gate_root, gb_mesh, arch_dark, Vector3(0.0, 5.42, 0.0), "Beam")
	_add_mi(gate_root, gt_mesh, _zone_mats_primary[0], Vector3(-4.24, 2.50, 0.20), "TubeL")
	_add_mi(gate_root, gt_mesh, _zone_mats_primary[0], Vector3(4.24, 2.50, 0.20), "TubeR")
	_add_mi(gate_root, gl_mesh, _zone_mats_secondary[1], Vector3(0.0, 5.20, 0.28), "LipLow")
	_add_mi(gate_root, gl_mesh, _zone_mats_primary[1], Vector3(0.0, 5.64, 0.28), "LipTop")

	# Finish gate at z = -600 with a bright FINISH label facing the runner.
	var fin_root := Node3D.new()
	fin_root.name = "FinishGate"
	fin_root.position = Vector3(0.0, 0.0, -600.0)
	add_child(fin_root)
	var gold_mat := _make_neon(Color(1.0, 0.62, 0.12), 3.2)
	var white_gold := _make_neon(Color(1.0, 0.86, 0.55), 2.8)
	var fp_mesh := BoxMesh.new()
	fp_mesh.size = Vector3(0.46, 5.6, 0.46)
	var fb_mesh := BoxMesh.new()
	fb_mesh.size = Vector3(10.1, 0.56, 0.56)
	var ft_mesh := BoxMesh.new()
	ft_mesh.size = Vector3(0.16, 5.0, 0.16)
	var fl_mesh := BoxMesh.new()
	fl_mesh.size = Vector3(8.8, 0.13, 0.18)
	_add_mi(fin_root, fp_mesh, arch_dark, Vector3(-4.55, 2.8, 0.0), "PillarL")
	_add_mi(fin_root, fp_mesh, arch_dark, Vector3(4.55, 2.8, 0.0), "PillarR")
	_add_mi(fin_root, fb_mesh, arch_dark, Vector3(0.0, 5.80, 0.0), "Beam")
	_add_mi(fin_root, ft_mesh, gold_mat, Vector3(-4.28, 2.7, 0.24), "TubeL")
	_add_mi(fin_root, ft_mesh, gold_mat, Vector3(4.28, 2.7, 0.24), "TubeR")
	_add_mi(fin_root, fl_mesh, gold_mat, Vector3(0.0, 5.47, 0.31), "LipLow")
	_add_mi(fin_root, fl_mesh, white_gold, Vector3(0.0, 6.07, 0.31), "LipTop")
	var fpn_mesh := BoxMesh.new()
	fpn_mesh.size = Vector3(0.24, 5.0, 0.14)
	var fbn_mesh := BoxMesh.new()
	fbn_mesh.size = Vector3(8.8, 0.18, 0.14)
	_add_mi(fin_root, fpn_mesh, gold_mat, Vector3(-4.55, 2.75, 0.30), "PillarNeonL")
	_add_mi(fin_root, fpn_mesh, gold_mat, Vector3(4.55, 2.75, 0.30), "PillarNeonR")
	_add_mi(fin_root, fbn_mesh, white_gold, Vector3(0.0, 5.80, 0.35), "BeamNeon")
	var fin_lbl := Label3D.new()
	fin_lbl.name = "FinishText"
	fin_lbl.text = "FINISH"
	fin_lbl.font = _display_font
	fin_lbl.font_size = 140
	fin_lbl.pixel_size = 0.011
	fin_lbl.modulate = Color(1.55, 1.30, 0.62, 1.0)
	fin_lbl.outline_size = 18
	fin_lbl.outline_modulate = Color(0.18, 0.05, 0.01, 1.0)
	fin_lbl.double_sided = true
	fin_lbl.position = Vector3(0.0, 6.72, 0.0)
	fin_root.add_child(fin_lbl)

	# Neon city towers (seeded, deterministic).
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261227
	var tower_dark := _make_dark(Color(0.028, 0.032, 0.070), 0.35, 0.55)
	var dt: float = -42.0
	while dt < 660.0:
		for side_i in [-1.0, 1.0]:
			var side: float = side_i
			var w: float = rng.randf_range(4.0, 7.0)
			var dep: float = rng.randf_range(4.0, 6.5)
			var h: float = rng.randf_range(7.0, 17.0)
			var px: float = side * (11.5 + rng.randf_range(0.0, 7.5))
			var zt: float = -dt + rng.randf_range(-6.0, 6.0)
			var zi: int = Cfg.zone_index(max(0.0, dt))
			_add_box(self, Vector3(px, h * 0.5, zt), Vector3(w, h, dep), tower_dark, "Tower")
			var strip_x: float = px - side * (w * 0.5 + 0.06)
			_add_box(self, Vector3(strip_x, h * 0.46, zt + dep * 0.5 + 0.05), Vector3(0.18, h * 0.82, 0.18), _zone_mats_primary[zi], "TowerStrip")
			_add_box(self, Vector3(px, h + 0.15, zt), Vector3(w + 0.25, 0.22, dep + 0.25), _zone_mats_secondary[zi], "TowerCrown")
		dt += 48.0

	# Floating crystals: on top of every second arch + beside the track.
	for i in range(0, ARCH_DS.size(), 2):
		var ad: float = float(ARCH_DS[i])
		var c := _spawn_glb("res://assets/crystal.glb")
		if c != null:
			c.name = "ArchCrystal%d" % i
			c.position = Vector3(0.0, 5.05, -ad)
			c.scale = Vector3.ONE * 1.25
			crystals.append({"node": c, "base": c.position, "phase": float(i) * 0.9, "spin": 0.55})
	for k in 10:
		var sd: float = 42.0 + float(k) * 56.0
		var side2: float = -1.0 if k % 2 == 0 else 1.0
		var c2 := _spawn_glb("res://assets/crystal.glb")
		if c2 != null:
			c2.name = "Crystal%d" % k
			var cx: float = side2 * (7.6 + float(k % 3) * 1.3)
			var cy: float = 1.8 + float((k * 7) % 5) * 0.45
			c2.position = Vector3(cx, cy, -sd)
			c2.scale = Vector3.ONE * (1.7 + float(k % 2) * 0.5)
			crystals.append({"node": c2, "base": c2.position, "phase": float(k) * 1.3, "spin": 0.42 if side2 > 0.0 else -0.42})

	# Low-cost floating stardust via a single billboarded MultiMesh.
	var dot_tex := _radial_tex([[0.0, Color(1, 1, 1, 1.0)], [0.35, Color(1, 1, 1, 0.85)], [1.0, Color(1, 1, 1, 0.0)]], 32)
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.albedo_texture = dot_tex
	pmat.vertex_color_use_as_albedo = true
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.billboard_keep_scale = true
	pmat.albedo_color = Color(1, 1, 1, 1)
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = qm
	mm.instance_count = 130
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 777
	var palette := [Color(0.40, 0.90, 1.0, 0.95), Color(0.95, 0.50, 1.0, 0.95), Color(1.0, 0.85, 0.50, 0.95), Color(0.82, 0.90, 1.0, 0.9)]
	for i in 130:
		var sx: float = rng2.randf_range(-26.0, 26.0)
		var sy: float = rng2.randf_range(1.6, 16.0)
		var sz: float = rng2.randf_range(-640.0, 45.0)
		var sc: float = rng2.randf_range(0.10, 0.36)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sc, sc, sc)), Vector3(sx, sy, sz)))
		mm.set_instance_color(i, palette[i % palette.size()])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "StarDust"
	mmi.multimesh = mm
	mmi.material_override = pmat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_obstacles() -> void:
	var list: Array = Cfg.build_obstacles()
	for i in list.size():
		var o: Dictionary = list[i]
		var node := _spawn_glb("res://assets/%s.glb" % str(o["type"]))
		if node != null:
			node.name = "Obstacle_%d_%s" % [i, str(o["type"])]
			node.position = Vector3(float(o["x"]), 0.0, float(o["z"]))
		o["node"] = node
		o["resolved"] = false
		obstacles.append(o)


func _build_coins() -> void:
	var list: Array = Cfg.build_coins()
	for i in list.size():
		var c: Dictionary = list[i]
		var node := _spawn_glb("res://assets/coin.glb")
		if node != null:
			node.name = "Coin_%d" % i
			node.position = Vector3(float(c["x"]), float(c["y"]), float(c["z"]))
			node.rotation.y = 0.0
			node.scale = Vector3.ONE * 1.1
		c["node"] = node
		c["collected"] = false
		coins.append(c)


# ============================================================ items / ghost building

func _item_mesh(type: String) -> Mesh:
	match type:
		"magnet":
			var tm := TorusMesh.new()
			tm.inner_radius = 0.11
			tm.outer_radius = 0.34
			tm.rings = 24
			tm.ring_segments = 12
			return tm
		"shield":
			var sm := SphereMesh.new()
			sm.radius = 0.30
			sm.height = 0.60
			sm.radial_segments = 20
			sm.rings = 10
			return sm
		"boost":
			var cm := CapsuleMesh.new()
			cm.radius = 0.17
			cm.height = 0.74
			cm.radial_segments = 16
			cm.rings = 8
			return cm
		_:
			var bm := BoxMesh.new()
			bm.size = Vector3(0.42, 0.42, 0.42)
			return bm


func _spawn_item(it: Dictionary, idx: int) -> void:
	var type: String = str(it["type"])
	var col: Color = Cfg.ITEM_COLORS.get(type, Color(1, 1, 1))
	var root := Node3D.new()
	root.name = "Item_%d_%s" % [idx, type]
	root.position = Vector3(float(it["x"]), 1.08, float(it["z"]))
	add_child(root)
	var mi := MeshInstance3D.new()
	mi.name = "Shape"
	mi.mesh = _item_mesh(type)
	mi.material_override = _make_neon(col, 2.6)
	if type == "double_jump":
		mi.rotation = Vector3(0.0, PI * 0.25, PI * 0.25)
	root.add_child(mi)
	var lbl := Label3D.new()
	lbl.name = "Glyph"
	lbl.text = str(Cfg.ITEM_GLYPH.get(type, "?"))
	lbl.font = Fonts.cn()
	lbl.font_size = 64
	lbl.pixel_size = 0.0055
	lbl.modulate = Color(1.7, 1.7, 1.7, 1.0)
	lbl.outline_size = 14
	lbl.outline_modulate = Color(col.r * 0.35, col.g * 0.35, col.b * 0.35, 1.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 0.62, 0.0)
	lbl.no_depth_test = true
	root.add_child(lbl)
	it["node"] = root
	it["taken"] = false
	it["spin"] = float(idx) * 0.7
	items.append(it)


func _build_items() -> void:
	var list: Array = Cfg.build_items(0.0)
	for i in list.size():
		_spawn_item(list[i], i)
	_base_item_n = items.size()


func _build_ghost() -> void:
	ghost_root = Node3D.new()
	ghost_root.name = "GhostRig"
	ghost_root.visible = false
	add_child(ghost_root)
	# Flat cyan ring under the ghost that lights up while its recorded frame is sliding.
	ghost_slide_ring = MeshInstance3D.new()
	ghost_slide_ring.name = "GhostSlideRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.44
	tm.outer_radius = 0.64
	tm.rings = 24
	tm.ring_segments = 8
	ghost_slide_ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(0.45, 0.92, 1.0, 0.85)
	rm.emission_enabled = true
	rm.emission = Color(0.35, 0.85, 1.0)
	rm.emission_energy_multiplier = 1.2
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	ghost_slide_ring.material_override = rm
	ghost_slide_ring.position = Vector3(0.0, 0.05, 0.0)
	ghost_slide_ring.rotation.x = PI * 0.5
	ghost_slide_ring.visible = false
	ghost_root.add_child(ghost_slide_ring)


func _ghost_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.45, 0.85, 1.0, 0.36)
	m.emission_enabled = true
	m.emission = Color(0.30, 0.75, 1.0)
	m.emission_energy_multiplier = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _ghost_apply_material(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for ch in node.get_children():
		_ghost_apply_material(ch, mat)


func _refresh_ghost_visual() -> void:
	ghost_data = load_ghost(mode_id)
	if ghost_root == null:
		return
	if ghost_data.is_empty():
		ghost_root.visible = false
		return
	var g_hero: String = str(ghost_data["hero"])
	ghost_slide_ring.visible = false
	if ghost_model == null or ghost_hero_id != g_hero:
		if ghost_model != null and is_instance_valid(ghost_model):
			ghost_model.free()
		ghost_model = null
		var base: Node = _load_glb(_hero_glb_path(g_hero))
		if base != null and base is Node3D:
			var inst := (base as Node).duplicate() as Node3D
			inst.name = "GhostModel"
			inst.rotation = Vector3(0.0, PI, 0.0)
			_ghost_apply_material(inst, _ghost_material())
			ghost_root.add_child(inst)
			ghost_model = inst
		ghost_hero_id = g_hero
	ghost_root.visible = ghost_enabled


func _hero_accent() -> Color:
	if hero.is_empty():
		return Cfg.ZONE_PRIMARY[0]
	var c: Color = hero.get("accent", Cfg.ZONE_PRIMARY[0])
	return c


func _hero_glb_path(id: String) -> String:
	if Cfg.HERO_GLB.has(id):
		return str(Cfg.HERO_GLB[id])
	return str(Cfg.HERO_GLB[Cfg.HERO_DEFAULT])


func _apply_hero(id: String) -> void:
	# Swap the active runner (dictionary + rig model) without rebuilding the rig.
	var hid: String = id if Cfg.ROSTER.has(id) else Cfg.HERO_DEFAULT
	hero_id = hid
	hero = Cfg.get_hero(hid)
	if player_rig == null:
		return
	var inst: Node3D = null
	var base: Node = _load_glb(_hero_glb_path(hid))
	if base != null and base is Node3D:
		inst = (base as Node).duplicate() as Node3D
	player_rig.set_hero(inst, _hero_accent())


func debug_set_hero(id: String, persist: bool = false) -> void:
	_apply_hero(id)
	_saved_hero_id = hero_id
	if persist:
		save_hero(hero_id)
	if ui != null:
		ui.apply_hero(hero)


func _build_player() -> void:
	player_rig = PlayerRigScript.new()
	player_rig.name = "PlayerRig"
	add_child(player_rig)
	var hero_inst: Node3D = null
	var hero_base: Node = _load_glb(_hero_glb_path(hero_id))
	if hero_base != null and hero_base is Node3D:
		hero_inst = (hero_base as Node).duplicate() as Node3D
	var shadow_tex := _radial_tex([[0.0, Color(1, 1, 1, 1.0)], [0.40, Color(1, 1, 1, 0.72)], [1.0, Color(1, 1, 1, 0.0)]], 96)
	var aura_tex := _radial_tex([[0.0, Color(1, 1, 1, 0.0)], [0.40, Color(1, 1, 1, 0.22)], [0.66, Color(1, 1, 1, 0.95)], [0.82, Color(1, 1, 1, 0.35)], [1.0, Color(1, 1, 1, 0.0)]], 128)
	player_rig.setup(hero_inst, shadow_tex, aura_tex, _hero_accent())


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.near = 0.08
	camera.far = 900.0
	camera.fov = 52.0
	camera.current = true
	add_child(camera)


func _setup_ui() -> void:
	ui = UIScript.new()
	ui.name = "UI"
	add_child(ui)
	ui.build(self)
	ui.start_requested.connect(_on_ui_start)
	ui.resume_requested.connect(_on_ui_resume)
	ui.restart_requested.connect(_on_ui_restart)
	ui.quit_requested.connect(_on_ui_quit)
	ui.title_requested.connect(_on_ui_title)
	ui.roster_requested.connect(_on_ui_roster)
	ui.hero_preview_requested.connect(_on_ui_hero_preview)
	ui.hero_confirmed.connect(_on_ui_hero_confirmed)
	ui.roster_cancelled.connect(_on_ui_roster_cancel)
	ui.mode_screen_requested.connect(_on_ui_mode_screen)
	ui.mode_preview_requested.connect(_on_ui_mode_preview)
	ui.mode_confirmed.connect(_on_ui_mode_confirmed)
	ui.mode_cancelled.connect(_on_ui_mode_cancel)
	ui.ghost_toggle_requested.connect(_on_ui_ghost_toggle)
	ui.end_race_requested.connect(_on_ui_end_race)
	ui.audio_panel_requested.connect(_on_ui_audio_panel_requested)
	ui.audio_music_toggle.connect(_on_ui_audio_music_toggle)
	ui.audio_sfx_toggle.connect(_on_ui_audio_sfx_toggle)
	ui.music_level_set.connect(_on_ui_music_level_set)
	ui.sfx_level_set.connect(_on_ui_sfx_level_set)
	ui.master_level_set.connect(_on_ui_master_level_set)
	ui.voice_level_set.connect(_on_ui_voice_level_set)
	ui.audio_master_toggle.connect(_on_ui_audio_master_toggle)
	ui.audio_voice_toggle.connect(_on_ui_audio_voice_toggle)
	ui.subtitles_toggle.connect(_on_ui_subtitles_toggle)
	ui.rival_difficulty_set.connect(_on_ui_rival_difficulty_set)
	ui.voice_audition.connect(_on_ui_voice_audition)
	ui.audio_panel_closed.connect(_on_ui_audio_panel_closed)


func _setup_audio() -> void:
	_ensure_audio_buses()
	bgm = AudioStreamPlayer.new()
	bgm.name = "BGM"
	bgm.bus = "Music"
	add_child(bgm)
	# P1-3: second BGM player for the dual-player crossfade (name does not start with "BGM"
	# so the legacy single-BGM-node counts stay untouched).
	bgm_b = AudioStreamPlayer.new()
	bgm_b.name = "Music2"
	bgm_b.bus = "Music"
	add_child(bgm_b)
	_bgm_players = [bgm, bgm_b]
	_bgm_active = 0
	_bgm_player_db = [-80.0, -80.0]
	var names := ["jump", "coin", "hit", "slide", "start", "dash", "finish"]
	var vols := {"jump": -2.0, "coin": -4.0, "hit": -1.0, "slide": -2.0, "start": 0.0, "dash": -1.0, "finish": 0.0}
	for n in names:
		var p := AudioStreamPlayer.new()
		p.name = "SFX_" + n
		p.bus = "Sfx"
		var wav: AudioStreamWAV = _load_wav_res("res://audio/sfx/%s.wav" % n)
		if wav != null:
			p.stream = wav
			p.volume_db = float(vols.get(n, -6.0))
		else:
			push_error("Neon Dash: failed to load SFX res://audio/sfx/%s.wav" % n)
		add_child(p)
		sfx[n] = p
		sfx_base_volumes[n] = float(vols.get(n, -6.0))
	# round 3: 8 new one-shot SFX in their own dict so the legacy 7-player checks stay untouched
	var vols_new := {"magnet": -3.0, "shield_break": -1.0, "boost": -1.0, "double_jump": -2.0, "perfect": -1.0, "ghost": -3.0, "mode_switch": -2.0, "record": 0.0}
	for n2 in SFX_NEW_NAMES:
		var p2 := AudioStreamPlayer.new()
		p2.name = "SFX2_" + str(n2)
		p2.bus = "Sfx"
		var wav2: AudioStreamWAV = _load_wav_res("res://audio/sfx/%s.wav" % str(n2))
		if wav2 != null:
			p2.stream = wav2
			p2.volume_db = float(vols_new.get(n2, -6.0))
		else:
			push_error("Neon Dash: failed to load SFX res://audio/sfx/%s.wav" % str(n2))
		add_child(p2)
		sfx_new[n2] = p2
		sfx_base_volumes[n2] = float(vols_new.get(n2, -6.0))
	_setup_audio_bgm()
	voice = VoiceMgrScript.new()
	voice.setup(self)
	voice.voice_enabled = voice_on
	voice.subtitles_on = subtitles_on
	rivals = RivalsScript.new()
	rivals.configure(rivals_on, rival_difficulty)
	_apply_audio_volumes()


func _ensure_audio_buses() -> void:
	# P0-1: Music / Sfx / Voice buses (send -> Master, 0 dB) + Master AudioEffectLimiter.
	for bname in AUDIO_BUS_NAMES:
		if AudioServer.get_bus_index(bname) >= 0:
			continue
		AudioServer.add_bus()
		var idx: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bname)
		AudioServer.set_bus_send(idx, "Master")
		AudioServer.set_bus_volume_db(idx, 0.0)
		AudioServer.set_bus_mute(idx, false)
	var master_i: int = AudioServer.get_bus_index("Master")
	var has_lim: bool = false
	for ei in AudioServer.get_bus_effect_count(master_i):
		if AudioServer.get_bus_effect(master_i, ei) is AudioEffectLimiter:
			has_lim = true
	if not has_lim:
		var lim := AudioEffectLimiter.new()
		lim.threshold_db = AUDIO_LIMITER_THRESHOLD_DB
		lim.ceiling_db = AUDIO_LIMITER_CEILING_DB
		AudioServer.add_bus_effect(master_i, lim)


func _audio_selfcheck() -> void:
	var sfx_loaded: int = 0
	for k in sfx.keys():
		if sfx[k] != null and sfx[k].stream != null:
			sfx_loaded += 1
	for k2 in sfx_new.keys():
		if sfx_new[k2] != null and sfx_new[k2].stream != null:
			sfx_loaded += 1
	var first: AudioStream = _bgm_streams.get("sector1", null)
	var bgm_len: float = 0.0 if first == null else first.get_length()
	print("AUDIO_SELFCHECK driver=%s mix_rate=%.0f bgm_len=%.3f bgm_streams=%d sfx=%d/15 bus=%d limiter=%s master_db=%.1f" % [AudioServer.get_driver_name(), AudioServer.get_mix_rate(), bgm_len, _bgm_streams.size(), sfx_loaded, AudioServer.bus_count, str(AudioServer.get_bus_effect_count(AudioServer.get_bus_index("Master")) > 0), AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master"))])


func _start_bgm() -> void:
	if bgm != null and bgm.stream != null:
		bgm_active = true
		_apply_audio_volumes()
		if not selftest_mode and not bgm.playing:
			bgm.play()


func play_sfx(n: String) -> void:
	var p: AudioStreamPlayer = sfx.get(n)
	if p == null:
		p = sfx_new.get(n)
	if p == null or p.stream == null:
		return
	if not sfx_on or sfx_level <= 0:
		return
	last_sfx = n
	sfx_counts[n] = int(sfx_counts.get(n, 0)) + 1
	p.volume_db = clamp(float(sfx_base_volumes.get(n, -6.0)) + float(AUDIO_SFX_OFFSET_DB[clampi(sfx_level, 0, 3)]), -80.0, 6.0)
	p.play()


# ============================================================ audio settings / bgm sectors

# Load a WAV from res://: desktop reads the raw .wav with load_from_file; in an
# exported PCK the raw file is absent, so fall back to the imported resource.
func _load_wav_res(path: String) -> AudioStreamWAV:
	var st: AudioStreamWAV = null
	if FileAccess.file_exists(path):
		st = AudioStreamWAV.load_from_file(path)
	if st == null and ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is AudioStreamWAV:
			st = res as AudioStreamWAV
	return st


func _load_ogg_res(path: String) -> AudioStreamOggVorbis:
	var st: AudioStreamOggVorbis = null
	if FileAccess.file_exists(path):
		st = AudioStreamOggVorbis.load_from_file(path)
	if st == null and ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is AudioStreamOggVorbis:
			st = res as AudioStreamOggVorbis
	return st


func _setup_audio_bgm() -> void:
	_bgm_streams.clear()
	for key_path in [["sector1", "res://audio/music/neon_dash_bgm.ogg"], ["sector2", "res://audio/music/neon_dash_bgm_sector2.ogg"], ["sector3", "res://audio/music/neon_dash_bgm_sector3.ogg"]]:
		var st: AudioStreamOggVorbis = _load_ogg_res(str(key_path[1]))
		if st != null:
			st.loop = true
			_bgm_streams[str(key_path[0])] = st
		else:
			push_error("Neon Dash: failed to load BGM %s" % str(key_path[1]))
	var first: AudioStreamOggVorbis = _bgm_streams.get("sector1", null)
	_bgm_last_db = -999.0
	_bgm_active = 0
	bgm = _bgm_players[0] if _bgm_players.size() > 0 else bgm
	if bgm_b != null:
		bgm_b.stream = null
		bgm_b.volume_db = -80.0
	if bgm != null and first != null:
		bgm.stream = first
		bgm.volume_db = float(AUDIO_MUSIC_DB[clampi(music_level, 0, 3)]) if music_on else -80.0
	bgm_sector = "sector1"
	_bgm_pending = ""
	_bgm_fade = 1.0


func _music_target_db() -> float:
	if not music_on:
		return -80.0
	return float(AUDIO_MUSIC_DB[clampi(music_level, 0, 3)])


func _apply_audio_volumes() -> void:
	# 4-way mixer: Master bus / Music (player gain + duck) / Sfx (per-player base + level offset) / Voice bus.
	var master_i: int = AudioServer.get_bus_index("Master")
	if master_i >= 0:
		var mlv: int = clampi(master_level, 0, 3)
		if not master_on or mlv <= 0:
			AudioServer.set_bus_mute(master_i, true)
			AudioServer.set_bus_volume_db(master_i, -80.0)
		else:
			AudioServer.set_bus_mute(master_i, false)
			AudioServer.set_bus_volume_db(master_i, float(AUDIO_MASTER_DB[mlv]))
	var music_i: int = AudioServer.get_bus_index("Music")
	if music_i >= 0:
		var duck: float = voice.duck_db if voice != null else 0.0
		AudioServer.set_bus_mute(music_i, false)
		AudioServer.set_bus_volume_db(music_i, duck)
	var voice_i: int = AudioServer.get_bus_index("Voice")
	if voice_i >= 0:
		var vlv: int = clampi(voice_level, 0, 3)
		if not voice_on or vlv <= 0:
			AudioServer.set_bus_mute(voice_i, true)
			AudioServer.set_bus_volume_db(voice_i, -80.0)
		else:
			AudioServer.set_bus_mute(voice_i, false)
			AudioServer.set_bus_volume_db(voice_i, float(AUDIO_VOICE_DB[vlv]))
	_apply_bgm_volume()
	for n in sfx.keys():
		var p: AudioStreamPlayer = sfx[n]
		if p != null:
			p.volume_db = clamp(float(sfx_base_volumes.get(n, -6.0)) + float(AUDIO_SFX_OFFSET_DB[clampi(sfx_level, 0, 3)]), -80.0, 6.0)
	for n in sfx_new.keys():
		var p2: AudioStreamPlayer = sfx_new[n]
		if p2 != null:
			p2.volume_db = clamp(float(sfx_base_volumes.get(n, -6.0)) + float(AUDIO_SFX_OFFSET_DB[clampi(sfx_level, 0, 3)]), -80.0, 6.0)


func _apply_bgm_volume() -> void:
	if bgm == null:
		return
	var tdb: float = _music_target_db()
	var want_db: float = -80.0
	if tdb > -79.0:
		if _bgm_pending != "":
			# Fading the old track out toward silence before the handoff.
			want_db = tdb + linear_to_db(max(_bgm_fade, 0.0005))
		else:
			# New track starts at BGM_FADE_IN_FROM_DB below target and ramps up (no silent gap).
			want_db = tdb + lerpf(BGM_FADE_IN_FROM_DB, 0.0, clamp(_bgm_fade, 0.0, 1.0))
	if abs(want_db - _bgm_last_db) > 0.02:
		_bgm_last_db = want_db
		bgm.volume_db = want_db


func _set_bgm_active(slot: int) -> void:
	if _bgm_players.is_empty():
		return
	_bgm_active = clampi(slot, 0, _bgm_players.size() - 1)
	bgm = _bgm_players[_bgm_active]


func bgm_audible_count() -> int:
	# "Audible" = a BGM player that is actually outputting (playing, not stream_paused, above -60 dB).
	# In logic-only modes (selftest/shots never start live playback) the active slot counts instead.
	var n: int = 0
	for i in _bgm_players.size():
		var p: AudioStreamPlayer = _bgm_players[i]
		if p == null:
			continue
		if selftest_mode or shots_mode:
			if i == _bgm_active and p.stream != null and not bgm_paused and p.volume_db > -60.0:
				n += 1
		else:
			if p.playing and not p.stream_paused and p.volume_db > -60.0:
				n += 1
	return n


func _bgm_sector_for_distance(d: float) -> String:
	var dd: float = d
	if bool(mode.get("endless", false)):
		dd = fmod(max(0.0, d), Cfg.TRACK_LENGTH)
	var zi: int = Cfg.zone_index(dd)
	if zi == 0:
		return "sector1"
	if zi == 1:
		return "sector2"
	return "sector3"


func _switch_bgm_stream(key: String) -> void:
	if not _bgm_streams.has(key):
		return
	bgm_sector = key
	bgm_paused = false
	var st: AudioStream = _bgm_streams[key]
	if selftest_mode or shots_mode:
		# Logic-only: hand the stream to the other slot and flip the active index.
		var ni_l: int = 1 - _bgm_active
		var np_l: AudioStreamPlayer = _bgm_players[ni_l]
		if np_l != null:
			np_l.stream = st
		_bgm_last_db = -999.0
		_set_bgm_active(ni_l)
		_apply_audio_volumes()
		return
	# Real playback: dual-player handoff (old player faded out already -> new player starts on the
	# other player at BGM_FADE_IN_FROM_DB below target, then ramps up; old player stops at handoff).
	var old_p: AudioStreamPlayer = bgm
	var ni: int = 1 - _bgm_active
	var new_p: AudioStreamPlayer = _bgm_players[ni]
	new_p.stream = st
	new_p.stream_paused = false
	var play_it: bool = music_on and music_level > 0 and not bgm_paused
	if play_it:
		new_p.volume_db = _music_target_db() + BGM_FADE_IN_FROM_DB
		new_p.play()
	else:
		new_p.volume_db = -80.0
	old_p.stop()
	old_p.stream_paused = false
	_bgm_last_db = -999.0
	_set_bgm_active(ni)
	_bgm_fade = 0.0
	_apply_audio_volumes()


func _request_bgm_sector(key: String, immediate: bool = false) -> void:
	if bgm == null:
		return
	if immediate:
		_bgm_pending = ""
		_bgm_fade = 1.0
		if key != bgm_sector or (not selftest_mode and bgm.stream != _bgm_streams.get(key, null)):
			_switch_bgm_stream(key)
		_apply_audio_volumes()
	else:
		if key != bgm_sector and _bgm_pending != key:
			_bgm_pending = key


func _tick_bgm(dt: float) -> void:
	if bgm == null:
		return
	if _bgm_pending != "":
		_bgm_fade = max(0.0, _bgm_fade - dt / BGM_XFADE_OUT)
		if _bgm_fade <= 0.0 and _bgm_pending != "":
			var nk: String = _bgm_pending
			_bgm_pending = ""
			_switch_bgm_stream(nk)
			_bgm_fade = 0.0
	else:
		if _bgm_fade < 1.0:
			_bgm_fade = min(1.0, _bgm_fade + dt / BGM_XFADE_IN)
	_apply_bgm_volume()


func set_music_on(on: bool) -> void:
	music_on = on
	if ui != null:
		ui.set_audio_state(music_on, music_level, sfx_on, sfx_level, master_on, master_level, voice_on, voice_level, subtitles_on)
	_apply_audio_volumes()
	if music_on and music_level > 0 and bgm != null and bgm.stream != null and not bgm.playing and state != GameState.RESULT:
		_start_bgm()
	save_settings()


func set_music_level(lv: int) -> void:
	music_level = clampi(lv, 0, 3)
	if ui != null:
		ui.set_audio_state(music_on, music_level, sfx_on, sfx_level, master_on, master_level, voice_on, voice_level, subtitles_on)
	_apply_audio_volumes()
	save_settings()


func set_sfx_on(on: bool) -> void:
	sfx_on = on
	if ui != null:
		ui.set_audio_state(music_on, music_level, sfx_on, sfx_level, master_on, master_level, voice_on, voice_level, subtitles_on)
	save_settings()


func set_sfx_level(lv: int) -> void:
	sfx_level = clampi(lv, 0, 3)
	if ui != null:
		ui.set_audio_state(music_on, music_level, sfx_on, sfx_level, master_on, master_level, voice_on, voice_level, subtitles_on)
	_apply_audio_volumes()
	save_settings()


func set_master_on(on: bool) -> void:
	master_on = on
	if ui != null:
		ui.set_audio_state(music_on, music_level, sfx_on, sfx_level, master_on, master_level, voice_on, voice_level, subtitles_on)
	_apply_audio_volumes()
	save_settings()


func set_master_level(lv: int) -> void:
	master_level = clampi(lv, 0, 3)
	if ui != null:
		ui.set_audio_state(music_on, music_level, sfx_on, sfx_level, master_on, master_level, voice_on, voice_level, subtitles_on)
	_apply_audio_volumes()
	save_settings()


func set_voice_on(on: bool) -> void:
	voice_on = on
	if voice != null:
		voice.set_voice_enabled(on)
	if ui != null:
		ui.set_audio_state(music_on, music_level, sfx_on, sfx_level, master_on, master_level, voice_on, voice_level, subtitles_on)
	_apply_audio_volumes()
	save_settings()


func set_voice_level(lv: int) -> void:
	voice_level = clampi(lv, 0, 3)
	if ui != null:
		ui.set_audio_state(music_on, music_level, sfx_on, sfx_level, master_on, master_level, voice_on, voice_level, subtitles_on)
	_apply_audio_volumes()
	save_settings()


func set_subtitles_on(on: bool) -> void:
	subtitles_on = on
	if voice != null:
		voice.set_subtitles_on(on)
	if ui != null:
		ui.set_audio_state(music_on, music_level, sfx_on, sfx_level, master_on, master_level, voice_on, voice_level, subtitles_on)
		if not on:
			ui.hide_subtitle()
	save_settings()


func cycle_music_level(dir: int) -> void:
	set_music_level((music_level + dir + 4) % 4)


func cycle_sfx_level(dir: int) -> void:
	set_sfx_level((sfx_level + dir + 4) % 4)


func cycle_master_level(dir: int) -> void:
	set_master_level((master_level + dir + 4) % 4)


func cycle_voice_level(dir: int) -> void:
	set_voice_level((voice_level + dir + 4) % 4)


func open_audio_panel() -> void:
	if ui != null and (state == GameState.TITLE or state == GameState.PAUSED):
		ui.show_audio_panel(music_on, music_level, sfx_on, sfx_level, master_on, master_level, voice_on, voice_level, subtitles_on)


# ============================================================ UI callbacks

func _on_ui_start() -> void:
	start_from_title()


func _on_ui_resume() -> void:
	resume()


func _on_ui_restart() -> void:
	restart_race()


func _on_ui_quit() -> void:
	quit_game()


func _on_ui_title() -> void:
	back_to_title()


func _on_ui_roster() -> void:
	enter_select()


func _on_ui_hero_preview(id: String) -> void:
	select_hero_at(id)


func _on_ui_hero_confirmed(_id: String) -> void:
	confirm_select()


func _on_ui_roster_cancel() -> void:
	cancel_select()


func _on_ui_mode_screen() -> void:
	enter_mode_select()


func _on_ui_mode_preview(id: String) -> void:
	mode_select_at(id)


func _on_ui_mode_confirmed(_id: String) -> void:
	confirm_mode()


func _on_ui_mode_cancel() -> void:
	cancel_mode()


func _on_ui_ghost_toggle() -> void:
	toggle_ghost()


func _on_ui_end_race() -> void:
	end_race_now()


func _on_ui_audio_panel_requested() -> void:
	open_audio_panel()


func _on_ui_audio_music_toggle() -> void:
	set_music_on(not music_on)


func _on_ui_audio_sfx_toggle() -> void:
	set_sfx_on(not sfx_on)


func _on_ui_music_level_set(lv: int) -> void:
	set_music_level(lv)


func _on_ui_sfx_level_set(lv: int) -> void:
	set_sfx_level(lv)


func _on_ui_audio_master_toggle() -> void:
	set_master_on(not master_on)


func _on_ui_audio_voice_toggle() -> void:
	set_voice_on(not voice_on)


func _on_ui_master_level_set(lv: int) -> void:
	set_master_level(lv)


func _on_ui_voice_level_set(lv: int) -> void:
	set_voice_level(lv)


func _on_ui_subtitles_toggle() -> void:
	set_subtitles_on(not subtitles_on)


func _on_ui_rival_difficulty_set(lv: int) -> void:
	set_rival_difficulty(lv)


func _on_ui_voice_audition() -> void:
	# V key / button in the audio panel or select screen: replay the current hero's select line.
	play_voice_cue(hero_id, "select", true)
	play_sfx("mode_switch")


func _on_ui_audio_panel_closed() -> void:
	pass


# ============================================================ M1: voice cues + rivals

func play_voice_cue(hero_key: String, event: String, force: bool = false, from_select: bool = false) -> float:
	if voice == null:
		return 0.0
	var hid: String = hero_key if Cfg.ROSTER.has(hero_key) else hero_id
	var dur: float = voice.play_cue(hid, event, force, from_select)
	if dur > 0.0 and subtitles_on and ui != null:
		var hd: Dictionary = Cfg.get_hero(hid)
		ui.show_subtitle("%s %s" % [str(hd.get("cn", "")), str(hd.get("en", ""))], Cfg.voice_line(hid, event), hd.get("accent", Color(0.1, 0.85, 1.0)), Cfg.VOICE_SUBTITLE_TIME)
	return dur


func _tick_voice(dt: float) -> void:
	if voice == null:
		return
	var was_duck: bool = voice.is_ducking()
	voice.tick(dt)
	# reflect duck offset on Music bus + active BGM player
	var music_i: int = AudioServer.get_bus_index("Music")
	if music_i >= 0:
		AudioServer.set_bus_volume_db(music_i, voice.duck_db)
	if voice.is_ducking() != was_duck or voice.duck_db != 0.0:
		_apply_bgm_volume()


func set_rivals_enabled(on: bool) -> void:
	rivals_on = on
	if rivals != null:
		rivals.configure(rivals_on, rival_difficulty)
		if state == GameState.TITLE or state == GameState.SELECT or state == GameState.MODESELECT:
			rivals.despawn()
	save_settings()


func set_rival_difficulty(lv: int) -> void:
	rival_difficulty = clampi(lv, 0, Cfg.rival_difficulty_count() - 1)
	if rivals != null:
		rivals.configure(rivals_on, rival_difficulty)
	if ui != null:
		ui.set_rival_state(rivals_on, rival_difficulty)
	save_settings()


# ============================================================ state control

func _enter_title(_first: bool) -> void:
	state = GameState.TITLE
	reset_race_state()
	title_time = 0.0
	cam_snap_next = true
	ui.show_screen("title")
	ui.set_title_best(best_data)
	ui.apply_hero(hero)
	ui.apply_mode(mode)
	ui.set_title_mode(mode)
	ui.set_ghost_state(ghost_enabled)
	ui.set_title_ghost(ghost_enabled)
	ui.set_audio_state(music_on, music_level, sfx_on, sfx_level, master_on, master_level, voice_on, voice_level, subtitles_on)
	ui.set_rival_state(rivals_on, rival_difficulty)
	bgm_paused = false
	if bgm != null and not selftest_mode:
		bgm.stream_paused = false
	_request_bgm_sector("sector1", true)
	_apply_audio_volumes()
	_start_bgm()
	refresh_visuals(0.0, true)


# ------------------------------------------------------------ character select

func enter_select() -> void:
	if state != GameState.TITLE:
		return
	state = GameState.SELECT
	select_index = Cfg.hero_index(hero_id)
	_saved_hero_id = hero_id
	title_time = 0.0
	cam_snap_next = false
	ui.show_screen("select")
	ui.apply_hero(hero)
	ui.set_select_hero(select_index)
	play_voice_cue(hero_id, "select", true, true)
	refresh_visuals(0.0, false)


func _preview_hero(id: String) -> void:
	_apply_hero(id)
	if ui != null:
		ui.set_select_hero(select_index)
		ui.apply_hero(hero)
	play_sfx("slide")
	# Audition: every previewed hero speaks its select line (subtitled).
	play_voice_cue(id, "select", true, true)
	refresh_visuals(0.0, false)


func select_step(dir: int) -> void:
	if state != GameState.SELECT:
		return
	select_index = Cfg.hero_index(Cfg.hero_id_at(select_index + dir))
	_preview_hero(Cfg.hero_id_at(select_index))


func select_hero_at(id: String) -> void:
	if state != GameState.SELECT:
		return
	select_index = Cfg.hero_index(id)
	_preview_hero(Cfg.hero_id_at(select_index))


func confirm_select() -> void:
	if state != GameState.SELECT:
		return
	var id: String = Cfg.hero_id_at(select_index)
	_apply_hero(id)
	_saved_hero_id = id
	save_hero(id)
	play_sfx("start")
	_enter_title(false)


func cancel_select() -> void:
	if state != GameState.SELECT:
		return
	_apply_hero(_saved_hero_id)
	_enter_title(false)


# ------------------------------------------------------------ mode select

func enter_mode_select() -> void:
	if state != GameState.TITLE:
		return
	state = GameState.MODESELECT
	mode_select_index = Cfg.mode_index(mode_id)
	_saved_mode_id = mode_id
	title_time = 0.0
	cam_snap_next = false
	play_sfx("mode_switch")
	ui.show_screen("mode")
	ui.apply_mode(mode)
	ui.set_select_mode(mode_select_index)
	refresh_visuals(0.0, false)


func _preview_mode(id: String) -> void:
	_apply_mode(id)
	if ui != null:
		ui.set_select_mode(mode_select_index)
		ui.apply_mode(mode)
	play_sfx("mode_switch")
	refresh_visuals(0.0, false)


func mode_step(dir: int) -> void:
	if state != GameState.MODESELECT:
		return
	mode_select_index = Cfg.mode_index(Cfg.mode_id_at(mode_select_index + dir))
	_preview_mode(Cfg.mode_id_at(mode_select_index))


func mode_select_at(id: String) -> void:
	if state != GameState.MODESELECT:
		return
	mode_select_index = Cfg.mode_index(id)
	_preview_mode(Cfg.mode_id_at(mode_select_index))


func confirm_mode() -> void:
	if state != GameState.MODESELECT:
		return
	var id: String = Cfg.mode_id_at(mode_select_index)
	_apply_mode(id)
	_saved_mode_id = id
	save_mode(id)
	play_sfx("start")
	_enter_title(false)


func cancel_mode() -> void:
	if state != GameState.MODESELECT:
		return
	_apply_mode(_saved_mode_id)
	_enter_title(false)


func _apply_mode(id: String) -> void:
	mode_id = id if Cfg.MODES.has(id) else Cfg.MODE_DEFAULT
	mode = Cfg.get_mode(mode_id)
	if ui != null:
		ui.apply_mode(mode)


func debug_set_mode(id: String, persist: bool = false) -> void:
	_apply_mode(id)
	_saved_mode_id = mode_id
	if persist:
		save_mode(mode_id)
	if ui != null:
		ui.apply_mode(mode)
		ui.set_title_mode(mode)
	_refresh_ghost_visual()
	if rivals != null and state == GameState.TITLE:
		rivals.despawn()
		ui.set_rival_state(rivals_on, rival_difficulty)


func reset_race_state() -> void:
	_trim_endless_nodes()
	race_time = 0.0
	distance = 0.0
	player_x = 0.0
	player_y = 0.0
	player_z = 0.0
	lane = 1
	target_lane = 1
	is_jumping = false
	jump_t = 0.0
	jump_base_y = 0.0
	is_sliding = false
	slide_t = 0.0
	slide_vis = 0.0
	invuln_t = 0.0
	stumble_t = 0.0
	hit_flash_t = 0.0
	hits = 0
	tokens = 0
	speed = Cfg.hero_base_speed(hero)
	run_phase = 0.0
	final_dash_done = false
	zone2_toast_done = false
	finish_toast_done = false
	finish_time = 0.0
	intro_cam_t = 0.0
	fov_kick = 0.0
	cam_shake_t = 0.0
	# round 2: buffs / combo / perfect / ghost recording
	magnet_t = 0.0
	shield_active = 0
	shield_break_t = 0.0
	boost_t = 0.0
	double_jump_t = 0.0
	air_jumps_left = 0
	combo = 0
	combo_t = 0.0
	combo_max = 0
	combo_bonus_total = 0
	perfect_bonus_total = 0
	bonus_score = 0
	perfect_count = 0
	perfect_done = {"jump": false, "slide": false, "lane": false}
	pending_jump_d = -1.0
	pending_slide_d = -1.0
	pending_lane_d = -1.0
	ghost_keys = PackedFloat32Array()
	ghost_extra = PackedFloat32Array()
	ghost_last_t = -1.0
	for o in obstacles:
		o["resolved"] = false
		o["smashed"] = false
		if o.get("node", null) != null and is_instance_valid(o["node"]):
			(o["node"] as Node3D).visible = true
	for c in coins:
		c["collected"] = false
		c["pulling"] = false
		if c["node"] != null:
			(c["node"] as Node3D).visible = true
	for it in items:
		it["taken"] = false
		if it.get("node", null) != null and is_instance_valid(it["node"]):
			(it["node"] as Node3D).visible = true
	if rivals != null:
		rivals.configure(rivals_on, rival_difficulty)
		rivals.spawn(self, hero_id, mode_id, mode, obstacles, Cfg.TRACK_LENGTH)
	if voice != null:
		voice.reset_session()
	if ui != null:
		ui.update_flash(0.0)
		ui.update_shield_flash(0.0)


func start_from_title() -> void:
	if state != GameState.TITLE:
		return
	play_sfx("start")
	state = GameState.RACE
	reset_race_state()
	_refresh_ghost_visual()
	if not ghost_data.is_empty() and ghost_enabled:
		play_sfx("ghost")
	bgm_paused = false
	if bgm != null and not selftest_mode:
		bgm.stream_paused = false
	_request_bgm_sector("sector1", true)
	_start_bgm()
	intro_from_pos = cam_pos
	intro_from_look = cam_look
	intro_cam_t = 0.8
	cam_snap_next = false
	ui.show_screen("race")
	play_voice_cue(hero_id, "start")
	refresh_visuals(0.0, false)


func restart_race() -> void:
	play_sfx("start")
	state = GameState.RACE
	reset_race_state()
	_refresh_ghost_visual()
	if not ghost_data.is_empty() and ghost_enabled:
		play_sfx("ghost")
	bgm_paused = false
	if bgm != null and not selftest_mode:
		bgm.stream_paused = false
	_request_bgm_sector("sector1", true)
	_start_bgm()
	intro_cam_t = 0.0
	cam_snap_next = true
	ui.show_screen("race")
	play_voice_cue(hero_id, "start")
	refresh_visuals(0.0, true)


func toggle_pause() -> void:
	if state == GameState.RACE:
		state = GameState.PAUSED
		ui.set_pause_stats(distance, compute_score(), tokens, hits)
		ui.set_pause_mode(mode, ghost_enabled)
		bgm_paused = true
		if bgm != null and not selftest_mode:
			bgm.stream_paused = true
		if voice != null and not selftest_mode:
			voice.pause()
		ui.show_screen("pause")
	elif state == GameState.PAUSED:
		resume()


func toggle_ghost() -> void:
	ghost_enabled = not ghost_enabled
	save_settings()
	if ui != null:
		ui.set_ghost_state(ghost_enabled)
		ui.set_title_ghost(ghost_enabled)
		ui.set_pause_mode(mode, ghost_enabled)
	if ghost_enabled and not ghost_data.is_empty() and (state == GameState.RACE or state == GameState.PAUSED):
		play_sfx("ghost")
	refresh_visuals(0.0, false)


func end_race_now() -> void:
	if state != GameState.RACE and state != GameState.PAUSED:
		return
	if not bool(mode.get("endless", false)):
		return
	state = GameState.RACE
	finish_race()


func resume() -> void:
	if state != GameState.PAUSED:
		return
	state = GameState.RACE
	bgm_paused = false
	if bgm != null:
		if not selftest_mode:
			bgm.stream_paused = false
			if not bgm.playing and music_on and music_level > 0:
				_start_bgm()
	if voice != null and not selftest_mode:
		voice.unpause()
	ui.show_screen("race")
	refresh_visuals(0.0, false)


func back_to_title() -> void:
	if state == GameState.RACE or state == GameState.PAUSED or state == GameState.RESULT:
		_enter_title(false)


func quit_game() -> void:
	_shutdown_audio()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(0)


func _shutdown_audio() -> void:
	# Stop players and drop stream references so the audio server releases
	# active playbacks cleanly before the tree is torn down. Stop first, give the
	# audio thread a short real-time window, then release the streams.
	var all_players: Array = []
	for bp in _bgm_players:
		if bp != null:
			all_players.append(bp)
	if bgm != null and not all_players.has(bgm):
		all_players.append(bgm)
	if voice != null and voice.player != null:
		all_players.append(voice.player)
	for k in sfx.keys():
		var p: AudioStreamPlayer = sfx[k]
		if p != null:
			all_players.append(p)
	for k2 in sfx_new.keys():
		var p2: AudioStreamPlayer = sfx_new[k2]
		if p2 != null:
			all_players.append(p2)
	for pl in all_players:
		pl.stop()
		pl.stream_paused = false
	OS.delay_msec(60)
	for pl2 in all_players:
		pl2.stream = null
	if rivals != null:
		rivals.despawn()
	if voice != null:
		voice.stop()


# ============================================================ input

func _input_key(k: int) -> void:
	if ui != null and ui.is_audio_panel_open():
		if k == KEY_ESCAPE or k == KEY_A or k == KEY_ENTER or k == KEY_KP_ENTER:
			ui.hide_audio_panel()
		elif k == KEY_LEFT:
			cycle_music_level(-1)
		elif k == KEY_RIGHT:
			cycle_music_level(1)
		elif k == KEY_UP:
			cycle_sfx_level(1)
		elif k == KEY_DOWN:
			cycle_sfx_level(-1)
		elif k == KEY_1:
			set_music_on(not music_on)
		elif k == KEY_2:
			set_sfx_on(not sfx_on)
		elif k == KEY_3:
			set_voice_on(not voice_on)
		elif k == KEY_4:
			set_subtitles_on(not subtitles_on)
		elif k == KEY_PAGEUP:
			cycle_master_level(1)
		elif k == KEY_PAGEDOWN:
			cycle_master_level(-1)
		elif k == KEY_BRACKETRIGHT:
			cycle_voice_level(1)
		elif k == KEY_BRACKETLEFT:
			cycle_voice_level(-1)
		elif k == KEY_V:
			_on_ui_voice_audition()
		return
	match state:
		GameState.TITLE:
			if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				start_from_title()
			elif k == KEY_C:
				enter_select()
			elif k == KEY_M:
				enter_mode_select()
			elif k == KEY_G:
				toggle_ghost()
			elif k == KEY_A:
				open_audio_panel()
			elif k == KEY_R:
				set_rival_difficulty((rival_difficulty + 1) % Cfg.rival_difficulty_count())
		GameState.SELECT:
			if k == KEY_A or k == KEY_LEFT:
				select_step(-1)
			elif k == KEY_D or k == KEY_RIGHT:
				select_step(1)
			elif k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				confirm_select()
			elif k == KEY_ESCAPE:
				cancel_select()
			elif k == KEY_V:
				_on_ui_voice_audition()
		GameState.MODESELECT:
			if k == KEY_A or k == KEY_LEFT:
				mode_step(-1)
			elif k == KEY_D or k == KEY_RIGHT:
				mode_step(1)
			elif k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				confirm_mode()
			elif k == KEY_ESCAPE:
				cancel_mode()
		GameState.RACE:
			if k == KEY_A or k == KEY_LEFT:
				change_lane(-1)
			elif k == KEY_D or k == KEY_RIGHT:
				change_lane(1)
			elif k == KEY_W or k == KEY_UP or k == KEY_SPACE:
				try_jump()
			elif k == KEY_S or k == KEY_DOWN:
				try_slide()
			elif k == KEY_ESCAPE:
				toggle_pause()
		GameState.PAUSED:
			if k == KEY_ESCAPE or k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				resume()
			elif k == KEY_R:
				restart_race()
			elif k == KEY_Q:
				quit_game()
			elif k == KEY_G:
				toggle_ghost()
			elif k == KEY_A:
				open_audio_panel()
			elif k == KEY_E and bool(mode.get("endless", false)):
				end_race_now()
		GameState.RESULT:
			if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE:
				restart_race()
			elif k == KEY_ESCAPE:
				back_to_title()


func _unhandled_input(event: InputEvent) -> void:
	if selftest_mode or shots_mode:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			var k: int = ke.keycode
			if k == 0:
				k = ke.physical_keycode
			_input_key(k)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var me := event as InputEventMouseButton
		if me.pressed and me.button_index == MOUSE_BUTTON_LEFT:
			if state == GameState.TITLE:
				start_from_title()
				get_viewport().set_input_as_handled()


# ============================================================ gameplay

func change_lane(dir: int) -> void:
	if state != GameState.RACE:
		return
	var old_t: int = target_lane
	var new_t: int = clampi(target_lane + dir, 0, 2)
	if new_t == old_t:
		return
	target_lane = new_t
	if not bool(perfect_done.get("lane", false)) and pending_lane_d < 0.0:
		var wall: Dictionary = _find_obstacle_in_window("high_wall", old_t, Cfg.PERFECT_WINDOW_MIN, Cfg.PERFECT_WINDOW_MAX)
		if not wall.is_empty():
			var gap: float = float(wall["d"]) - distance
			var blocked_new: Dictionary = _find_obstacle_in_window("high_wall", new_t, gap - 0.1, gap + 0.1)
			if blocked_new.is_empty():
				pending_lane_d = float(wall["d"])


func try_jump() -> void:
	if state != GameState.RACE:
		return
	if is_jumping:
		# Double jump item: one extra air jump while airborne.
		if air_jumps_left > 0:
			air_jumps_left -= 1
			jump_t = 0.0
			jump_base_y = player_y
			play_sfx("double_jump")
			_arm_perfect_jump()
		return
	if is_sliding:
		is_sliding = false
		slide_t = 0.0
	is_jumping = true
	jump_t = 0.0
	jump_base_y = 0.0
	player_y = 0.0
	play_sfx("jump")
	_arm_perfect_jump()


func try_slide() -> void:
	if state != GameState.RACE or is_sliding or is_jumping:
		return
	is_sliding = true
	slide_t = 0.0
	play_sfx("slide")
	_arm_perfect_slide()


func _find_obstacle_in_window(obs_type: String, lane_i: int, lo: float, hi: float) -> Dictionary:
	for o in obstacles:
		if bool(o["resolved"]):
			continue
		if str(o["type"]) != obs_type:
			continue
		if int(o["lane"]) != lane_i:
			continue
		var gap: float = float(o["d"]) - distance
		if gap >= lo and gap <= hi:
			return o
	return {}


func _arm_perfect_jump() -> void:
	pending_jump_d = -1.0
	if bool(perfect_done.get("jump", false)):
		return
	var o: Dictionary = _find_obstacle_in_window("low_bar", target_lane, Cfg.PERFECT_WINDOW_MIN, Cfg.PERFECT_WINDOW_MAX)
	if not o.is_empty():
		pending_jump_d = float(o["d"])


func _arm_perfect_slide() -> void:
	pending_slide_d = -1.0
	if bool(perfect_done.get("slide", false)):
		return
	var o: Dictionary = _find_obstacle_in_window("slide_gate", target_lane, Cfg.PERFECT_WINDOW_MIN, Cfg.PERFECT_WINDOW_MAX)
	if not o.is_empty():
		pending_slide_d = float(o["d"])


func _award_perfect(kind: String) -> void:
	if bool(perfect_done.get(kind, false)):
		return
	perfect_done[kind] = true
	perfect_count += 1
	var pts: int = int(Cfg.PERFECT_BONUS.get(kind, 0))
	var scored: bool = bool(mode.get("perfect_bonus", false))
	if scored:
		bonus_score += pts
		perfect_bonus_total += pts
	if ui != null:
		var nm: String = str(Cfg.PERFECT_NAMES.get(kind, kind))
		if scored:
			ui.show_perfect("PERFECT · %s  +%d" % [nm, pts])
		else:
			ui.show_perfect("PERFECT · %s" % nm)
	if kind == "jump":
		pending_jump_d = -1.0
	elif kind == "slide":
		pending_slide_d = -1.0
	else:
		pending_lane_d = -1.0
	play_sfx("perfect")
	play_voice_cue(hero_id, "perfect")


func register_hit(_obs: Variant = null) -> bool:
	if state != GameState.RACE:
		return false
	if invuln_t > 0.0:
		return false
	if shield_active > 0:
		# Shield item absorbs one obstacle hit: no score loss, no stumble, no hit count.
		shield_active = 0
		shield_break_t = 0.45
		invuln_t = 0.4
		cam_shake_t = 0.22
		combo = 0
		combo_t = 0.0
		pending_jump_d = -1.0
		pending_slide_d = -1.0
		pending_lane_d = -1.0
		play_sfx("shield_break")
		if ui != null:
			ui.show_toast("护盾抵挡 · 破盾抵消本次受击", 1.2)
		return false
	hits += 1
	invuln_t = Cfg.INVULN_TIME
	stumble_t = Cfg.hero_stumble_time(hero)
	hit_flash_t = Cfg.HIT_FLASH_TIME
	cam_shake_t = 0.35
	combo = 0
	combo_t = 0.0
	pending_jump_d = -1.0
	pending_slide_d = -1.0
	pending_lane_d = -1.0
	play_sfx("hit")
	play_voice_cue(hero_id, "hit")
	return true


func compute_score() -> int:
	var dist_part: int = int(floor(distance * Cfg.DIST_SCORE_SCALE))
	return max(0, dist_part + tokens * Cfg.hero_token_score(hero) - hits * Cfg.hero_hit_penalty(hero) + bonus_score)


func _rivals_step(dt: float) -> void:
	if rivals == null or not rivals.active:
		return
	var ev: Dictionary = rivals.update(dt, distance)
	var otk: Array = ev.get("overtakes", [])
	if otk.size() > 0:
		play_sfx("boost")
		play_voice_cue(hero_id, "overtake")
		if ui != null:
			ui.show_toast("超车！名次上升至 第 %d 名" % int(rivals.rank), 1.1)
	var otn: Array = ev.get("overtaken", [])
	if otn.size() > 0:
		play_sfx("ghost")
		play_voice_cue(hero_id, "overtaken")
		if ui != null and not endless_race():
			ui.show_toast("被 %s 超越！名次第 %d 名" % [rivals.name_for(str(otn[0])), int(rivals.rank)], 1.1)


func endless_race() -> bool:
	return bool(mode.get("endless", false))


func advance(dt: float) -> void:
	if state != GameState.RACE:
		return
	race_time += dt
	if invuln_t > 0.0:
		invuln_t = max(0.0, invuln_t - dt)
	if stumble_t > 0.0:
		stumble_t = max(0.0, stumble_t - dt)
	if hit_flash_t > 0.0:
		hit_flash_t = max(0.0, hit_flash_t - dt)
	if cam_shake_t > 0.0:
		cam_shake_t = max(0.0, cam_shake_t - dt)
	if fov_kick > 0.0:
		fov_kick = max(0.0, fov_kick - dt * 9.0)
	if magnet_t > 0.0:
		magnet_t = max(0.0, magnet_t - dt)
	if shield_break_t > 0.0:
		shield_break_t = max(0.0, shield_break_t - dt)
	if boost_t > 0.0:
		boost_t = max(0.0, boost_t - dt)
	if double_jump_t > 0.0:
		double_jump_t = max(0.0, double_jump_t - dt)
		if double_jump_t == 0.0:
			air_jumps_left = 0
	if combo_t > 0.0:
		combo_t = max(0.0, combo_t - dt)
		if combo_t == 0.0:
			combo = 0

	# Jump arc (0.55 s) / slide timer (0.55 s).
	if is_jumping:
		jump_t += dt
		if jump_t >= Cfg.JUMP_TIME:
			is_jumping = false
			jump_t = 0.0
			jump_base_y = 0.0
			player_y = 0.0
			air_jumps_left = 1 if double_jump_t > 0.0 else 0
		else:
			player_y = jump_base_y + Cfg.hero_jump_height_at(hero, jump_t)
	if is_sliding:
		slide_t += dt
		if slide_t >= Cfg.SLIDE_TIME:
			is_sliding = false
			slide_t = 0.0

	# Smooth lane change.
	var target_x: float = float(Cfg.LANES[target_lane])
	var kl: float = 1.0 - exp(-Cfg.LANE_SMOOTH * dt)
	player_x = lerpf(player_x, target_x, kl)
	if abs(player_x - target_x) < 0.004:
		player_x = target_x

	# Speed ramps hero base -> hero max across the course; stumble slows to 35 %; boost x1.25.
	var spd: float = Cfg.hero_speed_at(hero, distance, final_dash_done)
	if bool(mode.get("endless", false)):
		spd *= Cfg.endless_speed_mult(Cfg.endless_tier(distance))
	if stumble_t > 0.0:
		spd *= Cfg.STUMBLE_SPEED_FACTOR
	if boost_t > 0.0:
		spd *= Cfg.BOOST_MUL
	speed = spd
	player_z -= speed * dt
	var endless_mode: bool = bool(mode.get("endless", false))
	if endless_mode:
		distance = max(0.0, -player_z)
	else:
		distance = clamp(-player_z, 0.0, Cfg.TRACK_LENGTH)
	run_phase += dt * (3.5 + speed * 0.45)

	if endless_mode:
		_extend_endless()

	# BGM sector follows the track zone (0-200 / 200-400 / 400-600, looping in endless).
	_request_bgm_sector(_bgm_sector_for_distance(distance))
	_tick_bgm(dt)
	_tick_voice(dt)
	_rivals_step(dt)

	# Ghost keyframe recording at 10 Hz.
	if race_time - ghost_last_t >= 1.0 / Cfg.GHOST_FPS - 0.0001:
		_record_ghost_frame()

	# Sector / final dash events.
	if not endless_mode:
		if not zone2_toast_done and distance >= 200.0:
			zone2_toast_done = true
			ui.show_toast("SECTOR 2 · 紫粉脉冲", 1.8)
		if not finish_toast_done and distance >= 578.0:
			finish_toast_done = true
			ui.show_toast("终点就在前方 · 冲刺！", 1.8)
	if not final_dash_done and distance >= 400.0:
		final_dash_done = true
		fov_kick = 7.0
		cam_shake_t = max(cam_shake_t, 0.18)
		play_sfx("dash")
		ui.show_toast("FINAL DASH!  金橙冲刺", 1.8)

	_evaluate_obstacles()
	_collect_coins()
	_magnet_pull(dt)
	_evaluate_items()

	if endless_mode:
		if hits >= int(mode.get("max_hits", 3)):
			finish_race()
			return
	elif distance >= Cfg.TRACK_LENGTH:
		finish_race()
		return

	var flash: float = 0.0
	if hit_flash_t > 0.0:
		flash = clamp(hit_flash_t / 0.32, 0.0, 1.0) * 0.88
	ui.update_flash(flash)
	ui.update_shield_flash(clamp(shield_break_t / 0.35, 0.0, 1.0) if shield_break_t > 0.0 else 0.0)
	ui.tick(dt)
	refresh_visuals(dt, false)


func _evaluate_obstacles() -> void:
	for o in obstacles:
		if bool(o["resolved"]):
			continue
		if player_z <= float(o["z"]) + 0.001:
			o["resolved"] = true
			_resolve_obstacle(o)


func _resolve_obstacle(o: Dictionary) -> void:
	var dx: float = abs(player_x - float(o["x"]))
	if dx >= Cfg.LATERAL_HIT_DIST:
		# Cleared by lane change: perfect lane-change if armed for this high_wall.
		if str(o["type"]) == "high_wall" and pending_lane_d >= 0.0 and abs(float(o["d"]) - pending_lane_d) < 0.05:
			_award_perfect("lane")
		return
	var cleared := false
	var smashed := false
	var t: String = str(o["type"])
	if t == "low_bar":
		cleared = player_y >= Cfg.LOW_BAR_CLEAR_Y
		if not cleared and boost_t > 0.0:
			# Boost smashes low barriers instead of hitting them.
			cleared = true
			smashed = true
			o["smashed"] = true
			if o.get("node", null) != null and is_instance_valid(o["node"]):
				(o["node"] as Node3D).visible = false
			play_sfx("boost")
	elif t == "slide_gate":
		cleared = is_sliding and player_y <= Cfg.SLIDE_CLEAR_MAX_FEET_Y
	elif t == "high_wall":
		cleared = false
	if not cleared:
		register_hit(o)
		return
	if t == "low_bar":
		if not smashed and pending_jump_d >= 0.0 and abs(float(o["d"]) - pending_jump_d) < 0.05:
			_award_perfect("jump")
		elif pending_jump_d >= 0.0 and abs(float(o["d"]) - pending_jump_d) < 0.05:
			pending_jump_d = -1.0
	elif t == "slide_gate":
		if pending_slide_d >= 0.0 and abs(float(o["d"]) - pending_slide_d) < 0.05:
			_award_perfect("slide")


func _collect_coins() -> void:
	var chest_y: float = player_y + (0.38 if is_sliding else 0.85)
	for c in coins:
		if bool(c["collected"]):
			continue
		var dz: float = abs(player_z - float(c["z"]))
		if dz > Cfg.COIN_Z_TOL:
			continue
		if abs(player_x - float(c["x"])) > Cfg.COIN_X_TOL:
			continue
		if abs(chest_y - float(c["y"])) > Cfg.COIN_Y_TOL:
			continue
		_collect_coin(c)


func _collect_coin(c: Dictionary) -> void:
	if bool(c["collected"]):
		return
	c["collected"] = true
	c["pulling"] = false
	if c.get("node", null) != null and is_instance_valid(c["node"]):
		(c["node"] as Node3D).visible = false
	tokens += 1
	combo += 1
	combo_t = Cfg.COMBO_WINDOW
	if combo > combo_max:
		combo_max = combo
	if combo % Cfg.COMBO_STEP == 0:
		var cb: int = Cfg.hero_combo_bonus(hero)
		combo_bonus_total += cb
		var scored: bool = bool(mode.get("combo_bonus", false))
		if scored:
			bonus_score += cb
		if ui != null:
			if scored:
				ui.show_toast("连击 x%d！奖励 +%d" % [combo, cb], 0.9)
			else:
				ui.show_toast("连击 x%d！" % combo, 0.9)
	play_sfx("coin")


func debug_collect_coin(idx: int) -> void:
	if idx >= 0 and idx < coins.size():
		_collect_coin(coins[idx])


func _magnet_pull(dt: float) -> void:
	if magnet_t <= 0.0:
		return
	var chest := Vector3(player_x, player_y + 0.85, player_z)
	for c in coins:
		if bool(c["collected"]):
			continue
		if not bool(c.get("pulling", false)):
			var base := Vector3(float(c["x"]), float(c["y"]), float(c["z"]))
			if chest.distance_to(base) <= Cfg.MAGNET_RADIUS:
				c["pulling"] = true
				c["px"] = base.x
				c["py"] = base.y
				c["pz"] = base.z
		if bool(c.get("pulling", false)):
			var cur := Vector3(float(c["px"]), float(c["py"]), float(c["pz"]))
			var to: Vector3 = chest - cur
			var d: float = to.length()
			if d <= Cfg.MAGNET_COLLECT_DIST:
				_collect_coin(c)
				continue
			var step: float = min(d, Cfg.MAGNET_PULL_SPEED * dt)
			cur += to / d * step
			c["px"] = cur.x
			c["py"] = cur.y
			c["pz"] = cur.z


func _evaluate_items() -> void:
	for it in items:
		if bool(it["taken"]):
			continue
		if abs(player_z - float(it["z"])) > Cfg.ITEM_PICK_Z:
			continue
		if abs(player_x - float(it["x"])) > Cfg.ITEM_PICK_X:
			continue
		it["taken"] = true
		if it.get("node", null) != null and is_instance_valid(it["node"]):
			(it["node"] as Node3D).visible = false
		_apply_item(str(it["type"]))


func _apply_item(t: String) -> void:
	match t:
		"magnet":
			magnet_t = Cfg.MAGNET_TIME
		"shield":
			shield_active = 1
		"boost":
			boost_t = Cfg.BOOST_TIME
		"double_jump":
			double_jump_t = Cfg.DOUBLE_JUMP_TIME
			if not is_jumping:
				air_jumps_left = 1
	if ui != null:
		ui.show_toast("获得道具 · %s" % str(Cfg.ITEM_NAMES.get(t, t)), 1.0)
	var snd: String = "start"
	match t:
		"magnet":
			snd = "magnet"
		"boost":
			snd = "boost"
		"double_jump":
			snd = "double_jump"
	play_sfx(snd)


func _buffs_text() -> String:
	var parts: Array = []
	if magnet_t > 0.0:
		parts.append("磁铁 %.1fs" % magnet_t)
	if shield_active > 0:
		parts.append("护盾 就绪")
	if boost_t > 0.0:
		parts.append("冲刺 %.1fs" % boost_t)
	if double_jump_t > 0.0:
		parts.append("二段跳 %.1fs" % double_jump_t)
	return "    ".join(PackedStringArray(parts))


func _buffs_detail() -> Dictionary:
	return {
		"magnet": {"t": magnet_t, "max": Cfg.MAGNET_TIME},
		"shield": {"t": 1.0 if shield_active > 0 else 0.0, "max": 1.0},
		"boost": {"t": boost_t, "max": Cfg.BOOST_TIME},
		"double_jump": {"t": double_jump_t, "max": Cfg.DOUBLE_JUMP_TIME},
	}


func _extend_endless() -> void:
	if not bool(mode.get("endless", false)):
		return
	while distance + 260.0 > endless_built_to:
		var off: float = endless_built_to
		_extend_endless_visuals(off)
		for o in Cfg.build_obstacles():
			var od: Dictionary = o.duplicate()
			od["d"] = float(o["d"]) + off
			od["z"] = -float(od["d"])
			var node := _spawn_glb("res://assets/%s.glb" % str(od["type"]))
			if node != null:
				node.name = "Obstacle_E_%s_%d" % [str(od["type"]), int(od["d"])]
				node.position = Vector3(float(od["x"]), 0.0, float(od["z"]))
			od["node"] = node
			od["resolved"] = false
			od["smashed"] = false
			obstacles.append(od)
		# Round 4: from lap 3 onward extra rows raise the obstacle density (tier 2 = 7 rows, tier 3 = 13 rows).
		var lap_new: int = int(round(off / Cfg.TRACK_LENGTH)) + 1
		var tier_new: int = clampi(lap_new - 1, 0, Cfg.ENDLESS_MAX_TIER)
		for o2 in Cfg.build_endless_extra_rows(off, tier_new):
			var ox: Dictionary = o2.duplicate()
			var nx := _spawn_glb("res://assets/%s.glb" % str(ox["type"]))
			if nx != null:
				nx.name = "Obstacle_X_%s_%d" % [str(ox["type"]), int(ox["d"])]
				nx.position = Vector3(float(ox["x"]), 0.0, float(ox["z"]))
			ox["node"] = nx
			ox["resolved"] = false
			ox["smashed"] = false
			ox["extra"] = true
			obstacles.append(ox)
		for c in Cfg.build_coins():
			var cd: Dictionary = c.duplicate()
			cd["d"] = float(c["d"]) + off
			cd["z"] = -float(cd["d"])
			var node := _spawn_glb("res://assets/coin.glb")
			if node != null:
				node.name = "Coin_E_%d" % int(cd["d"])
				node.position = Vector3(float(cd["x"]), float(cd["y"]), float(cd["z"]))
				node.scale = Vector3.ONE * 1.1
			cd["node"] = node
			cd["collected"] = false
			cd["pulling"] = false
			coins.append(cd)
		for it in Cfg.build_items(off):
			_spawn_item(it, items.size())
		if rivals != null and rivals.active and rivals.endless:
			rivals.add_lap_rows(off, tier_new)
		endless_lap += 1
		endless_built_to = float(endless_lap) * Cfg.TRACK_LENGTH


func _reg_endless_vis(n) -> void:
	if n != null:
		_endless_vis_nodes.append(n)


func _extend_endless_visuals(off: float) -> void:
	# Round 4: keep the endless course looking continuous — road, rails, arches and towers
	# are repeated for every generated 600m lap and freed again on restart/trim.
	var ground_mat := _make_dark(Color(0.014, 0.017, 0.038), 0.05, 0.9)
	var gp := PlaneMesh.new()
	gp.size = Vector2(260.0, 616.0)
	_reg_endless_vis(_add_mi(self, gp, ground_mat, Vector3(0.0, -0.08, -(off + 300.0)), "GroundPlane_E%d" % int(off)))
	var road_emission := [Color(0.32, 0.60, 1.0), Color(1.0, 0.28, 0.86), Color(1.0, 0.52, 0.14)]
	var road_albedo := [Color(0.70, 0.80, 1.0), Color(0.98, 0.72, 0.95), Color(1.0, 0.82, 0.60)]
	var rt := _make_road_texture()
	var wall_mat := _make_dark(Color(0.045, 0.05, 0.105), 0.5, 0.4)
	for zi in 3:
		var rmat := StandardMaterial3D.new()
		rmat.albedo_texture = rt
		rmat.albedo_color = road_albedo[zi]
		rmat.metallic = 0.25
		rmat.roughness = 0.42
		rmat.emission_enabled = true
		rmat.emission = road_emission[zi]
		rmat.emission_texture = rt
		rmat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		rmat.emission_energy_multiplier = 0.9
		rmat.uv1_scale = Vector3(1.0, 200.0 / 12.5, 1.0)
		var rp := PlaneMesh.new()
		rp.size = Vector2(8.0, 200.0)
		var d0: float = off + float(zi) * 200.0
		_reg_endless_vis(_add_mi(self, rp, rmat, Vector3(0.0, 0.0, -(d0 + 100.0)), "RoadPlane_E%d_%d" % [int(off), zi]))
		var za: float = -d0
		var zb: float = -(d0 + 200.0)
		var strips: Array = [
			[-3.80, 0.16, za, zb],
			[3.80, 0.16, za, zb],
			[-4.02, 0.05, za, zb],
			[4.02, 0.05, za, zb],
		]
		_reg_endless_vis(_make_strip_mesh(strips, 0.012, _zone_mats_primary[zi], "EdgeStrips_E%d_%d" % [int(off), zi]))
		for side in [-1.0, 1.0]:
			var sd: float = side
			_reg_endless_vis(_add_box(self, Vector3(sd * 4.40, 0.27, -(d0 + 100.0)), Vector3(0.24, 0.54, 200.0), wall_mat, "SideWall_E"))
			_reg_endless_vis(_add_box(self, Vector3(sd * 4.26, 0.58, -(d0 + 100.0)), Vector3(0.09, 0.09, 200.0), _zone_mats_primary[zi], "RailNeon_E"))
			_reg_endless_vis(_add_box(self, Vector3(sd * 4.14, 0.22, -(d0 + 100.0)), Vector3(0.05, 0.05, 200.0), _zone_mats_secondary[zi], "RailNeonLow_E"))
	# lane dashes
	var dashes: Array = []
	for xd in [-1.1, 1.1]:
		var z: float = -(off + 2.0)
		while z > -(off + 598.0):
			dashes.append([xd, 0.09, z, z - 2.6])
			z -= 5.4
	_reg_endless_vis(_make_strip_mesh(dashes, 0.013, _strip_mat_white, "LaneDashes_E%d" % int(off)))
	# neon arches
	var arch_dark := _make_dark(Color(0.045, 0.05, 0.10), 0.55, 0.35)
	var pillar_mesh := BoxMesh.new()
	pillar_mesh.size = Vector3(0.30, 4.6, 0.30)
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(9.3, 0.36, 0.44)
	var tube_mesh := BoxMesh.new()
	tube_mesh.size = Vector3(0.10, 4.15, 0.10)
	var lip_mesh := BoxMesh.new()
	lip_mesh.size = Vector3(8.2, 0.09, 0.14)
	for i in ARCH_DS.size():
		var ad: float = float(ARCH_DS[i])
		var zi2: int = Cfg.zone_index(ad)
		var root := Node3D.new()
		root.name = "Arch_E%d_%d" % [int(off), i]
		root.position = Vector3(0.0, 0.0, -(off + ad))
		add_child(root)
		_reg_endless_vis(root)
		_add_mi(root, pillar_mesh, arch_dark, Vector3(-4.35, 2.30, 0.0), "PillarL")
		_add_mi(root, pillar_mesh, arch_dark, Vector3(4.35, 2.30, 0.0), "PillarR")
		_add_mi(root, beam_mesh, arch_dark, Vector3(0.0, 4.78, 0.0), "Beam")
		_add_mi(root, tube_mesh, _zone_mats_primary[zi2], Vector3(-4.16, 2.22, 0.17), "TubeL")
		_add_mi(root, tube_mesh, _zone_mats_primary[zi2], Vector3(4.16, 2.22, 0.17), "TubeR")
		_add_mi(root, lip_mesh, _zone_mats_secondary[zi2], Vector3(0.0, 4.94, 0.22), "Lip")
		_add_mi(root, lip_mesh, _zone_mats_primary[zi2], Vector3(0.0, 4.60, 0.24), "LipLow")
	# deterministic neon towers (layout seeded per lap)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261227 + int(off)
	var tower_dark := _make_dark(Color(0.028, 0.032, 0.070), 0.35, 0.55)
	var td: float = 0.0
	while td < 600.0:
		for side_i in [-1.0, 1.0]:
			var side: float = side_i
			var w: float = rng.randf_range(4.0, 7.0)
			var dep: float = rng.randf_range(4.0, 6.5)
			var h: float = rng.randf_range(7.0, 17.0)
			var px: float = side * (11.5 + rng.randf_range(0.0, 7.5))
			var zt: float = -(off + td) + rng.randf_range(-6.0, 6.0)
			var zi3: int = Cfg.zone_index(td)
			_reg_endless_vis(_add_box(self, Vector3(px, h * 0.5, zt), Vector3(w, h, dep), tower_dark, "Tower_E"))
			var strip_x: float = px - side * (w * 0.5 + 0.06)
			_reg_endless_vis(_add_box(self, Vector3(strip_x, h * 0.46, zt + dep * 0.5 + 0.05), Vector3(0.18, h * 0.82, 0.18), _zone_mats_primary[zi3], "TowerStrip_E"))
			_reg_endless_vis(_add_box(self, Vector3(px, h + 0.15, zt), Vector3(w + 0.25, 0.22, dep + 0.25), _zone_mats_secondary[zi3], "TowerCrown_E"))
		td += 48.0


func _trim_endless_nodes() -> void:
	while obstacles.size() > _base_obstacle_n:
		var oe = obstacles.pop_back()
		if oe is Dictionary and oe.get("node", null) != null and is_instance_valid(oe["node"]):
			(oe["node"] as Node).free()
	while coins.size() > _base_coin_n:
		var ce = coins.pop_back()
		if ce is Dictionary and ce.get("node", null) != null and is_instance_valid(ce["node"]):
			(ce["node"] as Node).free()
	while items.size() > _base_item_n:
		var ie = items.pop_back()
		if ie is Dictionary and ie.get("node", null) != null and is_instance_valid(ie["node"]):
			(ie["node"] as Node).free()
	while _endless_vis_nodes.size() > 0:
		var vn = _endless_vis_nodes.pop_back()
		if vn != null and is_instance_valid(vn):
			(vn as Node).free()
	endless_lap = 1
	endless_built_to = Cfg.TRACK_LENGTH


func _mode_grade(final_score: int) -> String:
	if mode_id == "time_trial":
		return Cfg.time_trial_grade(finish_time)
	if mode_id == "endless":
		return Cfg.endless_grade(distance)
	return Cfg.grade_for(final_score, hits)


func finish_race() -> void:
	if state != GameState.RACE:
		return
	finish_time = race_time
	var endless_mode: bool = bool(mode.get("endless", false))
	if not endless_mode:
		distance = Cfg.TRACK_LENGTH
		player_z = -Cfg.TRACK_LENGTH
	if is_jumping:
		is_jumping = false
		jump_t = 0.0
		jump_base_y = 0.0
		player_y = 0.0
	if is_sliding:
		is_sliding = false
		slide_t = 0.0
	_record_ghost_frame()
	var final_score: int = compute_score()
	var g: String = _mode_grade(final_score)
	var prev_best: int = int(best_data.get("best_score", 0))
	var rec: bool = false
	var result_extra: Dictionary = {}
	if mode_id == "time_trial":
		var prev_t: float = tt_best_time
		rec = prev_t <= 0.0 or finish_time < prev_t
		if rec:
			tt_best_time = finish_time
			tt_best_grade = g
		var target: float = float(mode.get("target_time", 36.0))
		result_extra = {
			"target_time": target,
			"target_hit": finish_time <= target,
			"prev_best_time": prev_t,
			"best_time": tt_best_time,
			"best_grade": tt_best_grade,
		}
	elif mode_id == "endless":
		var prev_d: float = endless_best_dist
		rec = distance > prev_d
		if rec:
			endless_best_dist = distance
			endless_best_grade = g
		result_extra = {
			"distance": distance,
			"prev_best_dist": prev_d,
			"best_dist": endless_best_dist,
			"best_dist_grade": endless_best_grade,
			"hit_limit": int(mode.get("max_hits", 3)),
			"ended_by": "hits" if hits >= int(mode.get("max_hits", 3)) else "manual",
		}
	else:
		rec = final_score > prev_best
		if rec:
			best_data = {
				"best_score": final_score,
				"best_time": finish_time,
				"best_tokens": tokens,
				"best_grade": g,
				"best_hits": hits,
			}
	save_best(best_data)
	new_record = rec
	_maybe_save_ghost(final_score)
	var bounced_best: Dictionary = best_data.duplicate()
	var race_table: Dictionary = {"rank": 1, "rows": [], "total": 1, "overtakes": 0, "overtaken": 0, "best_rank": 1}
	if rivals != null and rivals.active and rivals.rivals.size() > 0:
		race_table = rivals.results(finish_time)
		rivals.active = false
	var final_rank: int = int(race_table.get("rank", 1))
	result_data = {
		"time": finish_time,
		"tokens": tokens,
		"hits": hits,
		"score": final_score,
		"grade": g,
		"prev_best": prev_best,
		"best": bounced_best,
		"new_record": rec,
		"hero_id": hero_id,
		"hero_cn": str(hero.get("cn", "诺瓦")),
		"hero_en": str(hero.get("en", "NOVA")),
		"mode": mode_id,
		"mode_cn": str(mode.get("cn", "")),
		"mode_en": str(mode.get("en", "")),
		"distance": distance,
		"combo_max": combo_max,
		"perfect_count": perfect_count,
		"bonus_score": bonus_score,
		"combo_bonus": combo_bonus_total,
		"perfect_bonus": perfect_bonus_total,
		"rank": final_rank,
		"total_racers": int(race_table.get("total", 1)),
		"rivals": race_table.get("rows", []),
		"overtakes": int(race_table.get("overtakes", 0)),
		"overtaken": int(race_table.get("overtaken", 0)),
	}
	result_data.merge(result_extra)
	state = GameState.RESULT
	play_sfx("finish")
	if rec:
		play_sfx("record")
	if rivals != null and int(race_table.get("total", 1)) > 1:
		play_voice_cue(hero_id, "finish_win" if final_rank == 1 else "finish_lose", true)
	_bgm_pending = ""
	bgm_active = false
	if bgm != null and not selftest_mode:
		bgm.stop()
		bgm.stream_paused = false
	ui.update_flash(0.0)
	ui.update_shield_flash(0.0)
	ui.show_result(result_data)
	ui.show_screen("result")
	intro_cam_t = 0.0
	refresh_visuals(0.0, false)


# ============================================================ ghost storage / playback

func _record_ghost_frame() -> void:
	if ghost_keys.size() / Cfg.GHOST_STRIDE >= Cfg.GHOST_MAX_FRAMES:
		return
	ghost_keys.append(race_time)
	ghost_keys.append(player_x)
	ghost_keys.append(player_y)
	ghost_keys.append(player_z)
	ghost_keys.append(1.0 if is_sliding else 0.0)
	ghost_extra.append(clamp(jump_t / Cfg.JUMP_TIME, 0.0, 1.0) if is_jumping else -1.0)
	ghost_last_t = race_time


func load_ghost(mode_key: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(ghost_path) != OK:
		return {}
	if not cfg.has_section(mode_key):
		return {}
	var ver: int = int(cfg.get_value(mode_key, "ver", -1))
	if ver != Cfg.GHOST_VERSION:
		return {}
	var keys_v = cfg.get_value(mode_key, "keys", null)
	if not (keys_v is PackedFloat32Array):
		return {}
	var keys: PackedFloat32Array = keys_v
	if keys.size() == 0 or keys.size() % Cfg.GHOST_STRIDE != 0:
		return {}
	var count: int = keys.size() / Cfg.GHOST_STRIDE
	if count > Cfg.GHOST_MAX_FRAMES:
		return {}
	for i in range(0, keys.size(), Cfg.GHOST_STRIDE):
		for j in Cfg.GHOST_STRIDE:
			if not is_finite(keys[i + j]):
				return {}
	var hero_saved: String = str(cfg.get_value(mode_key, "hero", Cfg.HERO_DEFAULT))
	if not Cfg.ROSTER.has(hero_saved):
		hero_saved = Cfg.HERO_DEFAULT
	# Optional per-frame jump phase (round 4, compatible with ghosts recorded before it existed).
	var jump_keys: PackedFloat32Array = PackedFloat32Array()
	var jump_v = cfg.get_value(mode_key, "jump", PackedFloat32Array())
	if jump_v is PackedFloat32Array and (jump_v as PackedFloat32Array).size() == count:
		var jv_bad: bool = false
		for jf in (jump_v as PackedFloat32Array):
			if not is_finite(float(jf)):
				jv_bad = true
		if not jv_bad:
			jump_keys = jump_v
	return {
		"mode": mode_key,
		"ver": ver,
		"hero": hero_saved,
		"time": float(cfg.get_value(mode_key, "time", 0.0)),
		"score": int(cfg.get_value(mode_key, "score", 0)),
		"dist": float(cfg.get_value(mode_key, "dist", 0.0)),
		"count": count,
		"keys": keys,
		"jump": jump_keys,
	}


func save_ghost(mode_key: String, hero_saved: String, time_v: float, score_v: int, dist_v: float, keys: PackedFloat32Array, jump_keys: PackedFloat32Array = PackedFloat32Array()) -> int:
	var cfg := ConfigFile.new()
	cfg.load(ghost_path)
	var max_len: int = Cfg.GHOST_MAX_FRAMES * Cfg.GHOST_STRIDE
	var trimmed: PackedFloat32Array = keys
	if trimmed.size() > max_len:
		trimmed = trimmed.slice(0, max_len - (max_len % Cfg.GHOST_STRIDE))
	if trimmed.size() == 0 or trimmed.size() % Cfg.GHOST_STRIDE != 0:
		return ERR_INVALID_DATA
	var frame_count: int = trimmed.size() / Cfg.GHOST_STRIDE
	cfg.set_value(mode_key, "ver", Cfg.GHOST_VERSION)
	cfg.set_value(mode_key, "hero", hero_saved)
	cfg.set_value(mode_key, "time", time_v)
	cfg.set_value(mode_key, "score", score_v)
	cfg.set_value(mode_key, "dist", dist_v)
	cfg.set_value(mode_key, "count", frame_count)
	cfg.set_value(mode_key, "keys", trimmed)
	if jump_keys.size() == frame_count and frame_count > 0:
		cfg.set_value(mode_key, "jump", jump_keys)
	elif cfg.has_section_key(mode_key, "jump"):
		cfg.erase_section_key(mode_key, "jump")
	return cfg.save(ghost_path)


func _maybe_save_ghost(final_score: int) -> void:
	if ghost_keys.size() < Cfg.GHOST_STRIDE:
		return
	var prev: Dictionary = load_ghost(mode_id)
	var better: bool = prev.is_empty()
	if not prev.is_empty():
		if mode_id == "time_trial":
			better = finish_time < float(prev.get("time", 1.0e9))
		elif mode_id == "endless":
			better = distance > float(prev.get("dist", 0.0))
		else:
			better = final_score > int(prev.get("score", -1))
	if better:
		save_ghost(mode_id, hero_id, finish_time, final_score, distance, ghost_keys, ghost_extra)


func _update_ghost() -> void:
	if ghost_root == null:
		return
	if state != GameState.RACE and state != GameState.PAUSED and state != GameState.RESULT:
		ghost_root.visible = false
		if ghost_slide_ring != null:
			ghost_slide_ring.visible = false
		return
	if not ghost_enabled or ghost_data.is_empty():
		ghost_root.visible = false
		if ghost_slide_ring != null:
			ghost_slide_ring.visible = false
		return
	var keys: PackedFloat32Array = ghost_data["keys"]
	var count: int = int(ghost_data["count"])
	if count <= 0:
		ghost_root.visible = false
		return
	var tt: float = race_time
	var lo: int = 0
	var hi: int = count - 1
	while lo < hi:
		var mid: int = (lo + hi + 1) / 2
		if keys[mid * Cfg.GHOST_STRIDE] <= tt:
			lo = mid
		else:
			hi = mid - 1
	var i0: int = lo
	var i1: int = min(lo + 1, count - 1)
	var k0: int = i0 * Cfg.GHOST_STRIDE
	var k1: int = i1 * Cfg.GHOST_STRIDE
	var t0: float = keys[k0]
	var t1: float = keys[k1]
	var u: float = 0.0 if i1 == i0 or t1 <= t0 else clamp((tt - t0) / (t1 - t0), 0.0, 1.0)
	var gx: float = lerpf(keys[k0 + 1], keys[k1 + 1], u)
	var gy: float = lerpf(keys[k0 + 2], keys[k1 + 2], u)
	var gz: float = lerpf(keys[k0 + 3], keys[k1 + 3], u)
	var gslide: float = lerpf(keys[k0 + 4], keys[k1 + 4], u)
	var ju: float = -1.0
	var jkeys: PackedFloat32Array = ghost_data.get("jump", PackedFloat32Array())
	if jkeys.size() == count:
		var ja: float = jkeys[i0]
		var jb: float = jkeys[i1]
		if ja >= 0.0 and jb >= 0.0:
			ju = lerpf(ja, jb, u)
		elif ja >= 0.0:
			ju = ja if u < 0.5 else -1.0
		elif jb >= 0.0 and u >= 0.5:
			ju = jb
	ghost_root.visible = true
	ghost_root.position = Vector3(gx, gy, gz)
	if ghost_model != null and is_instance_valid(ghost_model):
		ghost_model.scale = Vector3(1.0 + 0.10 * gslide, 1.0 - 0.45 * gslide, 1.0 + 0.10 * gslide)
		var tilt: float = -0.60 * sin(PI * ju) if ju >= 0.0 else 0.0
		ghost_model.rotation = Vector3(tilt, PI, 0.0)
	if ghost_slide_ring != null:
		ghost_slide_ring.visible = gslide > 0.5
		if ghost_slide_ring.visible:
			var pulse: float = 1.0 + 0.06 * sin(anim_time * 12.0)
			ghost_slide_ring.scale = Vector3(pulse, 1.0, pulse)


# ============================================================ save

func default_best() -> Dictionary:
	return {"best_score": 0, "best_time": 0.0, "best_tokens": 0, "best_grade": "-", "best_hits": 0}


func load_best() -> Dictionary:
	var cfg := ConfigFile.new()
	var err: int = cfg.load(save_path)
	var d: Dictionary = default_best()
	var hid: String = Cfg.HERO_DEFAULT
	var mid: String = Cfg.MODE_DEFAULT
	var ghost_on: bool = true
	var tt_time: float = 0.0
	var tt_grade: String = "-"
	var en_dist: float = 0.0
	var en_grade: String = "-"
	var m_on: bool = true
	var m_lv: int = 2
	var s_on: bool = true
	var s_lv: int = 2
	var ms_on: bool = true
	var ms_lv: int = 2
	var v_on: bool = true
	var v_lv: int = 2
	var subs_on: bool = true
	var rv_on: bool = true
	var rv_diff: int = Cfg.RIVAL_DEFAULT_DIFFICULTY
	if err == OK:
		d["best_score"] = int(cfg.get_value("record", "best_score", 0))
		d["best_time"] = float(cfg.get_value("record", "best_time", 0.0))
		d["best_tokens"] = int(cfg.get_value("record", "best_tokens", 0))
		d["best_grade"] = str(cfg.get_value("record", "best_grade", "-"))
		d["best_hits"] = int(cfg.get_value("record", "best_hits", 0))
		hid = str(cfg.get_value("hero", "id", Cfg.HERO_DEFAULT))
		if not Cfg.ROSTER.has(hid):
			hid = Cfg.HERO_DEFAULT
		mid = str(cfg.get_value("mode", "id", Cfg.MODE_DEFAULT))
		if not Cfg.MODES.has(mid):
			mid = Cfg.MODE_DEFAULT
		ghost_on = bool(cfg.get_value("settings", "ghost", true))
		tt_time = float(cfg.get_value("time_trial", "best_time", 0.0))
		tt_grade = str(cfg.get_value("time_trial", "best_grade", "-"))
		en_dist = float(cfg.get_value("endless", "best_dist", 0.0))
		en_grade = str(cfg.get_value("endless", "best_grade", "-"))
		m_on = bool(cfg.get_value("audio", "music_on", true))
		m_lv = clampi(int(cfg.get_value("audio", "music_level", 2)), 0, 3)
		s_on = bool(cfg.get_value("audio", "sfx_on", true))
		s_lv = clampi(int(cfg.get_value("audio", "sfx_level", 2)), 0, 3)
		ms_on = bool(cfg.get_value("audio", "master_on", true))
		ms_lv = clampi(int(cfg.get_value("audio", "master_level", 2)), 0, 3)
		v_on = bool(cfg.get_value("audio", "voice_on", true))
		v_lv = clampi(int(cfg.get_value("audio", "voice_level", 2)), 0, 3)
		subs_on = bool(cfg.get_value("audio", "subtitles", true))
		rv_on = bool(cfg.get_value("race", "rivals", true))
		rv_diff = clampi(int(cfg.get_value("race", "difficulty", Cfg.RIVAL_DEFAULT_DIFFICULTY)), 0, Cfg.rival_difficulty_count() - 1)
	best_data = d
	hero_id = hid
	_saved_hero_id = hid
	hero = Cfg.get_hero(hid)
	mode_id = mid
	_saved_mode_id = mid
	mode = Cfg.get_mode(mid)
	ghost_enabled = ghost_on
	tt_best_time = tt_time
	tt_best_grade = tt_grade
	endless_best_dist = en_dist
	endless_best_grade = en_grade
	music_on = m_on
	music_level = m_lv
	sfx_on = s_on
	sfx_level = s_lv
	master_on = ms_on
	master_level = ms_lv
	voice_on = v_on
	voice_level = v_lv
	subtitles_on = subs_on
	rivals_on = rv_on
	rival_difficulty = rv_diff
	if voice != null:
		voice.set_voice_enabled(voice_on)
		voice.set_subtitles_on(subtitles_on)
	if rivals != null:
		rivals.configure(rivals_on, rival_difficulty)
	if bgm != null:
		_apply_audio_volumes()
	if ui != null:
		ui.set_audio_state(music_on, music_level, sfx_on, sfx_level, master_on, master_level, voice_on, voice_level, subtitles_on)
		ui.set_rival_state(rivals_on, rival_difficulty)
	return d


func _fill_cfg(cfg: ConfigFile, rec: Dictionary) -> void:
	cfg.set_value("record", "best_score", int(rec.get("best_score", 0)))
	cfg.set_value("record", "best_time", float(rec.get("best_time", 0.0)))
	cfg.set_value("record", "best_tokens", int(rec.get("best_tokens", 0)))
	cfg.set_value("record", "best_grade", str(rec.get("best_grade", "-")))
	cfg.set_value("record", "best_hits", int(rec.get("best_hits", 0)))
	cfg.set_value("hero", "id", hero_id)
	cfg.set_value("mode", "id", mode_id)
	cfg.set_value("settings", "ghost", ghost_enabled)
	cfg.set_value("time_trial", "best_time", tt_best_time)
	cfg.set_value("time_trial", "best_grade", tt_best_grade)
	cfg.set_value("endless", "best_dist", endless_best_dist)
	cfg.set_value("endless", "best_grade", endless_best_grade)
	cfg.set_value("audio", "music_on", music_on)
	cfg.set_value("audio", "music_level", music_level)
	cfg.set_value("audio", "sfx_on", sfx_on)
	cfg.set_value("audio", "sfx_level", sfx_level)
	cfg.set_value("audio", "master_on", master_on)
	cfg.set_value("audio", "master_level", master_level)
	cfg.set_value("audio", "voice_on", voice_on)
	cfg.set_value("audio", "voice_level", voice_level)
	cfg.set_value("audio", "subtitles", subtitles_on)
	cfg.set_value("race", "rivals", rivals_on)
	cfg.set_value("race", "difficulty", rival_difficulty)


func save_best(d: Dictionary) -> int:
	var cfg := ConfigFile.new()
	_fill_cfg(cfg, d)
	return cfg.save(save_path)


func save_hero(id: String) -> int:
	# Persist the chosen hero next to the best record without touching the record.
	hero_id = id if Cfg.ROSTER.has(id) else Cfg.HERO_DEFAULT
	var cfg := ConfigFile.new()
	_fill_cfg(cfg, best_data)
	return cfg.save(save_path)


func save_mode(id: String) -> int:
	mode_id = id if Cfg.MODES.has(id) else Cfg.MODE_DEFAULT
	var cfg := ConfigFile.new()
	_fill_cfg(cfg, best_data)
	return cfg.save(save_path)


func save_settings() -> int:
	var cfg := ConfigFile.new()
	_fill_cfg(cfg, best_data)
	return cfg.save(save_path)


# ============================================================ visuals

func refresh_visuals(dt: float, snap: bool = false) -> void:
	anim_time += dt
	var env_d: float = distance if (state == GameState.RACE or state == GameState.PAUSED or state == GameState.RESULT) else 0.0
	if bool(mode.get("endless", false)) and env_d > 0.0:
		env_d = fmod(env_d, Cfg.TRACK_LENGTH)
	var accent: Color = Cfg.theme_primary(env_d)
	var hero_acc: Color = _hero_accent()
	if world_env != null:
		world_env.fog_light_color = Cfg.theme_fog(env_d)
		world_env.ambient_light_color = Cfg.theme_ambient(env_d)

	var px: float = 0.0
	var py: float = 0.0
	var pz: float = 0.0
	var jump_u: float = -1.0
	var slide_blend: float = 0.0
	var lean_err: float = 0.0
	var bob_amp: float = 0.035
	var inv: float = 0.0
	var wob: float = 0.0
	var rp: float = 0.0

	match state:
		GameState.TITLE, GameState.SELECT, GameState.MODESELECT:
			px = 0.0
			py = 0.0
			pz = 0.0
			rp = title_time * 2.4
			bob_amp = 0.04
			accent = Cfg.ZONE_PRIMARY[0]
		GameState.PAUSED:
			px = player_x
			py = player_y
			pz = player_z
			if is_jumping:
				jump_u = clamp(jump_t / Cfg.JUMP_TIME, 0.0, 1.0)
			slide_vis = 1.0 if is_sliding else 0.0
			slide_blend = slide_vis
			lean_err = 0.0
			bob_amp = 0.0
			rp = run_phase
		_:
			px = player_x
			py = player_y
			pz = player_z
			if is_jumping:
				jump_u = clamp(jump_t / Cfg.JUMP_TIME, 0.0, 1.0)
			if snap:
				slide_vis = 1.0 if is_sliding else 0.0
			else:
				slide_vis = move_toward(slide_vis, 1.0 if is_sliding else 0.0, max(dt, 0.0) * 10.0)
			slide_blend = slide_vis
			if state == GameState.RACE:
				lean_err = float(Cfg.LANES[target_lane]) - player_x
				bob_amp = 0.065 if not is_sliding else 0.0
				rp = run_phase
				inv = invuln_t
				wob = stumble_t
			else:
				lean_err = 0.0
				bob_amp = 0.03
				rp = anim_time * 2.0
				inv = 0.0
				wob = 0.0

	if player_rig != null:
		player_rig.apply_pose({
			"x": px, "y": py, "z": pz,
			"jump_u": jump_u,
			"slide": slide_blend,
			"lean": lean_err,
			"run_phase": rp,
			"bob_amp": bob_amp,
			"invuln": inv,
			"hit": wob,
			"accent": hero_acc,
			"idle_t": title_time,
		})

	# Coins near the player spin and bob (or fly toward the player while pulled by the magnet).
	for c in coins:
		if bool(c["collected"]) or c["node"] == null:
			continue
		var cz: float = float(c["z"])
		if bool(c.get("pulling", false)):
			var pnode: Node3D = c["node"]
			pnode.position = Vector3(float(c["px"]), float(c["py"]), float(c["pz"]))
			pnode.rotation.y = anim_time * 9.0
			continue
		if abs(cz - pz) < 130.0:
			var node: Node3D = c["node"]
			var bob: float = sin(anim_time * 2.6 + float(c["phase"])) * 0.07
			node.position.y = float(c["y"]) + bob
			node.rotation.y = anim_time * 2.4

	# Pickups spin, bob and glow.
	for it in items:
		if bool(it["taken"]):
			continue
		if it.get("node", null) == null or not is_instance_valid(it["node"]):
			continue
		var inode: Node3D = it["node"]
		var iy: float = 1.08 + sin(anim_time * 2.2 + float(it.get("spin", 0.0))) * 0.10
		inode.position.y = iy
		inode.rotation.y = anim_time * 1.8 + float(it.get("spin", 0.0))

	# Crystals slowly spin and float.
	for c in crystals:
		var cnode: Node3D = c["node"]
		var base: Vector3 = c["base"]
		cnode.rotation.y = anim_time * float(c["spin"]) + float(c["phase"])
		cnode.position.y = base.y + sin(anim_time * 1.1 + float(c["phase"])) * 0.13

	_update_camera(dt, snap)
	_update_ghost()
	if rivals != null:
		var rv_show: bool = state == GameState.RACE or state == GameState.PAUSED or state == GameState.RESULT
		rivals.visual_update(dt, snap, rv_show)

	if state == GameState.RACE or state == GameState.PAUSED:
		var zone_d: float = distance
		if bool(mode.get("endless", false)):
			zone_d = fmod(distance, Cfg.TRACK_LENGTH)
		ui.update_hud({
			"time": race_time,
			"score": compute_score(),
			"tokens": tokens,
			"hits": hits,
			"distance": distance,
			"best_time": _hud_best_time(),
			"accent": Cfg.theme_primary(zone_d),
			"hero_accent": hero_acc,
			"near_finish": false,
			"mode": mode_id,
			"max_hits": int(mode.get("max_hits", 0)),
			"target_time": float(mode.get("target_time", 0.0)),
			"combo": combo,
			"combo_t": max(0.0, combo_t),
			"combo_max": combo_max,
			"buffs": _buffs_text(),
			"buffs_detail": _buffs_detail(),
			"endless_tier": Cfg.endless_tier(distance) if bool(mode.get("endless", false)) else 0,
			"endless_lap": int(distance / Cfg.TRACK_LENGTH) + 1,
			"rank": int(rivals.rank) if (rivals != null and rivals.active and rivals.rivals.size() > 0) else 0,
			"racers": int(rivals.total_racers()) if (rivals != null and rivals.active and rivals.rivals.size() > 0) else 0,
			"difficulty_cn": Cfg.rival_difficulty_cn(rival_difficulty),
		})
	else:
		ui.update_accent(hero_acc)


func _hud_best_time() -> float:
	if mode_id == "time_trial":
		return tt_best_time
	if mode_id == "endless":
		return 0.0
	return float(best_data.get("best_time", 0.0))


func _speed_ratio() -> float:
	var lo: float = Cfg.hero_base_speed(hero)
	var hi: float = Cfg.hero_max_speed(hero)
	return clamp((speed - lo) / max(0.001, hi - lo), 0.0, 1.0)


func _update_camera(dt: float, snap: bool) -> void:
	var target_pos: Vector3 = cam_pos
	var target_look: Vector3 = cam_look
	var target_fov: float = cam_fov

	match state:
		GameState.TITLE, GameState.SELECT, GameState.MODESELECT:
			var sway: float = sin(title_time * 0.42)
			if state == GameState.SELECT:
				# Frame the live 3D runner on the right half of the roster screen.
				# (The camera looks back toward +Z, so +X world shows up on screen right.)
				target_pos = Vector3(-1.80 + sway * 0.14, 1.30 + sin(title_time * 0.31) * 0.04, -3.05 - sway * 0.05)
				target_look = Vector3(2.05, 0.42, 0.40)
				target_fov = 51.0
			else:
				# Title: frame the hero on the right side so it never sits behind the start button.
				target_pos = Vector3(-1.80 + sway * 0.16, 1.30 + sin(title_time * 0.31) * 0.04, -3.05 - sway * 0.05)
				target_look = Vector3(3.45, 0.72, 0.40)
				target_fov = 51.0
			if snap or cam_snap_next:
				cam_pos = target_pos
				cam_look = target_look
				cam_fov = target_fov
			else:
				var kt: float = 1.0 - exp(-dt * 2.5)
				cam_pos = cam_pos.lerp(target_pos, kt)
				cam_look = cam_look.lerp(target_look, kt)
				cam_fov = lerpf(cam_fov, target_fov, kt)
		GameState.PAUSED:
			if snap:
				cam_pos = Vector3(player_x * 0.55, 2.68 + player_y * 0.34, player_z + 6.2)
				cam_look = Vector3(player_x * 0.78, 1.08 + player_y * 0.42, player_z - 8.5)
				cam_fov = 67.0 + 9.0 * _speed_ratio()
		GameState.RACE, GameState.RESULT:
			if state == GameState.RESULT:
				target_pos = Vector3(player_x * 0.6, 3.05, player_z + 7.4)
				target_look = Vector3(player_x * 0.6, 1.35, player_z - 4.5)
				target_fov = 62.0
			else:
				var ratio: float = _speed_ratio()
				target_pos = Vector3(player_x * 0.55, 2.68 + player_y * 0.34, player_z + 6.2)
				target_look = Vector3(player_x * 0.78, 1.08 + player_y * 0.42, player_z - 8.5)
				target_fov = 67.0 + 9.0 * ratio + fov_kick

			if snap or cam_snap_next:
				cam_pos = target_pos
				cam_look = target_look
				cam_fov = target_fov
				fov_kick = 0.0
			elif state == GameState.RACE and intro_cam_t > 0.0:
				intro_cam_t = max(0.0, intro_cam_t - dt)
				var u: float = 1.0 - intro_cam_t / 0.8
				var su: float = smoothstep(0.0, 1.0, u)
				var arc: float = sin(PI * su)
				cam_pos = intro_from_pos.lerp(target_pos, su) + Vector3(-3.6 * arc, 1.7 * arc, 0.0)
				cam_look = intro_from_look.lerp(target_look, su)
				cam_fov = lerpf(52.0, target_fov, su)
			else:
				var kp: float = 1.0 - exp(-dt * 7.0)
				var kf: float = 1.0 - exp(-dt * 4.0)
				cam_pos = cam_pos.lerp(target_pos, kp)
				cam_look = cam_look.lerp(target_look, kp)
				cam_fov = lerpf(cam_fov, target_fov, kf)

	cam_snap_next = false

	var shake_off := Vector3.ZERO
	if state == GameState.RACE and cam_shake_t > 0.0:
		var s: float = cam_shake_t / 0.35
		shake_off = Vector3(sin(anim_time * 97.0), sin(anim_time * 83.0 + 1.3), 0.0) * 0.16 * s

	camera.position = cam_pos + shake_off
	camera.look_at(cam_look + shake_off * 0.4, Vector3.UP)
	camera.fov = cam_fov


# ============================================================ debug helpers (shots / selftest)

func _debug_reset_run_buffers() -> void:
	magnet_t = 0.0
	shield_active = 0
	shield_break_t = 0.0
	boost_t = 0.0
	double_jump_t = 0.0
	air_jumps_left = 0
	jump_base_y = 0.0
	combo = 0
	combo_t = 0.0
	combo_max = 0
	combo_bonus_total = 0
	perfect_bonus_total = 0
	bonus_score = 0
	perfect_count = 0
	perfect_done = {"jump": false, "slide": false, "lane": false}
	pending_jump_d = -1.0
	pending_slide_d = -1.0
	pending_lane_d = -1.0
	ghost_keys = PackedFloat32Array()
	ghost_extra = PackedFloat32Array()
	ghost_last_t = -1.0


func debug_set_race_state(dist: float, lane_idx: int, jump_t_val: float, jumping: bool, sliding: bool, tok: int, hit_count: int, t: float) -> void:
	state = GameState.RACE
	ui.show_screen("race")
	race_time = t
	player_z = -dist
	if bool(mode.get("endless", false)):
		distance = max(0.0, dist)
	else:
		distance = clamp(dist, 0.0, Cfg.TRACK_LENGTH)
	player_x = float(Cfg.LANES[lane_idx])
	target_lane = lane_idx
	lane = lane_idx
	_debug_reset_run_buffers()
	is_jumping = jumping
	jump_t = jump_t_val
	player_y = Cfg.hero_jump_height_at(hero, jump_t_val) if jumping else 0.0
	is_sliding = sliding
	slide_t = 0.2 if sliding else 0.0
	slide_vis = 1.0 if sliding else 0.0
	invuln_t = 0.0
	stumble_t = 0.0
	hit_flash_t = 0.0
	hits = hit_count
	tokens = tok
	final_dash_done = distance >= 400.0
	speed = Cfg.hero_speed_at(hero, distance, final_dash_done)
	final_dash_done = distance >= 400.0
	zone2_toast_done = distance >= 200.0
	finish_toast_done = distance >= 578.0
	for o in obstacles:
		o["resolved"] = float(o["d"]) < dist - 0.02
		o["smashed"] = false
		if o.get("node", null) != null and is_instance_valid(o["node"]):
			(o["node"] as Node3D).visible = true
	for c in coins:
		var behind: bool = float(c["d"]) < dist - 0.6
		c["collected"] = behind
		c["pulling"] = false
		if c["node"] != null:
			(c["node"] as Node3D).visible = not behind
	for it in items:
		var ib: bool = float(it["d"]) < dist - 0.5
		it["taken"] = ib
		if it.get("node", null) != null and is_instance_valid(it["node"]):
			(it["node"] as Node3D).visible = not ib
	run_phase = 2.6
	fov_kick = 0.0
	cam_shake_t = 0.0
	intro_cam_t = 0.0
	_refresh_ghost_visual()
	if rivals != null and rivals.active:
		rivals.debug_place_at(distance, [-4.0, 5.0], [0, 2])
	ui.update_flash(0.0)
	ui.update_shield_flash(0.0)


func debug_place_race(dist: float, lane_idx: int, clear_behind: bool = true) -> void:
	reset_race_state()
	state = GameState.RACE
	ui.show_screen("race")
	player_z = -dist
	if bool(mode.get("endless", false)):
		distance = max(0.0, dist)
	else:
		distance = clamp(dist, 0.0, Cfg.TRACK_LENGTH)
	player_x = float(Cfg.LANES[lane_idx])
	target_lane = lane_idx
	lane = lane_idx
	zone2_toast_done = distance >= 200.0
	final_dash_done = distance >= 400.0
	speed = Cfg.hero_speed_at(hero, distance, final_dash_done)
	finish_toast_done = distance >= 578.0
	for o in obstacles:
		o["resolved"] = float(o["d"]) < dist - 0.02
	for it in items:
		if float(it["d"]) < dist - 0.5:
			it["taken"] = true
			if it.get("node", null) != null and is_instance_valid(it["node"]):
				(it["node"] as Node3D).visible = false
	if clear_behind:
		for c in coins:
			if float(c["d"]) < dist - 0.01:
				c["collected"] = true
				if c["node"] != null:
					(c["node"] as Node3D).visible = false
	run_phase = 0.0
	_refresh_ghost_visual()
	if rivals != null and rivals.active:
		rivals.debug_place_at(distance, [-4.0, 5.0], [0, 2])
	if ui != null:
		ui.show_screen("race")
		ui.update_flash(0.0)
		ui.update_shield_flash(0.0)


# ============================================================ M1 debug helpers (selftest / shots)

func debug_set_rival_state(difficulty_idx: int, rivals_enabled: bool = true) -> void:
	rival_difficulty = clampi(difficulty_idx, 0, Cfg.rival_difficulty_count() - 1)
	rivals_on = rivals_enabled
	if rivals != null:
		rivals.configure(rivals_on, rival_difficulty)
	if ui != null:
		ui.set_rival_state(rivals_on, rival_difficulty)
