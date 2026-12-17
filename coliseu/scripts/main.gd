extends Node3D
## Fluxo do jogo: menu, ondas de inimigos, pontuação, pausa e derrota.

const ENEMY_KINDS := ["cavaleiro_negro", "cavaleiro_sangue", "mercenario", "carrasco", "gladiador",
	"bandido", "barbaro", "cavaleiro_negro"]
const BOT_NAMES := ["Malrik", "Vorn", "Aldric", "Grimwald", "Hrothgar", "Cedric", "Mordren", "Baldric",
	"Osric", "Valen", "Ragnor", "Thane", "Ulric", "Wulfric", "Edric", "Corvin", "Sir Morgath", "Lorde Vex"]

var arena: Arena
var world: Node3D
var hud: Hud
var menu_camera: Camera3D
var player: Player
var crowd_audio: AudioStreamPlayer

var playing := false
var wave := 0
var kills := 0
var score := 0
var bots: Array[Bot] = []
var menu_angle := 0.0
var _wave_pending := false
var _demo_respawning := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	world = Node3D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	Game.main = self
	Game.world = world
	Game.player = null

	arena = Arena.new()
	world.add_child(arena)
	arena.build()

	menu_camera = Camera3D.new()
	menu_camera.fov = 65.0
	world.add_child(menu_camera)
	menu_camera.current = true

	crowd_audio = AudioStreamPlayer.new()
	crowd_audio.stream = Game.sounds["crowd_loop"]
	crowd_audio.volume_db = -16.0
	add_child(crowd_audio)
	crowd_audio.play()

	hud = Hud.new()
	add_child(hud)
	hud.start_requested.connect(start_game)
	hud.resume_requested.connect(func(): set_paused(false))
	hud.restart_requested.connect(restart)
	hud.quit_requested.connect(func(): get_tree().quit())

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Alguns bots treinando no fundo do menu
	for i in 2:
		_spawn_bot(i, 0.3, true)


func start_game(weapon_index: int) -> void:
	for b in bots:
		if is_instance_valid(b):
			b.queue_free()
	bots.clear()
	Game.selected_weapon = weapon_index
	player = Player.new()
	player.name = "Player"
	world.add_child(player)
	player.global_position = Vector3(0, 0.2, 6)
	Game.player = player
	player.died.connect(_on_player_died)
	player.got_hit.connect(_on_player_hit)
	player.landed_hit.connect(_on_player_landed)
	player.hit_blocked.connect(_on_player_blocked)
	menu_camera.current = false
	hud.show_game()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	playing = true
	wave = 0
	kills = 0
	score = 0
	Game.play_ui("horn", -6.0)
	_next_wave()


func restart() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func set_paused(on: bool) -> void:
	if not playing or player.is_dead():
		return
	get_tree().paused = on
	hud.show_pause(on)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and playing:
		set_paused(not get_tree().paused)
	elif event is InputEventMouseButton and playing and not get_tree().paused \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not player.is_dead():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- Ondas

func _next_wave() -> void:
	wave += 1
	_wave_pending = true
	var count := _wave_size(wave)
	hud.announce("ONDA %d" % wave, "%d gladiador%s entrando na arena" % [count, "" if count == 1 else "es"], 3.0)
	_update_hud()
	await get_tree().create_timer(3.0, false).timeout
	if not playing or player.is_dead():
		return
	Game.play_ui("horn", -8.0)
	arena.cheer(0.5)
	var skill := clampf(0.2 + wave * 0.07, 0.2, 0.92)
	for i in count:
		_spawn_bot(i, skill + randf_range(-0.05, 0.05), false)
		await get_tree().create_timer(0.6, false).timeout
	_wave_pending = false
	_update_hud()


func _wave_size(w: int) -> int:
	return mini(1 + w / 2, 6)


func _spawn_bot(index: int, skill: float, demo: bool) -> void:
	var b := Bot.new()
	var hp := 70.0 + wave * 6.0
	b.setup(randi() % Weapons.count(), clampf(skill, 0.05, 0.95), ENEMY_KINDS[randi() % ENEMY_KINDS.size()],
		BOT_NAMES[randi() % BOT_NAMES.size()], hp)
	world.add_child(b)
	if demo:
		b.team = 1 + index    # bots do menu lutam entre si
		b.global_position = Vector3(-1.5 + (index % 2) * 3.0, 0.2, 0)
	else:
		var gate := randi() % 4 if index > 0 else wave % 4
		var slot := 0
		while slot < 9 and _occupied(arena.gate_spawn(gate, slot)):
			slot += 1
		b.global_position = arena.gate_spawn(gate, slot)
		b.look_at(Vector3(0, b.global_position.y, 0), Vector3.UP)
		b.rise()
	b.died.connect(_on_bot_died)
	bots.append(b)


func _occupied(pos: Vector3) -> bool:
	for o in bots:
		if is_instance_valid(o) and o.global_position.distance_to(pos) < 1.1:
			return true
	return false


func _alive_bots() -> Array[Bot]:
	var out: Array[Bot] = []
	for b in bots:
		if is_instance_valid(b) and not b.is_dead():
			out.append(b)
	return out


func _on_bot_died(bot: Fighter, killer: Fighter) -> void:
	if not playing:
		return
	if killer == player:
		kills += 1
		score += 100 * wave
		hud.announce("ABATE!", "+%d" % (100 * wave), 1.2)
	arena.cheer(0.8)
	Game.play_ui("cheer", -6.0)
	_update_hud()
	if _alive_bots().is_empty() and not _wave_pending:
		_wave_cleared()


func _wave_cleared() -> void:
	var heal := 40.0
	player.health = minf(player.max_health, player.health + heal)
	score += 250 * wave
	hud.announce("ONDA %d VENCIDA!" % wave, "+%d de vida   ·   1-6 para trocar de arma" % int(heal), 3.0)
	_update_hud()
	await get_tree().create_timer(4.0, false).timeout
	if playing and not player.is_dead():
		_next_wave()


func _update_hud() -> void:
	hud.set_wave(wave, _alive_bots().size(), kills, score)


# ---------------------------------------------------------------- Eventos do jogador

func _on_player_hit(_f: Fighter, _attacker: Fighter, amount: float) -> void:
	player.add_shake(0.5)
	hud.flash_damage(amount)


func _on_player_landed(_a: Fighter, _t: Fighter, _amount: float) -> void:
	hud.flash_hit()
	player.add_shake(0.15)
	Game.hitstop()


func _on_player_blocked(_d: Fighter, _a: Fighter, parried: bool) -> void:
	if parried:
		hud.announce("APARADO!", "contra-ataque rápido agora", 0.9)
	player.add_shake(0.2)


func _on_player_died(_f: Fighter, _killer: Fighter) -> void:
	arena.cheer(1.0)
	Game.play_ui("cheer", -2.0)
	await get_tree().create_timer(2.0).timeout
	playing = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.show_death(wave, kills, score)


# ---------------------------------------------------------------- Quadro a quadro

func _process(delta: float) -> void:
	if menu_camera.current:
		menu_angle += delta * 0.08
		var r := 15.0
		menu_camera.global_position = Vector3(sin(menu_angle) * r, 5.5, cos(menu_angle) * r)
		menu_camera.look_at(Vector3(0, 1.5, 0))
		_demo_ai()
	if playing:
		_assign_aggression()


func _assign_aggression() -> void:
	var alive := _alive_bots()
	alive.sort_custom(func(a: Bot, b: Bot):
		return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
	var slots := 2 if wave < 6 else 3
	for i in alive.size():
		alive[i].aggressive = i < slots


func _demo_ai() -> void:
	# no menu, dois bots treinam um contra o outro
	var alive := _alive_bots()
	if alive.size() == 2:
		alive[0].target_override = alive[1]
		alive[1].target_override = alive[0]
		alive[0].aggressive = true
		alive[1].aggressive = true
	elif alive.size() < 2 and not _demo_respawning:
		_demo_respawning = true
		await get_tree().create_timer(3.0).timeout
		_demo_respawning = false
		if menu_camera.current and not playing:
			bots = _alive_bots()
			_spawn_bot(bots.size() + randi() % 50, 0.35, true)
