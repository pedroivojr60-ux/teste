class_name Fighter
extends CharacterBody3D
## Base de todo lutador (jogador e bots): vida, vigor, máquina de estados
## do combate, detecção de acerto, bloqueio/aparar e movimento.

signal died(fighter: Fighter, killer: Fighter)
signal got_hit(fighter: Fighter, attacker: Fighter, amount: float)
signal hit_blocked(defender: Fighter, attacker: Fighter, parried: bool)
signal landed_hit(attacker: Fighter, target: Fighter, amount: float)
signal weapon_changed(fighter: Fighter)

enum State { IDLE, WINDUP, RELEASE, RECOVERY, STAGGER, DEAD }
enum Atk { SLASH, OVERHEAD, STAB, KICK }

const GRAVITY := 20.0
const JUMP_SPEED := 6.5
const PARRY_WINDOW := 0.28      # segundos após apertar defender em que vira "aparar"
const BLOCK_RECHARGE := 0.35    # tempo sem defender para recuperar o aparar
const STAMINA_REGEN := 22.0
const STAMINA_DELAY := 0.9
const FEINT_COST := 10.0
const KICK_COST := 15.0
const SLASH_ARC := 80.0         # graus para cada lado no corte horizontal
const BODY_RADIUS := 0.45
const WINDUP_MULT := [1.0, 1.15, 0.85]
const REACH_BONUS := [0.0, 0.0, 0.1]
const HIT_RADIUS := 0.34      # raio do corpo para o acerto pela lâmina (com folga)

var team := 0
var display_name := "Lutador"
var max_health := 100.0
var health := 100.0
var max_stamina := 100.0
var stamina := 100.0
var move_speed := 4.6
var sprint_speed := 7.0

var weapon_index := 0
var weapon: Dictionary = {}

var state: State = State.IDLE
var state_time := 0.0
var state_duration := 0.0
var attack: Atk = Atk.SLASH
var slash_dir := -1.0
var did_hit := false
var hit_list: Array = []
var sweep_prev := 0.0
var queued_attack := -1
var rebound := false        # o último golpe bateu numa defesa (a arma quica)
var was_parried := false
var impact_stop := false    # arma de impacto acertou: parou no alvo (sem continuação)
var impact_p := 0.0
var impact_pending := -1.0  # acertou com arma de impacto: para quando o golpe chegar aqui         # em que ponto do golpe ela parou
var cut_drag := 0.0         # lâmina atravessando o alvo: o golpe perde velocidade um instante
var anim_rate := 1.0
var test_grounded := false  # só nas ferramentas de teste (sem física rodando)        # multiplica a velocidade da animação (o corte "arrasta" na carne)
const IMPACT_HOLD := 0.11
const WEIGHT_F := {"L": -1.0, "": 0.0, "H": 1.0, "X": 1.6}
var last_hit_kind := "L"     # de onde veio o último golpe: L, R, Top, Stab    # o atordoamento atual veio de uma aparada

var blocking := false
var block_time := 0.0
var last_block_release := -10.0
var parry_available := false
var riposte_timer := 0.0
var stamina_delay := 0.0
var clock := 0.0
var feint_clock := -10.0   # quando fintou pela última vez (para o "puxão" visível)
var feint_from := Transform3D()


func _ready() -> void:
	add_to_group("fighters")
	collision_layer = 2
	collision_mask = 1 | 2
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	shape.shape = cap
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)
	if weapon.is_empty():
		set_weapon(weapon_index)


func set_weapon(index: int) -> void:
	weapon_index = index
	weapon = Weapons.get_weapon(index)
	weapon_changed.emit(self)
	_on_weapon_changed()


func is_dead() -> bool:
	return state == State.DEAD


func reach() -> float:
	if attack == Atk.KICK:
		return 1.4
	return float(weapon["reach"]) + float(REACH_BONUS[attack])


func progress() -> float:
	return clampf(state_time / maxf(state_duration, 0.001), 0.0, 1.0)


# ---------------------------------------------------------------- Ações

func can_start_attack() -> bool:
	if state == State.IDLE:
		return true
	return state == State.RECOVERY and state_time > state_duration * 0.35


func try_attack(a: int) -> bool:
	if state == State.DEAD or state == State.STAGGER:
		return false
	if not can_start_attack():
		if state == State.RELEASE or state == State.RECOVERY:
			queued_attack = a
		return false
	var cost: float = KICK_COST if a == Atk.KICK else float(weapon["stamina"])
	if stamina < cost * 0.5:
		return false
	_spend(cost)
	attack = a as Atk
	rebound = false
	was_parried = false
	impact_stop = false
	impact_pending = -1.0
	cut_drag = 0.0
	if attack == Atk.SLASH:
		slash_dir = -slash_dir
	blocking = false
	queued_attack = -1
	_enter(State.WINDUP)
	return true


func feint() -> bool:
	if state != State.WINDUP or attack == Atk.KICK:
		return false
	if state_time > state_duration * 0.75 or stamina < FEINT_COST:
		return false
	_spend(FEINT_COST)
	feint_from = weapon_pose()
	feint_clock = clock
	_enter(State.IDLE)
	Game.play_sfx("whoosh", global_position + Vector3(0, 1.3, 0), -10.0)
	return true


func set_block(on: bool, allow_feint := false) -> void:
	if on and not blocking:
		if state == State.WINDUP and allow_feint:
			if not feint():
				return
		# dá para sair da recuperação direto para a defesa (depois do primeiro terço)
		if state == State.RECOVERY and state_time > state_duration * 0.35:
			queued_attack = -1
			_enter(State.IDLE)
		if state != State.IDLE or stamina <= 1.0:
			return
		blocking = true
		block_time = 0.0
		parry_available = clock - last_block_release > BLOCK_RECHARGE
	elif not on and blocking:
		blocking = false
		last_block_release = clock


# ---------------------------------------------------------------- Ciclo

var _step_dist := 0.0


## Passos na areia: um som a cada passada (mais longa correndo).
func _footsteps(delta: float) -> void:
	if not is_on_floor() or is_dead():
		_step_dist = 0.0
		return
	var hv := Vector2(velocity.x, velocity.z).length()
	if hv < 0.5:
		_step_dist = minf(_step_dist, 0.3)
		return
	_step_dist += hv * delta
	var stride := 1.3 if hv > 4.5 else 0.8
	if _step_dist >= stride:
		_step_dist -= stride
		var vol := -12.0 + clampf((hv - 2.0) * 1.5, 0.0, 5.0)
		Game.play_sfx("step", global_position + Vector3(0, 0.05, 0), vol, 0.15)


func _physics_process(delta: float) -> void:
	clock += delta
	_footsteps(delta)
	if riposte_timer > 0.0:
		riposte_timer -= delta
	_update_combat(delta)
	_update_stamina(delta)
	_update_movement(delta)
	_update_visuals(delta)


func _phase_duration(st: State) -> float:
	match st:
		State.WINDUP:
			if attack == Atk.KICK:
				return 0.3
			var w: float = float(weapon["windup"]) * float(WINDUP_MULT[attack])
			if riposte_timer > 0.0:
				w *= 0.6
			return w
		State.RELEASE:
			return 0.15 if attack == Atk.KICK else float(weapon["release"])
		State.RECOVERY:
			if attack == Atk.KICK:
				return 0.35
			return float(weapon["recovery"]) * (0.7 if did_hit else 1.0)
	return 0.0


func _enter(st: State, duration := -1.0) -> void:
	state = st
	state_time = 0.0
	state_duration = duration if duration >= 0.0 else _phase_duration(st)
	if st == State.RELEASE:
		hit_list.clear()
		did_hit = false
		sweep_prev = _sweep_angle(0.0)
		_seg_prev = weapon_hit_segment()
		if attack != Atk.KICK:
			var heavy: bool = float(weapon["windup"]) >= 0.5
			Game.play_sfx("whoosh_heavy" if heavy else "whoosh", global_position + Vector3(0, 1.3, 0), -4.0)
	_on_state_entered(st)


func _enter_stagger(duration: float) -> void:
	was_parried = false
	blocking = false
	queued_attack = -1
	_enter(State.STAGGER, duration)


func _update_combat(delta: float) -> void:
	if state == State.DEAD:
		return
	if blocking:
		block_time += delta
	anim_rate = 1.0
	if cut_drag > 0.0:
		cut_drag -= delta
		if state == State.RELEASE:
			anim_rate = 0.35
	state_time += delta * anim_rate
	match state:
		State.WINDUP:
			if state_time >= state_duration:
				_enter(State.RELEASE)
		State.RELEASE:
			if impact_pending >= 0.0:
				if progress() >= impact_pending:
					impact_stop = true
					impact_p = impact_pending
					impact_pending = -1.0
					velocity += global_transform.basis.z * 0.6
					_enter(State.RECOVERY, float(weapon["recovery"]) * 0.9 + IMPACT_HOLD)
				return
			_check_hits()
			if state == State.RELEASE and state_time >= state_duration:
				_enter(State.RECOVERY)
		State.RECOVERY:
			if queued_attack >= 0 and state_time > state_duration * 0.35:
				var q := queued_attack
				queued_attack = -1
				state = State.IDLE
				try_attack(q)
			elif state_time >= state_duration:
				_enter(State.IDLE)
		State.STAGGER:
			if state_time >= state_duration:
				_enter(State.IDLE)


func _update_stamina(delta: float) -> void:
	if state == State.DEAD:
		return
	if stamina_delay > 0.0:
		stamina_delay -= delta
		return
	var rate := STAMINA_REGEN * (0.4 if blocking else 1.0)
	stamina = minf(max_stamina, stamina + rate * delta)


func _spend(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	stamina_delay = STAMINA_DELAY


# ---------------------------------------------------------------- Acertos

## Ângulo (graus) da lâmina no corte horizontal. Positivo = esquerda.
func _sweep_angle(p: float) -> float:
	return slash_dir * lerpf(-SLASH_ARC, SLASH_ARC, p)


func _damage() -> float:
	if attack == Atk.KICK:
		return 8.0
	var d: float = weapon["dmg"][attack]
	return d


var _seg_prev: Array = []


## Sobrescrito por Player e Bot: segmento global da parte da arma que acerta.
func weapon_hit_segment() -> Array:
	return []


static func _seg_seg_dist(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> float:
	# distância entre dois segmentos (amostrada: suficiente para o acerto)
	var best := 1e9
	for i in 7:
		var a := p1.lerp(q1, i / 6.0)
		best = minf(best, a.distance_to(Geometry3D.get_closest_point_to_segment(a, p2, q2)))
	for i in 7:
		var b := p2.lerp(q2, i / 6.0)
		best = minf(best, b.distance_to(Geometry3D.get_closest_point_to_segment(b, p1, q1)))
	return best


## Acerto pela posição real da arma: a lâmina varre o espaço entre o quadro
## anterior e o atual; acerta quem estiver encostado nessa faixa.
func _blade_hits() -> Array:
	var seg := weapon_hit_segment()
	if seg.is_empty():
		return []
	if _seg_prev.is_empty():
		_seg_prev = seg
	var out := []
	for node in get_tree().get_nodes_in_group("fighters"):
		var o := node as Fighter
		if o == null or o == self or o.team == team or o.is_dead() or hit_list.has(o):
			continue
		if o.global_position.distance_to(global_position) > 4.0:
			continue
		var c0 := o.global_position + Vector3(0, 0.25, 0)
		var c1 := o.global_position + Vector3(0, 1.8, 0)
		for k in 4:
			var u := k / 3.0
			var a: Vector3 = (_seg_prev[0] as Vector3).lerp(seg[0], u)
			var b: Vector3 = (_seg_prev[1] as Vector3).lerp(seg[1], u)
			if _seg_seg_dist(a, b, c0, c1) < HIT_RADIUS:
				out.append(o)
				break
	_seg_prev = seg
	return out


func _check_hits() -> void:
	if attack != Atk.KICK:
		var seg_test := weapon_hit_segment()
		if not seg_test.is_empty():
			for o in _blade_hits():
				if _resolve_hit(o, progress(), true):
					return
			return
	var p := progress()
	var cur := _sweep_angle(p)
	var r := reach()
	for node in get_tree().get_nodes_in_group("fighters"):
		var o := node as Fighter
		if o == null or o == self or o.team == team or o.is_dead() or hit_list.has(o):
			continue
		var local := to_local(o.global_position)
		if absf(local.y) > 1.3:
			continue
		var dist := Vector2(local.x, local.z).length()
		if dist > r + BODY_RADIUS:
			continue
		var ang := rad_to_deg(atan2(-local.x, -local.z))
		var margin := rad_to_deg(atan2(BODY_RADIUS, maxf(dist, 0.1)))
		var hit := false
		if attack == Atk.SLASH:
			hit = ang >= minf(sweep_prev, cur) - margin and ang <= maxf(sweep_prev, cur) + margin
		else:
			var cone := 40.0
			if attack == Atk.STAB:
				cone = 20.0
			elif attack == Atk.OVERHEAD:
				cone = 26.0
			hit = p >= 0.3 and absf(ang) <= cone + margin
		if not hit:
			continue
		if _resolve_hit(o, p):
			return
	sweep_prev = cur


## Aplica o golpe em `o`. Devolve true se o golpe acabou ali (defesa, aparada, impacto).
func _resolve_hit(o: Fighter, p: float, exact := false) -> bool:
	hit_list.append(o)
	var result := o.receive_hit(self, _damage(), attack)
	if result == "parry":
		_enter_stagger(0.75)
		was_parried = true
		velocity += global_transform.basis.z * 3.0   # cambaleia para trás
		return true
	if result == "block":
		rebound = true
		velocity += global_transform.basis.z * 1.0
		_enter(State.RECOVERY, float(weapon["recovery"]) * 0.8)
		return true
	if result == "hit":
		did_hit = true
		landed_hit.emit(self, o, _damage())
		if attack != Atk.KICK and is_blunt():
			# impacto: a arma segue até encostar no alvo e para ali (sem atravessar)
			var contact := 0.55
			if attack == Atk.OVERHEAD:
				contact = 0.62
			elif attack == Atk.STAB:
				contact = 0.75
			# pela lâmina o contato é exato; sem ela, estima pelo tipo de golpe
			impact_pending = p if exact else maxf(p, contact)
			return true
		# lâmina: atravessa e segue, mas perde velocidade por um instante
		cut_drag = 0.08 + 0.03 * weight_f()
	return false


## Recebe um golpe. Retorna "hit", "block", "parry" ou "none".
func is_blunt() -> bool:
	return String(weapon.get("kind", "cut")) == "blunt"


func weight_f() -> float:
	return float(WEIGHT_F.get(String(weapon.get("weight", "")), 0.0))


func receive_hit(attacker: Fighter, dmg: float, atk: int) -> String:
	if state == State.DEAD:
		return "none"
	var rel := to_local(attacker.global_position)
	var facing := absf(rad_to_deg(atan2(-rel.x, -rel.z))) < 75.0
	var push := (global_position - attacker.global_position)
	push.y = 0.0
	push = push.normalized()
	var impact := global_position + Vector3(0, 1.3, 0)

	match atk:
		Atk.OVERHEAD:
			last_hit_kind = "Top"
		Atk.STAB, Atk.KICK:
			last_hit_kind = "Stab"
		_:
			# corte da direita para a esquerda (de quem ataca) entra pela esquerda de quem leva
			last_hit_kind = "L" if attacker.slash_dir > 0.0 else "R"
	if atk == Atk.KICK:
		if blocking:
			set_block(false)
			_spend(25.0)
		Game.play_sfx("kick", impact)
		velocity += push * 5.0
		_take_damage(dmg, attacker)
		if state != State.DEAD:
			_enter_stagger(0.6)
		return "hit"

	if blocking and facing:
		if parry_available and block_time <= PARRY_WINDOW:
			riposte_timer = 0.7
			_spend(3.0)
			Game.play_sfx("parry", impact)
			Game.burst(impact - push * 0.5, Color(1.0, 0.7, 0.25), 18, 4.5, 6.0)
			hit_blocked.emit(self, attacker, true)
			_on_block_event(true)
			return "parry"
		_spend(dmg * 0.5 * float(attacker.weapon.get("block_drain", 1.0)))
		Game.play_sfx("clang", impact)
		Game.burst(impact - push * 0.5, Color(1.0, 0.65, 0.25), 10, 3.5, 5.0)
		hit_blocked.emit(self, attacker, false)
		_on_block_event(false)
		velocity += push * 1.5
		if stamina > 0.0:
			return "block"
		# guarda quebrada: o golpe passa com metade do dano
		dmg *= 0.5
		_enter_stagger(0.9)

	if state == State.WINDUP:
		_enter_stagger(0.3)   # levar golpe interrompe a preparação
	velocity += push * 2.5
	Game.play_sfx("hit", impact)
	if attacker and attacker.attack != Atk.KICK:
		# por cima do baque: estalo de armadura (impacto) ou corte (lâmina)
		Game.play_sfx("bonk" if attacker.is_blunt() else "slice", impact, -3.0)
	Game.burst(impact, Color(0.45, 0.02, 0.03), 22, 3.5)
	_take_damage(dmg, attacker)
	return "hit"


func _take_damage(amount: float, attacker: Fighter) -> void:
	health -= amount
	got_hit.emit(self, attacker, amount)
	_on_hurt(amount)
	if health <= 0.0:
		health = 0.0
		_die(attacker)


func _die(killer: Fighter) -> void:
	state = State.DEAD
	blocking = false
	collision_layer = 0
	collision_mask = 1
	died.emit(self, killer)
	_on_died()


# ---------------------------------------------------------------- Movimento

func _update_movement(delta: float) -> void:
	var wish := _get_wish_dir() if state != State.DEAD else Vector3.ZERO
	var speed := move_speed
	_sprint_factor = 0.0
	if _wants_sprint() and state == State.IDLE and not blocking and stamina > 1.0 and wish.length() > 0.1:
		_sprint_factor = _sprint_dir_factor(wish)
	if _sprint_factor > 0.0:
		speed = lerpf(move_speed, sprint_speed, _sprint_factor)
		stamina = maxf(0.0, stamina - 12.0 * _sprint_factor * delta)
		stamina_delay = 0.4
	if blocking:
		speed *= 0.6
	if state == State.WINDUP or state == State.RELEASE:
		speed *= 0.75
	elif state == State.STAGGER:
		speed *= 0.4
	var target := wish * speed
	var k := 1.0 - exp(-(12.0 if is_on_floor() else 2.0) * delta)
	velocity.x = lerpf(velocity.x, target.x, k)
	velocity.z = lerpf(velocity.z, target.z, k)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif _wants_jump() and state != State.DEAD and stamina >= 8.0:
		velocity.y = JUMP_SPEED
		_spend(8.0)
	move_and_slide()
	# Ninguém fica em pé na cabeça de ninguém: escorrega para o lado.
	if is_on_floor() and global_position.y > 0.6:
		for i in get_slide_collision_count():
			var other := get_slide_collision(i).get_collider()
			if other is Fighter:
				var away: Vector3 = global_position - (other as Fighter).global_position
				away.y = 0.0
				if away.length() < 0.05:
					away = Vector3(randf() - 0.5, 0, randf() - 0.5)
				global_position += away.normalized() * 0.08
				velocity.y = -2.0
				break
	if global_position.y > 12.0 or global_position.y < -5.0:
		global_position = Vector3(global_position.x * 0.8, 0.1, global_position.z * 0.8)
		velocity = Vector3.ZERO


# ---------------------------------------------------------------- Pose da arma
# Calcula onde a mão/arma está, no espaço do corpo (x = direita,
# y = cima, -z = frente). Usado tanto pela visão em 1ª pessoa quanto
# pelo modelo dos bots.

static func _pose(pos: Vector3, rx: float, ry: float, rz: float) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(rx), deg_to_rad(ry), deg_to_rad(rz))), pos)


func idle_pose() -> Transform3D:
	# pesadas ficam mais baixas e inclinadas (o peso puxa); leves mais altas e prontas
	var h := maxf(weight_f(), 0.0)
	var l := maxf(-weight_f(), 0.0)
	# guarda como se segura de verdade: o fio (e a cabeça do machado/martelo)
	# virado para o inimigo, não para o lado; lâmina erguida e com a ponta
	# inclinada para o centro da tela
	var t := _pose(Vector3(0.33 + 0.03 * h, 1.08 - 0.06 * h + 0.03 * l, -0.42 + 0.02 * h), -12.0 - 9.0 * h, -4.0, 9.0 - 5.0 * h)
	t.basis = t.basis * Basis(Vector3.UP, deg_to_rad(48.0))
	return t


func weapon_pose() -> Transform3D:
	var idle := idle_pose()
	var since := clock - feint_clock
	if state == State.IDLE and not blocking and since < 0.32:
		# finta: a arma é puxada de volta com um giro rápido do pulso
		var k := since / 0.32
		var back := feint_from.interpolate_with(idle, smoothstep(0.0, 1.0, minf(1.0, k * 1.6)))
		var twirl := sin(PI * k) * deg_to_rad(38.0)
		back.basis = back.basis * Basis(Vector3.UP, twirl)
		back.origin += Vector3(0, 0.04, 0.06) * sin(PI * k)
		return back
	if blocking:
		# defesa: arma erguida à direita, lâmina inclinada para a esquerda
		return _pose(Vector3(0.36, 1.46, -0.42), -6.0, -12.0, 64.0)
	var p := progress()
	var sm := smoothstep(0.0, 1.0, p)
	match state:
		State.WINDUP:
			# pesadas chegam ao alto cedo e "carregam"; leves vão direto
			var wf := weight_f()
			var e := sm
			if wf > 0.0:
				e = lerpf(sm, 1.0 - pow(1.0 - p, 3.0), clampf(wf, 0.0, 1.0))
			return idle.interpolate_with(_attack_start_pose(), e)
		State.RELEASE:
			return _release_pose(p)
		State.RECOVERY:
			if impact_stop:
				# parou no alvo: segura um instante, recua um pouco e volta à guarda
				var hold := IMPACT_HOLD / maxf(state_duration, 0.01)
				var at := _release_pose(impact_p)
				if p < hold:
					return at
				var u := smoothstep(0.0, 1.0, (p - hold) / (1.0 - hold))
				var back := at.translated(Vector3(0, 0.05, 0.12))
				if u < 0.25:
					return at.interpolate_with(back, u / 0.25)
				# volta por cima: a cabeça da arma sobe antes de voltar à guarda,
				# em vez de passar por baixo (curva com um ponto erguido no meio)
				var v := (u - 0.25) / 0.75
				var mid := back.interpolate_with(idle, 0.5)
				mid.origin += Vector3(0.04, 0.16, 0.04)
				mid.basis = mid.basis * Basis(Vector3.RIGHT, deg_to_rad(-22.0))
				var a1 := back.interpolate_with(mid, v)
				var a2 := mid.interpolate_with(idle, v)
				return a1.interpolate_with(a2, v)
			if rebound:
				# a arma quica para trás e para cima e volta à guarda
				return _edge_twist(_pose(Vector3(0.42, 1.5, -0.15), 35.0, -15.0, -35.0)).interpolate_with(idle, sm)
			var h := maxf(weight_f(), 0.0)
			if h > 0.0:
				# pesada: o embalo leva a arma mais longe antes de voltar devagar
				var over := _release_pose(1.0)
				over.origin += Vector3(0.0, -0.08 * h, -0.04 * h)
				var cut := 0.3
				if p < cut:
					return _release_pose(1.0).interpolate_with(over, smoothstep(0.0, 1.0, p / cut))
				var u := (p - cut) / (1.0 - cut)
				return over.interpolate_with(idle, u * u * (3.0 - 2.0 * u))
			return _release_pose(1.0).interpolate_with(idle, sm)
		State.STAGGER:
			if was_parried:
				return _edge_twist(_pose(Vector3(0.6, 1.2, 0.0), 20.0, -60.0, -60.0)).interpolate_with(idle, sm * sm)
			return _pose(Vector3(0.35, 1.0, -0.1), -10.0, -40.0, -40.0)
	return idle


## O fio da arma (+X: lâmina, cabeça do machado) precisa ir na frente do
## movimento: gira a arma no próprio eixo conforme o golpe.
func _edge_twist(t: Transform3D) -> Transform3D:
	match attack:
		Atk.SLASH:
			if slash_dir > 0:
				t.basis = t.basis * Basis(Vector3.UP, PI)
		Atk.OVERHEAD:
			t.basis = t.basis * Basis(Vector3.UP, PI * 0.5)
	return t


func _attack_start_pose() -> Transform3D:
	return _edge_twist(_attack_start_pose_raw())


func _release_pose(p: float) -> Transform3D:
	return _edge_twist(_release_pose_raw(p))


func _attack_start_pose_raw() -> Transform3D:
	match attack:
		Atk.SLASH:
			var wf := weight_f()
			# arma erguida ao lado do ombro, ponta para trás e para cima (não deitada
			# na altura da cintura); o fio já aponta para onde o corte vai
			return _pose(Vector3((0.3 + 0.04 * wf) * slash_dir + 0.05, 1.4 + 0.03 * wf, -0.1 + 0.04 * wf), -58.0, slash_dir * -110.0 * (1.0 + 0.12 * wf), 0.0)
		Atk.OVERHEAD:
			# arma erguida acima do ombro direito, sem passar por cima da câmera
			var wf := weight_f()
			return _pose(Vector3(0.4, 1.68 + 0.05 * wf, -0.28 + 0.05 * wf), 18.0 + 8.0 * wf, 0.0, -28.0)
		Atk.STAB:
			return _pose(Vector3(0.25, 1.2, 0.05), -90.0, 6.0, 0.0)
	return idle_pose()


func _release_pose_raw(p: float) -> Transform3D:
	match attack:
		Atk.SLASH:
			# o corte desce de leve: começa erguido e termina quase na horizontal
			return _pose(Vector3(0.05, lerpf(1.36, 1.24, p), -0.3), lerpf(-60.0, -82.0, p), _sweep_angle(p), 0.0)
		Atk.OVERHEAD:
			return _pose(Vector3(0.4, 1.68, -0.28).lerp(Vector3(0.1, 1.2, -0.55), p), lerpf(18.0, -110.0, p), 0.0, lerpf(-28.0, 0.0, p))
		Atk.STAB:
			return _pose(Vector3(0.25, 1.2, 0.05).lerp(Vector3(0.05, 1.3, -0.85), p), -90.0, 6.0, 0.0)
	return idle_pose()


# ---------------------------------------------------------------- Ganchos
# Sobrescritos por Player e Bot.

## Só dá para correr para a frente: o sprint vale com o movimento a até ~50°
## da frente do corpo. Entre 45° e 55° ele diminui aos poucos (sem liga/desliga
## nem velocidade "pulsando" quando a direção oscila no limite); de lado ou
## para trás, anda na velocidade normal e não gasta vigor.
const SPRINT_FULL_ANGLE := 45.0
const SPRINT_NONE_ANGLE := 55.0
var _sprint_factor := 0.0

func _sprint_dir_factor(wish: Vector3) -> float:
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	var w := Vector3(wish.x, 0.0, wish.z)
	if fwd.length() < 0.01 or w.length() < 0.01:
		return 0.0
	var ang := rad_to_deg(fwd.normalized().angle_to(w.normalized()))
	return 1.0 - smoothstep(SPRINT_FULL_ANGLE, SPRINT_NONE_ANGLE, ang)


func _get_wish_dir() -> Vector3:
	return Vector3.ZERO


## Ponto para onde a cabeça olha (Vector3.INF = nenhum).
func look_point() -> Vector3:
	return Vector3.INF


func _wants_sprint() -> bool:
	return false


func _wants_jump() -> bool:
	return false


func _update_visuals(_delta: float) -> void:
	pass


func _on_state_entered(_st: State) -> void:
	pass


func _on_weapon_changed() -> void:
	pass


func _on_died() -> void:
	pass


func _on_block_event(_parried: bool) -> void:
	pass


func _on_hurt(_amount: float) -> void:
	pass
