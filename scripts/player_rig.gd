extends Node3D
# Procedural animation rig for Nova (hero.glb): pivot at torso center so the
# character can lean, squash, stretch and tilt around its body instead of feet.

const PIVOT_H := 0.66
const HERO_ROT_Y := PI

var pivot: Node3D
var model_root: Node3D
var hero: Node3D
var shadow: MeshInstance3D
var aura: MeshInstance3D
var aura_mat: StandardMaterial3D
var shadow_mat: StandardMaterial3D
var light: OmniLight3D
var has_hero_asset := false
var base_accent: Color = Color(0.1, 0.85, 1.0)


func setup(hero_node: Node, shadow_tex: Texture2D, aura_tex: Texture2D, hero_accent: Color = Color(0.1, 0.85, 1.0)) -> void:
	pivot = Node3D.new()
	pivot.name = "Pivot"
	add_child(pivot)
	model_root = Node3D.new()
	model_root.name = "ModelRoot"
	pivot.add_child(model_root)

	if hero_node != null:
		hero = hero_node
		has_hero_asset = true
	else:
		hero = _make_placeholder()
		has_hero_asset = false
	hero.name = "Hero"
	if hero is Node3D:
		(hero as Node3D).rotation.y = HERO_ROT_Y
		(hero as Node3D).position.y = -PIVOT_H
	model_root.add_child(hero)

	# Soft blob shadow on the road.
	shadow = MeshInstance3D.new()
	shadow.name = "BlobShadow"
	var q1 := QuadMesh.new()
	q1.size = Vector2(1.85, 1.85)
	shadow.mesh = q1
	shadow.rotation.x = -PI * 0.5
	shadow.position = Vector3(0.0, 0.022, 0.0)
	shadow_mat = StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.albedo_texture = shadow_tex
	shadow_mat.albedo_color = Color(0.0, 0.0, 0.02, 0.78)
	shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shadow.material_override = shadow_mat
	add_child(shadow)

	# Additive neon halo under the hero.
	aura = MeshInstance3D.new()
	aura.name = "Aura"
	var q2 := QuadMesh.new()
	q2.size = Vector2(2.1, 2.1)
	aura.mesh = q2
	aura.rotation.x = -PI * 0.5
	aura.position = Vector3(0.0, 0.03, 0.0)
	aura_mat = StandardMaterial3D.new()
	aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	aura_mat.albedo_texture = aura_tex
	aura_mat.albedo_color = Color(hero_accent.r, hero_accent.g, hero_accent.b, 0.9)
	aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	aura.material_override = aura_mat
	add_child(aura)

	# Small local light so the hero, coins and obstacles pop with theme color.
	light = OmniLight3D.new()
	light.name = "PlayerLight"
	light.position = Vector3(0.0, 1.65, 0.5)
	light.light_color = hero_accent
	light.light_energy = 1.35
	light.omni_range = 8.0
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	add_child(light)
	base_accent = hero_accent


func _make_placeholder() -> Node3D:
	# Fallback placeholder so the game still runs if a hero GLB is missing.
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.32
	cap.height = 1.3
	mi.mesh = cap
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.9, 0.92, 0.96)
	pm.emission_enabled = true
	pm.emission = Color(0.1, 0.5, 0.8)
	pm.emission_energy_multiplier = 0.4
	mi.material_override = pm
	return mi


func set_hero(hero_node: Node3D, hero_accent: Color = Color(0.1, 0.85, 1.0)) -> void:
	# Swap the visible runner model (Character Select / saved hero) without
	# rebuilding the rig or its lights.
	if hero != null and is_instance_valid(hero):
		if hero.get_parent() != null:
			hero.get_parent().remove_child(hero)
		hero.free()
	if hero_node == null:
		hero = _make_placeholder()
		has_hero_asset = false
	else:
		hero = hero_node
		has_hero_asset = true
	hero.name = "Hero"
	if hero is Node3D:
		(hero as Node3D).rotation.y = HERO_ROT_Y
		(hero as Node3D).position.y = -PIVOT_H
	model_root.add_child(hero)
	model_root.visible = true
	aura_mat.albedo_color = Color(hero_accent.r, hero_accent.g, hero_accent.b, 0.88)
	light.light_color = hero_accent
	base_accent = hero_accent


func apply_pose(p: Dictionary) -> void:
	var x: float = float(p.get("x", 0.0))
	var y: float = float(p.get("y", 0.0))
	var z: float = float(p.get("z", 0.0))
	var jump_u: float = float(p.get("jump_u", -1.0))
	var slide: float = clamp(float(p.get("slide", 0.0)), 0.0, 1.0)
	var lean_err: float = float(p.get("lean", 0.0))
	var run_phase: float = float(p.get("run_phase", 0.0))
	var bob_amp: float = float(p.get("bob_amp", 0.0))
	var invuln: float = float(p.get("invuln", 0.0))
	var hit_t: float = float(p.get("hit", 0.0))
	var accent: Color = p.get("accent", base_accent)
	var idle_t: float = float(p.get("idle_t", 0.0))

	position = Vector3(x, 0.0, z)
	var bob: float = abs(sin(run_phase)) * bob_amp * (1.0 - slide * 0.9)
	var sy: float = lerp(1.0, 0.46, slide)
	var sxz: float = lerp(1.0, 1.12, slide)
	var jump_rot: float = 0.0
	if jump_u >= 0.0:
		var u: float = clamp(jump_u, 0.0, 1.0)
		var arc: float = sin(PI * u)
		jump_rot = -0.62 * arc
		sy *= 1.0 + 0.12 * arc
		sxz *= 1.0 - 0.05 * arc
	pivot.position.y = PIVOT_H * sy + y + bob
	pivot.scale = Vector3(sxz, sy, sxz)
	var hit_rot: float = 0.0
	if hit_t > 0.0:
		hit_rot = sin(hit_t * 42.0) * 0.20 * clamp(hit_t / 0.6, 0.0, 1.0)
	pivot.rotation.x = jump_rot + slide * 0.62 + hit_rot
	var lean: float = -clamp(lean_err * 0.30, -0.42, 0.42)
	pivot.rotation.z = lean + sin(run_phase) * 0.035 * (1.0 - slide) + sin(idle_t * 1.3) * 0.015

	var air: float = clamp(y / 1.35, 0.0, 1.0)
	shadow.scale = Vector3.ONE * (1.0 - 0.42 * air - 0.10 * slide)
	aura.scale = Vector3.ONE * (1.0 + 0.22 * air - 0.12 * slide)
	aura_mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.88)
	light.light_color = accent
	light.position = Vector3(0.0, 1.65 + y * 0.5, 0.5)

	if invuln > 0.0:
		model_root.visible = int(invuln * 18.0) % 2 == 0
	else:
		model_root.visible = true
