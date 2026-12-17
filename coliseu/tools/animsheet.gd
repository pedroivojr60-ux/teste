extends Node3D
## Folha de quadros de animação: para cada animação, 6 quadros lado a lado
## (cavaleiro de blocos), vistos de frente em 3/4. Uso:
##   ... res://tools/animsheet.tscn -- --out=DIR --anims=a,b --kind=cavaleiro --view=front|side|back
var out_dir := "user://screenshots"
const FRACS := [0.0, 0.2, 0.35, 0.5, 0.65, 0.85]

func _ready() -> void:
	var anims := ["Guard_1H"]
	var kind := "cavaleiro"
	var view := "front"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--anims="):
			anims = Array(arg.substr(8).split(","))
		elif arg.begins_with("--kind="):
			kind = arg.substr(7)
		elif arg.begins_with("--view="):
			view = arg.substr(7)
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
	for a in anims:
		var chars := []
		for i in FRACS.size():
			var c := KayCharacter.new()
			add_child(c)
			c.position = Vector3((i - 2.5) * 1.25, 0, 0)
			c.build(kind)
			c.set_weapon(Weapons.get_weapon(1 if String(a).contains("2H") else 0))
			chars.append(c)
		await get_tree().process_frame
		for i in chars.size():
			var c: KayCharacter = chars[i]
			c.ap.play(a, 0.0)
			c.ap.seek(c.ap.get_animation(a).length * FRACS[i], true)
			if a.contains("eath"):
				c.skeleton.position.y = BlockyBody.LIFT
				c._settle_on_ground(1.0)
			c.ap.pause()
			if OS.has_environment("MDEBUG") and i == 0:
				await get_tree().process_frame
				var sk2: Skeleton3D = c.skeleton
				var pr := sk2.find_bone("palm_R")
				print(a, " anim=", c.ap.current_animation, " palm_d=", sk2.get_bone_global_pose(sk2.find_bone("wep_pos_R")).basis.y, " wep=", (sk2.global_transform.affine_inverse() * c.weapon_node.global_transform).basis.y.normalized())
		match view:
			"side":
				for c in chars:
					c.rotation.y = -PI * 0.5
			"back":
				for c in chars:
					c.rotation.y = 0.0
			_:
				for c in chars:
					c.rotation.y = PI - 0.5
		cam.position = Vector3(0, 1.5, 8.6)
		cam.look_at(Vector3(0, 1.0, 0))
		if view == "top":
			for c in chars:
				c.rotation.y = PI
			cam.position = Vector3(0, 9.0, 0.6)
			cam.look_at(Vector3(0, 0, 0.2))
		await get_tree().create_timer(0.15).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_%s.png" % [a.replace("/", "_"), view]))
		for c in chars:
			c.queue_free()
		await get_tree().process_frame
	get_tree().quit()
