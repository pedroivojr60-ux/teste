class_name Player
extends Fighter
## Jogador em primeira pessoa.

var head: Node3D
var camera: Camera3D
var viewmodel: Node3D
var hand: Node3D
var weapon_node: Node3D
var fp_leg: Node3D
var equip_t := 1.0
const EQUIP_TIME := 0.5
const LEG_HIDDEN := Vector3(0.12, -1.25, -0.3)
var model: KayCharacter
var trail: WeaponTrail
var fp_tip := 1.0
var gauntlets: Array[Node3D] = []
var forearms: Array[Node3D] = []
var uppers: Array[Node3D] = []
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
var look_sway := Vector2.ZERO    # a arma atrasa um pouco atrás do mouse
var cam_kick := Vector3.ZERO     # tranco da câmera ao levar golpe (pitch, yaw, roll)
var jolt := Vector3.ZERO         # tranco da arma ao acertar/bater na defesa
var _was_rebound := false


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
	# o golpe "pesa" ao acertar: armas pesadas dão um tranco maior e tremem a câmera
	landed_hit.connect(func(_a, _t, _d):
		var h := maxf(weight_f(), 0.0)
		jolt += Vector3(-0.01, 0.02, 0.06) * (1.0 + 0.9 * h)
		if is_blunt():
			add_shake(0.12 + 0.14 * h))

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
		var u := Node3D.new()
		u.add_child(BlockyBody.fp_upperarm(PLAYER_KIND))
		viewmodel.add_child(u)
		uppers.append(u)
	# perna do chute: fica escondida abaixo da tela e só aparece ao chutar
	fp_leg = Node3D.new()
	fp_leg.add_child(BlockyBody.fp_leg(PLAYER_KIND))
	fp_leg.position = LEG_HIDDEN
	fp_leg.visible = false
	camera.add_child(fp_leg)
	trail = WeaponTrail.new()
	add_child(trail)
	super._ready()
	hand.transform = idle_pose()
	model.set_layers(2)
	Game.set_layers(viewmodel, 4)
	Game.set_layers(fp_leg, 4)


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
		uppers[1].visible = two
	Game.set_layers(weapon_node, 4)
	equip_t = 0.0   # a arma sobe da parte de baixo da tela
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
		look_sway += motion.relative * 0.0009 * (1.0 + 0.5 * maxf(weight_f(), 0.0) - 0.25 * maxf(-weight_f(), 0.0))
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
	# peso: armas pesadas seguem a mão com atraso (inércia); leves respondem na hora
	var h := maxf(weight_f(), 0.0)
	var l := maxf(-weight_f(), 0.0)
	var rate := (40.0 * (1.0 - 0.22 * h) + 10.0 * l) if state == State.RELEASE else (18.0 * (1.0 - 0.2 * h) + 6.0 * l)
	hand.transform = hand.transform.interpolate_with(target, minf(1.0, rate * delta))
	_update_forearms()

	# balanço ao andar
	var flat := Vector2(velocity.x, velocity.z).length()
	if is_on_floor():
		bob_time += delta * flat * 1.8
	var bob := Vector3(cos(bob_time) * 0.012, absf(sin(bob_time)) * 0.018, 0) * clampf(flat / 4.0, 0.0, 1.5) * (1.0 + 0.6 * h)
	# balanço da arma: atrasa atrás do mouse e abaixa ao correr
	look_sway = look_sway.lerp(Vector2.ZERO, minf(1.0, 10.0 / (1.0 + 0.6 * h) * delta)).limit_length(0.12 * (1.0 + 0.5 * h))
	var running := flat > 5.5 and state == State.IDLE and not blocking
	var run_tilt := 1.0 if running else 0.0
	jolt = jolt.lerp(Vector3.ZERO, minf(1.0, 9.0 * delta))
	if rebound and not _was_rebound:
		jolt += Vector3(0.02, 0.05, 0.09)    # a arma quica de volta
	_was_rebound = rebound
	var kick_aside := _update_kick_leg()
	# sacar a arma: vem de baixo, girada, e assenta na guarda
	var draw := Vector3.ZERO
	var draw_rot := Vector3.ZERO
	if equip_t < 1.0:
		equip_t = minf(1.0, equip_t + delta / (EQUIP_TIME * (1.0 + 0.3 * h)))
		var e := 1.0 - pow(1.0 - equip_t, 3.0)
		draw = Vector3(0.05, -0.45, 0.1) * (1.0 - e)
		draw_rot = Vector3(-0.9, 0.0, -0.5) * (1.0 - e)
	viewmodel.position = viewmodel.position.lerp(Vector3(0.05, -1.6 * 0.6 - 0.08 - run_tilt * 0.05 * (1.0 + h), -0.35) + bob + kick_aside + draw, minf(1.0, 20.0 * delta) if equip_t >= 1.0 else 1.0) + jolt
	viewmodel.rotation = viewmodel.rotation.lerp(Vector3(look_sway.y + run_tilt * 0.12, look_sway.x - run_tilt * 0.25, -look_sway.x * 0.5 - run_tilt * 0.18) + draw_rot, minf(1.0, 8.0 * delta) if equip_t >= 1.0 else 1.0)

	# a câmera acompanha o golpe (inclina no corte, mergulha no golpe por cima)
	var roll := 0.0
	var dip := 0.0
	var lunge := 0.0
	var heave := 0.0   # a câmera afunda junto com o corpo nos golpes pesados
	var p := progress()
	if attack == Atk.KICK:
		# chute: a câmera recua um pouco ao erguer a perna e avança no empurrão
		match state:
			# o olhar desce para acompanhar o pé (como no Mordhau)
			State.WINDUP:
				dip = -0.12 * smoothstep(0.0, 1.0, p)
				lunge = -0.04 * smoothstep(0.0, 1.0, p)
			State.RELEASE:
				dip = lerpf(-0.12, -0.24, p)
				lunge = 0.1 * sin(PI * minf(1.0, p * 1.3))
			State.RECOVERY:
				dip = -0.24 * (1.0 - smoothstep(0.0, 1.0, p))
	if attack != Atk.KICK:
		match state:
			State.WINDUP:
				var sm := smoothstep(0.0, 1.0, p)
				if attack == Atk.SLASH:
					roll = -0.025 * slash_dir * sm * (1.0 + 0.8 * h)
				elif attack == Atk.OVERHEAD:
					dip = 0.035 * sm * (1.0 + 0.7 * h)
			State.RELEASE:
				var arc := sin(PI * p)
				heave = -0.045 * h * sin(PI * minf(p * 0.8 + 0.2, 1.0))
				if attack == Atk.SLASH:
					roll = 0.05 * slash_dir * arc
				elif attack == Atk.OVERHEAD:
					dip = lerpf(0.035, -0.06, p)
				else:
					lunge = 0.12 * arc
			State.RECOVERY:
				if attack == Atk.OVERHEAD:
					dip = -0.06 * (1.0 - smoothstep(0.0, 1.0, p))
				heave = -0.04 * h * (1.0 - smoothstep(0.0, 0.7, p))
	var wscale := (1.0 + 0.45 * h) * (1.0 - 0.3 * l)
	roll *= wscale
	dip *= wscale
	lunge *= wscale
	cam_kick = cam_kick.lerp(Vector3.ZERO, minf(1.0, 7.0 * delta))
	var k := minf(1.0, 14.0 * delta)
	camera.rotation.x = lerpf(camera.rotation.x, dip + cam_kick.x, k)
	camera.rotation.y = lerpf(camera.rotation.y, cam_kick.y, k)
	camera.rotation.z = lerpf(camera.rotation.z, roll + cam_kick.z, k)
	camera.position.z = lerpf(camera.position.z, -lunge, k)
	camera.position.y = lerpf(camera.position.y, heave, k)

	# tremida de câmera
	shake = maxf(0.0, shake - delta * 3.0)
	camera.h_offset = randf_range(-1.0, 1.0) * shake * 0.08
	camera.v_offset = randf_range(-1.0, 1.0) * shake * 0.08


## Braços da 1ª pessoa como articulação de verdade (dois ossos): do ombro,
## fora da tela, ao pulso que segura a arma; o cotovelo dobra para fora e
## para baixo, então o antebraço não estica nem os braços se cruzam.
const SHOULDERS := [Vector3(0.5, 1.2, 0.5), Vector3(-0.55, 1.2, 0.5)]
const UPPER_LEN := 0.66
const FORE_LEN := 0.62
const UPPER_MESH := 0.4


func _update_forearms() -> void:
	var inv := viewmodel.global_transform.affine_inverse()
	var wrists: Array[Vector3] = []
	for g in gauntlets:
		wrists.append(inv * (g.global_transform * WRIST))
	# a mão mais à direita usa o ombro direito (braços não se cruzam)
	var right := 0 if wrists.size() < 2 or not gauntlets[1].visible or wrists[0].x >= wrists[1].x else 1
	for k in forearms.size():
		var side := 1.0 if k == right else -1.0
		var sh: Vector3 = SHOULDERS[0 if k == right else 1]
		var wrist := wrists[k]
		var sw := wrist - sh
		var d := sw.length()
		if d < 0.01:
			continue
		var n := sw / d
		var lu := UPPER_LEN
		var lf := FORE_LEN
		# longe demais: os dois ossos esticam um pouco (como todo jogo em 1ª pessoa)
		var reach := lu + lf
		if d > reach * 0.98:
			var k2 := d / (reach * 0.98)
			lu *= k2
			lf *= k2
		var a := (lu * lu - lf * lf + d * d) / (2.0 * d)
		var hh := sqrt(maxf(lu * lu - a * a, 0.0))
		# o cotovelo aponta para fora e para baixo
		var pole := Vector3(side, -1.2, 0.2)
		var perp := (pole - n * pole.dot(n))
		if perp.length() < 0.001:
			perp = Vector3.DOWN
		perp = perp.normalized()
		var elbow := sh + n * a + perp * hh
		var f := forearms[k]
		var fd := elbow - wrist
		var up := Vector3.UP if absf(fd.normalized().y) < 0.95 else Vector3.FORWARD
		f.transform = Transform3D(Basis.looking_at(fd, up) * Basis.from_scale(Vector3(1, 1, fd.length() / FOREARM_LEN)), wrist)
		var u := uppers[k]
		var ud := sh - elbow
		var up2 := Vector3.UP if absf(ud.normalized().y) < 0.95 else Vector3.FORWARD
		u.transform = Transform3D(Basis.looking_at(ud, up2) * Basis.from_scale(Vector3(1, 1, ud.length() / UPPER_MESH)), elbow)


## Perna do chute em 1ª pessoa: o joelho sobe, a sola empurra para a frente
## e a perna volta para baixo da tela. Devolve o quanto a arma se afasta.
func _update_kick_leg() -> Vector3:
	if fp_leg == null:
		return Vector3.ZERO
	var kicking := attack == Atk.KICK and (state == State.WINDUP or state == State.RELEASE or state == State.RECOVERY)
	fp_leg.visible = kicking
	if not kicking:
		fp_leg.position = LEG_HIDDEN
		return Vector3.ZERO
	var p := progress()
	var knee_up := Vector3(0.12, -0.62, -0.4)     # joelho erguido, canela para baixo
	var thrust := Vector3(0.09, -0.5, -0.45)     # perna esticada, sola para a frente
	var pos := LEG_HIDDEN
	var ang := 0.0
	var aside := 0.0
	match state:
		State.WINDUP:
			var e := smoothstep(0.0, 1.0, p)
			pos = LEG_HIDDEN.lerp(knee_up, e)
			ang = lerpf(0.2, 0.6, e)
			aside = e
		State.RELEASE:
			var e := 1.0 - pow(1.0 - p, 3.0)
			pos = knee_up.lerp(thrust, e)
			ang = lerpf(0.6, 1.45, e)
			aside = 1.0
		State.RECOVERY:
			var e := smoothstep(0.0, 1.0, p)
			pos = thrust.lerp(LEG_HIDDEN, e)
			ang = lerpf(1.45, 0.3, e)
			aside = 1.0 - e
	fp_leg.position = pos
	fp_leg.rotation = Vector3(ang, 0.08, 0.0)
	# a arma sai da frente (sobe e vai para a direita) enquanto a perna trabalha
	return Vector3(0.06, 0.05, 0.02) * aside


func _on_block_event(_parried: bool) -> void:
	model.flash("Block_Hit", 0.35)


func _on_hurt(_amount: float) -> void:
	model.hit_flash()
	# a cabeça é jogada para o lado de onde veio o golpe
	match last_hit_kind:
		"L":
			cam_kick += Vector3(0.02, -0.05, -0.09)
		"R":
			cam_kick += Vector3(0.02, 0.05, 0.09)
		"Top":
			cam_kick += Vector3(-0.1, 0.0, randf_range(-0.03, 0.03))
		_:
			cam_kick += Vector3(-0.06, 0.0, 0.0)


func add_shake(amount: float) -> void:
	shake = minf(1.0, shake + amount)


func _on_died() -> void:
	input_enabled = false
	viewmodel.visible = false
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(head, "position:y", 0.35, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(head, "rotation:z", 1.2, 0.8)


## Parte da arma que acerta: a lâmina inteira (corte) ou só a cabeça (impacto).
func weapon_hit_segment() -> Array:
	if model == null:
		return []
	return model.weapon_segment(0.62 if is_blunt() else 0.18, 1.0)
