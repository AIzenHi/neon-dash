extends CanvasLayer
# Neon Dash UI: title, character select, in-race HUD, pause and result screens
# built in code. Emits high-level intent signals; main.gd owns all game state.
# Fonts: ZCOOL KuaiLe (Chinese / general UI) + Orbitron (numbers / Latin).

signal start_requested
signal resume_requested
signal restart_requested
signal quit_requested
signal title_requested
signal roster_requested
signal hero_preview_requested(hero_id: String)
signal hero_confirmed(hero_id: String)
signal roster_cancelled
signal mode_screen_requested
signal mode_preview_requested(mode_id: String)
signal mode_confirmed(mode_id: String)
signal mode_cancelled
signal ghost_toggle_requested
signal end_race_requested
signal audio_panel_requested
signal audio_music_toggle
signal audio_sfx_toggle
signal music_level_set(level: int)
signal sfx_level_set(level: int)
signal master_level_set(level: int)
signal voice_level_set(level: int)
signal audio_master_toggle
signal audio_voice_toggle
signal subtitles_toggle
signal rival_difficulty_set(level: int)
signal voice_audition
signal audio_panel_closed

const Cfg = preload("res://scripts/game_config.gd")
const Fonts = preload("res://scripts/fonts.gd")

const W := 1280.0
const H := 720.0

const COL_TEXT := Color(0.92, 0.96, 1.0)
const COL_DIM := Color(0.68, 0.76, 0.92)
const COL_GOLD := Color(1.0, 0.82, 0.32)
const COL_PINK := Color(1.0, 0.45, 0.72)
const COL_PANEL := Color(0.025, 0.040, 0.085, 0.86)
const COL_PANEL_SOLID := Color(0.030, 0.045, 0.090, 0.95)

var font_regular: Font
var font_bold: Font
var font_num: Font

var root: Control
var title_root: Control
var select_root: Control
var hud_root: Control
var pause_root: Control
var result_root: Control

# title
var _start_panel: Panel
var _title_glow: Label
var _title_main: Label
var _title_line: Panel
var _title_hero_panel: Panel
var _title_hero_portrait: TextureRect
var _title_hero_name: Label
var _title_hero_sub: Label
var _lbl_best_title_score: Label
var _lbl_best_title_time: Label
var _roster_button: Button
var _title_mode_btn: Button
var _lbl_title_ghost: Label

# select
var _sel_cards: Array = []
var _sel_stat_rows: Array = []
var _sel_index: int = 0
var _sel_big_back: Panel
var _sel_big_portrait: TextureRect
var _sel_cn: Label
var _sel_en_title: Label
var _sel_tagline: Label
var _sel_trait: Label
var _sel_hint: Label
var _sel_back_btn: Button
var _sel_confirm_btn: Button

# mode select
var mode_root: Control
var _mode_cards: Array = []
var _mode_index: int = 0
var _mode_hint: Label
var _mode_back_btn: Button
var _mode_confirm_btn: Button

# hud
var _lbl_score: Label
var _lbl_tokens: Label
var _lbl_hits: Label
var _lbl_small_score: Label
var _lbl_sector: Label
var _lbl_time: Label
var _lbl_best: Label
var _lbl_dist: Label
var _progress: ProgressBar
var _progress_fill: StyleBoxFlat
var _lbl_hint: Label
var _lbl_toast: Label
var _lbl_finish: Label
var _flash: TextureRect
var _flash_shield: TextureRect
var _lbl_buffs: Label
var _rank_pill: Panel
var _lbl_rank: Label
var _lbl_perfect: Label
var _perfect_t: float = 0.0
var _combo_panel: Panel
var _lbl_combo: Label
var _combo_bar: ProgressBar
var _combo_fill: StyleBoxFlat
var _buff_widgets: Dictionary = {}

# pause
var _lbl_pause_stats: Label
var _lbl_pause_hero: Label
var _pause_panel: Panel
var _btn_pause_end: Button
var _btn_pause_ghost: Button
var _lbl_pause_mode: Label

# result
var _result_panel: Panel
var _badge_panel: Panel
var _lbl_grade: Label
var _lbl_grade_caption: Label
var _lbl_res_sub: Label
var _lbl_new_record: Label
var _lbl_prev_best: Label
var _lbl_res_time: Label
var _lbl_res_time_name: Label
var _lbl_res_tokens_name: Label
var _lbl_res_hits_name: Label
var _lbl_res_best_name: Label
var _lbl_res_best2_name: Label
var _lbl_res_tokens: Label
var _lbl_res_hits: Label
var _lbl_res_score: Label
var _lbl_res_best: Label
var _lbl_res_best_time: Label
var _rank_panel: Panel
var _rank_rows: Array = []

# audio settings panel
var audio_root: Control
var _audio_panel: Panel
var _audio_music_toggle_btn: Button
var _audio_sfx_toggle_btn: Button
var _audio_music_btns: Array = []
var _audio_sfx_btns: Array = []
var _audio_close_btn: Button
var _audio_master_toggle_btn: Button
var _audio_voice_toggle_btn: Button
var _audio_master_btns: Array = []
var _audio_voice_btns: Array = []
var _audio_sub_btn: Button
var _audio_audition_btn: Button
var _audio_level_bars: Dictionary = {}
var _audio_music_on: bool = true
var _audio_music_level: int = 2
var _audio_sfx_on: bool = true
var _audio_sfx_level: int = 2
var _audio_master_on: bool = true
var _audio_master_level: int = 2
var _audio_voice_on: bool = true
var _audio_voice_level: int = 2
var _audio_subtitles: bool = true

# subtitle strip (bottom of the screen; shown while a voice cue plays)
var _subtitle_panel: Panel
var _subtitle_speaker: Label
var _subtitle_line: Label
var subtitle_visible_t: float = 0.0
var last_subtitle_text: String = ""
var last_subtitle_speaker: String = ""

# rival difficulty row on the title screen
var _title_diff_btns: Array = []
var _rivals_on: bool = true
var _rival_difficulty: int = Cfg.RIVAL_DEFAULT_DIFFICULTY

var accent: Color = Color(0.05, 0.85, 1.0)
var _accent_applied: Color = Color(-1, -1, -1)
var _mode: String = "title"
var _toast_t: float = 0.0
var _toast_dur: float = 1.0
var _title_t: float = 0.0

var _hero_id: String = Cfg.HERO_DEFAULT
var _hero_accent: Color = Color(0.05, 0.85, 1.0)
var _portrait_cache: Dictionary = {}
var _mode_id: String = Cfg.MODE_DEFAULT
var _ghost_on: bool = true


func build(_main_node: Node) -> void:
	font_regular = Fonts.cn()
	font_bold = Fonts.cn()
	font_num = Fonts.num()

	root = Control.new()
	root.name = "Root"
	root.position = Vector2.ZERO
	root.size = Vector2(W, H)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_title()
	_build_select()
	_build_mode()
	_build_hud()
	_build_pause()
	_build_result()
	_build_subtitle()
	_build_audio()
	show_screen("title")


# ---------------------------------------------------------------- helpers

static func _is_ascii(s: String) -> bool:
	for i in s.length():
		if s.unicode_at(i) >= 128:
			return false
	return true


func _portrait(id: String) -> Texture2D:
	if _portrait_cache.has(id):
		return _portrait_cache[id]
	var tex: Texture2D = null
	var rpath: String = Cfg.hero_portrait_path(id)
	var path: String = ProjectSettings.globalize_path(rpath)
	if FileAccess.file_exists(path):
		var img: Image = Image.load_from_file(path)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if tex == null and ResourceLoader.exists(rpath):
		var res: Resource = load(rpath)
		if res is Texture2D:
			tex = res as Texture2D
	_portrait_cache[id] = tex
	return tex


func _style(bg: Color, border: Color, bw: int = 2, radius: int = 16, shadow: Color = Color(0, 0, 0, 0.45), shadow_size: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = shadow
	sb.shadow_size = shadow_size
	sb.shadow_offset = Vector2(0, 3)
	sb.anti_aliasing = true
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


func _seg_style(filled: bool, col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if filled:
		sb.bg_color = col
		sb.shadow_color = Color(col.r, col.g, col.b, 0.55)
		sb.shadow_size = 5
	else:
		sb.bg_color = Color(0.13, 0.17, 0.28, 0.95)
		sb.border_color = Color(0.30, 0.38, 0.60, 0.55)
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.anti_aliasing = true
	return sb


func _panel(parent: Control, rect: Rect2, sb: StyleBoxFlat, name: String = "Panel") -> Panel:
	var p := Panel.new()
	p.name = name
	p.position = rect.position
	p.size = rect.size
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _label(parent: Control, text: String, pos: Vector2, sz: Vector2, font_size: int, color: Color, bold: bool = false, align: int = HORIZONTAL_ALIGNMENT_LEFT, valign: int = VERTICAL_ALIGNMENT_TOP, outline_color: Color = Color(0, 0, 0, 0), outline_size: int = 0, shadow_color: Color = Color(0, 0, 0, 0), shadow_size: int = 0, num: int = -1) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.vertical_alignment = valign
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if num == -1:
		num = 1 if _is_ascii(text) else 0
	var f: Font = font_num if num == 1 else (font_bold if bold else font_regular)
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if outline_size > 0:
		l.add_theme_color_override("font_outline_color", outline_color)
		l.add_theme_constant_override("outline_size", outline_size)
	if shadow_size > 0:
		l.add_theme_color_override("font_shadow_color", shadow_color)
		l.add_theme_constant_override("shadow_offset_x", 4)
		l.add_theme_constant_override("shadow_offset_y", 5)
		l.add_theme_constant_override("shadow_outline_size", shadow_size)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, rect: Rect2, primary: bool = false, font_size: int = 20) -> Button:
	var b := Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var acc: Color = accent
	var bg: Color = Color(0.05, 0.15, 0.23, 0.97) if primary else Color(0.07, 0.09, 0.16, 0.95)
	var bg_h: Color = Color(0.08, 0.26, 0.38, 0.98) if primary else Color(0.12, 0.16, 0.28, 0.98)
	var border: Color = Color(acc.r, acc.g, acc.b, 0.95) if primary else Color(0.40, 0.50, 0.80, 0.75)
	b.add_theme_stylebox_override("normal", _style(bg, border, 2 if primary else 1, 14, Color(acc.r, acc.g, acc.b, 0.38) if primary else Color(0, 0, 0, 0.35), 12 if primary else 6))
	b.add_theme_stylebox_override("hover", _style(bg_h, Color(0.95, 0.98, 1.0, 0.95), 2, 14, Color(acc.r, acc.g, acc.b, 0.70), 18))
	b.add_theme_stylebox_override("pressed", _style(bg, Color(acc.r, acc.g, acc.b, 1.0), 2, 14, Color(0, 0, 0, 0.30), 4))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_override("font", font_bold)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color(0.93, 0.97, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(0.85, 0.92, 1.0))
	parent.add_child(b)
	return b


func _vignette_tex(inner: Color, mid: Color, edge: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([inner, mid, edge])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 256
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


# ---------------------------------------------------------------- title

func _build_title() -> void:
	title_root = Control.new()
	title_root.name = "Title"
	title_root.position = Vector2.ZERO
	title_root.size = Vector2(W, H)
	title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title_root)

	# top/bottom darkening gradient for legibility
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.30, 0.68, 1.0])
	grad.colors = PackedColorArray([
		Color(0.012, 0.012, 0.045, 0.88),
		Color(0.012, 0.012, 0.045, 0.0),
		Color(0.012, 0.012, 0.045, 0.0),
		Color(0.012, 0.012, 0.045, 0.86),
	])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 8
	gt.height = 256
	gt.fill = GradientTexture2D.FILL_LINEAR
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	var bg := TextureRect.new()
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.position = Vector2.ZERO
	bg.size = Vector2(W, H)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_root.add_child(bg)

	_label(title_root, "SYNTHWAVE RUNNER  //  SECTOR 600", Vector2(0, 40), Vector2(W, 26), 17, Color(0.86, 0.52, 1.0, 0.95), true, HORIZONTAL_ALIGNMENT_CENTER)

	_title_glow = _label(title_root, "NEON DASH", Vector2(7, 78), Vector2(W, 150), 108, Color(1.0, 0.18, 0.84, 0.72), true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)
	_title_main = _label(title_root, "NEON DASH", Vector2(0, 72), Vector2(W, 150), 108, Color(0.88, 0.98, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.06, 0.32, 0.86, 0.95), 12, Color(0.0, 0.0, 0.03, 0.85), 16)

	_label(title_root, "霓虹疾跑  ·  3 车道  ·  600m 极速冲刺", Vector2(0, 228), Vector2(W, 40), 26, Color(0.80, 0.90, 1.0, 0.98), true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.02, 0.02, 0.08, 0.85), 6)

	# accent divider
	_title_line = Panel.new()
	_title_line.position = Vector2(540, 282)
	_title_line.size = Vector2(200, 3)
	var line_sb := StyleBoxFlat.new()
	line_sb.bg_color = Color(0.15, 0.9, 1.0, 0.95)
	line_sb.shadow_color = Color(0.1, 0.8, 1.0, 0.8)
	line_sb.shadow_size = 8
	line_sb.set_corner_radius_all(2)
	_title_line.add_theme_stylebox_override("panel", line_sb)
	_title_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_root.add_child(_title_line)

	# current hero card (top left)
	_title_hero_panel = _panel(title_root, Rect2(20, 26, 300, 92), _style(Color(0.03, 0.04, 0.10, 0.82), Color(0.08, 0.86, 1.0, 0.75), 1, 16, Color(0.05, 0.80, 1.0, 0.30), 12), "HeroCard")
	_title_hero_portrait = TextureRect.new()
	_title_hero_portrait.position = Vector2(12, 14)
	_title_hero_portrait.size = Vector2(64, 64)
	_title_hero_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title_hero_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title_hero_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# title hero card portrait keeps its rect even though the texture arrives later
	_title_hero_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title_hero_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title_hero_portrait.custom_minimum_size = Vector2(64, 64)
	_title_hero_panel.add_child(_title_hero_portrait)
	_label(_title_hero_panel, "当前角色  CURRENT HERO", Vector2(86, 8), Vector2(210, 18), 12, Color(0.74, 0.82, 0.95, 0.88), false)
	_title_hero_name = _label(_title_hero_panel, "诺瓦 NOVA", Vector2(86, 25), Vector2(210, 32), 22, Color(0.10, 0.85, 1.0), true, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
	_title_hero_sub = _label(_title_hero_panel, "霓虹新星 · 均衡全能", Vector2(86, 59), Vector2(210, 22), 14, COL_DIM, false)

	# best record card (top right)
	var best_panel := _panel(title_root, Rect2(972, 26, 288, 92), _style(Color(0.03, 0.04, 0.10, 0.80), Color(0.62, 0.35, 1.0, 0.65), 1, 16, Color(0.55, 0.25, 1.0, 0.30), 12), "BestCard")
	_label(best_panel, "最佳纪录  BEST RECORD", Vector2(16, 10), Vector2(258, 20), 14, Color(0.82, 0.68, 1.0), true)
	_lbl_best_title_score = _label(best_panel, "SCORE 0  ·  —", Vector2(16, 31), Vector2(258, 32), 24, COL_TEXT, true)
	_lbl_best_title_time = _label(best_panel, "TIME --:--.--  ·  TOKEN 0", Vector2(16, 63), Vector2(258, 20), 14, COL_DIM, false)

	# start prompt (pulsing pill)
	_start_panel = _panel(title_root, Rect2(408, 436, 464, 68), _style(Color(0.035, 0.075, 0.14, 0.88), Color(0.08, 0.86, 1.0, 0.95), 2, 34, Color(0.05, 0.80, 1.0, 0.55), 18), "StartPrompt")
	_label(_start_panel, "按 Enter / 空格 / 点击 开始", Vector2(0, 0), Vector2(464, 68), 25, Color(0.94, 0.99, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.02, 0.12, 0.22, 0.9), 4)

	_roster_button = _button(title_root, "选择角色  (C)", Rect2(525, 516, 230, 42), false, 19)
	_roster_button.pressed.connect(func() -> void: roster_requested.emit())

	_title_mode_btn = _button(title_root, "模式：经典竞速  (M)", Rect2(20, 126, 240, 36), false, 16)
	_title_mode_btn.pressed.connect(func() -> void: mode_screen_requested.emit())
	_lbl_title_ghost = _label(title_root, "幽灵回放：开  (G)", Vector2(22, 166), Vector2(240, 20), 13, Color(0.66, 0.80, 0.96, 0.88), false)
	var audio_btn := _button(title_root, "音频设置  (A)", Rect2(20, 190, 240, 34), false, 15)
	audio_btn.pressed.connect(func() -> void: audio_panel_requested.emit())
	# M1: AI rival difficulty row on the title screen (3 tiers, default 标准; R cycles)
	_label(title_root, "AI 对手难度 (R)：休闲 0.92 / 标准 1.00 / 专家 1.08", Vector2(22, 230), Vector2(250, 18), 11, Color(0.66, 0.80, 0.96, 0.90), false, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
	for di in 3:
		var db := Button.new()
		db.name = "DiffBtn_%d" % di
		db.text = "%s %.2f" % [Cfg.rival_difficulty_cn(di), float(Cfg.RIVAL_DIFFICULTIES[di])]
		db.position = Vector2(20 + di * 80, 250)
		db.size = Vector2(76, 26)
		db.focus_mode = Control.FOCUS_NONE
		db.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		db.clip_text = true
		db.add_theme_font_override("font", font_bold)
		db.add_theme_font_size_override("font_size", 11)
		db.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		db.pressed.connect(func() -> void: rival_difficulty_set.emit(di))
		title_root.add_child(db)
		_title_diff_btns.append(db)

	_label(title_root, "ENTER / SPACE 开始   ·   C 角色   ·   M 模式   ·   G 幽灵", Vector2(0, 564), Vector2(W, 20), 14, Color(0.62, 0.76, 0.95, 0.75), false, HORIZONTAL_ALIGNMENT_CENTER)

	# controls strip
	var ctrl_panel := _panel(title_root, Rect2(270, 598, 740, 58), _style(Color(0.025, 0.04, 0.085, 0.78), Color(0.35, 0.45, 0.75, 0.45), 1, 16, Color(0, 0, 0, 0.35), 8), "Controls")
	_label(ctrl_panel, "A / D 或 ← →  变道      W / ↑ / 空格  跳跃      S / ↓  滑铲      Esc  暂停", Vector2(0, 0), Vector2(740, 58), 19, Color(0.86, 0.92, 1.0), false, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)
	_label(title_root, "躲避霓虹障碍，收集 Token，冲击 S 评级", Vector2(0, 676), Vector2(W, 22), 15, Color(0.70, 0.80, 0.96, 0.80), false, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- select

func _build_select() -> void:
	select_root = Control.new()
	select_root.name = "Select"
	select_root.position = Vector2.ZERO
	select_root.size = Vector2(W, H)
	select_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(select_root)

	_label(select_root, "选择角色", Vector2(28, 8), Vector2(240, 46), 36, COL_TEXT, true, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, Color(0.05, 0.25, 0.6, 0.9), 6)
	_label(select_root, "SELECT YOUR RUNNER  ·  6 名跑者", Vector2(32, 52), Vector2(400, 22), 15, Color(0.78, 0.62, 1.0, 0.95), false)
	_sel_hint = _label(select_root, "← / → 或 A / D 切换  ·  点击卡片选择  ·  Enter 确认  ·  Esc 返回", Vector2(420, 14), Vector2(500, 30), 16, Color(0.82, 0.90, 1.0, 0.95), false, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.02, 0.03, 0.08, 0.9), 4)

	_sel_back_btn = _button(select_root, "返回  Esc", Rect2(930, 14, 150, 44), false, 18)
	_sel_back_btn.pressed.connect(func() -> void: roster_cancelled.emit())
	_sel_confirm_btn = _button(select_root, "确认出战  Enter", Rect2(1092, 14, 170, 44), true, 18)
	_sel_confirm_btn.pressed.connect(func() -> void: hero_confirmed.emit(get_selected_hero_id()))

	# ---- selected hero detail panel (left)
	var detail := _panel(select_root, Rect2(24, 92, 590, 384), _style(COL_PANEL_SOLID, Color(0.35, 0.48, 0.85, 0.55), 2, 22, Color(0, 0, 0, 0.5), 16), "HeroDetail")
	_sel_big_back = _panel(detail, Rect2(20, 20, 196, 196), _style(Color(0.06, 0.08, 0.15, 0.96), Color(0.10, 0.85, 1.0, 0.85), 3, 18, Color(0.05, 0.75, 1.0, 0.45), 16), "PortraitFrame")
	_sel_big_portrait = TextureRect.new()
	_sel_big_portrait.position = Vector2(26, 26)
	_sel_big_portrait.size = Vector2(184, 184)
	_sel_big_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sel_big_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sel_big_portrait.custom_minimum_size = Vector2(184, 184)
	_sel_big_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(_sel_big_portrait)

	_sel_cn = _label(detail, "诺瓦", Vector2(236, 12), Vector2(330, 52), 42, COL_TEXT, true, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, Color(0.03, 0.05, 0.12, 0.9), 6)
	_sel_en_title = _label(detail, "NOVA · 霓虹新星", Vector2(238, 68), Vector2(336, 28), 20, Color(0.10, 0.85, 1.0), true)
	_sel_tagline = _label(detail, "霓虹新星 · 均衡全能", Vector2(238, 98), Vector2(336, 26), 17, COL_DIM, false)
	_sel_trait = _label(detail, "万能均衡：速度、弹跳、Token 与稳健全面在线，新手上手首选。", Vector2(236, 128), Vector2(338, 88), 15, Color(0.86, 0.92, 1.0, 0.95), false)
	_sel_trait.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	for i in Cfg.STAT_KEYS.size():
		var ry: float = 224.0 + float(i) * 36.0
		var row: Dictionary = {"label": null, "segs": [], "grade": null}
		row["label"] = _label(detail, str(Cfg.STAT_LABELS[i]), Vector2(24, ry), Vector2(74, 32), 17, COL_TEXT, true, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
		for s in 5:
			var seg := Panel.new()
			seg.position = Vector2(110.0 + float(s) * 70.0, ry + 10.0)
			seg.size = Vector2(60, 14)
			seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			seg.add_theme_stylebox_override("panel", _seg_style(false, accent))
			detail.add_child(seg)
			row["segs"].append(seg)
		row["grade"] = _label(detail, "A", Vector2(480, ry), Vector2(80, 32), 24, accent, true, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_CENTER)
		_sel_stat_rows.append(row)

	# ---- live 3D preview tag (right side stays transparent to show the runner)
	_label(select_root, "实时预览  LIVE 3D PREVIEW", Vector2(656, 98), Vector2(580, 26), 16, Color(0.90, 0.96, 1.0, 0.95), true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.03, 0.05, 0.12, 0.9), 6)

	# ---- 6 compact hero cards along the bottom
	var card_w: float = 190.0
	var card_h: float = 150.0
	var gap: float = 14.0
	var x0: float = 35.0
	var cy: float = 488.0
	for i in Cfg.HERO_IDS.size():
		var id: String = str(Cfg.HERO_IDS[i])
		var hd: Dictionary = Cfg.get_hero(id)
		var acc: Color = hd["color"]
		var cx: float = x0 + float(i) * (card_w + gap)
		var card := Panel.new()
		card.name = "Card_" + id
		card.position = Vector2(cx, cy)
		card.size = Vector2(card_w, card_h)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.add_theme_stylebox_override("panel", _style(COL_PANEL, Color(0.35, 0.45, 0.80, 0.45), 1, 16, Color(0, 0, 0, 0.4), 8))
		card.gui_input.connect(_on_card_input.bind(id))
		select_root.add_child(card)
		var tr := TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.position = Vector2((card_w - 92.0) * 0.5, 8.0)
		tr.size = Vector2(92, 92)
		tr.custom_minimum_size = Vector2(92, 92)
		tr.texture = _portrait(id)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(tr)
		_label(card, str(hd["en"]), Vector2(0, 100), Vector2(card_w, 20), 15, acc, true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0, 0, 0, 0.55), 4)
		_label(card, "%s · %s" % [str(hd["cn"]), str(hd["title"])], Vector2(0, 120), Vector2(card_w, 22), 14, COL_TEXT, false, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)
		_sel_cards.append({"panel": card, "portrait": tr, "id": id, "accent": acc})

	_label(select_root, "6 名跑者已就位 · 选中的角色会保存到本地存档，下次启动自动沿用", Vector2(0, 660), Vector2(W, 24), 14, Color(0.80, 0.88, 0.98, 0.92), false, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.02, 0.03, 0.08, 0.92), 6)


func _on_card_input(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			hero_preview_requested.emit(id)


func get_selected_hero_id() -> String:
	return Cfg.hero_id_at(_sel_index)


# ---------------------------------------------------------------- mode select

func _build_mode() -> void:
	mode_root = Control.new()
	mode_root.name = "ModeSelect"
	mode_root.position = Vector2.ZERO
	mode_root.size = Vector2(W, H)
	mode_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mode_root)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.05, 0.62)
	dim.position = Vector2.ZERO
	dim.size = Vector2(W, H)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mode_root.add_child(dim)

	_label(mode_root, "选择模式", Vector2(28, 40), Vector2(260, 48), 38, COL_TEXT, true, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, Color(0.05, 0.25, 0.6, 0.9), 6)
	_label(mode_root, "SELECT MODE  ·  三种玩法", Vector2(32, 88), Vector2(420, 22), 15, Color(0.78, 0.62, 1.0, 0.95), false)
	_mode_hint = _label(mode_root, "← / → 或 A / D 切换  ·  点击卡片选择  ·  Enter 确认  ·  Esc 返回", Vector2(440, 46), Vector2(500, 30), 16, Color(0.82, 0.90, 1.0, 0.95), false, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.02, 0.03, 0.08, 0.9), 4)
	_mode_back_btn = _button(mode_root, "返回  Esc", Rect2(930, 44, 150, 44), false, 18)
	_mode_back_btn.pressed.connect(func() -> void: mode_cancelled.emit())
	_mode_confirm_btn = _button(mode_root, "确认模式  Enter", Rect2(1092, 44, 170, 44), true, 18)
	_mode_confirm_btn.pressed.connect(func() -> void: mode_confirmed.emit(get_selected_mode_id()))

	var cw: float = 380.0
	var ch: float = 400.0
	var gap: float = 30.0
	var x0: float = 40.0
	var cy: float = 140.0
	for i in Cfg.MODE_IDS.size():
		var id: String = str(Cfg.MODE_IDS[i])
		var md: Dictionary = Cfg.get_mode(id)
		var acc: Color = md["color"]
		var cx: float = x0 + float(i) * (cw + gap)
		var card := Panel.new()
		card.name = "ModeCard_" + id
		card.position = Vector2(cx, cy)
		card.size = Vector2(cw, ch)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.add_theme_stylebox_override("panel", _style(COL_PANEL_SOLID, Color(0.35, 0.45, 0.80, 0.45), 2, 22, Color(0, 0, 0, 0.5), 10))
		card.gui_input.connect(_on_mode_card_input.bind(id))
		mode_root.add_child(card)
		_label(card, str(md["en"]), Vector2(0, 26), Vector2(cw, 36), 28, acc, true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0, 0, 0, 0.6), 6)
		_label(card, str(md["cn"]), Vector2(0, 70), Vector2(cw, 56), 42, COL_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.03, 0.05, 0.12, 0.9), 6)
		_label(card, str(md["tagline"]), Vector2(0, 132), Vector2(cw, 28), 18, acc, true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)
		var sep := Panel.new()
		sep.position = Vector2(36, 172)
		sep.size = Vector2(cw - 72, 2)
		var ssb := StyleBoxFlat.new()
		ssb.bg_color = Color(acc.r, acc.g, acc.b, 0.55)
		ssb.set_corner_radius_all(1)
		sep.add_theme_stylebox_override("panel", ssb)
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(sep)
		var dsc := Label.new()
		dsc.position = Vector2(30, 188)
		dsc.size = Vector2(cw - 60, 92)
		dsc.custom_minimum_size = Vector2(cw - 60, 92)
		dsc.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		dsc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		dsc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		dsc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dsc.add_theme_font_override("font", font_regular)
		dsc.add_theme_font_size_override("font_size", 16)
		dsc.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0, 0.95))
		dsc.text = str(md["desc"])
		card.add_child(dsc)
		var ry: float = 294.0
		for rk in ["rule1", "rule2", "rule3"]:
			_label(card, "◆  " + str(md[rk]), Vector2(30, ry), Vector2(cw - 60, 26), 15, Color(0.76, 0.86, 0.99, 0.95), false, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
			ry += 30.0
		var badge := _label(card, "当前模式", Vector2(cw - 116, 14), Vector2(104, 24), 13, acc, true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.02, 0.03, 0.08, 0.9), 4)
		badge.name = "CurrentBadge"
		badge.visible = false
		_mode_cards.append({"panel": card, "id": id, "accent": acc, "badge": badge})

	_label(mode_root, "经典竞速保持第 0/1 轮手感与计分 · 计时挑战 / 无尽冲刺 启用连击与 PERFECT 加分", Vector2(0, 566), Vector2(W, 24), 15, Color(0.78, 0.88, 0.98, 0.9), false, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.02, 0.03, 0.08, 0.92), 5)
	_label(mode_root, "模式会保存到本地存档 · 幽灵回放按模式分别记录", Vector2(0, 604), Vector2(W, 22), 14, Color(0.68, 0.78, 0.94, 0.78), false, HORIZONTAL_ALIGNMENT_CENTER)


func _on_mode_card_input(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			mode_preview_requested.emit(id)


func get_selected_mode_id() -> String:
	return Cfg.mode_id_at(_mode_index)


func set_select_mode(index: int) -> void:
	_mode_index = Cfg.mode_index(Cfg.mode_id_at(index))
	var cur_id: String = Cfg.mode_id_at(_mode_index)
	for c in _mode_cards:
		var md: Dictionary = Cfg.get_mode(str(c["id"]))
		var acc: Color = c["accent"]
		var p: Panel = c["panel"]
		var on: bool = str(c["id"]) == cur_id
		if on:
			p.add_theme_stylebox_override("panel", _style(Color(0.045 + acc.r * 0.10, 0.055 + acc.g * 0.10, 0.10 + acc.b * 0.10, 0.97), Color(acc.r, acc.g, acc.b, 0.98), 3, 22, Color(acc.r, acc.g, acc.b, 0.55), 24))
		else:
			p.add_theme_stylebox_override("panel", _style(Color(0.03, 0.04, 0.09, 0.86), Color(0.35, 0.45, 0.80, 0.40), 2, 22, Color(0, 0, 0, 0.45), 10))
		var badge: Label = c["badge"]
		badge.visible = str(c["id"]) == _mode_id


func apply_mode(mode: Dictionary) -> void:
	if mode.is_empty():
		return
	_mode_id = str(mode.get("id", Cfg.MODE_DEFAULT))
	if not _mode_cards.is_empty():
		set_select_mode(Cfg.mode_index(_mode_id))
	if _title_mode_btn != null:
		_title_mode_btn.text = "模式：%s  (M)" % str(mode.get("cn", ""))


func set_title_mode(_mode: Dictionary) -> void:
	pass


func set_title_ghost(on: bool) -> void:
	_ghost_on = on
	if _lbl_title_ghost != null:
		_lbl_title_ghost.text = "幽灵回放：%s  (G)" % ("开" if on else "关")


func set_ghost_state(on: bool) -> void:
	_ghost_on = on
	if _btn_pause_ghost != null:
		_btn_pause_ghost.text = "幽灵回放：%s  (G)" % ("开" if on else "关")
	set_title_ghost(on)


func set_pause_mode(mode: Dictionary, ghost_on: bool) -> void:
	var endless_m: bool = bool(mode.get("endless", false))
	if _btn_pause_end != null:
		_btn_pause_end.visible = endless_m
	if _lbl_pause_mode != null:
		var md: Dictionary = Cfg.get_mode(str(mode.get("id", Cfg.MODE_DEFAULT)))
		_lbl_pause_mode.text = "模式  %s · %s" % [str(md["cn"]), str(md["tagline"])]
		var mc: Color = md["color"]
		_lbl_pause_mode.add_theme_color_override("font_color", mc.lerp(Color(1, 1, 1), 0.25))
	set_ghost_state(ghost_on)


func _apply_mode_visual() -> void:
	pass


func apply_hero(hero: Dictionary) -> void:
	# Called whenever the active hero changes (title, select preview, confirm).
	if hero.is_empty():
		return
	_hero_id = str(hero.get("id", Cfg.HERO_DEFAULT))
	var acc: Color = hero.get("accent", Color(0.05, 0.85, 1.0))
	var hcol: Color = hero.get("color", acc)
	_hero_accent = acc
	accent = acc
	_accent_applied = Color(-1, -1, -1)
	update_accent(acc)

	if _title_hero_panel != null:
		_title_hero_panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.04, 0.10, 0.82), Color(hcol.r, hcol.g, hcol.b, 0.88), 1, 16, Color(hcol.r, hcol.g, hcol.b, 0.32), 12))
		_title_hero_portrait.texture = _portrait(_hero_id)
		_title_hero_name.text = "%s %s" % [str(hero.get("cn", "")), str(hero.get("en", ""))]
		_title_hero_name.add_theme_color_override("font_color", hcol.lerp(Color(1.0, 1.0, 1.0), 0.30))
		_title_hero_sub.text = str(hero.get("tagline", ""))
	if _title_line != null:
		var lsb := StyleBoxFlat.new()
		lsb.bg_color = Color(hcol.r, hcol.g, hcol.b, 0.95)
		lsb.shadow_color = Color(hcol.r, hcol.g, hcol.b, 0.85)
		lsb.shadow_size = 8
		lsb.set_corner_radius_all(2)
		_title_line.add_theme_stylebox_override("panel", lsb)
	if _pause_panel != null:
		_pause_panel.add_theme_stylebox_override("panel", _style(COL_PANEL_SOLID, Color(hcol.r, hcol.g, hcol.b, 0.85), 2, 24, Color(hcol.r, hcol.g, hcol.b, 0.38), 26))
	if _lbl_pause_hero != null:
		_lbl_pause_hero.text = "当前角色  %s %s · %s" % [str(hero.get("cn", "")), str(hero.get("en", "")), str(hero.get("title", ""))]
		_lbl_pause_hero.add_theme_color_override("font_color", hcol.lerp(Color(1.0, 1.0, 1.0), 0.35))
	# Refresh select UI if the select screen already exists.
	if not _sel_cards.is_empty():
		set_select_hero(Cfg.hero_index(_hero_id))


func set_select_hero(index: int) -> void:
	_sel_index = Cfg.hero_index(Cfg.hero_id_at(index))
	var cur_id: String = Cfg.hero_id_at(_sel_index)
	var hd: Dictionary = Cfg.get_hero(cur_id)
	var acc: Color = hd["color"]
	for c in _sel_cards:
		var on: bool = str(c["id"]) == cur_id
		var cacc: Color = c["accent"]
		var p: Panel = c["panel"]
		if on:
			p.add_theme_stylebox_override("panel", _style(Color(0.045 + cacc.r * 0.10, 0.05 + cacc.g * 0.10, 0.09 + cacc.b * 0.10, 0.96), Color(cacc.r, cacc.g, cacc.b, 0.98), 3, 16, Color(cacc.r, cacc.g, cacc.b, 0.55), 20))
		else:
			p.add_theme_stylebox_override("panel", _style(COL_PANEL, Color(0.35, 0.45, 0.80, 0.45), 1, 16, Color(0, 0, 0, 0.4), 8))
		(c["portrait"] as TextureRect).modulate = Color(1, 1, 1, 1.0 if on else 0.60)

	if _sel_big_back != null:
		_sel_big_back.add_theme_stylebox_override("panel", _style(Color(0.06, 0.08, 0.15, 0.96), Color(acc.r, acc.g, acc.b, 0.95), 3, 18, Color(acc.r, acc.g, acc.b, 0.50), 18))
		_sel_big_portrait.texture = _portrait(cur_id)
		_sel_cn.text = str(hd["cn"])
		_sel_cn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0).lerp(acc, 0.35))
		_sel_en_title.text = "%s · %s" % [str(hd["en"]), str(hd["title"])]
		_sel_en_title.add_theme_color_override("font_color", acc)
		_sel_tagline.text = str(hd["tagline"])
		_sel_trait.text = str(hd["trait"])
		var grades: Dictionary = hd["grades"]
		var bars: Dictionary = hd["bars"]
		for i in Cfg.STAT_KEYS.size():
			var k: String = str(Cfg.STAT_KEYS[i])
			var row: Dictionary = _sel_stat_rows[i]
			(row["label"] as Label).add_theme_color_override("font_color", COL_TEXT)
			var n: int = int(bars.get(k, 0))
			for s in 5:
				var seg: Panel = row["segs"][s]
				seg.add_theme_stylebox_override("panel", _seg_style(s < n, acc))
			var gl: Label = row["grade"]
			gl.text = str(grades.get(k, "-"))
			gl.add_theme_color_override("font_color", acc)
		_sel_hint.add_theme_color_override("font_color", Color(0.74, 0.84, 0.97, 0.92))


# ---------------------------------------------------------------- hud

func _build_hud() -> void:
	hud_root = Control.new()
	hud_root.name = "HUD"
	hud_root.position = Vector2.ZERO
	hud_root.size = Vector2(W, H)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud_root)

	# score card
	var score_panel := _panel(hud_root, Rect2(22, 16, 262, 100), _style(COL_PANEL, Color(0.35, 0.48, 0.85, 0.55), 1, 16, Color(0, 0, 0, 0.45), 10), "ScoreCard")
	_lbl_small_score = _label(score_panel, "SCORE", Vector2(18, 8), Vector2(220, 18), 13, accent, true)
	_lbl_score = _label(score_panel, "000000", Vector2(18, 23), Vector2(232, 44), 38, COL_TEXT, true)
	_lbl_tokens = _label(score_panel, "TOKEN  ◆ 0", Vector2(18, 68), Vector2(122, 24), 17, COL_GOLD, true)
	_lbl_hits = _label(score_panel, "受击 0", Vector2(140, 68), Vector2(112, 24), 16, COL_PINK, true, HORIZONTAL_ALIGNMENT_RIGHT)

	# time card
	var time_panel := _panel(hud_root, Rect2(996, 16, 262, 100), _style(COL_PANEL, Color(0.35, 0.48, 0.85, 0.55), 1, 16, Color(0, 0, 0, 0.45), 10), "TimeCard")
	_label(time_panel, "TIME", Vector2(18, 8), Vector2(220, 18), 13, Color(0.72, 0.82, 1.0), true)
	_lbl_time = _label(time_panel, "00:00.00", Vector2(18, 23), Vector2(232, 44), 33, COL_TEXT, true)
	_lbl_best = _label(time_panel, "BEST --:--.--", Vector2(18, 68), Vector2(232, 24), 14, COL_DIM, false)

	# progress card
	var prog_panel := _panel(hud_root, Rect2(304, 16, 672, 74), _style(COL_PANEL, Color(0.35, 0.48, 0.85, 0.55), 1, 16, Color(0, 0, 0, 0.45), 10), "ProgressCard")
	_lbl_sector = _label(prog_panel, "SECTOR 1/3 · 青蓝霓虹", Vector2(20, 8), Vector2(420, 24), 16, accent, true)
	_lbl_dist = _label(prog_panel, "0 / 600 m", Vector2(440, 8), Vector2(212, 24), 16, COL_TEXT, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_progress = ProgressBar.new()
	_progress.position = Vector2(20, 40)
	_progress.size = Vector2(632, 18)
	_progress.min_value = 0.0
	_progress.max_value = Cfg.TRACK_LENGTH
	_progress.value = 0.0
	_progress.show_percentage = false
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pbg := StyleBoxFlat.new()
	pbg.bg_color = Color(0.08, 0.10, 0.18, 0.95)
	pbg.set_corner_radius_all(9)
	pbg.border_color = Color(0.30, 0.40, 0.70, 0.40)
	pbg.set_border_width_all(1)
	_progress_fill = StyleBoxFlat.new()
	_progress_fill.bg_color = accent
	_progress_fill.set_corner_radius_all(9)
	_progress_fill.shadow_color = Color(accent.r, accent.g, accent.b, 0.65)
	_progress_fill.shadow_size = 6
	_progress.add_theme_stylebox_override("background", pbg)
	_progress.add_theme_stylebox_override("fill", _progress_fill)
	prog_panel.add_child(_progress)
	# sector ticks at 200m / 400m
	for tick_d in [200.0, 400.0]:
		var tick := ColorRect.new()
		tick.color = Color(1, 1, 1, 0.35)
		tick.position = Vector2(20 + 632 * float(tick_d) / Cfg.TRACK_LENGTH - 1.0, 40)
		tick.size = Vector2(2, 18)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		prog_panel.add_child(tick)

	# M1: rank pill (shown when AI rivals are on track)
	_rank_pill = _panel(hud_root, Rect2(304, 94, 180, 30), _style(Color(0.03, 0.045, 0.10, 0.90), Color(1.0, 0.62, 0.25, 0.85), 1, 15, Color(1.0, 0.55, 0.2, 0.30), 8), "RankPill")
	_lbl_rank = _label(_rank_pill, "名次 1/3", Vector2(0, 0), Vector2(180, 30), 16, Color(1.0, 0.84, 0.40), true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)
	_rank_pill.visible = false

	# toast
	_lbl_toast = _label(hud_root, "", Vector2(0, 102), Vector2(W, 44), 27, Color(0.96, 0.99, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.03, 0.02, 0.10, 0.95), 10, Color(0, 0, 0, 0.6), 8)
	_lbl_toast.visible = false

	# round 4: BUFF widgets (icon pill + countdown bar) stacked under the score card
	var buff_specs := [
		["magnet", "磁铁", "磁", Cfg.ITEM_COLORS["magnet"]],
		["shield", "护盾", "盾", Cfg.ITEM_COLORS["shield"]],
		["boost", "冲刺", "冲", Cfg.ITEM_COLORS["boost"]],
		["double_jump", "二段跳", "跳", Cfg.ITEM_COLORS["double_jump"]],
	]
	for bi in buff_specs.size():
		var bkey: String = str(buff_specs[bi][0])
		var bcn: String = str(buff_specs[bi][1])
		var bglyph: String = str(buff_specs[bi][2])
		var bcol: Color = buff_specs[bi][3]
		var bp := _panel(hud_root, Rect2(22, 124 + bi * 44, 176, 38), _style(Color(0.03, 0.045, 0.10, 0.90), Color(bcol.r, bcol.g, bcol.b, 0.85), 1, 12, Color(bcol.r, bcol.g, bcol.b, 0.28), 8), "Buff_" + bkey)
		_label(bp, bglyph, Vector2(7, 3), Vector2(24, 27), 18, bcol, true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.02, 0.03, 0.08, 0.9), 4)
		_label(bp, bcn, Vector2(32, 3), Vector2(58, 27), 14, Color(0.94, 0.98, 1.0), true, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
		var bval := _label(bp, "", Vector2(88, 3), Vector2(80, 27), 13, bcol.lerp(Color(1, 1, 1), 0.35), true, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_CENTER)
		var bbar := ProgressBar.new()
		bbar.position = Vector2(8, 25)
		bbar.size = Vector2(160, 7)
		bbar.min_value = 0.0
		bbar.max_value = 1.0
		bbar.value = 0.0
		bbar.show_percentage = false
		bbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bbg := StyleBoxFlat.new()
		bbg.bg_color = Color(0.11, 0.13, 0.22, 0.95)
		bbg.set_corner_radius_all(4)
		var bfill := StyleBoxFlat.new()
		bfill.bg_color = bcol
		bfill.set_corner_radius_all(4)
		bbar.add_theme_stylebox_override("background", bbg)
		bbar.add_theme_stylebox_override("fill", bfill)
		bp.add_child(bbar)
		bp.visible = false
		_buff_widgets[bkey] = {"panel": bp, "bar": bbar, "val": bval, "fill": bfill, "color": bcol}

	# combo panel (right, under the time card)
	_combo_panel = _panel(hud_root, Rect2(996, 124, 262, 58), _style(Color(0.03, 0.045, 0.10, 0.88), Color(1.0, 0.72, 0.25, 0.75), 1, 14, Color(0, 0, 0, 0.4), 8), "ComboPanel")
	_lbl_combo = _label(_combo_panel, "COMBO x0", Vector2(14, 5), Vector2(234, 26), 19, Color(1.0, 0.84, 0.40), true)
	_combo_bar = ProgressBar.new()
	_combo_bar.position = Vector2(14, 35)
	_combo_bar.size = Vector2(234, 10)
	_combo_bar.min_value = 0.0
	_combo_bar.max_value = Cfg.COMBO_WINDOW
	_combo_bar.value = 0.0
	_combo_bar.show_percentage = false
	_combo_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cbg := StyleBoxFlat.new()
	cbg.bg_color = Color(0.10, 0.12, 0.20, 0.95)
	cbg.set_corner_radius_all(5)
	_combo_fill = StyleBoxFlat.new()
	_combo_fill.bg_color = Color(1.0, 0.78, 0.30)
	_combo_fill.set_corner_radius_all(5)
	_combo_bar.add_theme_stylebox_override("background", cbg)
	_combo_bar.add_theme_stylebox_override("fill", _combo_fill)
	_combo_panel.add_child(_combo_bar)
	_combo_panel.visible = false

	# PERFECT popup
	_lbl_perfect = _label(hud_root, "", Vector2(0, 196), Vector2(W, 64), 46, Color(1.0, 0.86, 0.32), true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.25, 0.08, 0.0, 0.95), 10, Color(0, 0, 0, 0.65), 12)
	_lbl_perfect.visible = false

	# finish banner
	_lbl_finish = _label(hud_root, "FINISH!", Vector2(0, 146), Vector2(W, 120), 96, Color(1.0, 0.90, 0.55), true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(1.0, 0.30, 0.72, 0.95), 14, Color(0, 0, 0, 0.7), 16)
	_lbl_finish.visible = false

	# bottom hint pill
	var hint_panel := _panel(hud_root, Rect2(356, 670, 568, 34), _style(Color(0.02, 0.03, 0.07, 0.66), Color(0.30, 0.40, 0.65, 0.40), 1, 17, Color(0, 0, 0, 0.3), 6), "HintPill")
	_lbl_hint = _label(hint_panel, "A/D 变道   W/空格 跳跃   S 滑铲   Esc 暂停", Vector2(0, 0), Vector2(568, 34), 15, Color(0.82, 0.88, 0.98, 0.92), false, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)

	# red damage vignette
	_flash = TextureRect.new()
	_flash.texture = _vignette_tex(Color(1.0, 0.05, 0.12, 0.0), Color(1.0, 0.04, 0.10, 0.10), Color(1.0, 0.02, 0.08, 0.92))
	_flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flash.stretch_mode = TextureRect.STRETCH_SCALE
	_flash.position = Vector2.ZERO
	_flash.size = Vector2(W, H)
	_flash.modulate = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(_flash)

	# blue shield-break vignette
	_flash_shield = TextureRect.new()
	_flash_shield.texture = _vignette_tex(Color(0.20, 0.60, 1.0, 0.0), Color(0.20, 0.60, 1.0, 0.08), Color(0.25, 0.70, 1.0, 0.85))
	_flash_shield.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flash_shield.stretch_mode = TextureRect.STRETCH_SCALE
	_flash_shield.position = Vector2.ZERO
	_flash_shield.size = Vector2(W, H)
	_flash_shield.modulate = Color(1, 1, 1, 0)
	_flash_shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(_flash_shield)


# ---------------------------------------------------------------- pause

func _build_pause() -> void:
	pause_root = Control.new()
	pause_root.name = "Pause"
	pause_root.position = Vector2.ZERO
	pause_root.size = Vector2(W, H)
	pause_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pause_root)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.012, 0.045, 0.72)
	dim.position = Vector2.ZERO
	dim.size = Vector2(W, H)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_root.add_child(dim)

	_pause_panel = _panel(pause_root, Rect2(390, 128, 500, 472), _style(COL_PANEL_SOLID, Color(0.10, 0.86, 1.0, 0.85), 2, 24, Color(0.05, 0.75, 1.0, 0.38), 26), "PausePanel")
	_label(_pause_panel, "PAUSED", Vector2(0, 18), Vector2(500, 52), 42, COL_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.08, 0.5, 0.9, 0.6), 8, Color(0.05, 0.75, 1.0, 0.45), 12)
	_label(_pause_panel, "已暂停 · 调整节奏再出发", Vector2(0, 72), Vector2(500, 24), 18, Color(0.42, 0.90, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_pause_stats = _label(_pause_panel, "DIST 0m  ·  SCORE 0  ·  TOKEN 0  ·  受击 0", Vector2(0, 100), Vector2(500, 22), 16, COL_DIM, false, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_pause_hero = _label(_pause_panel, "当前角色  诺瓦 NOVA · 霓虹新星", Vector2(0, 122), Vector2(500, 20), 14, Color(0.42, 0.90, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_pause_mode = _label(_pause_panel, "模式  经典竞速 · 标准 600m · 冲线争 S 评级", Vector2(0, 143), Vector2(500, 20), 14, Color(0.42, 0.90, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER)

	var b1 := _button(_pause_panel, "继续游戏  (Enter / Esc)", Rect2(80, 172, 340, 46), true, 19)
	b1.pressed.connect(func() -> void: resume_requested.emit())
	var b2 := _button(_pause_panel, "重新开始  (R)", Rect2(80, 226, 340, 46), false, 19)
	b2.pressed.connect(func() -> void: restart_requested.emit())
	var b3 := _button(_pause_panel, "退出游戏  (Q)", Rect2(80, 280, 340, 46), false, 19)
	b3.pressed.connect(func() -> void: quit_requested.emit())
	_btn_pause_end = _button(_pause_panel, "结束本局  (E)", Rect2(80, 334, 340, 40), false, 17)
	_btn_pause_end.visible = false
	_btn_pause_end.pressed.connect(func() -> void: end_race_requested.emit())
	_btn_pause_ghost = _button(_pause_panel, "幽灵回放：开  (G)", Rect2(80, 382, 165, 36), false, 15)
	_btn_pause_ghost.pressed.connect(func() -> void: ghost_toggle_requested.emit())
	var pause_audio := _button(_pause_panel, "音频设置  (A)", Rect2(255, 382, 165, 36), false, 15)
	pause_audio.pressed.connect(func() -> void: audio_panel_requested.emit())
	_label(_pause_panel, "重新开始会清空本局计时与 Token", Vector2(0, 428), Vector2(500, 22), 14, Color(0.60, 0.68, 0.85, 0.75), false, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- result

func _build_result() -> void:
	result_root = Control.new()
	result_root.name = "Result"
	result_root.position = Vector2.ZERO
	result_root.size = Vector2(W, H)
	result_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(result_root)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.012, 0.045, 0.56)
	dim.position = Vector2.ZERO
	dim.size = Vector2(W, H)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_root.add_child(dim)

	_result_panel = _panel(result_root, Rect2(300, 66, 680, 588), _style(COL_PANEL_SOLID, Color(1.0, 0.6, 0.2, 0.9), 3, 24, Color(1.0, 0.6, 0.2, 0.35), 26), "ResultPanel")
	_label(_result_panel, "RACE COMPLETE", Vector2(0, 20), Vector2(680, 50), 42, COL_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.05, 0.1, 0.2, 0.9), 6, Color(1.0, 0.5, 0.2, 0.35), 10)
	_lbl_res_sub = _label(_result_panel, "冲线成功 · 600m 霓虹赛道", Vector2(0, 72), Vector2(680, 26), 18, COL_GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)

	_badge_panel = _panel(_result_panel, Rect2(56, 122, 170, 170), _style(Color(0.06, 0.08, 0.15, 0.96), Color(1.0, 0.6, 0.2, 0.95), 4, 32, Color(1.0, 0.6, 0.2, 0.55), 22), "GradeBadge")
	_lbl_grade = _label(_badge_panel, "A", Vector2(0, 6), Vector2(170, 118), 110, COL_GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.2, 0.08, 0.0, 0.9), 8, Color(1.0, 0.6, 0.2, 0.55), 12)
	_lbl_grade_caption = _label(_badge_panel, "评级 GRADE", Vector2(0, 128), Vector2(170, 26), 15, Color(0.82, 0.88, 1.0, 0.9), true, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl_new_record = _label(_result_panel, "★ 新纪录 NEW RECORD ★", Vector2(40, 302), Vector2(202, 30), 17, COL_GOLD, true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.2, 0.1, 0.0, 0.9), 4)
	_lbl_prev_best = _label(_result_panel, "此前最佳 0", Vector2(40, 302), Vector2(202, 30), 15, COL_DIM, false, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)

	# stats column
	var x_name: float = 264.0
	var x_val: float = 448.0
	var w_val: float = 196.0
	_lbl_res_time_name = _label(_result_panel, "完赛时间", Vector2(x_name, 124), Vector2(180, 30), 19, COL_DIM, false, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
	_lbl_res_time = _label(_result_panel, "00:00.00", Vector2(x_val, 122), Vector2(w_val, 34), 26, COL_TEXT, true, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_CENTER)
	_lbl_res_tokens_name = _label(_result_panel, "Token 收集", Vector2(x_name, 170), Vector2(180, 30), 19, COL_DIM, false, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
	_lbl_res_tokens = _label(_result_panel, "0", Vector2(x_val, 168), Vector2(w_val, 34), 26, COL_GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_CENTER)
	_lbl_res_hits_name = _label(_result_panel, "受击次数", Vector2(x_name, 216), Vector2(180, 30), 19, COL_DIM, false, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
	_lbl_res_hits = _label(_result_panel, "0", Vector2(x_val, 214), Vector2(w_val, 34), 26, COL_PINK, true, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_CENTER)

	var sep := Panel.new()
	sep.position = Vector2(x_name, 260)
	sep.size = Vector2(380, 1)
	var sep_sb := StyleBoxFlat.new()
	sep_sb.bg_color = Color(0.45, 0.55, 0.85, 0.35)
	sep.add_theme_stylebox_override("panel", sep_sb)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_panel.add_child(sep)

	_label(_result_panel, "总分  SCORE", Vector2(x_name, 274), Vector2(180, 44), 21, COL_DIM, true, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
	_lbl_res_score = _label(_result_panel, "0", Vector2(x_val - 30, 270), Vector2(w_val + 30, 48), 40, COL_GOLD, true, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_CENTER, Color(0.2, 0.08, 0.0, 0.85), 4)
	_lbl_res_best_name = _label(_result_panel, "最佳成绩", Vector2(x_name, 340), Vector2(180, 30), 19, COL_DIM, false, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
	_lbl_res_best = _label(_result_panel, "0 · C", Vector2(x_val, 338), Vector2(w_val, 34), 24, Color(0.82, 0.90, 1.0), true, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_CENTER)
	_lbl_res_best2_name = _label(_result_panel, "最佳时间", Vector2(x_name, 382), Vector2(180, 30), 19, COL_DIM, false, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
	_lbl_res_best_time = _label(_result_panel, "--:--.--", Vector2(x_val, 380), Vector2(w_val, 34), 24, Color(0.82, 0.90, 1.0), true, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_CENTER)

	var b_again := _button(_result_panel, "再来一局  Enter", Rect2(80, 496, 250, 54), true)
	b_again.pressed.connect(func() -> void: restart_requested.emit())
	var b_title := _button(_result_panel, "返回标题  Esc", Rect2(350, 496, 250, 54), false)
	b_title.pressed.connect(func() -> void: title_requested.emit())

	# M1: race rank table (shown when AI rivals were on track)
	_rank_panel = Panel.new()
	_rank_panel.name = "RankTable"
	_rank_panel.position = Vector2(232, 414)
	_rank_panel.size = Vector2(416, 80)
	_rank_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rank_panel.add_theme_stylebox_override("panel", _style(Color(0.035, 0.045, 0.10, 0.92), Color(1.0, 0.62, 0.25, 0.75), 1, 10, Color(0, 0, 0, 0.35), 6))
	_rank_panel.visible = false
	_result_panel.add_child(_rank_panel)
	_rank_rows = []
	for ri in 4:
		var row_lbl := _label(_rank_panel, "", Vector2(10, 2 + ri * 19), Vector2(396, 19), 13, Color(0.86, 0.92, 1.0), true, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
		_rank_rows.append(row_lbl)


# ---------------------------------------------------------------- audio settings

func _level_btn_style(active: bool, col: Color) -> StyleBoxFlat:
	if active:
		return _style(Color(0.06 + col.r * 0.16, 0.08 + col.g * 0.16, 0.14 + col.b * 0.16, 0.98), Color(col.r, col.g, col.b, 0.98), 2, 12, Color(col.r, col.g, col.b, 0.5), 10)
	return _style(Color(0.05, 0.06, 0.12, 0.92), Color(0.32, 0.40, 0.68, 0.5), 1, 12, Color(0, 0, 0, 0.3), 4)


func _build_audio() -> void:
	audio_root = Control.new()
	audio_root.name = "AudioSettings"
	audio_root.position = Vector2.ZERO
	audio_root.size = Vector2(W, H)
	audio_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(audio_root)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.012, 0.045, 0.74)
	dim.position = Vector2.ZERO
	dim.size = Vector2(W, H)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	audio_root.add_child(dim)

	_audio_panel = _panel(audio_root, Rect2(290, 96, 700, 530), _style(COL_PANEL_SOLID, Color(0.86, 0.52, 1.0, 0.88), 2, 24, Color(0.70, 0.35, 1.0, 0.42), 28), "AudioPanel")
	_audio_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_label(_audio_panel, "音频设置  AUDIO SETTINGS", Vector2(0, 12), Vector2(700, 46), 32, COL_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER, Color(0.16, 0.05, 0.30, 0.95), 6)
	_label(_audio_panel, "四路音量：主音量 / 音乐 / 音效 / 语音 · 四档：静音 / 低 / 中 / 高 · 自动保存", Vector2(0, 58), Vector2(700, 20), 13, Color(0.78, 0.72, 0.96, 0.92), false, HORIZONTAL_ALIGNMENT_CENTER)

	var level_names := ["静音", "低", "中", "高"]
	var row_specs := [
		{"key": "master", "cn": "主音量", "en": "MASTER", "col": Color(1.0, 0.86, 0.45)},
		{"key": "music", "cn": "音乐", "en": "MUSIC", "col": Color(0.92, 0.55, 1.0)},
		{"key": "sfx", "cn": "音效", "en": "SFX", "col": Color(0.45, 0.86, 1.0)},
		{"key": "voice", "cn": "语音", "en": "VOICE", "col": Color(0.55, 1.0, 0.72)},
	]
	var row_y: float = 88.0
	for spec in row_specs:
		var y: float = row_y
		row_y += 50.0
		var key_s: String = str(spec["key"])
		var col: Color = spec["col"]
		_label(_audio_panel, "%s  %s" % [str(spec["cn"]), str(spec["en"])], Vector2(36, y), Vector2(150, 42), 20, Color(0.90, 0.96, 1.0), true, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
		var tb := _button(_audio_panel, "开", Rect2(196, y, 76, 42), false, 17)
		var btns: Array = []
		for i in 4:
			var b := _button(_audio_panel, level_names[i], Rect2(284 + i * 72, y, 64, 42), false, 15)
			match key_s:
				"master":
					b.pressed.connect(func() -> void: master_level_set.emit(i))
				"music":
					b.pressed.connect(_on_music_level_btn.bind(i))
				"sfx":
					b.pressed.connect(_on_sfx_level_btn.bind(i))
				"voice":
					b.pressed.connect(func() -> void: voice_level_set.emit(i))
			btns.append(b)
		# live level meter (0..1 from AudioServer bus peak)
		var bar := ProgressBar.new()
		bar.position = Vector2(580, y + 13)
		bar.size = Vector2(92, 16)
		bar.min_value = 0.0
		bar.max_value = 1.0
		bar.step = 0.0
		bar.value = 0.0
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pbg := StyleBoxFlat.new()
		pbg.bg_color = Color(0.08, 0.10, 0.18, 0.95)
		pbg.set_corner_radius_all(5)
		var pfill := StyleBoxFlat.new()
		pfill.bg_color = col
		pfill.set_corner_radius_all(5)
		bar.add_theme_stylebox_override("background", pbg)
		bar.add_theme_stylebox_override("fill", pfill)
		_audio_panel.add_child(bar)
		_audio_level_bars[key_s] = {"bar": bar, "fill": pfill, "col": col}
		match key_s:
			"master":
				_audio_master_toggle_btn = tb
				_audio_master_btns = btns
				tb.pressed.connect(func() -> void: audio_master_toggle.emit())
			"music":
				_audio_music_toggle_btn = tb
				_audio_music_btns = btns
				tb.pressed.connect(func() -> void: audio_music_toggle.emit())
			"sfx":
				_audio_sfx_toggle_btn = tb
				_audio_sfx_btns = btns
				tb.pressed.connect(func() -> void: audio_sfx_toggle.emit())
			"voice":
				_audio_voice_toggle_btn = tb
				_audio_voice_btns = btns
				tb.pressed.connect(func() -> void: audio_voice_toggle.emit())

	var sep := Panel.new()
	sep.position = Vector2(36, 294)
	sep.size = Vector2(628, 1)
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(0.55, 0.48, 0.85, 0.4)
	sep.add_theme_stylebox_override("panel", ssb)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_audio_panel.add_child(sep)

	# subtitles toggle + voice audition
	_label(_audio_panel, "字幕  SUBTITLES", Vector2(36, 304), Vector2(164, 38), 19, Color(0.90, 0.96, 1.0), true, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
	_audio_sub_btn = _button(_audio_panel, "开", Rect2(206, 304, 120, 38), false, 17)
	_audio_sub_btn.pressed.connect(func() -> void: subtitles_toggle.emit())
	_audio_audition_btn = _button(_audio_panel, "试听当前角色语音  (V)", Rect2(344, 304, 250, 38), false, 16)
	_audio_audition_btn.pressed.connect(func() -> void: voice_audition.emit())

	_label(_audio_panel, "· 音乐随赛段切换（青蓝 0–200m → 紫粉 200–400m → 金橙 400–600m），双播放器交叉淡入淡出。", Vector2(36, 350), Vector2(630, 22), 14, Color(0.84, 0.90, 1.0, 0.95), false)
	_label(_audio_panel, "· 语音播放时音乐自动压低 6 dB（duck），说完恢复；暂停时音乐与语音一同停顿。", Vector2(36, 374), Vector2(630, 22), 14, Color(0.84, 0.90, 1.0, 0.95), false)
	_label(_audio_panel, "· 右侧电平条实时显示总线输出（音乐 / 音效 / 语音 / 总输出）。", Vector2(36, 398), Vector2(630, 22), 14, Color(0.84, 0.90, 1.0, 0.95), false)
	_label(_audio_panel, "← → 音乐档   ↑ ↓ 音效档   PgUp/PgDn 主音量档   [ ] 语音档", Vector2(0, 430), Vector2(700, 24), 14, Color(0.92, 0.78, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)
	_label(_audio_panel, "1 音乐开关   2 音效开关   3 语音开关   4 字幕开关   V 试听   Esc 关闭", Vector2(0, 456), Vector2(700, 24), 14, Color(0.92, 0.78, 1.0), true, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)

	_audio_close_btn = _button(_audio_panel, "关闭  Esc", Rect2(280, 484, 140, 38), true, 17)
	_audio_close_btn.pressed.connect(_close_audio_panel)
	audio_root.visible = false
	set_audio_state(true, 2, true, 2, true, 2, true, 2, true)


func _on_music_level_btn(lv: int) -> void:
	music_level_set.emit(lv)


func _on_sfx_level_btn(lv: int) -> void:
	sfx_level_set.emit(lv)


func _close_audio_panel() -> void:
	hide_audio_panel()


func _apply_audio_row_state(toggle_btn: Button, btns: Array, on: bool, level: int, col: Color) -> void:
	if toggle_btn == null:
		return
	toggle_btn.text = "开" if on else "关"
	toggle_btn.add_theme_color_override("font_color", Color(0.62, 1.0, 0.80) if on else Color(1.0, 0.55, 0.62))
	for i in btns.size():
		var b: Button = btns[i]
		var active: bool = on and i == level
		b.add_theme_stylebox_override("normal", _level_btn_style(active, col))
		b.add_theme_color_override("font_color", Color(1, 1, 1) if active else Color(0.70, 0.76, 0.92, 0.9))


func set_audio_state(music_on_v: bool = true, music_level_v: int = 2, sfx_on_v: bool = true, sfx_level_v: int = 2, master_on_v: bool = true, master_level_v: int = 2, voice_on_v: bool = true, voice_level_v: int = 2, subtitles_v: bool = true) -> void:
	_audio_music_on = music_on_v
	_audio_music_level = clampi(music_level_v, 0, 3)
	_audio_sfx_on = sfx_on_v
	_audio_sfx_level = clampi(sfx_level_v, 0, 3)
	_audio_master_on = master_on_v
	_audio_master_level = clampi(master_level_v, 0, 3)
	_audio_voice_on = voice_on_v
	_audio_voice_level = clampi(voice_level_v, 0, 3)
	_audio_subtitles = subtitles_v
	if _audio_music_toggle_btn == null:
		return
	_apply_audio_row_state(_audio_master_toggle_btn, _audio_master_btns, _audio_master_on, _audio_master_level, Color(1.0, 0.86, 0.45))
	_apply_audio_row_state(_audio_music_toggle_btn, _audio_music_btns, _audio_music_on, _audio_music_level, Color(0.92, 0.55, 1.0))
	_apply_audio_row_state(_audio_sfx_toggle_btn, _audio_sfx_btns, _audio_sfx_on, _audio_sfx_level, Color(0.45, 0.86, 1.0))
	_apply_audio_row_state(_audio_voice_toggle_btn, _audio_voice_btns, _audio_voice_on, _audio_voice_level, Color(0.55, 1.0, 0.72))
	if _audio_sub_btn != null:
		_audio_sub_btn.text = "开" if _audio_subtitles else "关"
		_audio_sub_btn.add_theme_color_override("font_color", Color(0.62, 1.0, 0.80) if _audio_subtitles else Color(1.0, 0.55, 0.62))


func show_audio_panel(music_on_v: bool = true, music_level_v: int = 2, sfx_on_v: bool = true, sfx_level_v: int = 2, master_on_v: bool = true, master_level_v: int = 2, voice_on_v: bool = true, voice_level_v: int = 2, subtitles_v: bool = true) -> void:
	set_audio_state(music_on_v, music_level_v, sfx_on_v, sfx_level_v, master_on_v, master_level_v, voice_on_v, voice_level_v, subtitles_v)
	if audio_root != null:
		audio_root.visible = true


func hide_audio_panel() -> void:
	if audio_root != null and audio_root.visible:
		audio_root.visible = false
		audio_panel_closed.emit()


func is_audio_panel_open() -> bool:
	return audio_root != null and audio_root.visible


# ---------------------------------------------------------------- subtitle strip + rival state

func _build_subtitle() -> void:
	_subtitle_panel = Panel.new()
	_subtitle_panel.name = "SubtitleStrip"
	_subtitle_panel.position = Vector2(230, 616)
	_subtitle_panel.size = Vector2(820, 52)
	_subtitle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_panel.add_theme_stylebox_override("panel", _style(Color(0.02, 0.025, 0.06, 0.88), Color(0.10, 0.86, 1.0, 0.80), 2, 14, Color(0, 0, 0, 0.5), 10))
	_subtitle_panel.visible = false
	root.add_child(_subtitle_panel)
	_subtitle_speaker = _label(_subtitle_panel, "", Vector2(16, 6), Vector2(240, 40), 17, Color(0.10, 0.86, 1.0), true, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
	_subtitle_line = _label(_subtitle_panel, "", Vector2(150, 6), Vector2(650, 40), 19, Color(0.96, 0.99, 1.0), true, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER)
	_subtitle_line.clip_text = true


func show_subtitle(speaker: String, text: String, accent_col: Color = Color(0.1, 0.86, 1.0), dur: float = 2.0) -> void:
	if _subtitle_panel == null:
		return
	last_subtitle_speaker = speaker
	last_subtitle_text = text
	_subtitle_speaker.text = speaker
	_subtitle_speaker.add_theme_color_override("font_color", accent_col.lerp(Color(1, 1, 1), 0.25))
	_subtitle_line.text = text
	_subtitle_panel.add_theme_stylebox_override("panel", _style(Color(0.02, 0.025, 0.06, 0.88), Color(accent_col.r, accent_col.g, accent_col.b, 0.85), 2, 14, Color(0, 0, 0, 0.5), 10))
	subtitle_visible_t = max(0.2, dur)
	_subtitle_panel.visible = true
	_subtitle_panel.modulate.a = 1.0


func hide_subtitle() -> void:
	subtitle_visible_t = 0.0
	if _subtitle_panel != null:
		_subtitle_panel.visible = false


func is_subtitle_visible() -> bool:
	return _subtitle_panel != null and _subtitle_panel.visible


func set_rival_state(rivals_on_v: bool, difficulty_idx: int) -> void:
	_rivals_on = rivals_on_v
	_rival_difficulty = clampi(difficulty_idx, 0, 2)
	for i in _title_diff_btns.size():
		var b: Button = _title_diff_btns[i]
		var active: bool = _rivals_on and i == _rival_difficulty
		b.add_theme_stylebox_override("normal", _level_btn_style(active, Color(1.0, 0.62, 0.25)))
		b.add_theme_stylebox_override("hover", _level_btn_style(active, Color(1.0, 0.72, 0.35)))
		b.add_theme_stylebox_override("pressed", _level_btn_style(active, Color(1.0, 0.62, 0.25)))
		b.add_theme_color_override("font_color", Color(1, 1, 1) if active else Color(0.70, 0.76, 0.92, 0.9))


# ---------------------------------------------------------------- state / updates

func show_screen(mode: String) -> void:
	_mode = mode
	hide_subtitle()
	if audio_root != null:
		audio_root.visible = false
	title_root.visible = mode == "title"
	select_root.visible = mode == "select"
	mode_root.visible = mode == "mode"
	hud_root.visible = mode == "race" or mode == "pause"
	pause_root.visible = mode == "pause"
	result_root.visible = mode == "result"
	if mode == "title":
		_title_t = 0.0
		update_title_anim(0.0)
		hide_subtitle()
	elif mode == "race":
		_lbl_finish.visible = false
		_lbl_toast.visible = false
		_toast_t = 0.0
		_flash.modulate = Color(1, 1, 1, 0)
		_flash_shield.modulate = Color(1, 1, 1, 0)
		_lbl_perfect.visible = false
		_perfect_t = 0.0


func set_title_best(best: Dictionary) -> void:
	var score: int = int(best.get("best_score", 0))
	if score > 0:
		_lbl_best_title_score.text = "SCORE %d  ·  %s" % [score, str(best.get("best_grade", "-"))]
		_lbl_best_title_time.text = "TIME %s  ·  TOKEN %d" % [Cfg.fmt_time(float(best.get("best_time", 0.0))), int(best.get("best_tokens", 0))]
	else:
		_lbl_best_title_score.text = "SCORE 0  ·  —"
		_lbl_best_title_time.text = "TIME --:--.--  ·  TOKEN 0"


func update_title_anim(t: float) -> void:
	_title_t = t
	var pulse: float = 0.78 + 0.22 * sin(t * 3.4)
	_start_panel.modulate.a = pulse
	_title_glow.position = Vector2(7.0 + sin(t * 1.7) * 2.5, 80.0)
	_title_glow.modulate.a = 0.78 + 0.2 * sin(t * 2.1)


func show_toast(text: String, dur: float = 1.8) -> void:
	_lbl_toast.text = text
	_toast_t = dur
	_toast_dur = dur
	_lbl_toast.visible = true
	_lbl_toast.modulate.a = 1.0


func update_accent(col: Color) -> void:
	if col.is_equal_approx(_accent_applied):
		return
	_accent_applied = col
	accent = col
	if _progress_fill != null:
		_progress_fill.bg_color = col
		_progress_fill.shadow_color = Color(col.r, col.g, col.b, 0.65)
	if _lbl_small_score != null:
		_lbl_small_score.add_theme_color_override("font_color", col)
	if _lbl_sector != null:
		_lbl_sector.add_theme_color_override("font_color", col)


func update_hud(d: Dictionary) -> void:
	var zone_acc: Color = d.get("accent", accent)
	var hero_acc: Color = d.get("hero_accent", zone_acc)
	update_accent(hero_acc)
	if _lbl_sector != null:
		_lbl_sector.add_theme_color_override("font_color", zone_acc)
	var mode_key: String = str(d.get("mode", "classic"))
	var hits_n: int = int(d.get("hits", 0))
	var max_hits: int = int(d.get("max_hits", 0))
	var target_t: float = float(d.get("target_time", 0.0))
	_lbl_score.text = "%06d" % int(d.get("score", 0))
	_lbl_tokens.text = "TOKEN  ◆ %d" % int(d.get("tokens", 0))
	if mode_key == "endless":
		_lbl_hits.text = "受击 %d/%d" % [hits_n, max_hits]
	else:
		_lbl_hits.text = "受击 %d" % hits_n
	_lbl_time.text = Cfg.fmt_time(float(d.get("time", 0.0)))
	if mode_key == "time_trial" and target_t > 0.0:
		_lbl_best.text = "TARGET " + Cfg.fmt_time(target_t)
		var over: bool = float(d.get("time", 0.0)) > target_t
		_lbl_time.add_theme_color_override("font_color", Color(1.0, 0.42, 0.52) if over else COL_TEXT)
	else:
		var bt: float = float(d.get("best_time", 0.0))
		_lbl_best.text = "BEST " + (Cfg.fmt_time(bt) if bt > 0.0 else "--:--.--")
		_lbl_time.add_theme_color_override("font_color", COL_TEXT)
	var rank_n: int = int(d.get("rank", 0))
	var racers_n: int = int(d.get("racers", 0))
	if _rank_pill != null:
		_rank_pill.visible = rank_n > 0 and racers_n > 1
		if _rank_pill.visible:
			_lbl_rank.text = "名次 %d/%d · %s" % [rank_n, racers_n, str(d.get("difficulty_cn", ""))]
			_lbl_rank.add_theme_color_override("font_color", Color(1.0, 0.84, 0.40) if rank_n == 1 else Color(0.86, 0.92, 1.0))
	var dist: float = float(d.get("distance", 0.0))
	var zone_d: float = dist
	if mode_key == "endless":
		zone_d = fmod(dist, Cfg.TRACK_LENGTH)
		_lbl_dist.text = "%d m · 第 %d 圈" % [int(round(dist)), int(dist / Cfg.TRACK_LENGTH) + 1]
		_progress.value = clamp(zone_d, 0.0, Cfg.TRACK_LENGTH)
	else:
		_lbl_dist.text = "%d / 600 m" % int(round(dist))
		_progress.value = clamp(dist, 0.0, Cfg.TRACK_LENGTH)
	var zi: int = Cfg.zone_index(zone_d)
	var endless_tier_i: int = clampi(int(d.get("endless_tier", 0)), 0, 3)
	if mode_key == "endless":
		_lbl_sector.text = "无尽冲刺 · 难度 %d/4" % (endless_tier_i + 1)
	else:
		_lbl_sector.text = "SECTOR %d/3 · %s" % [zi + 1, Cfg.ZONE_NAMES[zi]]
	_lbl_finish.visible = false
	# combo xN + timer bar
	var combo_n: int = int(d.get("combo", 0))
	if combo_n >= 2:
		_combo_panel.visible = true
		_lbl_combo.text = "COMBO x%d" % combo_n
		_combo_bar.max_value = Cfg.COMBO_WINDOW
		_combo_bar.value = clamp(float(d.get("combo_t", 0.0)), 0.0, Cfg.COMBO_WINDOW)
		_combo_fill.bg_color = Color(1.0, 0.78, 0.30)
	else:
		_combo_panel.visible = false
	# active item buffs: icon pill + countdown bar per item (round 4)
	var bd: Dictionary = d.get("buffs_detail", {})
	for bkey2 in _buff_widgets.keys():
		var bw: Dictionary = _buff_widgets[bkey2]
		var binfo: Dictionary = bd.get(bkey2, {})
		var btv: float = float(binfo.get("t", 0.0))
		var bmx: float = max(0.001, float(binfo.get("max", 1.0)))
		var bpanel: Panel = bw["panel"]
		var bon: bool = btv > 0.0
		bpanel.visible = bon
		if bon:
			var bbar2: ProgressBar = bw["bar"]
			bbar2.max_value = bmx
			bbar2.value = clamp(btv, 0.0, bmx)
			var bvl: Label = bw["val"]
			if str(bkey2) == "shield":
				bvl.text = "就绪"
			else:
				bvl.text = "%.1fs" % btv
	if _lbl_buffs != null:
		_lbl_buffs.text = str(d.get("buffs", ""))
		_lbl_buffs.visible = false


func update_flash(alpha: float) -> void:
	_flash.modulate = Color(1, 1, 1, clamp(alpha, 0.0, 1.0))


func update_shield_flash(alpha: float) -> void:
	_flash_shield.modulate = Color(1, 1, 1, clamp(alpha, 0.0, 1.0))


func show_perfect(text: String) -> void:
	_lbl_perfect.text = text
	_perfect_t = 1.25
	_lbl_perfect.visible = true
	_lbl_perfect.modulate.a = 1.0
	_lbl_perfect.position.y = 196.0


func set_pause_stats(dist: float, score: int, tokens: int, hits: int) -> void:
	_lbl_pause_stats.text = "DIST %dm  ·  SCORE %d  ·  TOKEN %d  ·  受击 %d" % [int(dist), score, tokens, hits]


func show_result(data: Dictionary) -> void:
	var g: String = str(data.get("grade", "C"))
	var gcol: Color = _grade_color(g)
	_result_panel.add_theme_stylebox_override("panel", _style(COL_PANEL_SOLID, Color(gcol.r, gcol.g, gcol.b, 0.92), 3, 24, Color(gcol.r, gcol.g, gcol.b, 0.38), 26))
	_badge_panel.add_theme_stylebox_override("panel", _style(Color(0.06, 0.08, 0.15, 0.96), Color(gcol.r, gcol.g, gcol.b, 0.95), 4, 32, Color(gcol.r, gcol.g, gcol.b, 0.58), 22))
	_lbl_grade.text = g
	_lbl_grade.add_theme_color_override("font_color", gcol)
	_lbl_grade.add_theme_color_override("font_shadow_color", Color(gcol.r, gcol.g, gcol.b, 0.55))
	_lbl_grade.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.02, 0.9))
	var mode_key: String = str(data.get("mode", "classic"))
	var hcn: String = str(data.get("hero_cn", ""))
	var hen: String = str(data.get("hero_en", ""))
	var hero_txt: String = ("%s %s" % [hcn, hen]).strip_edges()
	var nr: bool = bool(data.get("new_record", false))
	if mode_key == "time_trial":
		var tt_hit: bool = bool(data.get("target_hit", false))
		var tgt: float = float(data.get("target_time", 36.0))
		_lbl_res_sub.text = "计时挑战 · 目标 %s · %s%s" % [Cfg.fmt_time(tgt), "达成！" if tt_hit else "未达成", ("  ·  " + hero_txt) if hero_txt != "" else ""]
		_lbl_res_sub.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35) if tt_hit else Color(0.80, 0.86, 0.96))
		_lbl_res_time_name.text = "完赛时间"
		_lbl_res_time.text = Cfg.fmt_time(float(data.get("time", 0.0)))
		_lbl_res_time.add_theme_color_override("font_color", COL_TEXT)
		_lbl_res_tokens_name.text = "Token 收集"
		_lbl_res_hits.text = str(int(data.get("hits", 0)))
		_lbl_res_hits_name.text = "受击次数"
		_lbl_res_best_name.text = "最佳时间"
		var btime: float = float(data.get("best_time", 0.0))
		_lbl_res_best.text = ("%s · %s" % [Cfg.fmt_time(btime), str(data.get("best_grade", "-"))]) if btime > 0.0 else "--:--.--"
		_lbl_res_best2_name.text = "目标时间"
		_lbl_res_best_time.text = Cfg.fmt_time(tgt)
		var prev_t: float = float(data.get("prev_best_time", 0.0))
		_lbl_prev_best.text = ("此前最佳 %s" % Cfg.fmt_time(prev_t)) if prev_t > 0.0 else "首次挑战"
		var bonus_i: int = int(data.get("bonus_score", 0))
		_lbl_new_record.text = "★ 新纪录 NEW RECORD ★" if nr else ("连击/完美加分 +%d" % bonus_i)
		_lbl_new_record.visible = nr or bonus_i > 0
		_lbl_prev_best.visible = not _lbl_new_record.visible
	elif mode_key == "endless":
		var dbest: float = float(data.get("best_dist", 0.0))
		var dcur: float = float(data.get("distance", 0.0))
		_lbl_res_sub.text = "无尽冲刺 · 最远 %d m · 评级 %s%s" % [int(round(dcur)), g, ("  ·  " + hero_txt) if hero_txt != "" else ""]
		_lbl_res_time_name.text = "最远距离"
		_lbl_res_time.text = "%d m" % int(round(dcur))
		_lbl_res_tokens_name.text = "Token 收集"
		_lbl_res_hits.text = "%d/%d" % [int(data.get("hits", 0)), int(data.get("hit_limit", 3))]
		_lbl_res_hits_name.text = "受击次数"
		_lbl_res_best_name.text = "历史最远"
		_lbl_res_best.text = "%d m · %s" % [int(round(dbest)), str(data.get("best_dist_grade", "-"))]
		_lbl_res_best2_name.text = "结束方式"
		_lbl_res_best_time.text = "受击上限" if str(data.get("ended_by", "hits")) == "hits" else "主动结束"
		var pd: float = float(data.get("prev_best_dist", 0.0))
		_lbl_prev_best.text = "此前最远 %d m" % int(round(pd))
	else:
		if hcn != "":
			_lbl_res_sub.text = "冲线成功 · 600m 霓虹赛道 · %s" % hero_txt
		else:
			_lbl_res_sub.text = "冲线成功 · 600m 霓虹赛道"
		_lbl_res_sub.add_theme_color_override("font_color", COL_GOLD)
		_lbl_res_time_name.text = "完赛时间"
		_lbl_res_time.text = Cfg.fmt_time(float(data.get("time", 0.0)))
		_lbl_res_time.add_theme_color_override("font_color", COL_TEXT)
		_lbl_res_tokens_name.text = "Token 收集"
		_lbl_res_hits.text = str(int(data.get("hits", 0)))
		_lbl_res_hits_name.text = "受击次数"
		_lbl_res_best_name.text = "最佳成绩"
		_lbl_res_best2_name.text = "最佳时间"
		var best: Dictionary = data.get("best", {})
		_lbl_res_best.text = "%d · %s" % [int(best.get("best_score", 0)), str(best.get("best_grade", "-"))]
		_lbl_res_best_time.text = Cfg.fmt_time(float(best.get("best_time", 0.0))) if int(best.get("best_score", 0)) > 0 else "--:--.--"
		_lbl_new_record.text = "★ 新纪录 NEW RECORD ★"
		_lbl_prev_best.text = "此前最佳 %d" % int(data.get("prev_best", 0))
	_lbl_res_tokens.text = str(int(data.get("tokens", 0)))
	_lbl_res_score.text = str(int(data.get("score", 0)))
	if mode_key == "classic":
		_lbl_new_record.visible = nr
		_lbl_prev_best.visible = not nr
	# M1: rank table from AI rivals (classic + endless with rivals on)
	_show_rank_table(data)


func _show_rank_table(data: Dictionary) -> void:
	if _rank_panel == null:
		return
	var rows: Array = data.get("rivals", [])
	var total: int = int(data.get("total_racers", 1))
	if rows.size() < 2:
		_rank_panel.visible = false
		return
	_rank_panel.visible = true
	var rk: int = int(data.get("rank", 1))
	var otk: int = int(data.get("overtakes", 0))
	var otn: int = int(data.get("overtaken", 0))
	# header line
	var head: Label = _rank_rows[0]
	head.text = "名次 第 %d/%d 名  ·  超车 %d  被超 %d" % [rk, total, otk, otn]
	head.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36) if rk == 1 else Color(0.86, 0.92, 1.0))
	head.add_theme_font_override("font", font_bold)
	var shown: int = 0
	for r in rows:
		if shown >= 3:
			break
		var lbl: Label = _rank_rows[1 + shown]
		var nm: String = "%s %s" % [str(r.get("name", "")), str(r.get("en", ""))]
		if bool(r.get("is_player", false)):
			nm = "%s %s" % [str(data.get("hero_cn", "")), str(data.get("hero_en", ""))]
		nm = nm.strip_edges()
		var t_str: String = Cfg.fmt_time(float(r.get("time", 0.0)))
		var gap: float = float(r.get("gap", 0.0))
		var gap_str: String = ""
		if not bool(r.get("is_player", false)):
			gap_str = ("  +%.2fs" % gap) if gap > 0.0 else ("  %.2fs" % gap)
		var tag: String = "  ◀ 你" if bool(r.get("is_player", false)) else ""
		lbl.text = "%d. %s  %s%s%s" % [int(r.get("place", 1)), nm, t_str, gap_str, tag]
		lbl.add_theme_font_override("font", font_regular)
		lbl.add_theme_color_override("font_color", Color(0.55, 1.0, 0.80) if bool(r.get("is_player", false)) else Color(0.80, 0.86, 0.96))
		shown += 1
	if total > 3:
		head.text = "名次 第 %d/%d 名  ·  超车 %d  被超 %d" % [rk, total, otk, otn]


func _update_level_bars() -> void:
	if audio_root == null or not audio_root.visible:
		return
	var mi: int = AudioServer.get_bus_index("Music")
	var si: int = AudioServer.get_bus_index("Sfx")
	var vi: int = AudioServer.get_bus_index("Voice")
	var m_db: float = AudioServer.get_bus_peak_volume_left_db(mi, 0) if mi >= 0 else -200.0
	var s_db: float = AudioServer.get_bus_peak_volume_left_db(si, 0) if si >= 0 else -200.0
	var v_db: float = AudioServer.get_bus_peak_volume_left_db(vi, 0) if vi >= 0 else -200.0
	var a_db: float = AudioServer.get_bus_peak_volume_left_db(0, 0)
	var vals: Dictionary = {"music": m_db, "sfx": s_db, "voice": v_db, "master": a_db}
	var muted_master: bool = not _audio_master_on or _audio_master_level <= 0
	for k in _audio_level_bars.keys():
		var ent: Dictionary = _audio_level_bars[k]
		var dbv: float = float(vals.get(k, -200.0))
		var lv: float = 0.0 if dbv <= -70.0 else clamp((dbv + 60.0) / 60.0, 0.0, 1.0)
		if muted_master:
			lv = 0.0
		(ent["bar"] as ProgressBar).value = lv


func tick(dt: float) -> void:
	if subtitle_visible_t > 0.0:
		subtitle_visible_t = max(0.0, subtitle_visible_t - dt)
		if _subtitle_panel != null:
			_subtitle_panel.visible = subtitle_visible_t > 0.0
			_subtitle_panel.modulate.a = clamp(subtitle_visible_t / 0.25, 0.0, 1.0)
	_update_level_bars()
	if _toast_t > 0.0:
		_toast_t = max(0.0, _toast_t - dt)
		_lbl_toast.visible = _toast_t > 0.0
		_lbl_toast.modulate.a = clamp(_toast_t / 0.35, 0.0, 1.0)
	if _lbl_finish.visible:
		_lbl_finish.modulate.a = 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.008)
	if _perfect_t > 0.0:
		_perfect_t = max(0.0, _perfect_t - dt)
		_lbl_perfect.visible = _perfect_t > 0.0
		_lbl_perfect.modulate.a = clamp(_perfect_t / 0.30, 0.0, 1.0)
		_lbl_perfect.position.y = 196.0 - (1.25 - _perfect_t) * 18.0


func _grade_color(g: String) -> Color:
	match g:
		"S":
			return Color(1.0, 0.84, 0.30)
		"A":
			return Color(0.20, 0.90, 1.0)
		"B":
			return Color(0.78, 0.48, 1.0)
		_:
			return Color(0.70, 0.76, 0.86)
