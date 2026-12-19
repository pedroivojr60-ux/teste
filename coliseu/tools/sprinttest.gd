extends Node3D
## Teste do sprint por direção: velocidade final, vigor gasto, maior variação
## de velocidade por quadro e oscilações perto do limite de ~50°.
const DT := 1.0 / 60.0

func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(400, 1, 400)
	cs.shape = bs
	floor_body.add_child(cs)
	floor_body.position = Vector3(0, -0.5, 0)
	add_child(floor_body)
	var b = load("res://tools/sprint_dummy.gd").new()
	b.setup(0, 0.5, "cavaleiro", "a", 100.0)
	add_child(b)
	b.set_physics_process(false)
	await get_tree().process_frame
	if b.is_in_group("fighters"):
		b.remove_from_group("fighters")
	b.spawn_lock = 0.0
	for ang in [0.0, 30.0, 45.0, 49.0, 53.0, 60.0, 90.0, 135.0, 180.0]:
		_reset(b)
		var r := deg_to_rad(ang)
		b.test_wish = Vector3(sin(r), 0, -cos(r))   # 0° = frente do corpo (-Z)
		b.test_sprint = true
		var st0: float = b.stamina
		for i in 120:
			await _step(b)
		var v := Vector2(b.velocity.x, b.velocity.z).length()
		print("DIR ang=%5.1f  vel=%.2f m/s  vigor_gasto=%.1f" % [ang, v, st0 - b.stamina])
	# virar no meio do sprint: frente -> lado, e lado -> frente
	# [dir antes, dir depois, sprint antes, sprint depois]
	for seq in [[0.0, 90.0, true, true], [90.0, 0.0, true, true], [0.0, 180.0, true, true],
			[0.0, 0.0, true, false], [0.0, 90.0, false, false]]:
		_reset(b)
		var maxd := 0.0
		var prev := 0.0
		var curve := []
		for i in 180:
			var a: float = seq[0] if i < 90 else seq[1]
			b.test_sprint = seq[2] if i < 90 else seq[3]
			var r := deg_to_rad(a)
			b.test_wish = Vector3(sin(r), 0, -cos(r))
			await _step(b)
			var v := Vector2(b.velocity.x, b.velocity.z).length()
			if i > 0:
				maxd = maxf(maxd, absf(v - prev))
			prev = v
			if i >= 88 and i < 112 and i % 4 == 0:
				curve.append("%.2f" % v)
		print("VIRA %s->%s sprint %s->%s  maior_variacao=%.3f m/s/quadro  curva=%s" % [seq[0], seq[1], seq[2], seq[3], maxd, " ".join(curve)])
	# oscilação de ±8° em volta de 50° (mouse/IA tremendo no limite)
	_reset(b)
	b.test_sprint = true
	var flips := 0
	var was := false
	var spent0: float = b.stamina
	var vmin := 99.0
	var vmax := 0.0
	var vprev := -1.0
	var dmax := 0.0
	for i in 240:
		var a := 50.0 + 8.0 * sin(i * DT * 9.0)
		var r := deg_to_rad(a)
		b.test_wish = Vector3(sin(r), 0, -cos(r))
		await _step(b)
		var sp: bool = float(b.get("_sprint_factor")) > 0.5 if b.get("_sprint_factor") != null else true
		if i > 0 and sp != was:
			flips += 1
		was = sp
		if i > 60:
			var v := Vector2(b.velocity.x, b.velocity.z).length()
			vmin = minf(vmin, v)
			vmax = maxf(vmax, v)
			if vprev >= 0.0:
				dmax = maxf(dmax, absf(v - vprev))
			vprev = v
	print("LIMITE 50±8°  trocas_sprint=%d  vel_min=%.2f vel_max=%.2f maior_variacao=%.3f vigor=%.1f" % [flips, vmin, vmax, dmax, spent0 - b.stamina])
	get_tree().quit()

func _reset(b) -> void:
	b.position = Vector3(0, 0.05, 0)
	b.rotation = Vector3.ZERO
	b.velocity = Vector3.ZERO
	b.stamina = b.max_stamina if b.get("max_stamina") != null else 100.0
	b.test_wish = Vector3.ZERO
	b.test_sprint = false
	if b.get("_sprint_factor") != null:
		b._sprint_factor = 0.0

func _step(b) -> void:
	b._physics_process(DT)
	b.rotation = Vector3.ZERO   # corpo sempre olhando para -Z
	await get_tree().physics_frame
