extends RefCounted
# Shared font loader: ZCOOL KuaiLe (Chinese display) and Orbitron (numbers/Latin),
# both OFL fonts copied into res://fonts/. Falls back to Noto Sans SC (bundled,
# OFL) first — the web export has no system fonts — and only then to SystemFont.

static var _cn: Font = null
static var _num: Font = null
static var _noto_regular: Font = null
static var _noto_bold: Font = null


# Bundled Noto Sans SC (OFL): loaded from res:// so it also works in the Web
# export where SystemFont cannot find any OS font (would render tofu boxes).
static func _noto(bold: bool = true) -> Font:
	if bold:
		if _noto_bold == null:
			var pb: String = "res://fonts/NotoSansSC-Bold.otf"
			if ResourceLoader.exists(pb):
				var rb: Resource = load(pb)
				if rb is Font:
					_noto_bold = rb as Font
		return _noto_bold
	if _noto_regular == null:
		var pr: String = "res://fonts/NotoSansSC-Regular.otf"
		if ResourceLoader.exists(pr):
			var rr: Resource = load(pr)
			if rr is Font:
				_noto_regular = rr as Font
	return _noto_regular


static func _system_cn() -> Font:
	var n: Font = _noto(true)
	if n != null:
		return n
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "Segoe UI", "Arial"])
	sf.font_weight = 700
	return sf


static func _system_latin() -> Font:
	var n: Font = _noto(true)
	if n != null:
		return n
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Segoe UI", "Arial", "Microsoft YaHei UI"])
	sf.font_weight = 700
	return sf


static func _load_ttf(file_name: String, fallback: Font) -> Font:
	var p: String = "res://fonts/" + file_name
	var ff: FontFile = null
	# Prefer the imported resource when available (works in the Web export too);
	# fall back to reading the raw TTF from res:// (desktop, no import step).
	if ResourceLoader.exists(p):
		var res: Resource = load(p)
		if res is FontFile:
			ff = res as FontFile
	if ff == null:
		ff = FontFile.new()
		var err: int = ff.load_dynamic_font(p)
		if err != OK:
			err = ff.load_dynamic_font(ProjectSettings.globalize_path(p))
		if err != OK:
			return fallback
	# Missing glyphs (rare punctuation, ♡ / √ etc.) are covered by bundled Noto Sans SC.
	var fb: Font = _noto(true)
	ff.fallbacks = [fb if fb != null else fallback]
	return ff


static func cn() -> Font:
	if _cn == null:
		_cn = _load_ttf("ZCOOLKuaiLe-Regular.ttf", _system_cn())
	return _cn


static func num() -> Font:
	if _num == null:
		_num = _load_ttf("Orbitron.ttf", _system_cn())
	return _num


static func is_custom_cn() -> bool:
	var f: Font = cn()
	return f is FontFile


static func is_custom_num() -> bool:
	var f: Font = num()
	return f is FontFile
