extends Node3D
## Vitrine das armas + personagens segurando cada uma.
var out_dir := "user://screenshots"

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.1, 0.09, 0.12)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.45, 0.45, 0.5)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 200, 0)
	sun.light_energy = 1.3
	add_child(sun)
	var warm := OmniLight3D.new()
	warm.light_color = Color(1.0, 0.6, 0.3)
	warm.light_energy = 2.0
	warm.omni_range = 8.0
	warm.position = Vector3(2, 2.5, -2)
	add_child(warm)
	add_child(Game.box(Vector3(30, 0.1, 10), Color(0.25, 0.24, 0.26), Vector3(0, -0.05, 0)))
	for i in Weapons.count():
		var w := Weapons.build_mesh(String(Weapons.get_weapon(i)["id"]))
		add_child(w)
		w.position = Vector3(-2.5 + i * 1.0, 1.0, 0)
		w.rotation = Vector3(0, PI * 0.5 + 0.35, 0.0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 1.1, -3.2)
	cam.look_at(Vector3(0, 1.05, 0))
	cam.current = true
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("armas.png"))
	for c in get_children():
		if c is Node3D and c.get_child_count() > 0 and c.name.begins_with("Weapon"):
			c.queue_free()
	var anims := ["Idle_Combat", "1H_Melee_Attack_Chop", "2H_Melee_Idle", "Blocking", "1H_Melee_Attack_Stab", "2H_Melee_Attack_Slice"]
	for i in Weapons.count():
		var c := KayCharacter.new()
		add_child(c)
		c.position = Vector3(-5.0 + i * 2.0, 0, 3)
		c.build(["cavaleiro", "cavaleiro_negro", "mercenario", "gladiador", "bandido", "barbaro"][i])
		c.set_weapon(Weapons.get_weapon(i))
		var a: String = anims[i]
		c.ap.play(a, 0.0)
		c.ap.seek(c.ap.get_animation(a).length * 0.4, true)
		c.ap.pause()
	cam.position = Vector3(0, 1.7, -4.5)
	cam.look_at(Vector3(0, 1.1, 3))
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("armas_maos.png"))
	get_tree().quit()
