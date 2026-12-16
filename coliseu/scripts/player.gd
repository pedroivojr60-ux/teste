class_name Player
extends Fighter
## Jogador em primeira pessoa.

var head: Node3D
var camera: Camera3D
var viewmodel: Node3D
var hand: Node3D
var weapon_node: Node3D
var model: CharacterModel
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
	model = CharacterModel.new()
	add_child(model)
	var o := CharacterModel.Outfit.new()
	o.tabard = Color(0.66, 0.62, 0.55)
	o.cross = Color(0.55, 0.05, 0.05)
	o.helmet = 0
	o.cape_color = Color(0.3, 0.03, 0.04)
	model.build(o)

	# luz quente suave que acompanha o jogador, para ler os inimigos no escuro
	var lantern := OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.72, 0.45)
	lantern.omni_range = 8.0
	lantern.omni_attenuation = 1.6
	lantern.light_energy = 0.45
	lantern.position = Vector3(0.3, 0.1, 0.3)
	head.add_child(lantern)

	viewmodel = Node3D.new()
	viewmodel.scale = Vector3.ONE * 0.6
	camera.add_child(viewmodel)
	hand = Node3D.new()
	viewmodel.add_child(hand)
	# luvas
	hand.add_child(Game.box(Vector3(0.09, 0.1, 0.11), Color(0.3, 0.2, 0.13), Vector3(0, 0.0, 0)))
	hand.add_child(Game.box(Vector3(0.09, 0.1, 0.11), Color(0.3, 0.2, 0.13), Vector3(0, -0.13, 0)))
	super._ready()
	hand.transform = idle_pose()
	model.hand.transform = idle_pose()
	Game.set_layers(model, 2)
	Game.set_layers(viewmodel, 4)


func _on_weapon_changed() -> void:
	if hand == null:
		return
	if weapon_node:
		weapon_node.queue_free()
	weapon_node = Weapons.build_mesh(String(weapon["id"]))
	hand.add_child(weapon_node)
	Game.set_layers(weapon_node, 4)
	if model:
		model.set_weapon(String(weapon["id"]))
		Game.set_layers(model, 2)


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
		return
	var target := weapon_pose()
	var rate := 40.0 if state == State.RELEASE else 18.0
	hand.transform = hand.transform.interpolate_with(target, minf(1.0, rate * delta))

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


func add_shake(amount: float) -> void:
	shake = minf(1.0, shake + amount)


func _on_died() -> void:
	input_enabled = false
	viewmodel.visible = false
	model.fall()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(head, "position:y", 0.35, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(head, "rotation:z", 1.2, 0.8)
