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

func mat(color: Color, metallic := 0.0, roughness := 0.9, emission := 0.0) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f_%.2f" % [color.to_html(), metallic, roughness, emission]
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_materials[key] = m
	return m


func box(size: Vector3, color: Color, pos := Vector3.ZERO, metallic := 0.0, roughness := 0.9) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(color, metallic, roughness)
	mi.position = pos
	return mi


func cylinder(radius: float, height: float, color: Color, pos := Vector3.ZERO, segments := 6, metallic := 0.0, roughness := 0.9) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = segments
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat(color, metallic, roughness)
	mi.position = pos
	return mi


func sphere(radius: float, color: Color, pos := Vector3.ZERO, metallic := 0.0, roughness := 0.9) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	mi.material_override = mat(color, metallic, roughness)
	mi.position = pos
	return mi


func set_layers(node: Node, layers: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layers
	for c in node.get_children():
		set_layers(c, layers)


# ---------------------------------------------------------------- Efeitos

func burst(pos: Vector3, color: Color, amount := 14, speed := 3.5) -> void:
	if world == null:
		return
	var p := CPUParticles3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 0.06, 0.06)
	bm.material = mat(color)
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
	a.stream = sounds[sound]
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
	a.stream = sounds[sound]
	a.volume_db = volume_db
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)


# ---------------------------------------------------------------- Sons
# Todos os sons são sintetizados aqui, sem arquivos de áudio. Depois dá
# para trocar por gravações de verdade só mudando o dicionário "sounds".

func _build_sounds() -> void:
	sounds["whoosh"] = _wav(_synth_whoosh(0.3))
	sounds["whoosh_heavy"] = _wav(_synth_whoosh(0.42, 0.6))
	sounds["hit"] = _wav(_synth_hit(0.28))
	sounds["clang"] = _wav(_synth_clang(0.7, 1.0, 7.0))
	sounds["parry"] = _wav(_synth_clang(0.9, 1.35, 4.5))
	sounds["kick"] = _wav(_synth_hit(0.2, 0.6))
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
