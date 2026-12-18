extends Node
## Autoload "Game": configurações, controles, sons gerados por código,
## materiais compartilhados e efeitos (partículas, hitstop).

const SAMPLE_RATE := 22050

var main: Node = null
var player: Node = null
var world: Node3D = null

var selected_weapon := 0
var mouse_sensitivity := 0.0025
var fov := 80.0

var sounds := {}
var _materials := {}
var _hitstop_active := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_inputs()
	_build_sounds()


# ---------------------------------------------------------------- Controles

func _setup_inputs() -> void:
	_add_key("move_forward", [KEY_W, KEY_UP])
	_add_key("move_back", [KEY_S, KEY_DOWN])
	_add_key("move_left", [KEY_A, KEY_LEFT])
	_add_key("move_right", [KEY_D, KEY_RIGHT])
	_add_key("jump", [KEY_SPACE])
	_add_key("sprint", [KEY_SHIFT])
	_add_key("feint", [KEY_Q])
	_add_key("kick", [KEY_F])
	_add_key("attack_overhead", [KEY_E])
	_add_key("attack_stab", [KEY_R])
	_add_key("pause", [KEY_ESCAPE, KEY_P])
	for i in 6:
		_add_key("weapon_%d" % (i + 1), [KEY_1 + i])
	_add_mouse("attack_slash", MOUSE_BUTTON_LEFT)
	_add_mouse("block", MOUSE_BUTTON_RIGHT)
	_add_mouse("attack_overhead", MOUSE_BUTTON_WHEEL_UP)
	_add_mouse("attack_stab", MOUSE_BUTTON_WHEEL_DOWN)
	_add_mouse("attack_stab", MOUSE_BUTTON_MIDDLE)


func _ensure_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


func _add_key(action: String, keys: Array) -> void:
	_ensure_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _add_mouse(action: String, button: MouseButton) -> void:
	_ensure_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------- Materiais
# Todo material usa o shader "dark_surface", que desenha uma textura
# pixelada (tijolo, calçamento, couro, metal gasto...) sem precisar de imagens.

enum Pat { NOISE, BRICK, COBBLE, WRAP, PLANKS, METAL }

const SURFACE_SHADER := preload("res://shaders/dark_surface.gdshader")


func mat(color: Color, metallic := 0.0, roughness := 0.9, emission := 0.0,
		pattern := Pat.NOISE, color2 := Color.BLACK, scale := 1.0, grime := 0.0) -> ShaderMaterial:
	var key := "%s_%s_%.2f_%.2f_%.2f_%d_%.2f_%.2f" % [color.to_html(), color2.to_html(), metallic, roughness, emission, pattern, scale, grime]
	if _materials.has(key):
		return _materials[key]
	var m := ShaderMaterial.new()
	m.shader = SURFACE_SHADER
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("albedo2", color2)
	m.set_shader_parameter("pattern", pattern)
	m.set_shader_parameter("scale", scale)
	m.set_shader_parameter("metallic_v", metallic)
	m.set_shader_parameter("roughness_v", roughness)
	m.set_shader_parameter("emission_v", emission)
	m.set_shader_parameter("grime", grime)
	_materials[key] = m
	return m


# Materiais prontos mais usados
func iron(tone := 0.34) -> ShaderMaterial:
	return mat(Color(tone, tone, tone * 1.08), 0.25, 0.55, 0.0, Pat.METAL, Color(0.3, 0.17, 0.1), 1.0)


func cloth(color: Color) -> ShaderMaterial:
	return mat(color, 0.0, 1.0, 0.0, Pat.NOISE)


func leather_wrap(a := Color(0.32, 0.07, 0.06), b := Color(0.12, 0.07, 0.05), scale := 22.0) -> ShaderMaterial:
	return mat(a, 0.0, 0.85, 0.0, Pat.WRAP, b, scale)


func glow(color: Color, energy := 3.0) -> ShaderMaterial:
	return mat(color, 0.0, 1.0, energy)


func _resolve(c) -> Material:
	if c is Material:
		return c
	return mat(c)


func box(size: Vector3, color, pos := Vector3.ZERO, metallic := 0.0, roughness := 0.9) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = color if color is Material else mat(color, metallic, roughness)
	mi.position = pos
	return mi


func cylinder(radius: float, height: float, color, pos := Vector3.ZERO, segments := 6, metallic := 0.0, roughness := 0.9, top_radius := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius if top_radius < 0.0 else top_radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = segments
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = color if color is Material else mat(color, metallic, roughness)
	mi.position = pos
	return mi


func cone(radius: float, height: float, color, pos := Vector3.ZERO, segments := 4) -> MeshInstance3D:
	return cylinder(radius, height, color, pos, segments, 0.0, 0.9, 0.0)


func sphere(radius: float, color, pos := Vector3.ZERO, metallic := 0.0, roughness := 0.9) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	mi.material_override = color if color is Material else mat(color, metallic, roughness)
	mi.position = pos
	return mi


## Extruda um polígono 2D (plano XY) com espessura em Z. Ótimo para
## lâminas, cabeças de machado, capas rasgadas e bandeiras.
func extrude(points: PackedVector2Array, depth: float, color, pos := Vector3.ZERO) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz := depth * 0.5
	var tris := Geometry2D.triangulate_polygon(points)
	for i in range(0, tris.size(), 3):
		var a := points[tris[i]]
		var b := points[tris[i + 1]]
		var c := points[tris[i + 2]]
		add_tri(st, Vector3(a.x, a.y, hz), Vector3(b.x, b.y, hz), Vector3(c.x, c.y, hz), Vector3(0, 0, 1))
		add_tri(st, Vector3(a.x, a.y, -hz), Vector3(b.x, b.y, -hz), Vector3(c.x, c.y, -hz), Vector3(0, 0, -1))
	var center := Vector2.ZERO
	for p in points:
		center += p
	center /= points.size()
	for i in points.size():
		var p0 := points[i]
		var p1 := points[(i + 1) % points.size()]
		var e := p1 - p0
		var nrm := Vector3(e.y, -e.x, 0).normalized()
		var mid := (p0 + p1) * 0.5
		if Vector2(nrm.x, nrm.y).dot(mid - center) < 0.0:
			nrm = -nrm
		var v0 := Vector3(p0.x, p0.y, hz)
		var v1 := Vector3(p1.x, p1.y, hz)
		var v2 := Vector3(p1.x, p1.y, -hz)
		var v3 := Vector3(p0.x, p0.y, -hz)
		add_tri(st, v0, v1, v2, nrm)
		add_tri(st, v0, v2, v3, nrm)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = color if color is Material else mat(color)
	mi.position = pos
	return mi


## Adiciona um triângulo na ordem certa para ficar virado para "n".
func add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var verts := [a, b, c] if (b - a).cross(c - a).dot(n) < 0.0 else [a, c, b]
	for v in verts:
		st.set_normal(n)
		st.add_vertex(v)


## Polígono de pano com a ponta de baixo rasgada (zigue-zague).
func tattered(width: float, height: float, teeth := 5, depth := 0.12, seed_v := 0) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var pts := PackedVector2Array()
	pts.append(Vector2(-width * 0.5, 0))
	pts.append(Vector2(width * 0.5, 0))
	var steps := teeth * 2
	for i in range(steps + 1):
		var x := width * 0.5 - width * float(i) / steps
		var y := -height + (0.0 if i % 2 == 0 else rng.randf_range(depth * 0.5, depth * 1.3))
		if i % 2 == 0:
			y -= rng.randf_range(0.0, depth * 0.5)
		pts.append(Vector2(x, y))
	return pts


func set_layers(node: Node, layers: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layers
	for c in node.get_children():
		set_layers(c, layers)


# ---------------------------------------------------------------- Efeitos

func burst(pos: Vector3, color: Color, amount := 14, speed := 3.5, emission := 0.0) -> void:
	if world == null:
		return
	var p := CPUParticles3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 0.06, 0.06)
	bm.material = mat(color, 0.0, 0.9, emission)
	p.mesh = bm
	p.amount = amount
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	world.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


func hitstop(duration := 0.06, scale := 0.12) -> void:
	if _hitstop_active:
		return
	_hitstop_active = true
	Engine.time_scale = scale
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	_hitstop_active = false


func play_sfx(sound: String, pos: Vector3, volume_db := 0.0, pitch_jitter := 0.1) -> void:
	if world == null or not sounds.has(sound):
		return
	var a := AudioStreamPlayer3D.new()
	a.stream = _pick(sounds[sound])
	a.volume_db = volume_db
	a.unit_size = 6.0
	a.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	world.add_child(a)
	a.global_position = pos
	a.play()
	a.finished.connect(a.queue_free)


func play_ui(sound: String, volume_db := 0.0) -> void:
	if not sounds.has(sound):
		return
	var a := AudioStreamPlayer.new()
	a.stream = _pick(sounds[sound])
	a.volume_db = volume_db
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)


# ---------------------------------------------------------------- Sons
# Impactos, cortes e passos são gravações (Kenney, CC0, em assets/sons);
# vento dos golpes, torcida e trombeta continuam sintetizados aqui.
# Cada som pode ter várias versões: uma é sorteada a cada vez.

func _pick(v: Variant) -> AudioStream:
	if v is Array:
		return v[randi() % v.size()]
	return v


## Carrega as versões numeradas (nome_000.ogg, nome_001.ogg...) de um som.
func _bank(names: Array) -> Array:
	var out := []
	for n in names:
		var single := "res://assets/sons/%s.ogg" % n
		if ResourceLoader.exists(single):
			out.append(load(single))
		for i in 6:
			var path := "res://assets/sons/%s_%03d.ogg" % [n, i]
			if ResourceLoader.exists(path):
				out.append(load(path))
	return out


func _real(names: Array, fallback: Variant) -> Variant:
	var b := _bank(names)
	return b if not b.is_empty() else fallback

func _build_sounds() -> void:
	sounds["whoosh"] = _wav(_synth_whoosh(0.3))
	sounds["whoosh_heavy"] = _wav(_synth_whoosh(0.42, 0.6))
	sounds["hit"] = _real(["impact_punch_heavy"], _wav(_synth_hit(0.28)))
	sounds["slice"] = _real(["knife_slice", "knife_slice_2", "chop"], _wav(_synth_hit(0.2)))
	sounds["bonk"] = _real(["impact_plate_heavy", "impact_soft_heavy"], _wav(_synth_hit(0.3, 0.6)))
	sounds["clang"] = _real(["impact_metal_heavy", "impact_metal_medium"], _wav(_synth_clang(0.7, 1.0, 7.0)))
	sounds["parry"] = _real(["impact_bell_heavy"], _wav(_synth_clang(0.9, 1.35, 4.5)))
	sounds["kick"] = _real(["impact_punch_medium"], _wav(_synth_hit(0.2, 0.6)))
	sounds["step"] = _real(["footstep_snow", "footstep_grass"], null)
	if sounds["step"] == null:
		sounds.erase("step")
	sounds["cheer"] = _wav(_synth_crowd(2.8, true))
	sounds["crowd_loop"] = _wav(_synth_crowd(6.0, false), true)
	sounds["horn"] = _wav(_synth_horn(1.6))


func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SAMPLE_RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


func _synth_whoosh(length: float, pitch := 1.0) -> PackedFloat32Array:
	var n := int(length * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / n
		var cutoff := (0.03 + 0.3 * sin(PI * t)) * pitch
		y += cutoff * (randf_range(-1.0, 1.0) - y)
		out[i] = y * pow(sin(PI * t), 2.0) * 1.6
	return out


func _synth_hit(length: float, pitch := 1.0) -> PackedFloat32Array:
	var n := int(length * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var freq := lerpf(130.0, 45.0, minf(t * 6.0, 1.0)) * pitch
		phase += TAU * freq / SAMPLE_RATE
		y += 0.25 * (randf_range(-1.0, 1.0) - y)
		out[i] = sin(phase) * exp(-t * 18.0) * 0.9 + y * exp(-t * 28.0) * 0.8
	return out


func _synth_clang(length: float, pitch: float, decay: float) -> PackedFloat32Array:
	var n := int(length * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var freqs := [820.0, 1230.0, 1960.0, 2750.0, 3410.0]
	var amps := [1.0, 0.6, 0.45, 0.3, 0.2]
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var s := 0.0
		for k in freqs.size():
			var f: float = freqs[k] * pitch
			var a: float = amps[k]
			s += sin(TAU * f * t) * a * exp(-t * decay * (1.0 + k * 0.4))
		s += randf_range(-1.0, 1.0) * exp(-t * 160.0)
		out[i] = s * 0.32
	return out


func _synth_crowd(length: float, cheer: bool) -> PackedFloat32Array:
	var n := int(length * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var mod := 0.0
	for i in n:
		var t := float(i) / n
		var x := randf_range(-1.0, 1.0)
		lp += 0.18 * (x - lp)
		lp2 += 0.03 * (x - lp2)
		var band := lp - lp2
		mod += 0.0008 * (randf_range(0.4, 1.0) - mod)
		var env := 1.0
		if cheer:
			env = minf(t * 6.0, 1.0) * pow(1.0 - t, 1.5)
		else:
			# leve fade nas pontas para o loop não estalar
			env = minf(minf(t * 40.0, (1.0 - t) * 40.0), 1.0) * 0.5 + 0.5
		out[i] = band * env * (0.6 + mod) * (2.2 if cheer else 1.2)
	return out


func _synth_horn(length: float) -> PackedFloat32Array:
	var n := int(length * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var f := 196.0 + sin(t * 30.0) * 1.5
		var s := sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.0 * t) + 0.3 * sin(TAU * f * 3.0 * t) + 0.15 * sin(TAU * f * 4.0 * t)
		var env := minf(t * 8.0, 1.0) * minf((length - t) * 3.0, 1.0)
		out[i] = s * env * 0.28
	return out
