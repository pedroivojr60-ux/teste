extends Node3D
## Teste das pernas em camada: 6 bots andando para a frente enquanto
## golpeiam; cada um é congelado num instante diferente do golpe.
## Uso: ... res://tools/movetest.tscn -- --out=DIR --atk=0..3 --vel=x,z --weapon=N --name=arquivo
const DT := 1.0 / 60.0
var TIMES := [0.15, 0.3, 0.45, 0.6, 0.8, 1.0]

func _ready() -> void:
	var out_dir := "user://screenshots"
	var atk := 0
	var vel := Vector3(0, 0, -2.3)
	var weapon := 0
	var fname := "movetest"
	var view := "side"
	var spin := 0.0
	var feint_t := -1.0
	var look := Vector3.INF
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--atk="):
			atk = int(arg.substr(6))
		elif arg.begins_with("--vel="):
			var p := arg.substr(6).split(",")
			vel = Vector3(float(p[0]), 0, float(p[1]))
		elif arg.begins_with("--weapon="):
			weapon = int(arg.substr(9))
		elif arg.begins_with("--name="):
			fname = arg.substr(7)
		elif arg.begins_with("--spin="):
			spin = float(arg.substr(7))
		elif arg.begins_with("--look="):
			var q := arg.substr(7).split(",")
			look = Vector3(float(q[0]), float(q[1]), float(q[2]))
		elif arg.begins_with("--feint="):
			feint_t = float(arg.substr(8))
		elif arg.begins_with("--view="):
			view = arg.substr(7)
	if feint_t >= 0.0:
		TIMES = [feint_t - 0.02, feint_t + 0.04, feint_t + 0.09, feint_t + 0.15, feint_t + 0.22, feint_t + 0.4]
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.22, 0.26)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.65, 0.63, 0.6)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 160, 0)
	add_child(sun)
	add_child(Game.box(Vector3(40, 0.1, 10), Color(0.4, 0.36, 0.3), Vector3(0, -0.05, 0)))
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 38
	var bots := []
	for i in TIMES.size():
		var b := Bot.new()
		b.setup(weapon, 0.5, "cavaleiro", "t", 100.0)
		add_child(b)
		b.set_physics_process(false)
		b.test_grounded = true
		b.position = Vector3((i - 2.5) * 1.35, 0, 0)
		bots.append(b)
	await get_tree().process_frame
	for i in bots.size():
		var b: Bot = bots[i]
		b.model.spawn_rise(0.0)
		if look != Vector3.INF:
			# alvos diferentes por boneco: gira o ponto em volta dele
			var ang := (i - 2.5) * 0.35
			b.look_override = b.global_position + Basis(Vector3.UP, ang) * look
		b.velocity = vel
		var t := 0.0
		# meio segundo andando, depois o golpe
		while t < 0.5:
			b.rotation.y += spin * DT
			b.model.animate(b, DT)
			t += DT
		if atk >= 0:
			b.try_attack(atk)
		t = 0.0
		while t < TIMES[i]:
			b.rotation.y += spin * DT
			if feint_t >= 0.0 and t <= feint_t and t + DT > feint_t:
				b.feint()
			b.clock += DT
			b._update_combat(DT)
			b.model.animate(b, DT)
			t += DT
	match view:
		"front":
			cam.position = Vector3(0, 1.3, -11.0)
			cam.look_at(Vector3(0, 0.95, 0))
		_:
			for b in bots:
				b.rotation.y = -PI / 2
			cam.position = Vector3(0, 1.3, 11.0)
			cam.look_at(Vector3(0, 0.95, 0))
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(fname + ".png"))
	get_tree().quit()
