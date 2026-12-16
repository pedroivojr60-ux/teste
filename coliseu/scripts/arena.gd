class_name Arena
extends Node3D
## Constrói o coliseu sombrio por código: céu noturno, chão de pedra,
## muralhas de tijolo, torres góticas com janelas acesas, portões com
## grade de ferro, braseiros, tochas, estandartes rasgados e o público.

const RADIUS := 22.0
const WALL_H := 4.5
const SEGMENTS := 36
const TIERS := 6
const OUTER_R := RADIUS + 1.6 + TIERS * 1.5 + 0.5

const STONE := Color(0.3, 0.29, 0.31)
const STONE_2 := Color(0.26, 0.25, 0.28)
const MORTAR := Color(0.08, 0.075, 0.085)
const ROOF := Color(0.13, 0.21, 0.17)
const BANNER_RED := Color(0.36, 0.03, 0.04)
const FIRE := Color(1.0, 0.45, 0.12)
const FIRE_CORE := Color(1.0, 0.8, 0.35)
const WINDOW := Color(1.0, 0.58, 0.22)
const MOON_DIR := Vector3(0.45, 0.42, -0.79)

var gate_angles := [0.0, PI * 0.5, PI, PI * 1.5]
var crowd_material: ShaderMaterial
var excitement := 0.25
var fires: Array[Dictionary] = []

var brick: Material
var brick_2: Material
var brick_big: Material
var cobble: Material
var roof: Material
var iron: Material
var iron_dark: Material
var wood: Material
var window_glow: Material
var black: Material


func build() -> void:
	_materials()
	_environment()
	_floor()
	_podium_wall()
	_stands()
	_outer_wall()
	_towers()
	_distant_castle()
	_crowd()
	_gates()
	_lord_balcony()
	_banners()
	_sconces()
	_braziers()
	_props()
	_embers()


func gate_spawn(index: int) -> Vector3:
	var a: float = gate_angles[index % gate_angles.size()]
	return Vector3(sin(a), 0, cos(a)) * (RADIUS - 2.5) + Vector3(0, 0.3, 0)


func cheer(amount := 1.0) -> void:
	excitement = minf(1.0, excitement + amount)


func _process(delta: float) -> void:
	excitement = move_toward(excitement, 0.2, delta * 0.12)
	if crowd_material:
		crowd_material.set_shader_parameter("excitement", excitement)
	var t := Time.get_ticks_msec() * 0.001
	for f in fires:
		var l: OmniLight3D = f["light"]
		var base: float = f["energy"]
		var ph: float = f["phase"]
		var flick := sin(t * 9.0 + ph) * 0.08 + sin(t * 23.0 + ph * 2.0) * 0.06 + randf_range(-0.05, 0.05)
		l.light_energy = base * (1.0 + flick)
		var flame: Node3D = f["flame"]
		flame.scale = Vector3(1.0, 1.0 + flick * 2.5, 1.0)


# ---------------------------------------------------------------- Base

func _materials() -> void:
	brick = Game.mat(STONE, 0.0, 0.95, 0.0, Game.Pat.BRICK, MORTAR, 2.6, 0.45)
	brick_2 = Game.mat(STONE_2, 0.0, 0.95, 0.0, Game.Pat.BRICK, MORTAR, 2.6, 0.45)
	brick_big = Game.mat(Color(0.24, 0.23, 0.26), 0.0, 0.95, 0.0, Game.Pat.BRICK, MORTAR, 1.4, 0.3)
	cobble = Game.mat(Color(0.3, 0.27, 0.25), 0.0, 0.9, 0.0, Game.Pat.COBBLE, Color(0.07, 0.065, 0.06), 3.2)
	roof = Game.mat(ROOF, 0.0, 0.85, 0.0, Game.Pat.PLANKS, Color(0.04, 0.07, 0.05), 7.0)
	iron = Game.iron(0.3)
	iron_dark = Game.iron(0.18)
	wood = Game.mat(Color(0.22, 0.14, 0.08), 0.0, 0.9, 0.0, Game.Pat.PLANKS, Color(0.08, 0.05, 0.03), 6.0)
	window_glow = Game.glow(WINDOW, 2.2)
	black = Game.mat(Color(0.015, 0.012, 0.015))


func _environment() -> void:
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/night_sky.gdshader")
	sky_mat.set_shader_parameter("moon_dir", MOON_DIR)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.32, 0.5)
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.13, 0.08, 0.22)
	env.fog_density = 0.008
	env.fog_sky_affect = 0.15
	env.ssao_enabled = true
	env.ssao_intensity = 1.5
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.transform = Transform3D.IDENTITY.looking_at(-MOON_DIR, Vector3.UP)
	moon.light_color = Color(0.66, 0.64, 0.92)
	moon.light_energy = 0.55
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 70.0
	add_child(moon)


func _put(size: Vector3, m: Material, xform: Transform3D, collide := false) -> MeshInstance3D:
	var mi := Game.box(size, m)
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
	return mi


func _place(node: Node3D, xform: Transform3D) -> Node3D:
	node.transform = xform
	add_child(node)
	return node


func _ring(angle: float, radius: float, y: float) -> Transform3D:
	var pos := Vector3(sin(angle), 0, cos(angle)) * radius
	pos.y = y
	return Transform3D(Basis(Vector3.UP, angle), pos)


## Fogo: chama brilhante, partículas e luz que tremula.
func _fire(pos: Vector3, size: float, energy: float, light_range: float, light_offset := Vector3(0, 0.6, 0)) -> void:
	var flame := Node3D.new()
	flame.position = pos
	add_child(flame)
	var outer := Game.box(Vector3(0.22, 0.42, 0.22) * size, Game.glow(FIRE, 4.0), Vector3(0, 0.2 * size, 0))
	outer.rotation.y = 0.6
	flame.add_child(outer)
	flame.add_child(Game.box(Vector3(0.12, 0.3, 0.12) * size, Game.glow(FIRE_CORE, 6.0), Vector3(0, 0.14 * size, 0)))
	var p := CPUParticles3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.08, 0.08) * size
	bm.material = Game.glow(FIRE, 5.0)
	p.mesh = bm
	p.amount = 10
	p.lifetime = 0.7
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = 0.6 * size
	p.initial_velocity_max = 1.4 * size
	p.gravity = Vector3(0, 1.0, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.08 * size
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	flame.add_child(p)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.25)
	l.omni_range = light_range
	l.omni_attenuation = 1.4
	l.light_energy = energy
	l.position = pos + light_offset
	add_child(l)
	fires.append({"light": l, "energy": energy, "flame": flame, "phase": randf() * TAU})


# ---------------------------------------------------------------- Chão

func _floor() -> void:
	# piso em ladrilhos (deixa a iluminação de muitas tochas funcionar bem)
	var tile := 6.0
	var n := int(ceil((OUTER_R + 2.0) / tile))
	for ix in range(-n, n):
		for iz in range(-n, n):
			var c := Vector3((ix + 0.5) * tile, -0.25, (iz + 0.5) * tile)
			if Vector2(c.x, c.z).length() > OUTER_R + tile:
				continue
			_put(Vector3(tile, 0.5, tile), cobble, Transform3D(Basis.IDENTITY, c))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = OUTER_R + 4.0
	shape.height = 1.0
	cs.shape = shape
	body.position.y = -0.5
	body.add_child(cs)
	add_child(body)
	# manchas de terra e sangue seco
	for i in 34:
		var pos := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).limit_length(1.0) * (RADIUS - 2.0)
		var blood := i % 3 == 0
		var col := Color(0.16, 0.02, 0.02) if blood else Color(0.17, 0.14, 0.12)
		var patch := Game.cylinder(randf_range(0.5, 1.8) if blood else randf_range(1.0, 2.8), 0.02, Game.mat(col, 0.0, 0.6 if blood else 1.0), pos, 7)
		patch.position.y = 0.006 + i * 0.0002
		patch.rotation.y = randf() * TAU
		add_child(patch)
	# grade de ferro do esgoto no centro
	var grate := Node3D.new()
	add_child(grate)
	grate.add_child(Game.box(Vector3(2.0, 0.03, 2.0), black, Vector3(0, 0.003, 0)))
	for k in 7:
		grate.add_child(Game.box(Vector3(2.0, 0.05, 0.07), iron_dark, Vector3(0, 0.02, -0.9 + k * 0.3)))
		grate.add_child(Game.box(Vector3(0.07, 0.05, 2.0), iron_dark, Vector3(-0.9 + k * 0.3, 0.02, 0)))


# ---------------------------------------------------------------- Muros

func _podium_wall() -> void:
	var seg_w := TAU * (RADIUS + 0.5) / SEGMENTS * 1.04
	for i in SEGMENTS:
		var a := TAU * i / SEGMENTS
		_put(Vector3(seg_w, WALL_H, 1.0), brick if i % 2 == 0 else brick_2, _ring(a, RADIUS + 0.5, WALL_H * 0.5), true)
		_put(Vector3(seg_w, 0.3, 1.4), brick_big, _ring(a, RADIUS + 0.4, WALL_H + 0.15))
		# espetos de ferro no topo
		for k in 3:
			var sp := Game.cone(0.05, 0.4, iron_dark, Vector3.ZERO, 4)
			_place(sp, _ring(a + (k - 1) * 0.05, RADIUS - 0.15, WALL_H + 0.5))
		# contrafortes
		if i % 3 == 1:
			_put(Vector3(0.9, WALL_H + 0.4, 0.7), brick_big, _ring(a, RADIUS - 0.1, (WALL_H + 0.4) * 0.5), true)
			_place(Game.cone(0.62, 0.9, brick_big, Vector3.ZERO, 4), _ring(a, RADIUS - 0.1, WALL_H + 0.85))
	# parede invisível alta para ninguém pular para fora
	for i in SEGMENTS:
		var a := TAU * i / SEGMENTS
		var body := StaticBody3D.new()
		body.transform = _ring(a, RADIUS + 0.5, WALL_H + 4.0)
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
			_put(Vector3(seg_w, top, 1.5), brick if (i + k) % 2 == 0 else brick_2, _ring(a, r, top * 0.5))


func _outer_wall() -> void:
	var h := WALL_H + TIERS * 1.1 + 4.0
	var seg := TAU * OUTER_R / SEGMENTS * 1.04
	for i in SEGMENTS:
		var a := TAU * i / SEGMENTS
		_put(Vector3(seg, h, 1.2), brick_big, _ring(a, OUTER_R, h * 0.5))
		# janelas em arco: algumas acesas
		var lit := randf() < 0.45
		var xf := _ring(a, OUTER_R - 0.62, h - 2.4)
		_put(Vector3(0.7, 1.4, 0.06), window_glow if lit else black, xf)
		_put(Vector3(0.5, 0.25, 0.06), window_glow if lit else black, xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.8, 0)))
		_put(Vector3(0.06, 1.4, 0.08), iron_dark, xf)
		# ameias
		_put(Vector3(seg * 0.42, 1.0, 1.3), brick_big, _ring(a - 0.04, OUTER_R, h + 0.5))


func _towers() -> void:
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var r := OUTER_R + 1.2
		var base := Vector3(sin(a), 0, cos(a)) * r
		var h := randf_range(21.0, 27.0)
		var t := Node3D.new()
		t.position = base
		t.rotation.y = a
		add_child(t)
		t.add_child(Game.cylinder(2.6, h, brick_big, Vector3(0, h * 0.5, 0), 8))
		t.add_child(Game.cylinder(2.95, 0.5, brick, Vector3(0, h - 0.3, 0), 8))
		t.add_child(Game.cylinder(3.0, 6.5, roof, Vector3(0, h + 3.2, 0), 8, 0.0, 0.9, 0.0))
		t.add_child(Game.cone(0.08, 1.6, iron_dark, Vector3(0, h + 7.2, 0), 4))
		for w in 3:
			var lit := randf() < 0.6
			var wy := h - 3.5 - w * 5.5
			t.add_child(Game.box(Vector3(0.6, 1.2, 0.1), window_glow if lit else black, Vector3(0, wy, -2.57)))
			t.add_child(Game.box(Vector3(0.75, 0.12, 0.3), brick, Vector3(0, wy - 0.68, -2.55)))
		var ban := Game.extrude(Game.tattered(1.4, 5.0, 4, 0.4, i), 0.04, Game.cloth(BANNER_RED), Vector3(0, h - 1.5, -2.72))
		t.add_child(ban)
		t.add_child(Game.box(Vector3(0.3, 1.3, 0.05), Game.cloth(Color(0.06, 0.05, 0.06)), Vector3(0, h - 3.2, -2.76)))
		t.add_child(Game.box(Vector3(0.9, 0.25, 0.05), Game.cloth(Color(0.06, 0.05, 0.06)), Vector3(0, h - 2.9, -2.76)))


func _distant_castle() -> void:
	# silhuetas de castelo ao longe, para dar profundidade
	for i in 14:
		var a := randf() * TAU
		var r := randf_range(60.0, 90.0)
		var pos := Vector3(sin(a), 0, cos(a)) * r
		var h := randf_range(18.0, 40.0)
		var w := randf_range(4.0, 8.0)
		var t := Node3D.new()
		t.position = pos
		t.rotation.y = a
		add_child(t)
		if i % 3 == 0:
			t.add_child(Game.box(Vector3(w * 2.5, h * 0.6, w * 1.5), brick_big, Vector3(0, h * 0.3, 0)))
			t.add_child(Game.cylinder(w * 1.6, h * 0.35, roof, Vector3(0, h * 0.6 + h * 0.17, 0), 4, 0.0, 0.9, 0.0))
		else:
			t.add_child(Game.cylinder(w * 0.5, h, brick_big, Vector3(0, h * 0.5, 0), 8))
			t.add_child(Game.cylinder(w * 0.6, w * 1.3, roof, Vector3(0, h + w * 0.65, 0), 8, 0.0, 0.9, 0.0))
		for k in 4:
			if randf() < 0.55:
				t.add_child(Game.box(Vector3(0.9, 1.6, 0.3), window_glow, Vector3(randf_range(-0.3, 0.3) * w, h * randf_range(0.3, 0.9), -w * 0.5)))


# ---------------------------------------------------------------- Público

func _crowd() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
uniform float excitement = 0.25;
varying vec3 col;
float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
void vertex() {
	float id = float(INSTANCE_ID);
	float spd = 4.0 + mod(id, 3.0) * 1.5;
	float jump = max(0.0, sin(TIME * spd + id * 1.7));
	float on = step(0.35, h1(id) * excitement * 2.0);
	VERTEX.y += jump * 0.22 * on * excitement * 1.6;
	// braços levantados quando animados
	if (VERTEX.y > 0.55 && VERTEX.y < 0.8 && abs(VERTEX.x) > 0.23) {
		VERTEX.y += on * excitement * 0.35;
	}
	vec3 skin = vec3(0.55, 0.42, 0.34);
	bool hooded = h1(id + 3.1) < 0.45;
	vec3 head = hooded ? COLOR.rgb * 0.7 : skin;
	col = mix(COLOR.rgb, head, step(0.86, VERTEX.y));
}
void fragment() {
	float n = fract(sin(dot(floor(UV * 8.0), vec2(12.9898, 78.233))) * 43758.5453);
	ALBEDO = col * (0.85 + 0.3 * n);
	ROUGHNESS = 1.0;
}
"""
	crowd_material = ShaderMaterial.new()
	crowd_material.shader = shader

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3(0, 0.42, 0), Vector3(0.44, 0.74, 0.3))
	_add_box(st, Vector3(0, 0.98, 0), Vector3(0.24, 0.24, 0.24))
	_add_box(st, Vector3(0.27, 0.5, 0), Vector3(0.1, 0.5, 0.12))
	_add_box(st, Vector3(-0.27, 0.5, 0), Vector3(0.1, 0.5, 0.12))
	var person := st.commit()

	var palette := [Color(0.3, 0.05, 0.05), Color(0.12, 0.1, 0.12), Color(0.22, 0.16, 0.12),
		Color(0.4, 0.37, 0.32), Color(0.16, 0.14, 0.2), Color(0.2, 0.08, 0.1), Color(0.1, 0.12, 0.1)]
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	for k in TIERS:
		var r := RADIUS + 1.6 + k * 1.5
		var y := WALL_H + 0.1 + k * 1.1
		var n := int(TAU * r / 0.75)
		for i in n:
			if randf() > 0.7:
				continue
			var a := TAU * (i + randf() * 0.3) / n
			if absf(wrapf(a - PI, -PI, PI)) < 0.22 and k < 4:
				continue
			var pos := Vector3(sin(a), 0, cos(a)) * r
			pos.y = y
			var b := Basis(Vector3.UP, a + randf_range(-0.3, 0.3))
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
		var uv0 := Vector2(0, 0)
		var uv1 := Vector2(1, 0)
		var uv2 := Vector2(1, 1)
		var uv3 := Vector2(0, 1)
		var tri_n := (p1 - p0).cross(p2 - p0)
		var verts := [p0, p1, p2, p0, p2, p3]
		var uvs := [uv0, uv1, uv2, uv0, uv2, uv3]
		if tri_n.dot(nrm) >= 0.0:
			verts = [p0, p2, p1, p0, p3, p2]
			uvs = [uv0, uv2, uv1, uv0, uv3, uv2]
		for j in 6:
			st.set_normal(nrm)
			st.set_uv(uvs[j])
			st.add_vertex(verts[j])


# ---------------------------------------------------------------- Detalhes

func _gates() -> void:
	for a in gate_angles:
		var ang: float = a
		var g := Node3D.new()
		g.transform = _ring(ang, RADIUS - 0.05, 0.0)
		add_child(g)
		# interior escuro com brilho quente lá no fundo
		g.add_child(Game.box(Vector3(2.8, 3.4, 0.2), black, Vector3(0, 1.7, 0.1)))
		g.add_child(Game.box(Vector3(1.6, 1.2, 0.05), Game.glow(Color(0.6, 0.25, 0.08), 0.6), Vector3(0, 0.9, 0.05)))
		# arco ogival
		for sx in [-1.0, 1.0]:
			g.add_child(Game.box(Vector3(0.55, 3.0, 0.5), brick_big, Vector3(sx * 1.65, 1.5, -0.1)))
			var arch := Game.box(Vector3(0.5, 2.0, 0.5), brick_big, Vector3(sx * 0.85, 3.55, -0.1))
			arch.rotation.z = sx * 0.95
			g.add_child(arch)
		g.add_child(Game.box(Vector3(0.45, 0.55, 0.55), brick, Vector3(0, 4.35, -0.12)))
		g.add_child(Game.box(Vector3(0.22, 0.3, 0.1), Game.mat(Color(0.55, 0.5, 0.42)), Vector3(0, 4.3, -0.42)))
		g.add_child(Game.box(Vector3(0.08, 0.06, 0.04), black, Vector3(-0.05, 4.34, -0.47)))
		g.add_child(Game.box(Vector3(0.08, 0.06, 0.04), black, Vector3(0.05, 4.34, -0.47)))
		# grade levadiça
		for k in 7:
			g.add_child(Game.box(Vector3(0.07, 3.3, 0.07), iron_dark, Vector3(-1.2 + k * 0.4, 1.65, -0.05)))
		for k in 5:
			g.add_child(Game.box(Vector3(2.6, 0.07, 0.07), iron_dark, Vector3(0, 0.4 + k * 0.7, -0.08)))
		for k in 7:
			g.add_child(Game.cone(0.05, 0.18, iron_dark, Vector3(-1.2 + k * 0.4, -0.05, -0.05)))
		# lanternas dos lados
		for sx in [-1.0, 1.0]:
			var lp := Vector3(sx * 2.25, 2.4, -0.35)
			g.add_child(Game.box(Vector3(0.05, 0.05, 0.35), iron_dark, lp + Vector3(0, 0.25, 0.15)))
			g.add_child(Game.box(Vector3(0.22, 0.04, 0.22), iron_dark, lp + Vector3(0, 0.2, 0)))
			g.add_child(Game.box(Vector3(0.22, 0.04, 0.22), iron_dark, lp + Vector3(0, -0.2, 0)))
			g.add_child(Game.box(Vector3(0.14, 0.32, 0.14), Game.glow(WINDOW, 4.0), lp))
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.6, 0.3)
		l.omni_range = 7.0
		l.light_energy = 1.4
		g.add_child(l)
		l.position = Vector3(0, 2.6, -1.0)


func _lord_balcony() -> void:
	var a := PI
	var xf := _ring(a, RADIUS + 2.4, WALL_H + 1.3)
	var b := Node3D.new()
	b.transform = xf
	add_child(b)
	b.add_child(Game.box(Vector3(6.4, 0.3, 3.2), brick_big, Vector3.ZERO))
	for sx in [-1.0, 1.0]:
		for dz in [-1.3, 1.3]:
			b.add_child(Game.box(Vector3(0.4, 3.6, 0.4), brick, Vector3(sx * 2.9, 1.8, dz)))
	b.add_child(Game.cylinder(3.6, 2.6, roof, Vector3(0, 4.9, 0), 4, 0.0, 0.9, 0.0))
	b.add_child(Game.box(Vector3(6.6, 0.4, 3.6), brick_big, Vector3(0, 3.7, 0)))
	# trono negro
	var throne := Game.mat(Color(0.08, 0.06, 0.07), 0.3, 0.6)
	b.add_child(Game.box(Vector3(1.0, 0.6, 0.8), throne, Vector3(0, 0.45, 0.6)))
	b.add_child(Game.box(Vector3(1.0, 2.0, 0.2), throne, Vector3(0, 1.3, 1.0)))
	b.add_child(Game.box(Vector3(0.7, 0.6, 0.1), Game.cloth(BANNER_RED), Vector3(0, 1.5, 0.88)))
	for sx in [-1.0, 1.0]:
		b.add_child(Game.cone(0.08, 0.5, iron_dark, Vector3(sx * 0.45, 2.5, 1.0), 4))
	# panos vermelhos pendurados sobre o muro
	for k in 3:
		var drape := Game.extrude(Game.tattered(1.5, 3.2, 3, 0.25, 40 + k), 0.04, Game.cloth(BANNER_RED), Vector3(-1.9 + k * 1.9, -0.1, -2.5))
		b.add_child(drape)
		b.add_child(Game.box(Vector3(0.12, 1.6, 0.05), Game.cloth(Color(0.05, 0.04, 0.05)), Vector3(-1.9 + k * 1.9, -1.1, -2.53)))
		b.add_child(Game.box(Vector3(0.7, 0.12, 0.05), Game.cloth(Color(0.05, 0.04, 0.05)), Vector3(-1.9 + k * 1.9, -0.75, -2.53)))
	for sx in [-1.0, 1.0]:
		b.add_child(Game.cylinder(0.25, 0.3, iron_dark, Vector3(sx * 2.4, 0.45, -1.2), 6, 0.0, 0.9, 0.35))
	_fire(xf * Vector3(-2.4, 0.6, -1.2), 1.0, 1.6, 8.0)
	_fire(xf * Vector3(2.4, 0.6, -1.2), 1.0, 1.6, 8.0)


func _banners() -> void:
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		var dark_ban := i % 2 == 1
		var col := Color(0.07, 0.06, 0.07) if dark_ban else BANNER_RED
		var cross_col := BANNER_RED if dark_ban else Color(0.06, 0.05, 0.06)
		var xf := _ring(a, RADIUS - 0.05, WALL_H - 0.3)
		var b := Node3D.new()
		b.transform = xf
		add_child(b)
		b.add_child(Game.extrude(Game.tattered(1.1, 2.8, 3, 0.3, i), 0.03, Game.cloth(col), Vector3(0, 0, -0.02)))
		b.add_child(Game.box(Vector3(1.3, 0.07, 0.07), iron_dark, Vector3(0, 0.03, -0.05)))
		b.add_child(Game.box(Vector3(0.14, 1.3, 0.03), Game.cloth(cross_col), Vector3(0, -1.0, -0.04)))
		b.add_child(Game.box(Vector3(0.6, 0.14, 0.03), Game.cloth(cross_col), Vector3(0, -0.7, -0.04)))


func _sconces() -> void:
	for i in 12:
		var a := TAU * (i + 0.0) / 12.0 + 0.13
		if i % 3 == 0:
			continue   # perto dos portões já há lanternas
		var xf := _ring(a, RADIUS - 0.05, 3.0)
		var s := Node3D.new()
		s.transform = xf
		add_child(s)
		s.add_child(Game.box(Vector3(0.12, 0.3, 0.1), iron_dark, Vector3(0, -0.1, -0.03)))
		var arm := Game.box(Vector3(0.06, 0.06, 0.4), iron_dark, Vector3(0, 0.0, -0.2))
		arm.rotation.x = -0.5
		s.add_child(arm)
		s.add_child(Game.cylinder(0.08, 0.16, iron_dark, Vector3(0, 0.12, -0.38), 6, 0.0, 0.9, 0.12))
		_fire(xf * Vector3(0, 0.2, -0.38), 0.8, 1.5, 9.0, xf.basis * Vector3(0, 0.4, -0.6))


func _braziers() -> void:
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var pos := Vector3(sin(a), 0, cos(a)) * (RADIUS - 3.4)
		var b := Node3D.new()
		b.position = pos
		add_child(b)
		for k in 3:
			var la := TAU * k / 3.0
			var leg := Game.box(Vector3(0.07, 1.0, 0.07), iron_dark, Vector3(sin(la) * 0.3, 0.45, cos(la) * 0.3))
			leg.rotation = Vector3(cos(la) * 0.25, 0, -sin(la) * 0.25)
			b.add_child(leg)
		b.add_child(Game.cylinder(0.32, 0.35, iron, Vector3(0, 1.05, 0), 8, 0.0, 0.9, 0.55))
		b.add_child(Game.cylinder(0.58, 0.06, iron_dark, Vector3(0, 1.24, 0), 8))
		b.add_child(Game.box(Vector3(0.5, 0.1, 0.5), Game.glow(Color(0.8, 0.2, 0.05), 3.0), Vector3(0, 1.24, 0)))
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.5
		shape.height = 1.3
		cs.shape = shape
		cs.position.y = 0.65
		body.add_child(cs)
		b.add_child(body)
		_fire(pos + Vector3(0, 1.25, 0), 2.0, 2.6, 12.0, Vector3(0, 1.2, 0))


func _props() -> void:
	var bone := Game.mat(Color(0.62, 0.58, 0.5))
	for i in 12:
		var a := TAU * (i + 0.3) / 12.0 + randf_range(-0.04, 0.04)
		var pos := Vector3(sin(a), 0, cos(a)) * (RADIUS - 0.9)
		match i % 4:
			0:
				var crate := Game.box(Vector3(0.9, 0.9, 0.9), wood, pos + Vector3(0, 0.45, 0))
				crate.rotation.y = randf() * TAU
				add_child(crate)
				add_child(Game.box(Vector3(0.6, 0.6, 0.6), wood, pos + Vector3(0.2, 1.2, 0.1)))
			1:
				add_child(Game.cylinder(0.4, 1.0, wood, pos + Vector3(0, 0.5, 0), 8))
				add_child(Game.cylinder(0.42, 0.06, iron_dark, pos + Vector3(0, 0.25, 0), 8))
				add_child(Game.cylinder(0.42, 0.06, iron_dark, pos + Vector3(0, 0.78, 0), 8))
			2:
				var rack := Node3D.new()
				rack.position = pos
				rack.rotation.y = a
				add_child(rack)
				rack.add_child(Game.box(Vector3(1.8, 0.1, 0.1), wood, Vector3(0, 1.2, 0)))
				rack.add_child(Game.box(Vector3(0.1, 1.3, 0.1), wood, Vector3(-0.85, 0.65, 0)))
				rack.add_child(Game.box(Vector3(0.1, 1.3, 0.1), wood, Vector3(0.85, 0.65, 0)))
				var ids := ["espada_longa", "machado_guerra", "maca", "martelo"]
				for j in 3:
					var w := Weapons.build_mesh(ids[(i + j) % ids.size()])
					w.position = Vector3(-0.5 + j * 0.5, 0.3, 0.1)
					w.rotation.z = 0.12
					rack.add_child(w)
			3:
				# pilha de crânios
				for k in 7:
					var sk := Node3D.new()
					sk.position = pos + Vector3(randf_range(-0.4, 0.4), 0.1 + (0.2 if k > 4 else 0.0), randf_range(-0.3, 0.3))
					sk.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.2, 0.2))
					add_child(sk)
					sk.add_child(Game.box(Vector3(0.2, 0.2, 0.22), bone, Vector3.ZERO))
					sk.add_child(Game.box(Vector3(0.05, 0.05, 0.02), black, Vector3(-0.045, 0.02, -0.11)))
					sk.add_child(Game.box(Vector3(0.05, 0.05, 0.02), black, Vector3(0.045, 0.02, -0.11)))
					sk.add_child(Game.box(Vector3(0.12, 0.06, 0.14), bone, Vector3(0, -0.11, -0.03)))
	# correntes penduradas no muro
	for i in 8:
		var a := TAU * (i + 0.7) / 8.0
		var xf := _ring(a, RADIUS - 0.08, WALL_H - 0.2)
		for k in 8:
			var link := Game.box(Vector3(0.05, 0.12, 0.03), iron_dark, Vector3.ZERO)
			link.transform = xf * Transform3D(Basis(Vector3.UP, (k % 2) * PI * 0.5), Vector3(0, -k * 0.11, -0.05))
			add_child(link)


func _embers() -> void:
	var p := CPUParticles3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.04, 0.04, 0.04)
	bm.material = Game.glow(Color(1.0, 0.5, 0.15), 6.0)
	p.mesh = bm
	p.amount = 140
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(RADIUS, 1.0, RADIUS)
	p.direction = Vector3.UP
	p.spread = 40.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0.15, 0.25, 0.0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.2, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	p.position = Vector3(0, 1.0, 0)
	add_child(p)
