class_name Arena
extends Node3D
## Constrói o coliseu inteiro por código: chão de areia, muro do pódio,
## arquibancadas com público animado, portões, camarote, bandeiras e tochas.

const RADIUS := 22.0
const WALL_H := 4.5
const SEGMENTS := 36
const TIERS := 6

const SAND := Color(0.7, 0.58, 0.4)
const STONE := Color(0.62, 0.57, 0.5)
const STONE_2 := Color(0.56, 0.51, 0.45)
const STONE_DARK := Color(0.42, 0.38, 0.33)
const WOOD_DARK := Color(0.3, 0.2, 0.12)
const RED := Color(0.62, 0.1, 0.1)
const GOLD := Color(0.86, 0.66, 0.22)

var gate_angles := [0.0, PI * 0.5, PI, PI * 1.5]
var crowd_material: ShaderMaterial
var excitement := 0.25
var torches: Array[OmniLight3D] = []


func build() -> void:
	_environment()
	_floor()
	_podium_wall()
	_stands()
	_crowd()
	_gates()
	_emperor_box()
	_banners()
	_torches()
	_props()


func gate_spawn(index: int) -> Vector3:
	var a: float = gate_angles[index % gate_angles.size()]
	return Vector3(sin(a), 0, cos(a)) * (RADIUS - 2.5) + Vector3(0, 0.3, 0)


func cheer(amount := 1.0) -> void:
	excitement = minf(1.0, excitement + amount)


func _process(delta: float) -> void:
	excitement = move_toward(excitement, 0.2, delta * 0.12)
	if crowd_material:
		crowd_material.set_shader_parameter("excitement", excitement)
	for l in torches:
		l.light_energy = 1.3 + randf_range(-0.25, 0.25)


# ---------------------------------------------------------------- Partes

func _environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.28, 0.45, 0.75)
	sky_mat.sky_horizon_color = Color(0.86, 0.76, 0.62)
	sky_mat.ground_bottom_color = Color(0.25, 0.22, 0.2)
	sky_mat.ground_horizon_color = Color(0.86, 0.76, 0.62)
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.fog_enabled = true
	env.fog_light_color = Color(0.82, 0.74, 0.62)
	env.fog_density = 0.004
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_color = Color(1.0, 0.9, 0.76)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)


func _static_box(size: Vector3, color: Color, xform: Transform3D, collide := true) -> void:
	var mi := Game.box(size, color)
	mi.transform = xform
	add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		body.transform = xform
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		add_child(body)


func _ring_xform(angle: float, radius: float, y: float) -> Transform3D:
	var pos := Vector3(sin(angle), 0, cos(angle)) * radius
	pos.y = y
	return Transform3D(Basis(Vector3.UP, angle), pos)


func _floor() -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = RADIUS + 12.0
	cm.bottom_radius = RADIUS + 12.0
	cm.height = 1.0
	cm.radial_segments = 28
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = Game.mat(SAND)
	mi.position.y = -0.5
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = RADIUS + 12.0
	shape.height = 1.0
	cs.shape = shape
	body.position.y = -0.5
	body.add_child(cs)
	add_child(body)
	# manchas na areia para quebrar a monotonia
	for i in 40:
		var patch := Game.cylinder(randf_range(0.6, 2.2), 0.02, SAND.darkened(randf_range(0.04, 0.12)),
			Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).limit_length(1.0) * (RADIUS - 3.0), 7)
		patch.position.y = 0.005
		patch.rotation.y = randf() * TAU
		add_child(patch)


func _podium_wall() -> void:
	var seg_w := TAU * (RADIUS + 0.5) / SEGMENTS * 1.04
	for i in SEGMENTS:
		var a := TAU * i / SEGMENTS
		var col := STONE if i % 2 == 0 else STONE_2
		_static_box(Vector3(seg_w, WALL_H, 1.0), col, _ring_xform(a, RADIUS + 0.5, WALL_H * 0.5))
		# borda do topo
		_static_box(Vector3(seg_w, 0.3, 1.3), STONE_DARK, _ring_xform(a, RADIUS + 0.4, WALL_H + 0.15), false)
	# parede invisível alta para ninguém pular para fora
	for i in SEGMENTS:
		var a := TAU * i / SEGMENTS
		var body := StaticBody3D.new()
		body.transform = _ring_xform(a, RADIUS + 0.5, WALL_H + 4.0)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(seg_w, 8.0, 1.0)
		cs.shape = bs
		body.add_child(cs)
		add_child(body)


func _stands() -> void:
	for k in TIERS:
		var r := RADIUS + 1.6 + k * 1.5
		var top := WALL_H + 0.1 + k * 1.1
		var seg_w := TAU * (r + 0.75) / SEGMENTS * 1.06
		for i in SEGMENTS:
			var a := TAU * i / SEGMENTS
			var col := STONE if (i + k) % 2 == 0 else STONE_2
			_static_box(Vector3(seg_w, top, 1.5), col, _ring_xform(a, r, top * 0.5), false)
	# muro externo com arcos
	var outer_r := RADIUS + 1.6 + TIERS * 1.5 + 0.5
	var outer_h := WALL_H + TIERS * 1.1 + 3.5
	var seg := TAU * outer_r / SEGMENTS * 1.04
	for i in SEGMENTS:
		var a := TAU * i / SEGMENTS
		_static_box(Vector3(seg, outer_h, 1.2), STONE_2, _ring_xform(a, outer_r, outer_h * 0.5), false)
		_static_box(Vector3(seg * 0.45, 2.2, 1.25), Color(0.12, 0.1, 0.09), _ring_xform(a, outer_r - 0.03, outer_h - 2.0), false)
		if i % 2 == 0:
			_static_box(Vector3(seg * 0.4, 1.0, 1.2), STONE, _ring_xform(a, outer_r, outer_h + 0.5), false)


func _crowd() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
uniform float excitement = 0.25;
varying vec3 col;
void vertex() {
	float id = float(INSTANCE_ID);
	float spd = 4.0 + mod(id, 3.0) * 1.5;
	float jump = max(0.0, sin(TIME * spd + id * 1.7));
	float on = step(0.35, fract(sin(id * 12.9898) * 43758.5453) * excitement * 2.0);
	VERTEX.y += jump * 0.22 * on * excitement * 1.6;
	vec3 skin = vec3(0.85, 0.66, 0.5);
	col = mix(COLOR.rgb, skin, step(0.86, VERTEX.y));
}
void fragment() {
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
"""
	crowd_material = ShaderMaterial.new()
	crowd_material.shader = shader

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3(0, 0.42, 0), Vector3(0.44, 0.74, 0.3))
	_add_box(st, Vector3(0, 0.98, 0), Vector3(0.24, 0.24, 0.24))
	var person := st.commit()

	var palette := [Color(0.62, 0.12, 0.1), Color(0.18, 0.28, 0.55), Color(0.82, 0.78, 0.66),
		Color(0.35, 0.45, 0.2), Color(0.5, 0.32, 0.18), Color(0.55, 0.45, 0.65), Color(0.85, 0.6, 0.2)]
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	for k in TIERS:
		var r := RADIUS + 1.6 + k * 1.5
		var y := WALL_H + 0.1 + k * 1.1
		var n := int(TAU * r / 0.75)
		for i in n:
			if randf() > 0.72:
				continue
			var a := TAU * (i + randf() * 0.3) / n
			# deixa vazio o espaço do camarote
			if absf(wrapf(a - PI, -PI, PI)) < 0.22 and k < 4:
				continue
			var pos := Vector3(sin(a), 0, cos(a)) * r
			pos.y = y
			var b := Basis(Vector3.UP, a + PI + randf_range(-0.3, 0.3))
			xforms.append(Transform3D(b, pos))
			colors.append(palette[randi() % palette.size()])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = person
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = crowd_material
	add_child(mmi)


func _add_box(st: SurfaceTool, c: Vector3, s: Vector3) -> void:
	var h := s * 0.5
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)],
		[Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
	]
	for f in faces:
		var nrm: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var center := c + nrm * h
		var su := u * h
		var sv := v * h
		var p0 := center - su - sv
		var p1 := center + su - sv
		var p2 := center + su + sv
		var p3 := center - su + sv
		# garante a ordem correta dos vértices (sentido horário visto de fora)
		var tri_n := (p1 - p0).cross(p2 - p0)
		var verts := [p0, p1, p2, p0, p2, p3] if tri_n.dot(nrm) < 0.0 else [p0, p2, p1, p0, p3, p2]
		for p in verts:
			st.set_normal(nrm)
			st.add_vertex(p)


func _gates() -> void:
	for a in gate_angles:
		var ang: float = a
		# moldura de pedra e porta de madeira
		_static_box(Vector3(3.6, 0.6, 1.4), STONE_DARK, _ring_xform(ang, RADIUS + 0.2, 3.6), false)
		_static_box(Vector3(0.5, 3.4, 1.4), STONE_DARK, _ring_xform(ang + 0.075, RADIUS + 0.2, 1.7), false)
		_static_box(Vector3(0.5, 3.4, 1.4), STONE_DARK, _ring_xform(ang - 0.075, RADIUS + 0.2, 1.7), false)
		_static_box(Vector3(2.8, 3.3, 0.3), WOOD_DARK, _ring_xform(ang, RADIUS - 0.05, 1.65), false)
		for j in 4:
			_static_box(Vector3(2.7, 0.08, 0.34), Color(0.2, 0.2, 0.22), _ring_xform(ang, RADIUS - 0.06, 0.5 + j * 0.85), false)


func _emperor_box() -> void:
	var a := PI
	var r := RADIUS + 2.4
	var xf := _ring_xform(a, r, WALL_H + 1.2 + 0.1)
	_static_box(Vector3(6.0, 0.2, 3.0), STONE_DARK, xf, false)
	for side in [-1.0, 1.0]:
		for depth in [-1.2, 1.2]:
			var p := xf * Vector3(side * 2.7, 1.6, depth)
			_static_box(Vector3(0.35, 3.2, 0.35), Color(0.9, 0.86, 0.78), Transform3D(xf.basis, p), false)
	_static_box(Vector3(6.4, 0.25, 3.4), RED, Transform3D(xf.basis, xf * Vector3(0, 3.3, 0)), false)
	_static_box(Vector3(6.6, 0.3, 0.2), GOLD, Transform3D(xf.basis, xf * Vector3(0, 3.1, -1.7)), false)
	_static_box(Vector3(1.0, 1.4, 0.8), GOLD, Transform3D(xf.basis, xf * Vector3(0, 0.8, 0.6)), false)
	_static_box(Vector3(5.0, 2.6, 0.12), RED, Transform3D(xf.basis, xf * Vector3(0, -1.4, -2.45)), false)
	_static_box(Vector3(5.2, 0.15, 0.16), GOLD, Transform3D(xf.basis, xf * Vector3(0, -0.15, -2.46)), false)


func _banners() -> void:
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		var col := RED if i % 2 == 0 else Color(0.15, 0.25, 0.5)
		_static_box(Vector3(1.1, 2.0, 0.05), col, _ring_xform(a, RADIUS - 0.03, 3.2), false)
		_static_box(Vector3(1.2, 0.1, 0.07), GOLD, _ring_xform(a, RADIUS - 0.04, 4.2), false)
		_static_box(Vector3(0.4, 0.4, 0.06), GOLD, _ring_xform(a, RADIUS - 0.06, 3.3), false)


func _torches() -> void:
	for i in 8:
		var a := TAU * (i + 0.25) / 8.0
		var pos := Vector3(sin(a), 0, cos(a)) * (RADIUS - 0.1)
		pos.y = WALL_H + 0.3
		add_child(Game.cylinder(0.05, 0.8, WOOD_DARK, pos + Vector3(0, 0.3, 0)))
		var flame := Game.box(Vector3(0.18, 0.28, 0.18), Color(1.0, 0.55, 0.15), pos + Vector3(0, 0.8, 0))
		flame.material_override = Game.mat(Color(1.0, 0.55, 0.15), 0.0, 1.0, 4.0)
		add_child(flame)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.3)
		l.omni_range = 9.0
		l.light_energy = 1.3
		l.position = pos + Vector3(0, 1.0, 0) - pos.normalized() * 0.6
		add_child(l)
		torches.append(l)


func _props() -> void:
	# suportes de armas, barris e caixotes encostados no muro
	for i in 10:
		var a := TAU * (i + 0.37) / 10.0 + randf_range(-0.05, 0.05)
		var pos := Vector3(sin(a), 0, cos(a)) * (RADIUS - 1.0)
		if i % 3 == 0:
			var crate := Game.box(Vector3(0.9, 0.9, 0.9), Color(0.55, 0.4, 0.22), pos + Vector3(0, 0.45, 0))
			crate.rotation.y = randf() * TAU
			add_child(crate)
		elif i % 3 == 1:
			add_child(Game.cylinder(0.4, 1.0, Color(0.45, 0.3, 0.16), pos + Vector3(0, 0.5, 0), 8))
			add_child(Game.cylinder(0.42, 0.08, Color(0.25, 0.25, 0.27), pos + Vector3(0, 0.8, 0), 8))
		else:
			var rack := Node3D.new()
			rack.position = pos
			rack.rotation.y = a
			add_child(rack)
			rack.add_child(Game.box(Vector3(1.8, 0.1, 0.1), Color(0.4, 0.27, 0.15), Vector3(0, 1.2, 0)))
			rack.add_child(Game.box(Vector3(0.1, 1.3, 0.1), Color(0.4, 0.27, 0.15), Vector3(-0.85, 0.65, 0)))
			rack.add_child(Game.box(Vector3(0.1, 1.3, 0.1), Color(0.4, 0.27, 0.15), Vector3(0.85, 0.65, 0)))
			var ids := ["espada_longa", "machado_guerra", "maca"]
			for j in 3:
				var w := Weapons.build_mesh(ids[j])
				w.position = Vector3(-0.5 + j * 0.5, 0.3, 0.1)
				w.rotation.z = 0.12
				rack.add_child(w)
