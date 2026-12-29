extends RefCounted
# Neon Dash — gameplay constants and deterministic course layout.
# Shared by main.gd, selftest.gd and shots.gd.

const TRACK_LENGTH := 600.0
const LANES := [-2.2, 0.0, 2.2]
const LANE_SMOOTH := 13.0
const ROAD_HALF_WIDTH := 4.0

const BASE_SPEED := 13.0
const MAX_SPEED := 18.0
const STUMBLE_SPEED_FACTOR := 0.35
const STUMBLE_TIME := 0.6
const INVULN_TIME := 0.8
const HIT_FLASH_TIME := 0.45

const JUMP_TIME := 0.55
const JUMP_HEIGHT := 1.35
const SLIDE_TIME := 0.55

const PLAYER_HALF_WIDTH := 0.35
const OBSTACLE_HALF_WIDTH := 0.95
const LATERAL_HIT_DIST := 1.30
const LOW_BAR_CLEAR_Y := 0.60
const SLIDE_CLEAR_MAX_FEET_Y := 0.20
const COIN_X_TOL := 0.85
const COIN_Z_TOL := 0.90
const COIN_Y_TOL := 0.65

const TOKEN_SCORE := 25
const HIT_PENALTY := 100
const DIST_SCORE_SCALE := 2.0
const GRADE_S_MIN := 2800
const GRADE_A_MIN := 2100
const GRADE_B_MIN := 1500

const OBSTACLE_TYPES := ["low_bar", "slide_gate", "high_wall"]
const ARC_OFFSETS := [-2.6, -1.3, 0.0, 1.3, 2.6]
const ARC_SPAN := 7.6
const ARC_BASE_Y := 0.9

# 14 obstacle rows along the 600 m track. Every row leaves at least one lane
# completely free (see selftest "layout_*" checks). Values: [lane, type].
const OBSTACLE_ROWS := [
	{"d": 55.0, "obs": [[1, "low_bar"], [0, "slide_gate"]]},
	{"d": 95.0, "obs": [[0, "high_wall"], [2, "low_bar"]]},
	{"d": 135.0, "obs": [[1, "slide_gate"], [2, "high_wall"]]},
	{"d": 175.0, "obs": [[0, "low_bar"], [1, "low_bar"]]},
	{"d": 215.0, "obs": [[0, "high_wall"], [1, "high_wall"]]},
	{"d": 255.0, "obs": [[0, "slide_gate"], [2, "slide_gate"]]},
	{"d": 295.0, "obs": [[0, "low_bar"], [2, "high_wall"]]},
	{"d": 335.0, "obs": [[1, "slide_gate"], [0, "high_wall"]]},
	{"d": 375.0, "obs": [[2, "low_bar"], [0, "slide_gate"]]},
	{"d": 415.0, "obs": [[1, "high_wall"], [0, "low_bar"]]},
	{"d": 455.0, "obs": [[2, "slide_gate"], [1, "high_wall"]]},
	{"d": 495.0, "obs": [[0, "low_bar"], [2, "low_bar"]]},
	{"d": 535.0, "obs": [[0, "high_wall"], [1, "low_bar"]]},
	{"d": 570.0, "obs": [[1, "slide_gate"], [2, "high_wall"]]},
]

# Straight coin strings placed in free lanes / between rows.
const COIN_LINES := [
	{"lane": 1, "y": 0.95, "ds": [17.0, 20.5, 24.0, 27.5]},
	{"lane": 2, "y": 0.95, "ds": [40.0, 43.5, 47.0]},
	{"lane": 1, "y": 0.95, "ds": [88.5, 92.0, 95.5, 99.0]},
	{"lane": 0, "y": 0.95, "ds": [120.0, 124.0, 128.0]},
	{"lane": 1, "y": 0.26, "ds": [133.5, 135.0, 136.5]},
	{"lane": 2, "y": 0.95, "ds": [165.0, 169.0, 173.0]},
	{"lane": 2, "y": 0.95, "ds": [207.0, 211.0, 215.0, 219.0, 223.0]},
	{"lane": 1, "y": 0.95, "ds": [246.0, 250.0, 254.0, 258.0]},
	{"lane": 1, "y": 0.95, "ds": [286.0, 290.0, 294.0, 298.0, 302.0]},
	{"lane": 1, "y": 0.26, "ds": [333.5, 335.0, 336.5]},
	{"lane": 2, "y": 0.95, "ds": [343.0, 347.0, 351.0]},
	{"lane": 1, "y": 0.95, "ds": [367.0, 371.0, 375.0, 379.0]},
	{"lane": 2, "y": 0.95, "ds": [407.0, 411.0, 415.0, 419.0, 423.0]},
	{"lane": 0, "y": 0.95, "ds": [447.0, 451.0, 455.0, 459.0]},
	{"lane": 1, "y": 0.95, "ds": [487.0, 491.0, 495.0, 499.0]},
	{"lane": 2, "y": 0.95, "ds": [527.0, 531.0, 535.0, 539.0]},
	{"lane": 1, "y": 0.26, "ds": [568.5, 570.0, 571.5]},
	{"lane": 0, "y": 0.95, "ds": [578.0, 582.0, 586.0, 590.0, 594.0]},
]

# Jump-arc coin arcs centered on low_bar rows (lane, obstacle distance).
const COIN_ARCS := [
	{"lane": 1, "d": 55.0},
	{"lane": 2, "d": 95.0},
	{"lane": 0, "d": 175.0},
	{"lane": 0, "d": 295.0},
	{"lane": 0, "d": 415.0},
]

const ZONE_NAMES := ["青蓝霓虹", "紫粉脉冲", "金橙极速"]
const ZONE_PRIMARY := [Color(0.05, 0.85, 1.0), Color(1.0, 0.28, 0.86), Color(1.0, 0.58, 0.12)]
const ZONE_SECONDARY := [Color(0.20, 0.45, 1.0), Color(0.55, 0.25, 1.0), Color(1.0, 0.22, 0.10)]
const ZONE_FOG := [Color(0.030, 0.075, 0.190), Color(0.130, 0.040, 0.200), Color(0.190, 0.080, 0.020)]
const ZONE_AMBIENT := [Color(0.30, 0.40, 0.68), Color(0.42, 0.32, 0.66), Color(0.58, 0.40, 0.28)]


const HERO_IDS := ["nova", "mira", "blaze", "luna", "volt", "echo"]
const HERO_DEFAULT := "nova"
const HERO_GLB := {
	"nova": "res://assets/hero.glb",
	"mira": "res://assets/heroes/mira.glb",
	"blaze": "res://assets/heroes/blaze.glb",
	"luna": "res://assets/heroes/luna.glb",
	"volt": "res://assets/heroes/volt.glb",
	"echo": "res://assets/heroes/echo.glb",
}
const ROSTER := {
	"nova": {
		"id": "nova", "cn": "诺瓦", "en": "NOVA", "title": "霓虹新星",
		"tagline": "霓虹新星 · 均衡全能",
		"trait": "全能均衡：速度、弹跳、Token 与稳健全面在线，新手上手首选。",
		"color": Color(1.0, 0.42, 0.12), "accent": Color(0.10, 0.85, 1.0),
		"grades": {"speed": "A", "jump": "A", "token": "B", "steady": "A"},
		"bars": {"speed": 4, "jump": 4, "token": 3, "steady": 4},
		"mods": {},
	},
	"mira": {
		"id": "mira", "cn": "米拉", "en": "MIRA", "title": "疾风猫步",
		"tagline": "疾风猫步 · 轻巧灵动",
		"trait": "猫耳耳机 + 轻量机体：跳跃高度 +16%，过栏与吃弧线币都更从容。",
		"color": Color(0.10, 0.92, 0.78), "accent": Color(0.66, 1.0, 0.93),
		"grades": {"speed": "A", "jump": "S", "token": "B", "steady": "B"},
		"bars": {"speed": 4, "jump": 5, "token": 3, "steady": 3},
		"mods": {"jump_mul": 1.16},
	},
	"blaze": {
		"id": "blaze", "cn": "布雷兹", "en": "BLAZE", "title": "涡轮烈焰",
		"tagline": "涡轮烈焰 · 极速狂飙",
		"trait": "火焰头冠 + 双涡轮背包：基础速度 +1.0、极速 +1.2 m/s，但跳跃略低。",
		"color": Color(1.0, 0.20, 0.08), "accent": Color(1.0, 0.48, 0.06),
		"grades": {"speed": "S", "jump": "C", "token": "C", "steady": "B"},
		"bars": {"speed": 5, "jump": 2, "token": 2, "steady": 3},
		"mods": {"speed_add": 1.0, "max_speed_add": 1.2, "jump_mul": 0.96},
	},
	"luna": {
		"id": "luna", "cn": "露娜", "en": "LUNA", "title": "星月魔导",
		"tagline": "星月魔导 · 星辉收藏",
		"trait": "月牙额饰 + 星星披风：每枚 Token 分数 ×1.6（25 → 40），收集收益最高。",
		"color": Color(0.66, 0.38, 1.0), "accent": Color(1.0, 0.86, 0.44),
		"grades": {"speed": "B", "jump": "B", "token": "S", "steady": "B"},
		"bars": {"speed": 3, "jump": 3, "token": 5, "steady": 3},
		"mods": {"token_mul": 1.6},
	},
	"volt": {
		"id": "volt", "cn": "伏特", "en": "VOLT", "title": "雷霆爆发",
		"tagline": "雷霆爆发 · 起步冲刺",
		"trait": "闪电天线 + 电池背包：起步速度 +1.6 m/s、加速曲线更陡，开局即领先。",
		"color": Color(1.0, 0.82, 0.12), "accent": Color(0.22, 0.58, 1.0),
		"grades": {"speed": "S", "jump": "B", "token": "B", "steady": "C"},
		"bars": {"speed": 5, "jump": 3, "token": 3, "steady": 2},
		"mods": {"speed_add": 1.6, "max_speed_add": 0.2, "ramp_pow": 0.82},
	},
	"echo": {
		"id": "echo", "cn": "艾可", "en": "ECHO", "title": "声波护盾",
		"tagline": "声波护盾 · 稳健推进",
		"trait": "圆耳声波环 + 音箱肩甲：受击僵直缩短至 0.35s，受击扣分降为 60。",
		"color": Color(0.16, 0.95, 0.50), "accent": Color(0.50, 1.0, 0.78),
		"grades": {"speed": "B", "jump": "B", "token": "B", "steady": "S"},
		"bars": {"speed": 3, "jump": 3, "token": 3, "steady": 5},
		"mods": {"stumble_time": 0.35, "hit_penalty_mul": 0.6},
	},
}

const STAT_KEYS := ["speed", "jump", "token", "steady"]
const STAT_LABELS := ["速度", "弹跳", "Token", "稳健"]


static func hero_ids() -> Array:
	return HERO_IDS


static func get_hero(id: String) -> Dictionary:
	if ROSTER.has(id):
		return ROSTER[id]
	return ROSTER[HERO_DEFAULT]


static func hero_index(id: String) -> int:
	var i: int = HERO_IDS.find(id)
	return i if i >= 0 else 0


static func hero_id_at(index: int) -> String:
	var n: int = HERO_IDS.size()
	var i: int = ((index % n) + n) % n
	return HERO_IDS[i]


static func hero_portrait_path(id: String) -> String:
	return "res://ui/portraits/%s.png" % id


static func hero_base_speed(hero: Dictionary) -> float:
	return BASE_SPEED + float(hero.get("mods", {}).get("speed_add", 0.0))


static func hero_max_speed(hero: Dictionary) -> float:
	return MAX_SPEED + float(hero.get("mods", {}).get("max_speed_add", 0.0))


static func hero_ramp_pow(hero: Dictionary) -> float:
	return float(hero.get("mods", {}).get("ramp_pow", 1.1))


static func hero_jump_height(hero: Dictionary) -> float:
	return JUMP_HEIGHT * float(hero.get("mods", {}).get("jump_mul", 1.0))


static func hero_jump_height_at(hero: Dictionary, t: float) -> float:
	var u: float = clamp(t / JUMP_TIME, 0.0, 1.0)
	return 4.0 * hero_jump_height(hero) * u * (1.0 - u)


static func hero_token_score(hero: Dictionary) -> int:
	return int(round(TOKEN_SCORE * float(hero.get("mods", {}).get("token_mul", 1.0))))


static func hero_stumble_time(hero: Dictionary) -> float:
	var mods: Dictionary = hero.get("mods", {})
	if mods.has("stumble_time"):
		return float(mods["stumble_time"])
	return STUMBLE_TIME * float(mods.get("stumble_mul", 1.0))


static func hero_hit_penalty(hero: Dictionary) -> int:
	return int(round(HIT_PENALTY * float(hero.get("mods", {}).get("hit_penalty_mul", 1.0))))


static func hero_speed_at(hero: Dictionary, distance: float, dash_done: bool = false) -> float:
	var frac: float = clamp(distance / TRACK_LENGTH, 0.0, 1.0)
	var lo: float = hero_base_speed(hero)
	var hi: float = hero_max_speed(hero)
	var spd: float = lo + (hi - lo) * pow(frac, hero_ramp_pow(hero))
	if dash_done:
		spd += 0.7
	return spd


static func jump_height_at(t: float) -> float:
	var u: float = clamp(t / JUMP_TIME, 0.0, 1.0)
	return 4.0 * JUMP_HEIGHT * u * (1.0 - u)


static func arc_coin_height(offset: float) -> float:
	var u: float = clamp((offset + ARC_SPAN * 0.5) / ARC_SPAN, 0.0, 1.0)
	return ARC_BASE_Y + 4.0 * JUMP_HEIGHT * u * (1.0 - u)


static func zone_index(d: float) -> int:
	if d < 200.0:
		return 0
	if d < 400.0:
		return 1
	return 2


static func _blend3(d: float, arr: Array) -> Color:
	var c0: Color = arr[0]
	var c1: Color = arr[1]
	var c2: Color = arr[2]
	if d < 190.0:
		return c0
	if d < 215.0:
		return c0.lerp(c1, smoothstep(190.0, 215.0, d))
	if d < 390.0:
		return c1
	if d < 415.0:
		return c1.lerp(c2, smoothstep(390.0, 415.0, d))
	return c2


static func theme_primary(d: float) -> Color:
	return _blend3(d, ZONE_PRIMARY)


static func theme_secondary(d: float) -> Color:
	return _blend3(d, ZONE_SECONDARY)


static func theme_fog(d: float) -> Color:
	return _blend3(d, ZONE_FOG)


static func theme_ambient(d: float) -> Color:
	return _blend3(d, ZONE_AMBIENT)


static func grade_for(score: int, hit_count: int) -> String:
	if score >= GRADE_S_MIN and hit_count == 0:
		return "S"
	if score >= GRADE_A_MIN:
		return "A"
	if score >= GRADE_B_MIN:
		return "B"
	return "C"


static func fmt_time(t: float) -> String:
	var total_centis: int = int(round(max(0.0, t) * 100.0))
	var minutes: int = total_centis / 6000
	var seconds: int = (total_centis % 6000) / 100
	var centis: int = total_centis % 100
	return "%02d:%02d.%02d" % [minutes, seconds, centis]


static func build_obstacles() -> Array:
	var out: Array = []
	for row in OBSTACLE_ROWS:
		var d: float = row["d"]
		for pair in row["obs"]:
			var lane_i: int = int(pair[0])
			var t: String = str(pair[1])
			out.append({"type": t, "lane": lane_i, "d": d, "x": LANES[lane_i], "z": -d})
	return out


static func build_coins() -> Array:
	var out: Array = []
	var idx: int = 0
	for line in COIN_LINES:
		var lane_i: int = int(line["lane"])
		var y: float = float(line["y"])
		for dd in line["ds"]:
			var d: float = float(dd)
			out.append({"x": LANES[lane_i], "y": y, "z": -d, "d": d, "kind": "line", "phase": float(idx) * 0.7})
			idx += 1
	for arc in COIN_ARCS:
		var lane_i: int = int(arc["lane"])
		var ad: float = float(arc["d"])
		for off in ARC_OFFSETS:
			var o: float = float(off)
			var y: float = arc_coin_height(o)
			out.append({"x": LANES[lane_i], "y": y, "z": -(ad + o), "d": ad + o, "kind": "arc", "phase": float(idx) * 0.7})
			idx += 1
	return out


static func row_free_lanes(row: Dictionary) -> Array:
	var used: Array = [false, false, false]
	for pair in row["obs"]:
		used[int(pair[0])] = true
	var free: Array = []
	for i in 3:
		if not used[i]:
			free.append(i)
	return free

# ============================================================ round 2: modes, items, combo, ghost

const MODE_IDS := ["classic", "time_trial", "endless"]
const MODE_DEFAULT := "classic"
const MODES := {
	"classic": {
		"id": "classic", "cn": "经典竞速", "en": "CLASSIC",
		"tagline": "标准 600m · 冲线争 S 评级",
		"desc": "原有 600m 霓虹赛道，14 行障碍与 94 枚\nToken；冲线按分数与受击评 S/A/B/C。",
		"rule1": "赛道长度 600 m", "rule2": "计分沿用经典公式", "rule3": "无受击上限",
		"color": Color(0.10, 0.85, 1.0),
		"length": 600.0, "target_time": 0.0, "max_hits": 0,
		"combo_bonus": false, "perfect_bonus": false, "endless": false,
	},
	"time_trial": {
		"id": "time_trial", "cn": "计时挑战", "en": "TIME TRIAL",
		"tagline": "600m 限时 · 目标 36.00s",
		"desc": "同样的 600m 赛道，按冲线时间评级；\n连击与完美动作加分计入总分。",
		"rule1": "目标时间 36.00 s", "rule2": "S ≤ 36.00 · A ≤ 39.00 · B ≤ 43.00", "rule3": "连击 / PERFECT 加分启用",
		"color": Color(1.0, 0.80, 0.25),
		"length": 600.0, "target_time": 36.0, "max_hits": 0,
		"combo_bonus": true, "perfect_bonus": true, "endless": false,
	},
	"endless": {
		"id": "endless", "cn": "无尽冲刺", "en": "ENDLESS",
		"tagline": "循环赛道 · 受击 3 次结束",
		"desc": "赛段每 600m 循环延伸，障碍、Token 与\n道具持续补给；累计受击 3 次或主动结束，\n记录最远距离。",
		"rule1": "循环生成赛道", "rule2": "累计受击 3 次结束", "rule3": "记录最远距离与评级",
		"color": Color(1.0, 0.35, 0.80),
		"length": 0.0, "target_time": 0.0, "max_hits": 3,
		"combo_bonus": true, "perfect_bonus": true, "endless": true,
	},
}

const TIME_TRIAL_A_MAX := 39.0
const TIME_TRIAL_B_MAX := 43.0
const ENDLESS_S_MIN := 1200.0
const ENDLESS_A_MIN := 900.0
const ENDLESS_B_MIN := 600.0

const ITEM_IDS := ["magnet", "shield", "boost", "double_jump"]
const ITEM_NAMES := {"magnet": "磁铁", "shield": "护盾", "boost": "冲刺", "double_jump": "二段跳"}
const ITEM_GLYPH := {"magnet": "磁", "shield": "盾", "boost": "冲", "double_jump": "跳"}
const ITEM_COLORS := {
	"magnet": Color(1.0, 0.28, 0.50),
	"shield": Color(0.20, 0.66, 1.0),
	"boost": Color(1.0, 0.74, 0.15),
	"double_jump": Color(0.40, 1.0, 0.55),
}
# Deterministic item layout (never inside legacy test windows 15-29 / 50-60 / 131-137.5 / 598-600).
const ITEM_LAYOUT := [
	{"d": 70.0, "lane": 1, "type": "magnet"},
	{"d": 105.0, "lane": 0, "type": "shield"},
	{"d": 150.0, "lane": 2, "type": "boost"},
	{"d": 190.0, "lane": 1, "type": "double_jump"},
	{"d": 230.0, "lane": 0, "type": "magnet"},
	{"d": 270.0, "lane": 2, "type": "shield"},
	{"d": 310.0, "lane": 1, "type": "boost"},
	{"d": 350.0, "lane": 0, "type": "double_jump"},
	{"d": 390.0, "lane": 2, "type": "magnet"},
	{"d": 430.0, "lane": 1, "type": "shield"},
	{"d": 470.0, "lane": 0, "type": "boost"},
	{"d": 510.0, "lane": 2, "type": "double_jump"},
	{"d": 550.0, "lane": 1, "type": "magnet"},
]
const ITEM_PICK_X := 0.95
const ITEM_PICK_Z := 0.95
const MAGNET_TIME := 6.0
const MAGNET_RADIUS := 3.5
const MAGNET_PULL_SPEED := 17.0
const MAGNET_COLLECT_DIST := 0.80
const BOOST_TIME := 5.0
const BOOST_MUL := 1.25
const DOUBLE_JUMP_TIME := 12.0

const COMBO_WINDOW := 2.5
const COMBO_STEP := 5
const COMBO_BONUS_BASE := 50
const PERFECT_WINDOW_MIN := 2.5
const PERFECT_WINDOW_MAX := 7.0
const PERFECT_BONUS := {"jump": 75, "slide": 75, "lane": 60}
const PERFECT_NAMES := {"jump": "完美跳跃", "slide": "完美滑铲", "lane": "完美变道"}

const GHOST_VERSION := 1
const GHOST_FPS := 10.0
const GHOST_STRIDE := 5
const GHOST_MAX_FRAMES := 3000


static func mode_ids() -> Array:
	return MODE_IDS


static func get_mode(id: String) -> Dictionary:
	if MODES.has(id):
		return MODES[id]
	return MODES[MODE_DEFAULT]


static func mode_index(id: String) -> int:
	var i: int = MODE_IDS.find(id)
	return i if i >= 0 else 0


static func mode_id_at(index: int) -> String:
	var n: int = MODE_IDS.size()
	var i: int = ((index % n) + n) % n
	return MODE_IDS[i]


static func build_items(lap_offset: float = 0.0) -> Array:
	var out: Array = []
	for it in ITEM_LAYOUT:
		var d: float = float(it["d"]) + lap_offset
		var lane_i: int = int(it["lane"])
		out.append({"type": str(it["type"]), "lane": lane_i, "d": d, "x": LANES[lane_i], "z": -d})
	return out


static func hero_combo_bonus(hero: Dictionary) -> int:
	# Every COMBO_STEP-chain bonus scales with the hero Token multiplier (luna x1.6 -> 80).
	return int(round(float(COMBO_BONUS_BASE) * float(hero.get("mods", {}).get("token_mul", 1.0))))


static func time_trial_grade(t: float) -> String:
	if t <= 36.0:
		return "S"
	if t <= TIME_TRIAL_A_MAX:
		return "A"
	if t <= TIME_TRIAL_B_MAX:
		return "B"
	return "C"


static func endless_grade(dist: float) -> String:
	if dist >= ENDLESS_S_MIN:
		return "S"
	if dist >= ENDLESS_A_MIN:
		return "A"
	if dist >= ENDLESS_B_MIN:
		return "B"
	return "C"
# ============================================================ round 4: endless difficulty ramp

const ENDLESS_MAX_TIER := 3
const ENDLESS_TIER_SPEED_STEP := 0.035
const ENDLESS_TIER_SPEED_CAP := 1.0 + 0.035 * 3.0
# Extra rows inserted only from lap 3 onward (tier 2 = first 7, tier 3 = all 13).
# Every extra row keeps at least one lane completely free; distances sit between the base rows.
const ENDLESS_EXTRA_ROWS := [
	{"d": 75.0, "obs": [[0, "low_bar"], [2, "slide_gate"]]},
	{"d": 155.0, "obs": [[1, "high_wall"], [0, "low_bar"]]},
	{"d": 235.0, "obs": [[2, "low_bar"], [1, "slide_gate"]]},
	{"d": 315.0, "obs": [[0, "high_wall"], [2, "low_bar"]]},
	{"d": 395.0, "obs": [[1, "slide_gate"], [2, "high_wall"]]},
	{"d": 475.0, "obs": [[0, "low_bar"], [1, "high_wall"]]},
	{"d": 550.0, "obs": [[2, "slide_gate"], [0, "low_bar"]]},
	{"d": 115.0, "obs": [[0, "slide_gate"], [1, "high_wall"]]},
	{"d": 195.0, "obs": [[2, "high_wall"], [1, "low_bar"]]},
	{"d": 275.0, "obs": [[0, "low_bar"], [2, "high_wall"]]},
	{"d": 355.0, "obs": [[1, "high_wall"], [0, "slide_gate"]]},
	{"d": 435.0, "obs": [[2, "low_bar"], [0, "high_wall"]]},
	{"d": 515.0, "obs": [[1, "low_bar"], [2, "slide_gate"]]},
]


static func endless_tier(distance: float) -> int:
	return clampi(int(distance / TRACK_LENGTH), 0, ENDLESS_MAX_TIER)


static func endless_speed_mult(tier: int) -> float:
	return 1.0 + ENDLESS_TIER_SPEED_STEP * float(clampi(tier, 0, ENDLESS_MAX_TIER))


static func endless_extra_row_count(tier: int) -> int:
	var tt: int = clampi(tier, 0, ENDLESS_MAX_TIER)
	if tt <= 1:
		return 0
	if tt == 2:
		return 7
	return ENDLESS_EXTRA_ROWS.size()


static func endless_total_row_count(tier: int) -> int:
	return OBSTACLE_ROWS.size() + endless_extra_row_count(tier)


static func build_endless_extra_rows(lap_offset: float, tier: int) -> Array:
	var out: Array = []
	var n: int = endless_extra_row_count(tier)
	for i in n:
		var row: Dictionary = ENDLESS_EXTRA_ROWS[i % ENDLESS_EXTRA_ROWS.size()]
		var d: float = float(row["d"]) + lap_offset
		for pair in row["obs"]:
			var lane_i: int = int(pair[0])
			out.append({"type": str(pair[1]), "lane": lane_i, "d": d, "x": LANES[lane_i], "z": -d})
	return out

# ============================================================ round 5 (M1): AI rivals, voice lines, audio buses

# ---- P1-1 AI rivals: 2 opponents racing alongside the player (classic + endless only)
const RIVAL_COUNT := 2
const RIVAL_DIFFICULTIES := [0.92, 1.0, 1.08]
const RIVAL_DIFFICULTY_IDS := ["casual", "standard", "expert"]
const RIVAL_DIFFICULTY_CN := ["休闲", "标准", "专家"]
const RIVAL_DIFFICULTY_EN := ["CASUAL", "STANDARD", "EXPERT"]
const RIVAL_DEFAULT_DIFFICULTY := 1
const RIVAL_NAMES := ["米拉", "布雷兹", "露娜", "伏特", "艾可"]
const RIVAL_WOBBLE_AMP := 0.018
const RIVAL_WOBBLE_PERIOD_MIN := 1.7
const RIVAL_WOBBLE_PERIOD_MAX := 2.3
const RIVAL_RUBBER_BAND := 0.06
const RIVAL_RUBBER_RANGE := 18.0
const RIVAL_JUMP_LEAD := 2.6
const RIVAL_SLIDE_LEAD := 2.0
const RIVAL_SPAWN_OFFSETS := [-2.6, -1.2]
const RIVAL_LANE_LOOKAHEAD := 30.0

const VOICE_EVENTS := ["select", "start", "overtake", "overtaken", "hit", "perfect", "finish_win", "finish_lose"]
# Event priority: higher wins when a cue is already playing (same-or-lower blocked while locked).
const VOICE_PRIO := {"hit": 4, "finish_win": 4, "finish_lose": 4, "perfect": 3, "start": 2, "overtake": 2, "overtaken": 2, "select": 1}
# Per-event cooldown (seconds): the same event cannot retrigger within this window.
const VOICE_COOLDOWN := {"select": 0.4, "start": 0.5, "overtake": 1.6, "overtaken": 1.6, "hit": 1.2, "perfect": 1.2, "finish_win": 0.5, "finish_lose": 0.5}
const VOICE_DUCK_DB := -6.0
const VOICE_DUCK_IN := 0.10
const VOICE_DUCK_OUT := 0.22
const VOICE_SUBTITLE_TIME := 2.0
const VOICE_HERO_TO_VOICE := {
	"nova": "gw_gpt",
	"mira": "gw_gemini",
	"blaze": "gw_ds",
	"luna": "gw_kimi",
	"volt": "gw_glm",
	"echo": "gw_claude",
}
# Subtitle / TTS text per hero/event (single source of truth: tools/audio/voice_bank.json).
const VOICE_LINES := {
	"nova": {
		"select": "诺瓦就位。稳稳地，把冠军接住。",
		"start": "起跑！跟着我的节奏，稳稳向前。",
		"overtake": "超车成功，节奏正好。",
		"overtaken": "被超过了？没关系，我按自己的节奏追回来。",
		"hit": "失误一次，节奏还在。",
		"perfect": "完美！每一个节拍都刚刚好。",
		"finish_win": "冲线！第一名，稳稳地接住了。",
		"finish_lose": "冲线。差距我记下了，下一局再追。",
	},
	"mira": {
		"select": "米拉登场！再高的栏也拦不住我喵。",
		"start": "出发啦！看我用跳跃飞过去喵！",
		"overtake": "轻轻一跃，就超过去啦喵！",
		"overtaken": "呜，被超了，本喵马上追回来！",
		"hit": "哎呀！撞到了啦，气鼓鼓！",
		"perfect": "完美！本喵的猫步，可是极其精准的喵！",
		"finish_win": "冲线第一！哈基米，本喵赢定啦！",
		"finish_lose": "哼，就差一点点喵，下次绝对不让你赢！",
	},
	"blaze": {
		"select": "布雷兹点火！双涡轮全开，极速狂飙啦！",
		"start": "轰，出发！看我把赛道烧成一条火线！",
		"overtake": "涡轮加速，呼地一下就超过你啦！",
		"overtaken": "被超了？火气上来了，看我追回去！",
		"hit": "哎呀，好痛！火焰头冠都撞歪啦！",
		"perfect": "太完美了！这一跳，火候刚刚好！",
		"finish_win": "冲线！全场最快，第一名就是我！",
		"finish_lose": "可恶，就差一口涡轮的力气，下次烧穿终点！",
	},
	"luna": {
		"select": "露娜，以月光之名出战。星星会为我指路。",
		"start": "起跑。月色正好，随我一起追星星吧。",
		"overtake": "轻轻越过，星辉又近了一步。",
		"overtaken": "没关系，月光会照着我追回去的。",
		"hit": "啊，星星掉了一颗。",
		"perfect": "完美。像流星划过夜空一样漂亮。",
		"finish_win": "冲线！我收集到了今晚最亮的那颗星。",
		"finish_lose": "冲线。月亮也有阴晴圆缺，下次再来。",
	},
	"volt": {
		"select": "伏特上线！电量满格，起步就领先。",
		"start": "雷霆启动！起步这一下，就是最优解！",
		"overtake": "闪电超车，干脆利落！",
		"overtaken": "被反超了？看来得再充一格电！",
		"hit": "触电了！天线都歪了！",
		"perfect": "完美！精准得像一道闪电！",
		"finish_win": "冲线第一！雷霆爆发，最优解达成！",
		"finish_lose": "差一点。电量还够，下一局再爆发！",
	},
	"echo": {
		"select": "艾可，声波护盾就绪。稳一点，走到最后。",
		"start": "起跑。别急，稳健也是一种速度。",
		"overtake": "超过你了。稳扎稳打，照样领先。",
		"overtaken": "被超了。没关系，我按自己的节奏来。",
		"hit": "撞到了。下次会更稳。",
		"perfect": "完美。这个动作，我确定。",
		"finish_win": "冲线。第一名，稳扎稳打的结果。",
		"finish_lose": "冲线。差距不大，值得归档，下次再改。",
	},
}


static func rival_difficulty_count() -> int:
	return RIVAL_DIFFICULTIES.size()


static func rival_difficulty_mult(idx: int) -> float:
	return float(RIVAL_DIFFICULTIES[clampi(idx, 0, RIVAL_DIFFICULTIES.size() - 1)])


static func rival_difficulty_cn(idx: int) -> String:
	return RIVAL_DIFFICULTY_CN[clampi(idx, 0, RIVAL_DIFFICULTY_CN.size() - 1)]


static func rival_difficulty_en(idx: int) -> String:
	return RIVAL_DIFFICULTY_EN[clampi(idx, 0, RIVAL_DIFFICULTY_EN.size() - 1)]


static func rival_ids_for_player(player_hero: String) -> Array:
	# The two rivals are built from the 5 roster GLBs other than the player's pick.
	var pool: Array = []
	for id in HERO_IDS:
		if id != player_hero:
			pool.append(id)
	return [pool[0], pool[1]]


static func voice_line(hero_id: String, event: String) -> String:
	if VOICE_LINES.has(hero_id) and VOICE_LINES[hero_id].has(event):
		return str(VOICE_LINES[hero_id][event])
	return ""


static func voice_events() -> Array:
	return VOICE_EVENTS


static func voice_prio(event: String) -> int:
	return int(VOICE_PRIO.get(event, 1))


static func voice_cooldown(event: String) -> float:
	return float(VOICE_COOLDOWN.get(event, 1.0))


static func voice_voice_id(hero_id: String) -> String:
	return str(VOICE_HERO_TO_VOICE.get(hero_id, "gw_gpt"))


static func voice_rel_path(hero_id: String, event: String) -> String:
	return "res://audio/voice/%s/%s.wav" % [hero_id, event]
