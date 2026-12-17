class_name WeaponTrail
extends MeshInstance3D
## Rastro da lâmina: guarda as últimas posições (base e ponta) da arma e
## desenha uma fita que some aos poucos.

const MAX_POINTS := 14

var color := Color(1.0, 0.9, 0.8)
var _points: Array = []   # cada item: [base, ponta, idade]
var _mesh := ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	material_override = m
	global_transform = Transform3D.IDENTITY


## Chame todo quadro. active = a arma está golpeando agora.
func feed(base: Vector3, tip: Vector3, active: bool, delta: float) -> void:
	for p in _points:
		p[2] += delta
	while _points.size() > 0 and _points[0][2] > 0.16:
		_points.pop_front()
	if active:
		_points.append([base, tip, 0.0])
		while _points.size() > MAX_POINTS:
			_points.pop_front()
	_rebuild()


func _rebuild() -> void:
	_mesh.clear_surfaces()
	if _points.size() < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _points.size()
	for i in n:
		var p: Array = _points[i]
		var a := clampf(float(i) / (n - 1), 0.0, 1.0) * (1.0 - float(p[2]) / 0.16)
		var c := Color(color.r, color.g, color.b, a * 0.55)
		var c2 := Color(color.r, color.g, color.b, a * 0.1)
		_mesh.surface_set_color(c2)
		_mesh.surface_add_vertex(p[0])
		_mesh.surface_set_color(c)
		_mesh.surface_add_vertex(p[1])
	_mesh.surface_end()
