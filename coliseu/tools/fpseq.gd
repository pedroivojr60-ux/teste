extends Node
## Sequência em 1ª pessoa de um golpe: fotos em frações do golpe.
## Uso: -- --out=DIR --weapon=N --atk=N --name=arquivo
var main: Node
var aim_target: Fighter

func _ready() -> void:
	var out_dir := "user://fp"
	var weapon := 0
	var atk := 1
	var fname := "fp"
	var do_feint := false
	var do_block := false
	var do_equip := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--weapon="):
			weapon = int(arg.substr(9))
		elif arg.begins_with("--atk="):
			atk = int(arg.substr(6))
		elif arg == "--equip":
			do_equip = true
		elif arg == "--block":
			do_block = true
		elif arg == "--feint":
			do_feint = true
		elif arg.begins_with("--name="):
			fname = arg.substr(7)
	seed(3)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	main.start_game(weapon)
	await get_tree().create_timer(5.0).timeout
	var p: Player = Game.player
	p.input_enabled = false
	p.max_health = 1e9
	p.health = 1e9
	p.set_weapon(weapon)
	var bot: Bot = main.bots[0]
	bot.set_physics_process(false)
	bot.max_health = 1e9
	bot.health = 1e9
	bot.global_position = p.global_position + p.global_transform.basis * Vector3(0.2, 0, -2.6)
	bot.look_at(p.global_position, Vector3.UP, true)
	p.head.rotation.x = -0.05
	await get_tree().create_timer(1.0).timeout
	var total: float = float(p.weapon["windup"]) + float(p.weapon["release"]) + float(p.weapon["recovery"])
	var fracs := [0.0, 0.3, 0.55, 0.68, 0.8, 0.95]
	if atk == 3:
		fracs = []
		for t in [0.12, 0.26, 0.34, 0.42, 0.55, 0.72]:
			fracs.append(t / total)
	var feint_at := -1.0
	if do_feint:
		feint_at = float(p.weapon["windup"]) * 0.55
		var w := feint_at
		fracs = [w * 0.9 / total, (w + 0.04) / total, (w + 0.1) / total, (w + 0.16) / total, (w + 0.24) / total, (w + 0.45) / total]
	if do_equip:
		p.set_weapon((weapon + 1) % 6)
		p.set_weapon(weapon)
		fracs = []
		for t in [0.03, 0.1, 0.18, 0.26, 0.36, 0.6]:
			fracs.append(t / total)
	if do_block:
		p.set_block(true)
	if atk >= 0:
		p.try_attack(atk)
	var gt := 0.0
	for i in fracs.size():
		var want: float = fracs[i] * total
		while gt < want:
			await get_tree().physics_frame
			gt += 1.0 / Engine.physics_ticks_per_second
			if feint_at >= 0.0 and gt >= feint_at:
				print("finta: ", p.feint())
				feint_at = -1.0
		# para o tempo e deixa a arma (que segue a pose com atraso) assentar como no jogo
		get_tree().paused = false
		await RenderingServer.frame_post_draw
		print("quadro %d t=%.2f estado=%d p=%.2f fps=%d mão=%s" % [i, gt, p.state, p.progress(), Engine.get_frames_per_second(), p.hand.transform.origin])
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_%d.png" % [fname, i]))
	get_tree().quit()
