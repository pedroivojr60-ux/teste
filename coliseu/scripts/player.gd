class_name Player
extends Fighter
## Jogador em primeira pessoa.

var head: Node3D
var camera: Camera3D
var viewmodel: Node3D
var hand: Node3D
var weapon_node: Node3D
var model: KayCharacter
var trail: WeaponTrail
var fp_tip := 1.0
var gauntlets: Array[Node3D] = []
var forearms: Array[Node3D] = []
## Cotovelos (espaço do corpo, como a pose da mão): o antebraço sempre aponta para eles.
## Cotovelos (espaço do viewmodel): abaixo da tela, um de cada lado, para os
## braços entrarem pelos cantos como em Mordhau/Chivalry.
const ELBOWS := [Vector3(0.56, 0.8, 0.12), Vector3(-0.28, 0.8, 0.14)]
const FOREARM_LEN := 0.36
const WRIST := Vector3(0, -0.01, 0.045)
const PLAYER_KIND := "cavaleiro"
var pitch := 0.0
var shake := 0.0
var bob_time := 0.0
var input_enabled := true


func _ready() -> void:
	team = 0
	display_name = "Você"
	max_health = 100.0
	health = max_health
	weapon_index = Game.selected_weapon

	head = Node3D.new()
	head.position = Vector3(0, 1.6, 0)
	add_child(head)
	camera = Camera3D.new()
	camera.fov = Game.fov
	camera.near = 0.03
	camera.far = 400.0
	head.add_child(camera)
	camera.current = true
	camera.cull_mask &= ~2   # não vê o próprio corpo (camada 2)

	# corpo do jogador: só aparece em outras câmeras e na sombra
	model = KayCharacter.new()
	add_child(model)
	model.build(PLAYER_KIND)

	# luz quente suave que acompanha o jogador, para ler os inimigos no escuro
	var lantern := OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.72, 0.45)
	lantern.omni_range = 8.0
	lantern.omni_attenuation = 1.6
	lantern.light_energy = 0.0   # (à noite dá para acender)
	lantern.position = Vector3(0.3, 0.1, 0.3)
	head.add_child(lantern)

	viewmodel = Node3D.new()
	viewmodel.scale = Vector3.ONE * 0.6
	camera.add_child(viewmodel)
	hand = Node3D.new()
	viewmodel.add_child(hand)
	# mãos e antebraços de blocos, com a mesma roupa do corpo do jogador
	for k in 2:
		var g := Node3D.new()
		g.position = Vector3(0, -0.02 - k * 0.15, 0)
		g.add_child(BlockyBody.fp_hand(PLAYER_KIND))
		hand.add_child(g)
		gauntlets.append(g)
		var f := Node3D.new()
		f.add_child(BlockyBody.fp_forearm(PLAYER_KIND))
		viewmodel.add_child(f)
		forearms.append(f)
	trail = WeaponTrail.new()
	add_child(trail)
	super._ready()
	hand.transform = idle_pose()
	model.set_layers(2)
	Game.set_layers(viewmodel, 4)


func _on_weapon_changed() -> void:
	if hand == null:
		return
	if weapon_node:
		weapon_node.queue_free()
	weapon_node = Weapons.build_mesh(String(weapon["id"]), true)
	hand.add_child(weapon_node)
	# tamanho na primeira pessoa proporcional ao alcance da arma
	var tip := Weapons.tip_length(weapon_node)
	var s := (float(weapon["reach"]) * 0.56) / tip
	weapon_node.scale = Vector3.ONE * s
	fp_tip = tip * s
	# armas de uma mão: só a mão direita no cabo
	var two := bool(weapon.get("two_handed", false))
	if gauntlets.size() > 1:
		gauntlets[1].visible = two
		forearms[1].visible = two
	Game.set_layers(weapon_node, 4)
	if model:
		model.set_weapon(weapon)
		model.set_layers(2)


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or is_dead():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		var turn_scale := 0.55 if state == State.RELEASE else 1.0
		rotate_y(-motion.relative.x * Game.mouse_sensitivity * turn_scale)
		pitch = clampf(pitch - motion.relative.y * Game.mouse_sensitivity, -1.45, 1.45)
		head.rotation.x = pitch
		return
	if event.is_echo():
		return
	if event.is_action_pressed("attack_slash"):
		try_attack(Atk.SLASH)
	elif event.is_action_pressed("attack_overhead"):
		try_attack(Atk.OVERHEAD)
	elif event.is_action_pressed("attack_stab"):
		try_attack(Atk.STAB)
	elif event.is_action_pressed("kick"):
		try_attack(Atk.KICK)
	elif event.is_action_pressed("feint"):
		feint()
	elif event.is_action_pressed("block"):
		set_block(true, true)
	elif event.is_action_released("block"):
		set_block(false)
	else:
		for i in Weapons.count():
			if event.is_action_pressed("weapon_%d" % (i + 1)) and state == State.IDLE and not blocking:
				set_weapon(i)
				Game.selected_weapon = i


func _physics_process(delta: float) -> void:
	# continuar defendendo depois de um golpe se o botão seguir apertado
	if input_enabled and not is_dead() and not blocking and state == State.IDLE and Input.is_action_pressed("block"):
		set_block(true)
	super._physics_process(delta)


func _get_wish_dir() -> Vector3:
	if not input_enabled:
		return Vector3.ZERO
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := global_transform.basis * Vector3(v.x, 0, v.y)
	dir.y = 0.0
	return dir.normalized() * minf(v.length(), 1.0)


func _wants_sprint() -> bool:
	return input_enabled and Input.is_action_pressed("sprint")


func _wants_jump() -> bool:
	return input_enabled and Input.is_action_just_pressed("jump")


func _update_visuals(delta: float) -> void:
	model.animate(self, delta)
	if is_dead():
		trail.feed(Vector3.ZERO, Vector3.ZERO, false, delta)
		return
	if weapon_node:
		var t := weapon_node.global_transform
		trail.feed(t * Vector3(0, fp_tip * 0.45 / weapon_node.scale.x, 0), t * Vector3(0, fp_tip / weapon_node.scale.x, 0),
			state == State.RELEASE and attack != Atk.KICK, delta)
	var target := weapon_pose()
	var rate := 40.0 if state == State.RELEASE else 18.0
	hand.transform = hand.transform.interpolate_with(target, minf(1.0, rate * delta))
	_update_forearms()

	# balanço ao andar
	var flat := Vector2(velocity.x, velocity.z).length()
	if is_on_floor():
		bob_time += delta * flat * 1.8
	var bob := Vector3(cos(bob_time) * 0.012, absf(sin(bob_time)) * 0.018, 0) * clampf(flat / 4.0, 0.0, 1.5)
	viewmodel.position = Vector3(0.05, -1.6 * 0.6 - 0.08, -0.35) + bob

	# tremida de câmera
	shake = maxf(0.0, shake - delta * 3.0)
	camera.h_offset = randf_range(-1.0, 1.0) * shake * 0.08
	camera.v_offset = randf_range(-1.0, 1.0) * shake * 0.08


func _update_forearms() -> void:
	var inv := viewmodel.global_transform.affine_inverse()
	var wrists: Array[Vector3] = []
	for g in gauntlets:
		wrists.append(inv * (g.global_transform * WRIST))
	# a mão mais à direita usa o cotovelo direito (braços não se cruzam)
	var right := 0 if wrists.size() < 2 or not gauntlets[1].visible or wrists[0].x >= wrists[1].x else 1
	for k in forearms.size():
		var f := forearms[k]
		var wrist := wrists[k]
		# o cotovelo acompanha um pouco a mão (braço não é de pau)
		var hp := hand.transform.origin
		var elbow: Vector3 = ELBOWS[0 if k == right else 1] + Vector3((hp.x - 0.28) * 0.5, (hp.y - 1.1) * 0.55, (hp.z + 0.35) * 0.3)
		var dir := elbow - wrist
		if dir.length() < 0.01:
			continue
		var up := Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.FORWARD
		# o antebraço estica/encolhe um pouco para chegar ao cotovelo
		var stretch := clampf(dir.length() / FOREARM_LEN, 0.8, 1.38)
		f.transform = Transform3D(Basis.looking_at(dir, up) * Basis.from_scale(Vector3(1, 1, stretch)), wrist)


func _on_block_event(_parried: bool) -> void:
	model.flash("Block_Hit", 0.35)


func _on_hurt(_amount: float) -> void:
	model.hit_flash()


func add_shake(amount: float) -> void:
	shake = minf(1.0, shake + amount)


func _on_died() -> void:
	input_enabled = false
	viewmodel.visible = false
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(head, "position:y", 0.35, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(head, "rotation:z", 1.2, 0.8)
