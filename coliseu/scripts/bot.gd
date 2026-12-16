class_name Bot
extends Fighter
## Gladiador controlado pelo computador.
## skill (0..1) controla reflexo, chance de defender, de aparar e de fintar.

var skill := 0.4
var aggressive := false
var model: CharacterModel
var tunic := Color(0.6, 0.15, 0.12)
var helmet_style := 0

var think_timer := 1.0
var strafe_dir := 1.0
var strafe_timer := 0.0
var watching_attack := false
var pending_block := false
var reaction_timer := 0.0
var block_hold := 0.0
var feint_timer := -1.0
var wish := Vector3.ZERO
var target_override: Fighter = null

var bar_root: Node3D
var bar_fill: MeshInstance3D
var name_label: Label3D


func setup(p_weapon: int, p_skill: float, p_tunic: Color, p_name: String, p_health: float) -> void:
	weapon_index = p_weapon
	skill = p_skill
	tunic = p_tunic
	display_name = p_name
	max_health = p_health
	health = p_health
	helmet_style = randi() % 3
	move_speed = 3.9 + skill * 0.7


func _ready() -> void:
	team = 1
	model = CharacterModel.new()
	add_child(model)
	model.build(tunic, helmet_style)
	_build_bar()
	super._ready()
	model.hand.transform = idle_pose()
	think_timer = randf_range(0.8, 1.6)
	strafe_dir = 1.0 if randf() < 0.5 else -1.0


func _on_weapon_changed() -> void:
	if model:
		model.set_weapon(String(weapon["id"]))


func _build_bar() -> void:
	bar_root = Node3D.new()
	bar_root.position = Vector3(0, 2.25, 0)
	add_child(bar_root)
	var bg := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.09)
	bg.mesh = q
	bg.material_override = _unshaded(Color(0.05, 0.05, 0.05, 0.8))
	bar_root.add_child(bg)
	bar_fill = MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(0.76, 0.06)
	bar_fill.mesh = q2
	bar_fill.material_override = _unshaded(Color(0.85, 0.12, 0.1))
	bar_fill.position = Vector3(0, 0, 0.002)
	bar_root.add_child(bar_fill)
	name_label = Label3D.new()
	name_label.text = display_name
	name_label.font_size = 40
	name_label.pixel_size = 0.0025
	name_label.outline_size = 10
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
	_think(delta)
	super._physics_process(delta)


func _think(delta: float) -> void:
	wish = Vector3.ZERO
	if is_dead():
		return
	var target := _current_target()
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
	var ideal: float = (float(weapon["reach"]) - 0.25) if aggressive else 4.2
	var side := Vector3(-dirn.z, 0, dirn.x) * strafe_dir
	if dist > ideal + 0.4:
		wish = dirn + side * 0.25
	elif dist < ideal - 0.5:
		wish = -dirn * 0.8 + side * 0.4
	else:
		wish = side * (0.6 if aggressive else 0.4)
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
	var threatened := target.state == State.WINDUP and target.attack != Atk.KICK \
		and dist < target.reach() + 1.0 and target_facing_me
	if threatened and not watching_attack and state != State.RELEASE:
		watching_attack = true
		if randf() < 0.1 + skill * 0.8:
			var remaining := target.state_duration - target.state_time
			var react := lerpf(0.38, 0.12, skill) + randf() * 0.1
			reaction_timer = maxf(react, remaining - randf_range(0.06, 0.45))
			pending_block = true
	if target.state != State.WINDUP and target.state != State.RELEASE:
		watching_attack = false

	if pending_block:
		reaction_timer -= delta
		if reaction_timer <= 0.0:
			pending_block = false
			set_block(true, true)
			block_hold = 0.45
	if blocking:
		block_hold -= delta
		if target.state == State.WINDUP or target.state == State.RELEASE:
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
	var in_range := dist < float(weapon["reach"]) + 0.5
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
	var cam := get_viewport().get_camera_3d()
	if cam and bar_root.visible:
		var cp := cam.global_position
		bar_root.look_at(Vector3(cp.x, bar_root.global_position.y, cp.z), Vector3.UP, true)
	var ratio := clampf(health / max_health, 0.0, 1.0)
	bar_fill.scale.x = maxf(ratio, 0.001)
	bar_fill.position.x = -0.38 * (1.0 - ratio)


func _on_died() -> void:
	bar_root.visible = false
	model.fall()
	get_tree().create_timer(6.0).timeout.connect(queue_free)
