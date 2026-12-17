extends Node3D
## Ferramenta de desenvolvimento: põe todos os personagens lado a lado,
## cada um numa pose, e tira um print.

var out_dir := "user://screenshots"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.12, 0.11, 0.14)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	add_child(sun)
	var floor_mi := Game.box(Vector3(30, 0.1, 10), Color(0.25, 0.24, 0.26), Vector3(0, -0.05, 0))
	add_child(floor_mi)
	var kinds := KayCharacter.G6_KINDS.keys()
	var anims := ["Idle", "1H_Melee_Attack_Slice_Horizontal", "2H_Melee_Attack_Chop", "Blocking",
		"Walking_A", "1H_Melee_Attack_Stab", "Running_Strafe_Left", "Idle"]
	for i in kinds.size():
		var c := KayCharacter.new()
		add_child(c)
		c.position = Vector3(-7.0 + i * 2.0, 0, 0)
		c.build(kinds[i])
		c.set_weapon(Weapons.get_weapon(i % Weapons.count()))
		var a: String = anims[i % anims.size()]
		c.ap.play(a, 0.0)
		c.ap.seek(c.ap.get_animation(a).length * 0.45, true)
		c.ap.pause()
	var cam := Camera3D.new()
	add_child(cam)
	# os personagens olham para -Z; a câmera fica na frente deles
	cam.position = Vector3(0, 2.0, -9.0)
	cam.look_at(Vector3(0, 1.0, 0))
	cam.current = true
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("lineup.png"))
	cam.position = Vector3(5.0, 2.0, 7.0)
	cam.look_at(Vector3(0, 1.0, 0))
	await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("lineup_back.png"))
	get_tree().quit()
