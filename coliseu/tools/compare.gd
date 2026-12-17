extends Node3D
## Compara a animação original (KayKit) com a transferida (G6).
var out_dir := "user://screenshots"
var FRAC := 0.5

func _ready() -> void:
	var anims := ["Idle", "Walking_A", "1H_Melee_Attack_Chop", "Blocking"]
	var kinds := []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		if arg.begins_with("--frac="):
			FRAC = float(arg.substr(7))
		if arg.begins_with("--name="):
			pass
		if arg.begins_with("--kinds="):
			kinds = Array(arg.substr(8).split(","))
		if arg.begins_with("--anims="):
			anims = Array(arg.substr(8).split(","))
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.12, 0.11, 0.14)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 200, 0)
	add_child(sun)
	add_child(Game.box(Vector3(30, 0.1, 10), Color(0.25, 0.24, 0.26), Vector3(0, -0.05, 0)))
	for i in anims.size():
		for j in [1]:
			var c := KayCharacter.new()
			add_child(c)
			c.position = Vector3(-(anims.size() - 1) * 0.7 + i * 1.4, 0, 0)
			if OS.get_cmdline_user_args().has("--variants"):
				c.variant = 1000 + i * 7919
			c.build(kinds[i] if i < kinds.size() else "cavaleiro")
			c.set_weapon(Weapons.get_weapon(1 if String(anims[i]).begins_with("2H") or String(anims[i]).contains("two_handed") else 0))
			var a: String = anims[i]
			c.ap.play(a, 0.0)
			c.ap.seek(c.ap.get_animation(a).length * FRAC, true)
			c.ap.pause()
			c.ap.advance(0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 1.6, -4.5)
	cam.look_at(Vector3(0, 1.0, 0))
	cam.current = true
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("compare.png"))
	cam.position = Vector3(9.0, 1.6, 0.0)
	cam.look_at(Vector3(0, 1.0, 0))
	await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("compare_side.png"))
	# closes: 3 de cada vez, de frente, e de trás
	for g in range(0, anims.size(), 3):
		var cx := -(anims.size() - 1) * 0.7 + (g + 1) * 1.4
		cam.fov = 40
		cam.position = Vector3(cx, 1.3, -3.4)
		cam.look_at(Vector3(cx, 1.0, 0))
		await get_tree().create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("close_%d.png" % g))
	cam.position = Vector3(0, 1.5, 4.5)
	cam.fov = 75
	cam.look_at(Vector3(0, 1.0, 0))
	await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("compare_back.png"))
	if OS.get_cmdline_user_args().has("--weapons"):
		for c in get_children():
			if c is KayCharacter:
				c.visible = false
		for i in Weapons.count():
			var w := Weapons.build_mesh(String(Weapons.get_weapon(i)["id"]))
			add_child(w)
			w.position = Vector3(-2.5 + i * 1.0, 0.95, 0)
			w.rotation.y = PI
		cam.fov = 45
		cam.position = Vector3(0, 1.1, -5.2)
		cam.look_at(Vector3(0, 1.0, 0))
		await get_tree().create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("weapons.png"))
		for i in Weapons.count():
			pass
		cam.fov = 22
		cam.position = Vector3(-2.0, 1.4, -3.0)
		cam.look_at(Vector3(-2.0, 1.25, 0))
		await get_tree().create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("weapons_close.png"))
	get_tree().quit()
