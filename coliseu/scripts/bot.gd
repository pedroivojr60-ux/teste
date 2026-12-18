class_name Bot
extends Fighter
## Gladiador controlado pelo computador.
## skill (0..1) controla reflexo, chance de defender, de aparar e de fintar.

var skill := 0.4
var aggressive := false
var model: KayCharacter
var kind := "cavaleiro_negro"
var trail: WeaponTrail
var spawn_lock := 0.0

var think_timer := 1.0
var strafe_dir := 1.0
var strafe_timer := 0.0
var watching_attack := false
var pending_block := false
var reaction_timer := 0.0
var block_hold := 0.0
var dodge_timer := 0.0      # recuando de um chute
var feint_timer := -1.0
var wish := Vector3.ZERO
var target_override: Fighter = null

var bar_root: Node3D
var bar_fill: MeshInstance3D
var name_label: Label3D


func setup(p_weapon: int, p_skill: float, p_kind: String, p_name: String, p_health: float) -> void:
	weapon_index = p_weapon
	skill = p_skill
	kind = p_kind
	display_name = p_name
	max_health = p_health
	health = p_health
	move_speed = 3.9 + skill * 0.7


func _ready() -> void:
	team = 1
	model = KayCharacter.new()
	add_child(model)
	model.variant = randi() % 100000 + 1
	model.build(kind)
	trail = WeaponTrail.new()
	trail.color = Color(1.0, 0.55, 0.45) if kind.contains("sangue") or kind == "carrasco" else Color(0.9, 0.9, 1.0)
	add_child(trail)
	_build_bar()
	super._ready()
	think_timer = randf_range(0.8, 1.6)
	strafe_dir = 1.0 if randf() < 0.5 else -1.0


func _on_weapon_changed() -> void:
	if model:
		model.set_weapon(weapon)


func _build_bar() -> void:
	bar_root = Node3D.new()
	bar_root.position = Vector3(0, 2.2, 0)
	add_child(bar_root)
	var bg := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.07)
	bg.mesh = q
	bg.material_override = _unshaded(Color(0.05, 0.05, 0.05, 0.8))
	bar_root.add_child(bg)
	bar_fill = MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(0.76, 0.04)
	bar_fill.mesh = q2
	bar_fill.material_override = _unshaded(Color(0.7, 0.06, 0.05))
	bar_fill.position = Vector3(0, 0, 0.002)
	bar_root.add_child(bar_fill)
	name_label = Label3D.new()
	name_label.text = display_name
	name_label.font_size = 48
	name_label.pixel_size = 0.0025
	name_label.outline_size = 14
	name_label.modulate = Color(1, 0.95, 0.85)
	name_label.position = Vector3(0, 0.14, 0)
	bar_root.add_child(name_label)


func _unshaded(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


# ---------------------------------------------------------------- IA

func _physics_process(delta: float) -> void:
	if spawn_lock > 0.0:
		spawn_lock -= delta
		wish = Vector3.ZERO
		_update_visuals(delta)
		return
	_think(delta)
	super._physics_process(delta)


## Entrada em cena: esqueletos brotam do chão.
func rise(duration := 1.6) -> void:
	spawn_lock = duration
	model.spawn_rise(duration)
	Game.burst(global_position + Vector3(0, 0.2, 0), Color(0.25, 0.2, 0.17), 24, 3.0)


func _think(delta: float) -> void:
	wish = Vector3.ZERO
	if is_dead():
		return
	var target := _current_target()
	model.set_cheering(target != null and target.is_dead())
	if target == null or target.is_dead():
		set_block(false)
		return

	var to_t := target.global_position - global_position
	to_t.y = 0.0
	var dist := to_t.length()
	var dirn := to_t / maxf(dist, 0.01)

	# virar para o alvo (mais devagar durante o golpe: dá para "driblar")
	var desired_yaw := atan2(-to_t.x, -to_t.z)
	var turn := 7.0 if state != State.RELEASE else 2.2
	rotation.y = rotate_toward(rotation.y, desired_yaw, turn * delta)

	_defend(target, dist, delta)
	_attack_logic(target, dist, delta)

	# movimento: aproximar, manter distância e circular
	strafe_timer -= delta
	if strafe_timer <= 0.0:
		strafe_timer = randf_range(1.0, 2.5)
		if randf() < 0.4:
			strafe_dir = -strafe_dir
	# a lâmina precisa encostar de verdade: fica um pouco dentro do alcance
	var ideal: float = (float(weapon["reach"]) - 0.45) if aggressive else 4.2
	var side := Vector3(-dirn.z, 0, dirn.x) * strafe_dir
	if dist > ideal + 0.4:
		wish = dirn + side * 0.25
	elif dist < ideal - 0.5:
		wish = -dirn * 0.8 + side * 0.4
	else:
		wish = side * (0.6 if aggressive else 0.4)
	if dodge_timer > 0.0:
		dodge_timer -= delta
		wish = -dirn + side * 0.3
	for node in get_tree().get_nodes_in_group("fighters"):
		var o := node as Fighter
		if o == self or o == null or o.team != team or o.is_dead():
			continue
		var away := global_position - o.global_position
		away.y = 0.0
		var d := away.length()
		if d < 1.6 and d > 0.01:
			wish += away / d * (1.6 - d)
	wish = wish.limit_length(1.0)


func _defend(target: Fighter, dist: float, delta: float) -> void:
	var t_rel := target.to_local(global_position)
	var target_facing_me := absf(rad_to_deg(atan2(-t_rel.x, -t_rel.z))) < 50.0
	var attacking := target.state == State.WINDUP or target.state == State.RELEASE
	var in_reach := dist < target.reach() + 0.6
	# chute vindo: defender não adianta (quebra a guarda); os bons recuam
	if target.state == State.WINDUP and target.attack == Atk.KICK and in_reach:
		if blocking and randf() < skill * delta * 8.0:
			set_block(false)
			dodge_timer = 0.4
		pending_block = false
		return
	var threatened := attacking and target.attack != Atk.KICK and in_reach and target_facing_me
	if threatened and not watching_attack:
		watching_attack = true
		var chance := 0.25 + skill * 0.65
		if target.state == State.RELEASE:
			chance *= 0.45   # percebeu tarde
		var enemy_left := target.state_duration - target.state_time if target.state == State.WINDUP else 0.0
		# eu acerto primeiro? então sigo no golpe (troca a meu favor)
		var mine_first := state == State.WINDUP and attack != Atk.KICK \
			and (state_duration - state_time) + 0.06 < enemy_left and dist < reach()
		if not mine_first and randf() < chance:
			var react := lerpf(0.34, 0.1, skill) + randf() * 0.08
			# os habilidosos esperam para levantar a guarda perto do impacto (aparada)
			var wait := enemy_left - lerpf(0.4, 0.12, skill) - randf() * 0.1
			reaction_timer = maxf(react, wait)
			pending_block = true
	if not attacking:
		watching_attack = false
		pending_block = false

	if pending_block:
		reaction_timer -= delta
		if reaction_timer <= 0.0:
			set_block(true, true)
			if blocking:
				pending_block = false
				block_hold = 0.35
			elif not threatened:
				pending_block = false   # a chance passou
	if blocking:
		block_hold -= delta
		if attacking and in_reach:
			block_hold = maxf(block_hold, 0.12)
		if block_hold <= 0.0:
			set_block(false)


func _attack_logic(target: Fighter, dist: float, delta: float) -> void:
	if feint_timer >= 0.0:
		feint_timer -= delta
		if feint_timer < 0.0:
			feint()
	if blocking or pending_block or state != State.IDLE:
		return
	var in_range := dist < float(weapon["reach"]) - 0.05
	# contra-ataque depois de aparar
	if riposte_timer > 0.0 and in_range and randf() < skill:
		try_attack(_pick_attack(target))
		return
	think_timer -= delta
	if think_timer > 0.0:
		return
	think_timer = randf_range(0.35, 1.2) * lerpf(1.7, 0.7, skill)
	if aggressive and in_range:
		if try_attack(_pick_attack(target)) and attack != Atk.KICK and randf() < skill * 0.3:
			feint_timer = state_duration * randf_range(0.3, 0.6)


func _pick_attack(target: Fighter) -> int:
	var r := randf()
	if target.blocking and r < 0.35:
		return Atk.KICK
	if r < 0.45:
		return Atk.SLASH
	if r < 0.72:
		return Atk.OVERHEAD
	if r < 0.94:
		return Atk.STAB
	return Atk.KICK


func _current_target() -> Fighter:
	if target_override and is_instance_valid(target_override):
		return target_override
	return Game.player as Fighter


var look_override := Vector3.INF   # para testes


func look_point() -> Vector3:
	if look_override != Vector3.INF:
		return look_override
	var t := _current_target()
	if t == null or not is_instance_valid(t) or t.is_dead():
		return Vector3.INF
	return t.global_position + Vector3(0, 1.55, 0)


func _get_wish_dir() -> Vector3:
	return wish


func _wants_sprint() -> bool:
	var t := _current_target()
	if t == null:
		return false
	return aggressive and global_position.distance_to(t.global_position) > 8.0


# ---------------------------------------------------------------- Visual

func _update_visuals(delta: float) -> void:
	model.animate(self, delta)
	var pts: Array = model.blade_points()
	if pts.size() == 2:
		trail.feed(pts[0], pts[1], state == State.RELEASE and attack != Atk.KICK, delta)
	var cam := get_viewport().get_camera_3d()
	if cam and not is_dead():
		var cp := cam.global_position
		var d := cp.distance_to(global_position)
		bar_root.visible = d < 16.0 or health < max_health
		# de longe a barra cresce um pouco para continuar legível
		var sc := clampf(d / 6.0, 0.6, 2.0)
		bar_root.scale = Vector3.ONE * sc
		# se a barra de outro lutador mais perto da câmera cobre esta, sobe esta
		var lift := 0.0
		if bar_root.visible and not cam.is_position_behind(global_position):
			var my_scr := cam.unproject_position(global_position + Vector3(0, 2.2, 0))
			var px_per_m := cam.unproject_position(global_position + Vector3(0, 2.2, 0) + cam.global_basis.x).distance_to(my_scr)
			for node in get_tree().get_nodes_in_group("fighters"):
				var o := node as Bot
				if o == null or o == self or o.is_dead() or not o.bar_root.visible:
					continue
				var od := cp.distance_to(o.global_position)
				if od >= d or cam.is_position_behind(o.global_position):
					continue
				var o_scr := cam.unproject_position(o.bar_root.global_position)
				var w := 0.8 * px_per_m * sc
				var h := 0.32 * px_per_m * sc
				if absf(o_scr.x - my_scr.x) < w and absf(o_scr.y - my_scr.y) < h:
					lift = maxf(lift, (h - (o_scr.y - my_scr.y)) / maxf(px_per_m, 1.0))
		bar_root.position.y = lerpf(bar_root.position.y, 2.2 + minf(lift, 1.2), minf(1.0, delta * 10.0))
		# nome só para quem está perto ou na mira; os outros mostram só a barra
		var aim := -cam.global_basis.z
		var to := (global_position + Vector3(0, 1.4, 0) - cp).normalized()
		name_label.visible = d < 9.0 or aim.dot(to) > 0.985
		if cp.distance_to(bar_root.global_position) > 0.1:
			bar_root.look_at(Vector3(cp.x, bar_root.global_position.y, cp.z), Vector3.UP, true)
	var ratio := clampf(health / max_health, 0.0, 1.0)
	bar_fill.scale.x = maxf(ratio, 0.001)
	bar_fill.position.x = -0.38 * (1.0 - ratio)


func _on_block_event(_parried: bool) -> void:
	model.flash("Block_Hit", 0.35)


func _on_hurt(_amount: float) -> void:
	model.hit_flash()
	# todo golpe recebido aparece no corpo (o atordoamento tem a sua própria)
	if state == State.IDLE and not is_dead():
		model.flash("Hit_" + last_hit_kind, 0.45)


func _on_died() -> void:
	bar_root.visible = false
	# o corpo afunda no chão depois de um tempo
	var tw := create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(model, "position:y", -1.2, 2.0)
	tw.tween_callback(queue_free)


## Parte da arma que acerta: a lâmina inteira (corte) ou só a cabeça (impacto).
func weapon_hit_segment() -> Array:
	if model == null:
		return []
	return model.weapon_segment(0.62 if is_blunt() else 0.18, 1.0)
