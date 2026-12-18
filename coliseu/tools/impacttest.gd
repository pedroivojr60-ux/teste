extends Node3D
## Teste de impacto: pares de lutadores (atacante + alvo imortal); cada par
## é congelado num instante diferente do golpe. Mostra se a arma para no
## alvo (impacto) ou atravessa (lâmina).
## Uso: ... res://tools/impacttest.tscn -- --out=DIR --atk=0..2 --weapon=N --name=arquivo
const DT := 1.0 / 60.0
var TIMES := [0.0, 0.25, 0.45, 0.6, 0.8, 1.05]

func _ready() -> void:
	var out_dir := "user://screenshots"
	var atk := 0
	var weapon := 0
	var fname := "impacto"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--times="):
			TIMES = []
			for x in arg.substr(8).split(","):
				TIMES.append(float(x))
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--atk="):
			atk = int(arg.substr(6))
		elif arg.begins_with("--weapon="):
			weapon = int(arg.substr(9))
		elif arg.begins_with("--name="):
			fname = arg.substr(7)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.22, 0.26)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.65, 0.63, 0.6)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 150, 0)
	add_child(sun)
	add_child(Game.box(Vector3(60, 0.1, 10), Color(0.4, 0.36, 0.3), Vector3(0, -0.05, 0)))
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 30
	var pairs := []
	for i in TIMES.size():
		var a := Bot.new()
		a.setup(weapon, 0.5, "cavaleiro", "a", 100.0)
		add_child(a)
		var t := Bot.new()
		t.setup(0, 0.5, "mercenario", "b", 100.0)
		add_child(t)
		for b in [a, t]:
			b.set_physics_process(false)
		var x := (i - 2.5) * 2.7
		a.position = Vector3(x - 0.75, 0, 0)
		t.position = Vector3(x + 0.75, 0, 0)
		a.rotation.y = -PI / 2   # olha para +X
		t.rotation.y = PI / 2
		pairs.append([a, t])
	await get_tree().process_frame
	for pr in pairs:
		for b in pr:
			b.test_grounded = true
			b.team = 2 if b == pr[1] else 1
			b.max_health = 1e9
			b.health = 1e9
			b.model.spawn_rise(0.0)
	for i in pairs.size():
		var a: Bot = pairs[i][0]
		var t: Bot = pairs[i][1]
		# só o par atual participa (os outros ficam fora do grupo de alvos)
		for j in pairs.size():
			for b in pairs[j]:
				if j == i:
					if not b.is_in_group("fighters"):
						b.add_to_group("fighters")
				elif b.is_in_group("fighters"):
					b.remove_from_group("fighters")
		var tt := 0.0
		while tt < 0.3:
			for b in [a, t]:
				b.model.animate(b, DT)
			await get_tree().process_frame
			tt += DT
		a.try_attack(atk)
		tt = 0.0
		while tt < TIMES[i] + 0.001:
			for b in [a, t]:
				b._update_combat(DT)
				b.model.animate(b, DT)
			await get_tree().process_frame
			tt += DT
		print("par %d t=%.2f estado=%d impacto=%s" % [i, TIMES[i], a.state, a.impact_stop])
	cam.position = Vector3(0, 1.3, 11.5)
	cam.look_at(Vector3(0, 1.0, 0))
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(fname + ".png"))
	get_tree().quit()
