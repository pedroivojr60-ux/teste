extends Node
## Ferramenta de desenvolvimento: abre o jogo, encena algumas situações e
## salva prints em user://screenshots (ou na pasta passada com --out=...).
## Uso: godot --path . res://tools/screenshots.tscn -- --out=/caminho

var main: Node
var out_dir := "user://screenshots"
var aim_target: Node3D = null


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	seed(7)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _wait(3.0)
	await _shot("01_menu")

	main.start_game(0)
	await _wait(6.0)
	var p: Player = Game.player
	p.max_health = 100000.0   # imortal só para a sessão de fotos
	p.health = p.max_health
	var bot: Bot = main.bots[0]
	bot.max_health = 100000.0
	bot.health = bot.max_health
	bot.global_position = p.global_position + Vector3(0.6, 0, -3.2)
	aim_target = bot
	await _wait(0.8)
	await _shot("02_frente_a_frente")
	p.try_attack(Fighter.Atk.SLASH)
	await _wait(p.state_duration + p.weapon["release"] * 0.5)
	await _shot("03_corte_horizontal")
	await _wait(1.2)
	p.set_weapon(2)
	await _wait(0.3)
	p.try_attack(Fighter.Atk.OVERHEAD)
	await _wait(p.state_duration * 0.95)
	await _shot("04_machado_por_cima")
	await _wait(1.0)
	p.set_weapon(4)
	p.set_block(true)
	await _wait(0.5)
	await _shot("05_defendendo_maca")
	p.set_block(false)

	# visão aérea com vários gladiadores
	aim_target = null
	main.wave = 5
	for i in 4:
		main._spawn_bot(i, 0.6, false)
	await _wait(5.5)
	var near_bot: Bot = main._alive_bots()[0]
	near_bot.global_position = p.global_position + Vector3(0.4, 0, -2.4)
	aim_target = near_bot
	await _wait(0.4)
	p.try_attack(Fighter.Atk.OVERHEAD)
	await _wait(p.state_duration * 0.9)
	var cam := Camera3D.new()
	cam.fov = 70
	cam.cull_mask &= ~4   # esconde a arma de 1ª pessoa
	Game.world.add_child(cam)
	cam.global_position = p.global_position + Vector3(4.5, 4.0, 5.5)
	cam.look_at(p.global_position + Vector3(0, 1, -1.5))
	cam.current = true
	p.visible = true
	await _wait(0.2)
	await _shot("06_luta_terceira_pessoa")
	cam.global_position = Vector3(6, 15, -27)
	cam.look_at(Vector3(0, 3, 6))
	await _wait(0.2)
	await _shot("07_coliseu_visao_geral")
	# morte: golpe fatal de lado, arma voando da mão
	if is_instance_valid(near_bot) and not near_bot.is_dead():
		aim_target = null
		cam.global_position = near_bot.global_position + Vector3(3.2, 1.6, 2.6)
		cam.look_at(near_bot.global_position + Vector3(0, 0.8, 0))
		p.slash_dir = 1
		near_bot.blocking = false
		near_bot.receive_hit(p, 100000.0, Fighter.Atk.SLASH)
		await _wait(0.75)
		await _shot("08_morte_arma_voando")
		await _wait(1.6)
		await _shot("09_morte_no_chao")
	get_tree().quit()


func _process(_delta: float) -> void:
	var p := Game.player as Player
	if p and aim_target and is_instance_valid(aim_target):
		var d := aim_target.global_position - p.global_position
		p.rotation.y = atan2(-d.x, -d.z)
		p.head.rotation.x = -0.12


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join(name + ".png")
	img.save_png(path)
	print("print salvo: ", path)
