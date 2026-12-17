extends Node3D

var out_dir := "user://screenshots"
const SETS := [
	["heavy", "male"], ["medium", "male"], ["light", "male"], ["light_2", "male"],
	["light_3", "male"], ["light_4", "male"], ["heavy", "female"], ["none", "male"],
]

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
	sun.rotation_degrees = Vector3(-40, 150, 0)
	add_child(sun)
	add_child(Game.box(Vector3(30, 0.1, 10), Color(0.25, 0.24, 0.26), Vector3(0, -0.05, 0)))
	for i in SETS.size():
		var sc: PackedScene = load("res://assets/g6/human_%s.glb" % SETS[i][1])
		var n := sc.instantiate()
		add_child(n)
		n.position = Vector3(-7.0 + i * 2.0, 0, 0)
		var outfit: String = SETS[i][0]
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var nm: String = mi.name
			var show := false
			if outfit == "none":
				show = nm.ends_with("_default")
			else:
				var parts := ["armor", "boots", "gloves", "helmet"]
				for p in parts:
					var want := "%s_%s" % [outfit.split("_")[0], p]
					if outfit.contains("_") and p == "armor":
						want = "%s_armor_%s" % [outfit.split("_")[0], outfit.split("_")[1]]
					if nm.ends_with(want):
						show = true
				if nm.ends_with("head_default"):
					show = true
			mi.visible = show
		var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)

		var anims := ap.get_animation_list()
		var a: String = anims[i * 5 % anims.size()]
		ap.play(a)
		ap.seek(ap.get_animation(a).length * 0.5, true)
		ap.pause()
		print(i, " ", a, " ", n.get_child_count())
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 2.5, 9.0)
	cam.look_at(Vector3(0, 1.4, 0))
	cam.current = true
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("g6.png"))
	get_tree().quit()
