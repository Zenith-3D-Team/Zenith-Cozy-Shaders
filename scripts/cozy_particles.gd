extends Node3D
## Cozy 3D ambient particles (daytime drifting petals/pollen + nighttime glowing fireflies)
## for the Cozy look (cozy-shaders/cozy).

const LOOK_COZY := "cozy-shaders/cozy"
const PETAL_COUNT := 260
const FIREFLY_COUNT := 140
const BOX := Vector3(44.0, 18.0, 44.0)

var api
var _petals: MultiMeshInstance3D
var _fireflies: MultiMeshInstance3D
var _petal_mm: MultiMesh
var _firefly_mm: MultiMesh
var _petal_mat: ShaderMaterial
var _firefly_mat: ShaderMaterial
var _ready_ok := false


func setup(a) -> void:
	api = a
	_clear_children()

	var base_dir := (get_script() as Script).resource_path.get_base_dir().get_base_dir()
	var petal_shader := load(base_dir.path_join("shaders/cozy_petals.gdshader")) as Shader
	var firefly_shader := load(base_dir.path_join("shaders/cozy_fireflies.gdshader")) as Shader
	if petal_shader == null or firefly_shader == null:
		if api != null and api.has_method("note"):
			api.note("cozy particle shaders can't be read: ambient particles off")
		return

	_petal_mat = ShaderMaterial.new()
	_petal_mat.shader = petal_shader
	_petal_mm = _make_multimesh(PETAL_COUNT, Vector2(0.18, 0.14), 42421)
	_petals = _make_instance("CozyPetals", _petal_mm, _petal_mat)
	add_child(_petals)

	_firefly_mat = ShaderMaterial.new()
	_firefly_mat.shader = firefly_shader
	_firefly_mm = _make_multimesh(FIREFLY_COUNT, Vector2(0.22, 0.22), 77319)
	_fireflies = _make_instance("CozyFireflies", _firefly_mm, _firefly_mat)
	add_child(_fireflies)

	_hide_all()
	_ready_ok = true


func _make_multimesh(count: int, quad_size: Vector2, seed_val: int) -> MultiMesh:
	var quad := QuadMesh.new()
	quad.size = quad_size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count
	mm.visible_instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	return mm


func _make_instance(node_name: String, mm: MultiMesh, mat: ShaderMaterial) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 16384.0
	mmi.custom_aabb = AABB(Vector3(-BOX.x * 0.5, -2.0, -BOX.z * 0.5), BOX + Vector3(0.0, 4.0, 0.0))
	return mmi


func _clear_children() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_petals = null
	_fireflies = null
	_petal_mm = null
	_firefly_mm = null
	_petal_mat = null
	_firefly_mat = null
	_ready_ok = false


func _setting(key: String, fallback: Variant) -> Variant:
	if api == null or api.get("settings") == null:
		return fallback
	var v: Variant = api.settings.value(key)
	return fallback if v == null else v


func _hide_all() -> void:
	if _petals != null:
		_petals.visible = false
	if _fireflies != null:
		_fireflies.visible = false


func clear() -> void:
	_hide_all()


func cleanup() -> void:
	_hide_all()
	_clear_children()
	api = null


func _is_space() -> bool:
	if api == null or api.get("world") == null:
		return true
	if api.world.has_method("on_platform") and bool(api.world.on_platform()):
		return true
	return false


func _process(_delta: float) -> void:
	if not _ready_ok or api == null:
		return
	if not api.in_game() or str(api.shaders.current_look()) != LOOK_COZY or _is_space():
		_hide_all()
		return

	var intensity := clampf(float(_setting("particles", 1.0)), 0.0, 1.5)
	if intensity <= 0.005:
		_hide_all()
		return

	var focus: Vector2 = api.world.focus()
	var ground_y: float = float(api.terrain.height_at(focus.x, focus.y)) if api.get("terrain") != null else 0.0
	var center := Vector3(focus.x, ground_y, focus.y)

	var night_factor := 0.0
	var sun: Dictionary = api.shaders.sun()
	if sun.has("elevation"):
		var elev := float(sun["elevation"])
		night_factor = clampf((10.0 - elev) / 17.0, 0.0, 1.0)
	else:
		night_factor = clampf(float(api.world.darkness()) / 0.85, 0.0, 1.0)
	var day_factor := 1.0 - night_factor

	var pal_id := str(_setting("palette", "natural"))
	var petal_col := Color(1.0, 0.78, 0.88) if pal_id == "sakura" else Color(1.0, 0.96, 0.82)

	if is_inside_tree():
		_petals.global_position = center
	else:
		_petals.position = center
	_petals.visible = true
	_petal_mm.visible_instance_count = mini(PETAL_COUNT, maxi(1, roundi(float(PETAL_COUNT) * minf(intensity, 1.0))))
	_petal_mat.set_shader_parameter("volume_center", center)
	_petal_mat.set_shader_parameter("box_size", BOX)
	_petal_mat.set_shader_parameter("ground_y", ground_y)
	_petal_mat.set_shader_parameter("intensity", intensity)
	_petal_mat.set_shader_parameter("day_factor", day_factor)
	_petal_mat.set_shader_parameter("night_factor", night_factor)
	_petal_mat.set_shader_parameter("petal_color", petal_col)

	if night_factor > 0.25:
		if is_inside_tree():
			_fireflies.global_position = center
		else:
			_fireflies.position = center
		_fireflies.visible = true
		_firefly_mm.visible_instance_count = mini(FIREFLY_COUNT, maxi(1, roundi(float(FIREFLY_COUNT) * minf(intensity, 1.0))))
		_firefly_mat.set_shader_parameter("volume_center", center)
		_firefly_mat.set_shader_parameter("box_size", BOX)
		_firefly_mat.set_shader_parameter("ground_y", ground_y)
		_firefly_mat.set_shader_parameter("intensity", intensity)
		_firefly_mat.set_shader_parameter("night_factor", night_factor)
	else:
		_fireflies.visible = false
