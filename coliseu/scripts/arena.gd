class_name Arena
extends Node3D
## O coliseu. A construção (muros, arquibancadas, fachada, camarote, toldos,
## colinas) é um modelo low-poly feito no Blender (tools/blender/coliseu.py).
## Aqui ficam a luz, o céu, as colisões, o público, as grades dos portões,
## o fogo e os detalhes espalhados pela areia.

const RADIUS := 22.0
const WALL_H := 4.5
const WALL_T := 1.2
const ROWS := 10
const ROW_RISE := 0.75
const ROW_DEPTH := 1.05
const CAVEA_R0 := RADIUS + WALL_T + 0.6
const CAVEA_Z0 := WALL_H + 0.3
const GATES_DEG := [0.0, 90.0, 180.0, 270.0]   # 180 = camarote do imperador
const GATE_W := 3.4
const GATE_H := 3.8

const SUN_DIR := Vector3(-0.55, -0.62, 0.56)   # de onde a luz vem (invertido)
const FIRE := Color(1.0, 0.5, 0.15)
const FIRE_CORE := Color(1.0, 0.82, 0.4)
const IRON := Color(0.17, 0.17, 0.19)
const WOOD := Color(0.42, 0.27, 0.16)
const RED := Color(0.62, 0.1, 0.08)
const GOLD := Color(0.85, 0.62, 0.22)
const CREAM := Color(0.9, 0.84, 0.7)

var gate_angles := [0.0, PI * 0.5, PI, PI * 1.5]
var crowd_material: ShaderMaterial
var excitement := 0.25
var fires: Array[Dictionary] = []
var _flat := {}


func build() -> void:
	_environment()
	_structure()
	_collisions()
	_crowd()
	_gates()
	_banners()
	_braziers()
	_props()
	_dust()


## Ponto no mesmo sistema de ângulos do modelo do Blender (graus).
static func polar(deg: float, r: float, y := 0.0) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(sin(a) * r, y, -cos(a) * r)


## Transformação "de frente para o centro" num ângulo do anel.
static func ring_xf(deg: float, r: float, y := 0.0) -> Transform3D:
	var pos := polar(deg, r, y)
	var b := Basis.looking_at(Vector3(-pos.x, 0, -pos.z).normalized(), Vector3.UP)
	return Transform3D(b, pos)


## Posição de entrada pelo portão `index`. `slot` espalha quem entra pelo
## mesmo portão (lado a lado e em fila), para ninguém nascer em cima de ninguém.
func gate_spawn(index: int, slot := 0) -> Vector3:
	var deg: float = GATES_DEG[index % GATES_DEG.size()]
	var side := (slot % 3 - 1) * 1.3
	var row := float(slot / 3) * 1.4
	var a := deg_to_rad(deg)
	var lateral := Vector3(cos(a), 0, sin(a))
	return polar(deg, RADIUS - 2.5 - row, 0.05) + lateral * side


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
		var flick := sin(t * 9.0 + ph) * 0.08 + sin(t * 23.0 + ph * 2.0) * 0.06 + randf_range(-0.04, 0.04)
		l.light_energy = base * (1.0 + flick)
		var flame: Node3D = f["flame"]
		flame.scale = Vector3(1.0, 1.0 + flick * 2.5, 1.0)


# ---------------------------------------------------------------- Materiais

## Material liso (estilo low-poly): cor sólida, sem textura.
func flat(color: Color, roughness := 0.85, metallic := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), roughness, metallic]
	if _flat.has(key):
		return _flat[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	_flat[key] = m
	return m


func glow(color: Color, energy := 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _box(size: Vector3, m: Material, xf: Transform3D, parent: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.transform = xf
	parent.add_child(mi)
	return mi


func _cyl(r: float, h: float, m: Material, xf: Transform3D, seg := 8, r_top := -1.0, parent: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r if r_top < 0.0 else r_top
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.transform = xf
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- Céu e luz

func _environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.24, 0.42, 0.74)
	sky_mat.sky_horizon_color = Color(0.72, 0.76, 0.82)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.3, 0.32, 0.25)
	sky_mat.ground_horizon_color = Color(0.7, 0.72, 0.74)
	sky_mat.sun_angle_max = 12.0
	sky_mat.sun_curve = 0.08
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.ambient_light_color = Color(0.86, 0.78, 0.7)
	env.ambient_light_sky_contribution = 0.55   # sombras menos azuladas
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.75, 0.82)
	env.fog_density = 0.0028
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.4
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.2
	env.ssao_power = 1.4
	env.ssil_enabled = true
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.transform = Transform3D.IDENTITY.looking_at(SUN_DIR, Vector3.UP)
	sun.light_color = Color(1.0, 0.9, 0.76)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.5
	add_child(sun)


# ---------------------------------------------------------------- Construção

func _structure() -> void:
	var scene: Node3D = (load("res://assets/coliseu/coliseu.glb") as PackedScene).instantiate()
	add_child(scene)
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for si in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(si)
			if src is StandardMaterial3D:
				var d: StandardMaterial3D = src.duplicate()
				d.vertex_color_use_as_albedo = true
				d.metallic = 0.0
				d.metallic_specular = 0.3
				# lona e grama não refletem; areia tem um pouco de brilho
				if String(mi.name).ends_with("creme") or String(mi.name).ends_with("vermelho"):
					d.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.set_surface_override_material(si, d)
		# as colinas e a fachada externa não precisam projetar sombra longe
		if String(mi.name).ends_with("grama"):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _collisions() -> void:
	# chão
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := WorldBoundaryShape3D.new()
	cs.shape = shape
	floor_body.add_child(cs)
	add_child(floor_body)
	# muro do pódio (fechado, inclusive nos portões, e alto: ninguém sai)
	var n := 48
	var seg_w := TAU * (RADIUS + 0.6) / n * 1.05
	for i in n:
		var deg := 360.0 * i / n
		var body := StaticBody3D.new()
		body.transform = ring_xf(deg, RADIUS + 0.6, 6.0)
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(seg_w, 12.0, 1.2)
		c.shape = b
		body.add_child(c)
		add_child(body)


# ---------------------------------------------------------------- Público

func _crowd() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_back;
uniform float excitement = 0.25;
varying vec3 col;
float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
void vertex() {
	float id = float(INSTANCE_ID);
	float spd = 4.0 + mod(id, 3.0) * 1.6;
	float on = step(0.4, h1(id) * excitement * 2.2);
	float jump = max(0.0, sin(TIME * spd + id * 1.7));
	// levanta do assento e pula quando o público se anima
	VERTEX.y += (0.12 + jump * 0.18) * on * excitement;
	// braços (marcados com UV.x > 0.5) sobem quando animados
	if (UV.x > 0.5 && VERTEX.y > 0.5) {
		VERTEX.y += on * excitement * (0.45 + 0.1 * sin(TIME * spd + id));
	}
	vec3 skin = mix(vec3(0.86, 0.66, 0.5), vec3(0.45, 0.3, 0.2), h1(id + 9.0));
	vec3 hair = mix(vec3(0.12, 0.08, 0.05), vec3(0.55, 0.42, 0.25), h1(id + 4.0));
	// UV.y: 0 = roupa, 1 = pele, 2 = cabelo/capuz
	col = UV.y < 0.5 ? COLOR.rgb : (UV.y < 1.5 ? skin : (h1(id + 2.0) < 0.3 ? COLOR.rgb * 0.8 : hair));
}
void fragment() {
	ALBEDO = col;
	ROUGHNESS = 0.9;
}
"""
	crowd_material = ShaderMaterial.new()
	crowd_material.shader = shader

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# pessoa sentada, olhando para -Z (UV.y marca a parte: roupa/pele/cabelo)
	_add_box(st, Vector3(0, 0.62, 0.02), Vector3(0.4, 0.52, 0.24), 0.0)          # tronco
	_add_box(st, Vector3(0, 0.98, 0.0), Vector3(0.2, 0.22, 0.21), 1.0)           # cabeça
	_add_box(st, Vector3(0, 1.08, 0.03), Vector3(0.22, 0.08, 0.22), 2.0)         # cabelo
	_add_box(st, Vector3(0, 0.33, -0.16), Vector3(0.36, 0.14, 0.44), 0.0)        # coxas
	_add_box(st, Vector3(0, 0.14, -0.34), Vector3(0.34, 0.3, 0.12), 0.0)         # canelas
	_add_box(st, Vector3(0.25, 0.62, -0.04), Vector3(0.1, 0.44, 0.12), 0.0, 1.0)  # braço dir.
	_add_box(st, Vector3(-0.25, 0.62, -0.04), Vector3(0.1, 0.44, 0.12), 0.0, 1.0) # braço esq.
	var person := st.commit()

	var palette := [Color(0.55, 0.16, 0.12), Color(0.78, 0.72, 0.6), Color(0.34, 0.38, 0.48), Color(0.48, 0.4, 0.3),
		Color(0.36, 0.42, 0.3), Color(0.62, 0.5, 0.26), Color(0.4, 0.3, 0.36), Color(0.84, 0.82, 0.76),
		Color(0.5, 0.32, 0.2), Color(0.26, 0.25, 0.27), Color(0.62, 0.58, 0.5), Color(0.42, 0.34, 0.26)]
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	for k in ROWS:
		var r := CAVEA_R0 + k * ROW_DEPTH + 0.42
		var y := CAVEA_Z0 + (k + 1) * ROW_RISE
		var n := int(TAU * r / 0.62)
		for i in n:
			var deg := 360.0 * (i + randf_range(-0.15, 0.15)) / n
			if randf() > 0.78:
				continue
			# escadarias e vomitórios ficam livres
			var stair := fmod(deg - 11.25 + 360.0, 22.5)
			if stair < 2.1 or stair > 20.4:
				continue
			if k >= 3 and k <= 6 and fmod(deg - 22.5 + 360.0, 45.0) < 3.2 or (k >= 3 and k <= 6 and fmod(deg - 22.5 + 360.0, 45.0) > 41.8):
				continue
			var xf := ring_xf(deg, r, y)
			xf.basis = xf.basis * Basis(Vector3.UP, randf_range(-0.25, 0.25))
			xf.basis = xf.basis.scaled(Vector3.ONE * randf_range(0.92, 1.06))
			xforms.append(xf)
			colors.append((palette[randi() % palette.size()] as Color) * randf_range(0.85, 1.05))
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


func _add_box(st: SurfaceTool, c: Vector3, s: Vector3, part: float, arm := 0.0) -> void:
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
		var verts := [p0, p1, p2, p0, p2, p3]
		if (p1 - p0).cross(p2 - p0).dot(nrm) >= 0.0:
			verts = [p0, p2, p1, p0, p3, p2]
		for j in 6:
			st.set_normal(nrm)
			st.set_uv(Vector2(arm, part))
			st.add_vertex(verts[j])


# ---------------------------------------------------------------- Portões

func _gates() -> void:
	var iron := flat(IRON, 0.55, 0.4)
	for deg in GATES_DEG:
		var g := Node3D.new()
		g.transform = ring_xf(deg, RADIUS + 0.35)
		add_child(g)
		# grade levadiça (meio levantada no portão do imperador)
		var lift := 2.6 if deg == 180.0 else 0.0
		for k in 9:
			var x := -GATE_W * 0.5 + 0.2 + k * (GATE_W - 0.4) / 8.0
			_box(Vector3(0.08, GATE_H, 0.08), iron, Transform3D(Basis.IDENTITY, Vector3(x, GATE_H * 0.5 + lift, 0)), g)
			_cyl(0.06, 0.2, iron, Transform3D(Basis.IDENTITY.rotated(Vector3.RIGHT, PI), Vector3(x, lift - 0.08, 0)), 4, 0.0, g)
		for k in 6:
			_box(Vector3(GATE_W, 0.08, 0.08), iron, Transform3D(Basis.IDENTITY, Vector3(0, 0.35 + k * 0.62 + lift, -0.04)), g)
		# tochas dos lados
		for sx in [-1.0, 1.0]:
			var tp := Vector3(sx * (GATE_W * 0.5 + 1.15), 3.0, -0.25)
			_box(Vector3(0.14, 0.32, 0.1), iron, Transform3D(Basis.IDENTITY, tp + Vector3(0, -0.2, 0.15)), g)
			var arm := _box(Vector3(0.06, 0.06, 0.38), iron, Transform3D(Basis.IDENTITY.rotated(Vector3.RIGHT, -0.5), tp + Vector3(0, -0.05, -0.02)), g)
			arm.name = "braco"
			_cyl(0.09, 0.22, flat(WOOD), Transform3D(Basis.IDENTITY, tp + Vector3(0, 0.1, -0.18)), 6, 0.11, g)
			_fire(g.transform * (tp + Vector3(0, 0.22, -0.18)), 0.75, 1.2, 7.0, g.transform.basis * Vector3(0, 0.3, -0.5))


## Fogo: chama brilhante, partículas e luz que tremula.
func _fire(pos: Vector3, size: float, energy: float, light_range: float, light_offset := Vector3(0, 0.6, 0)) -> void:
	var flame := Node3D.new()
	flame.position = pos
	add_child(flame)
	var outer := _box(Vector3(0.22, 0.42, 0.22) * size, glow(FIRE, 4.0), Transform3D(Basis(Vector3.UP, 0.6), Vector3(0, 0.2 * size, 0)), flame)
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var core := _box(Vector3(0.12, 0.3, 0.12) * size, glow(FIRE_CORE, 6.0), Transform3D(Basis.IDENTITY, Vector3(0, 0.14 * size, 0)), flame)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var p := CPUParticles3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.07, 0.07, 0.07) * size
	bm.material = glow(FIRE, 5.0)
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
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.add_child(p)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.3)
	l.omni_range = light_range
	l.omni_attenuation = 1.4
	l.light_energy = energy
	l.position = pos + light_offset
	add_child(l)
	fires.append({"light": l, "energy": energy, "flame": flame, "phase": randf() * TAU})


# ---------------------------------------------------------------- Estandartes

func _banners() -> void:
	# estandartes compridos pendurados no muro, entre os portões
	var cloth_red := flat(RED, 0.95)
	var cloth_dark := flat(Color(0.14, 0.13, 0.16), 0.95)
	var gold := flat(GOLD, 0.45, 0.5)
	for i in 8:
		var deg := 45.0 * i + 22.5
		var red := i % 2 == 0
		var xf := ring_xf(deg, RADIUS - 0.12, WALL_H + 0.1)
		var b := Node3D.new()
		b.transform = xf
		add_child(b)
		var main := cloth_red if red else cloth_dark
		var trim := cloth_dark if red else cloth_red
		_box(Vector3(1.5, 0.1, 0.1), flat(WOOD), Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), b)
		_box(Vector3(1.2, 3.2, 0.04), main, Transform3D(Basis.IDENTITY, Vector3(0, -1.65, 0.02)), b)
		# ponta em "V"
		var tip := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(1.2, 0.5, 0.04)
		tip.mesh = pm
		tip.material_override = main
		tip.transform = Transform3D(Basis(Vector3.FORWARD, PI), Vector3(0, -3.5, 0.02))
		b.add_child(tip)
		_box(Vector3(1.22, 0.12, 0.05), trim, Transform3D(Basis.IDENTITY, Vector3(0, -0.25, 0.02)), b)
		# emblema: cruz e círculo dourados
		_box(Vector3(0.14, 1.1, 0.05), gold, Transform3D(Basis.IDENTITY, Vector3(0, -1.6, 0.0)), b)
		_box(Vector3(0.7, 0.14, 0.05), gold, Transform3D(Basis.IDENTITY, Vector3(0, -1.35, 0.0)), b)


# ---------------------------------------------------------------- Braseiros

func _braziers() -> void:
	var iron := flat(IRON, 0.55, 0.4)
	for i in 4:
		var deg := 90.0 * i + 45.0
		var pos := polar(deg, RADIUS - 3.4)
		var b := Node3D.new()
		b.position = pos
		add_child(b)
		for k in 3:
			var la := TAU * k / 3.0
			var leg := _box(Vector3(0.08, 1.05, 0.08), iron, Transform3D(Basis.from_euler(Vector3(cos(la) * 0.25, 0, -sin(la) * 0.25)),
				Vector3(sin(la) * 0.3, 0.48, cos(la) * 0.3)), b)
			leg.name = "perna"
		_cyl(0.34, 0.36, iron, Transform3D(Basis.IDENTITY, Vector3(0, 1.08, 0)), 8, 0.55, b)
		_cyl(0.6, 0.06, iron, Transform3D(Basis.IDENTITY, Vector3(0, 1.27, 0)), 8, -1.0, b)
		_box(Vector3(0.6, 0.1, 0.6), glow(Color(0.9, 0.3, 0.06), 2.5), Transform3D(Basis.IDENTITY, Vector3(0, 1.26, 0)), b)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.5
		shape.height = 1.3
		cs.shape = shape
		cs.position.y = 0.65
		body.add_child(cs)
		b.add_child(body)
		_fire(pos + Vector3(0, 1.28, 0), 1.8, 1.8, 10.0, Vector3(0, 1.2, 0))


# ---------------------------------------------------------------- Detalhes

func _props() -> void:
	var wood := flat(WOOD)
	var wood_dark := flat(Color(0.3, 0.19, 0.11))
	var iron := flat(IRON, 0.55, 0.4)
	var straw := flat(Color(0.82, 0.68, 0.36), 1.0)
	# manchas de sangue e marcas na areia
	for i in 30:
		var pos := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).limit_length(1.0) * (RADIUS - 2.0)
		var blood := i % 3 == 0
		var col := Color(0.45, 0.09, 0.07) if blood else Color(0.76, 0.63, 0.45)
		var r := randf_range(0.25, 0.7) if blood else randf_range(0.8, 2.0)
		# mancha irregular: alguns discos achatados sobrepostos
		for k in (3 if blood else 2):
			var off := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * r * 0.6
			var patch := _cyl(r * randf_range(0.5, 0.9), 0.01, flat(col, 0.6 if blood else 1.0),
				Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(1.0, 1.0, randf_range(0.5, 1.0))),
				pos + off + Vector3(0, 0.004 + i * 0.0003 + k * 0.0001, 0)), 9)
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# junto ao muro: barris, caixotes, fardos de feno, suportes de armas e escudos
	var ids := ["espada_longa", "machado_guerra", "maca", "martelo", "montante", "machadinha"]
	for i in 16:
		var deg := 22.5 * i + 11.25 + randf_range(-3.0, 3.0)
		var xf := ring_xf(deg, RADIUS - 0.9)
		match i % 4:
			0:
				_box(Vector3(0.9, 0.9, 0.9), wood, xf * Transform3D(Basis(Vector3.UP, randf()), Vector3(0, 0.45, 0)))
				_box(Vector3(0.6, 0.6, 0.6), wood_dark, xf * Transform3D(Basis(Vector3.UP, randf()), Vector3(0.35, 1.2, 0.1)))
			1:
				for k in 2:
					var off := Vector3(-0.45 + k * 0.9, 0.5, 0.0)
					_cyl(0.4, 1.0, wood, xf * Transform3D(Basis.IDENTITY, off), 10, 0.36)
					_cyl(0.42, 0.07, iron, xf * Transform3D(Basis.IDENTITY, off + Vector3(0, -0.28, 0)), 10)
					_cyl(0.42, 0.07, iron, xf * Transform3D(Basis.IDENTITY, off + Vector3(0, 0.28, 0)), 10)
			2:
				var rack := Node3D.new()
				rack.transform = xf
				add_child(rack)
				_box(Vector3(2.0, 0.1, 0.1), wood, Transform3D(Basis.IDENTITY, Vector3(0, 1.25, 0.15)), rack)
				_box(Vector3(2.0, 0.1, 0.1), wood, Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0.15)), rack)
				_box(Vector3(0.1, 1.4, 0.1), wood, Transform3D(Basis.IDENTITY, Vector3(-0.95, 0.7, 0.15)), rack)
				_box(Vector3(0.1, 1.4, 0.1), wood, Transform3D(Basis.IDENTITY, Vector3(0.95, 0.7, 0.15)), rack)
				for j in 3:
					var w := Weapons.build_mesh(ids[(i + j) % ids.size()])
					w.transform = Transform3D(Basis(Vector3.FORWARD, 0.1), Vector3(-0.55 + j * 0.55, 0.32, 0.05))
					rack.add_child(w)
			3:
				_box(Vector3(1.2, 0.7, 0.8), straw, xf * Transform3D(Basis(Vector3.UP, 0.2), Vector3(0, 0.35, 0)))
				_box(Vector3(1.1, 0.6, 0.75), straw, xf * Transform3D(Basis(Vector3.UP, -0.3), Vector3(0.2, 0.98, 0.05)))
				# escudo redondo encostado
				var sh := _cyl(0.42, 0.06, flat(RED), xf * Transform3D(Basis.from_euler(Vector3(-PI * 0.5 + 0.3, 0, 0)), Vector3(-1.0, 0.42, -0.25)), 12)
				_cyl(0.12, 0.08, iron, sh.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)), 8)


func _dust() -> void:
	# poeira dourada no ar (pega a luz do sol)
	var p := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.05, 0.05)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.92, 0.75, 0.35)
	qm.material = m
	p.mesh = qm
	p.amount = 90
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(RADIUS, 2.0, RADIUS)
	p.direction = Vector3(1, 0.2, 0)
	p.spread = 60.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.4
	p.gravity = Vector3(0.05, 0.02, 0.0)
	p.position = Vector3(0, 2.0, 0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
