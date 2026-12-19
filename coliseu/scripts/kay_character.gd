class_name KayCharacter
extends Node3D
## Personagem animado (modelos KayKit). Liga as animações do pacote aos
## estados do combate: andar, correr, defender, golpes sincronizados com o
## momento do dano, levar golpe, morrer, comemorar e "brotar do chão".

const SCALE := 0.85

## Personagens realistas (System G6): esqueleto humano com roupas modulares.
## Cada tipo escolhe as peças ("parts") e um tom de cor para cada uma.
const G6_SCALE := 1.0
const G6_ANIMS := "res://assets/g6/anims_male.res"
const MELEE_ANIMS := "res://assets/g6/melee_anims.res"
const G6_KINDS := {
	"cavaleiro": {"parts": {"heavy_armor": Color(0.92, 0.9, 0.86), "heavy_boots": Color(0.85, 0.84, 0.8),
		"heavy_gloves": Color(0.85, 0.84, 0.8), "heavy_helmet": Color(0.92, 0.9, 0.86)}},
	"cavaleiro_negro": {"parts": {"heavy_armor": Color(0.5, 0.5, 0.55), "heavy_boots": Color(0.42, 0.41, 0.44),
		"heavy_gloves": Color(0.45, 0.44, 0.47), "heavy_helmet": Color(0.52, 0.52, 0.57)}},
	"cavaleiro_sangue": {"parts": {"heavy_armor": Color(0.62, 0.3, 0.27), "heavy_boots": Color(0.35, 0.3, 0.3),
		"heavy_gloves": Color(0.4, 0.32, 0.3), "medium_helmet": Color(0.45, 0.12, 0.1)}},
	"mercenario": {"parts": {"medium_armor": Color(0.78, 0.8, 0.78), "medium_boots": Color.WHITE,
		"medium_gloves": Color.WHITE, "medium_helmet": Color(0.8, 0.82, 0.8)}},
	"carrasco": {"parts": {"medium_armor": Color(0.42, 0.36, 0.36), "medium_boots": Color(0.6, 0.55, 0.5),
		"medium_gloves": Color(0.6, 0.55, 0.5), "medium_helmet": Color(0.25, 0.22, 0.24)}},
	"gladiador": {"parts": {"body_default": Color.WHITE, "head_3": Color.WHITE, "light_armor_2": Color(0.7, 0.55, 0.45),
		"heavy_boots": Color(0.7, 0.66, 0.6), "heavy_gloves": Color(0.75, 0.7, 0.62), "heavy_helmet": Color(0.8, 0.7, 0.55)}},
	"bandido": {"parts": {"light_armor": Color(0.75, 0.68, 0.62), "light_boots": Color.WHITE,
		"light_gloves": Color.WHITE, "medium_helmet": Color(0.5, 0.42, 0.36)}},
	"barbaro": {"parts": {"body_default": Color(0.86, 0.72, 0.62), "head_6": Color(0.86, 0.72, 0.62), "hair_6": Color(0.75, 0.7, 0.66),
		"light_armor_2": Color(0.55, 0.45, 0.38), "light_boots_2": Color.WHITE, "light_gloves_3": Color.WHITE}},
}

## Bonecos KayKit originais (fonte das animações; usados só como reserva).
const KINDS := {
	"knight": "res://assets/kaykit/adventurers/characters/Knight.glb",
	"skeleton_warrior": "res://assets/kaykit/skeletons/characters/Skeleton_Warrior.glb",
}

const LOOPED := ["Walking_Strafe_Left", "Walking_Strafe_Right", "Idle", "Idle_Combat", "2H_Melee_Idle", "Walking_A", "Walking_B", "Walking_Backwards",
	"Running_A", "Running_B", "Running_Strafe_Left", "Running_Strafe_Right", "Blocking", "Cheer",
	"Jump_Idle", "Unarmed_Idle", "Walking_D_Skeletons"]

# Partes "de fábrica" que escondemos (armas, escudos, livros...)
const HIDE_WORDS := ["sword", "shield", "axe", "crossbow", "staff", "dagger", "wand", "book", "quiver",
	"blade", "mug", "arrow", "bow"]

## Tempos de cada golpe medidos na animação (cache compartilhado):
## nome -> {"start": início do golpe, "end": fim do golpe, "len": duração}
static var timing := {}

var kind := ""
var model: Node3D
var skeleton: Skeleton3D
var ap: AnimationPlayer
var hand: BoneAttachment3D
var weapon_node: Node3D
var two_handed := false
var weight_sfx := ""   # "H" = arma pesada, "L" = leve (variações dos golpes)
var variant := 0   # variação de pele/cabelo/roupa (0 = a roupa padrão do tipo)
var weapon_tip := 1.2
var meshes: Array[MeshInstance3D] = []

var _anim := ""
var _last_state := -1
var _last_attack := -1
var _flash_anim := ""
var _flash_time := 0.0
var _death_anim := ""
var _hit_overlay: StandardMaterial3D
var _hit_flash := 0.0
var _spawn_time := 0.0
var _cheering := false


func build(p_kind: String) -> void:
	kind = p_kind
	if G6_KINDS.has(kind):
		_build_g6()
		return
	model = (load(KINDS[kind]) as PackedScene).instantiate()
	model.scale = Vector3.ONE * SCALE
	model.rotation.y = PI     # os modelos olham para +Z; no jogo a frente é -Z
	add_child(model)
	skeleton = model.find_child("Skeleton3D", true, false)
	ap = model.find_child("AnimationPlayer", true, false)
	for c in skeleton.get_children():
		if c is BoneAttachment3D:
			var n := String(c.name).to_lower()
			for w in HIDE_WORDS:
				if w in n:
					c.visible = false
					break
	hand = BoneAttachment3D.new()
	hand.bone_name = "handslot.r"
	skeleton.add_child(hand)
	_hit_overlay = StandardMaterial3D.new()
	_hit_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hit_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hit_overlay.albedo_color = Color(0.85, 0.08, 0.06, 0.0)
	_collect_meshes(model)
	for m in meshes:
		m.material_overlay = _hit_overlay
	for a in LOOPED:
		if ap.has_animation(a):
			ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	ap.playback_default_blend_time = 0.15
	_play(_idle_anim(), 0.0)


static var _g6_lib: AnimationLibrary
static var _g6_own: AnimationLibrary
static var _tint_cache := {}


func _build_g6() -> void:
	model = (load("res://assets/g6/human_male.glb") as PackedScene).instantiate()
	model.scale = Vector3.ONE * G6_SCALE
	model.rotation.y = PI
	add_child(model)
	skeleton = model.find_child("Skeleton3D", true, false)
	var own: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	ap = AnimationPlayer.new()
	model.add_child(ap)   # root_node padrão ("..") = o próprio modelo
	if own:
		# animações próprias do modelo (feitas para este corpo): biblioteca "g6"
		if _g6_own == null:
			_g6_own = own.get_animation_library("")
			for a in _g6_own.get_animation_list():
				if a.contains("idle") or a.ends_with("_run"):
					_g6_own.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		own.get_parent().remove_child(own)
		own.queue_free()
		ap.add_animation_library("g6", _g6_own)
	if _g6_lib == null:
		_g6_lib = load(G6_ANIMS)
		# golpes, guarda e defesa próprios (IK; ver tools/melee_anims.gd)
		var melee: AnimationLibrary = load(MELEE_ANIMS)
		for a in melee.get_animation_list():
			_g6_lib.add_animation(a, melee.get_animation(a))
		for a in LOOPED:
			if _g6_lib.has_animation(a):
				_g6_lib.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	ap.add_animation_library("", _g6_lib)
	var parts: Dictionary = G6_KINDS[kind]["parts"]
	if BlockyBody.has(kind):
		# corpo de blocos (estilo BattleBit) no mesmo esqueleto animado
		parts = {}
		for mb in BlockyBody.build(skeleton, kind, variant):
			mb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			meshes.append(mb)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if mi in meshes:
			continue
		var part := String(mi.name).trim_prefix("human_male_")
		mi.visible = parts.has(part)
		if not mi.visible:
			mi.queue_free()
			continue
		var tint: Color = parts[part]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for si in mi.mesh.get_surface_count():
			var key := "%s|%d|%s" % [part, si, tint.to_html()]
			if not _tint_cache.has(key):
				var m: Material = mi.mesh.surface_get_material(si)
				if m is StandardMaterial3D:
					var d: StandardMaterial3D = m.duplicate()
					d.albedo_color = tint
					d.roughness = 0.62
					if "armor" in part or "helmet" in part or "gloves" in part or "boots" in part:
						d.metallic = 0.35 if part.begins_with("heavy") else 0.1
						d.metallic_specular = 0.55
					d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					_tint_cache[key] = d
				else:
					_tint_cache[key] = m
			mi.set_surface_override_material(si, _tint_cache[key])
		meshes.append(mi)
	var palm := BoneAttachment3D.new()
	palm.bone_name = "wep_pos_R"   # encaixe de arma do próprio modelo (lâmina = +Y)
	skeleton.add_child(palm)
	hand = palm
	var slot := Node3D.new()
	slot.name = "Slot"
	slot.transform = Transform3D.IDENTITY
	palm.add_child(slot)
	_hit_overlay = StandardMaterial3D.new()
	_hit_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hit_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hit_overlay.albedo_color = Color(0.85, 0.08, 0.06, 0.0)
	for m in meshes:
		m.material_overlay = _hit_overlay
	ap.playback_default_blend_time = 0.15
	_play(_idle_anim(), 0.0)


static func _node_xf(n: Node, top: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur := n
	while cur and cur != top:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


func _collect_meshes(n: Node) -> void:
	if n is MeshInstance3D:
		meshes.append(n)
	for c in n.get_children():
		_collect_meshes(c)


func set_layers(layers: int) -> void:
	for m in meshes:
		m.layers = layers
	if weapon_node:
		Game.set_layers(weapon_node, layers)


func set_weapon(w: Dictionary) -> void:
	if weapon_node:
		weapon_node.queue_free()
	weapon_node = Weapons.build_mesh(String(w["id"]), false)
	weapon_tip = Weapons.tip_length(weapon_node)
	if hand.has_node("Slot"):
		hand.get_node("Slot").add_child(weapon_node)
		if BlockyBody.has(kind):
			# o esqueleto foi encolhido por S: a arma volta ao tamanho real (metros)
			weapon_node.scale *= 1.15 / BlockyBody.S
	else:
		hand.add_child(weapon_node)
	two_handed = bool(w.get("two_handed", false))
	weight_sfx = String(w.get("weight", ""))
	_last_state = -1


## A arma cai da mão ao morrer: vira um corpo físico solto no chão.
func _drop_weapon(f: Fighter) -> void:
	if weapon_node == null or not is_instance_valid(weapon_node):
		return
	var xf := weapon_node.global_transform
	var sc := xf.basis.get_scale().x
	var body := RigidBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 1
	body.mass = 3.0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var len := maxf(0.4, weapon_tip * sc)
	box.size = Vector3(0.12, len, 0.06)
	shape.shape = box
	shape.position = Vector3(0, len * 0.5, 0)
	body.add_child(shape)
	get_tree().current_scene.add_child(body)
	body.global_transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
	weapon_node.get_parent().remove_child(weapon_node)
	body.add_child(weapon_node)
	weapon_node.transform = Transform3D(Basis.from_scale(Vector3.ONE * sc), Vector3.ZERO)
	var away := f.global_transform.basis.z * randf_range(-1.0, 1.0) + f.global_transform.basis.x * randf_range(-1.5, 1.5)
	body.linear_velocity = away + Vector3(0, 2.5, 0)
	body.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-3, 3), randf_range(-6, 6))
	weapon_node = null
	# some junto com o corpo
	var tw := body.create_tween()
	tw.tween_interval(6.5)
	tw.tween_property(body, "position:y", -1.0, 1.5)
	tw.tween_callback(body.queue_free)


## Ponta e base da lâmina no mundo (para o rastro do golpe).
## Segmento da arma (global) entre duas frações do comprimento (0 = cabo, 1 = ponta).
func weapon_segment(from_f: float, to_f: float) -> Array:
	if weapon_node == null or not is_instance_valid(weapon_node) or not weapon_node.is_inside_tree():
		return []
	var t := weapon_node.global_transform
	return [t * Vector3(0, weapon_tip * from_f, 0), t * Vector3(0, weapon_tip * to_f, 0)]


func blade_points() -> Array:
	if weapon_node == null:
		return []
	var t := weapon_node.global_transform
	return [t * Vector3(0, weapon_tip * 0.35, 0), t * Vector3(0, weapon_tip, 0)]


# ---------------------------------------------------------------- Animação

func _idle_anim() -> String:
	if G6_KINDS.has(kind):
		return _m("Guard")
	if two_handed and ap.has_animation("2H_Melee_Idle"):
		return "2H_Melee_Idle"
	if ap.has_animation("Idle_Combat"):
		return "Idle_Combat"
	return "Idle"


## Nome da animação própria (M_...) com o sufixo de 1 ou 2 mãos.
func _m(base: String) -> String:
	var n := "M_%s_%s" % [base, "2H" if two_handed else "1H"]
	if weight_sfx != "" and ap and ap.has_animation(n + weight_sfx):
		return n + weight_sfx
	return n


func _attack_anim(atk: int, slash_dir: float) -> String:
	if G6_KINDS.has(kind):
		match atk:
			Fighter.Atk.SLASH:
				return _m("Slash_R" if slash_dir > 0.0 else "Slash_L")
			Fighter.Atk.OVERHEAD:
				return _m("Overhead")
			Fighter.Atk.STAB:
				return _m("Stab")
			Fighter.Atk.KICK:
				return _m("Kick") if ap.has_animation(_m("Kick")) else "Unarmed_Melee_Attack_Kick"
	var pre := "2H" if two_handed else "1H"
	match atk:
		Fighter.Atk.SLASH:
			if two_handed:
				return "2H_Melee_Attack_Slice"
			return "1H_Melee_Attack_Slice_Horizontal" if slash_dir > 0.0 else "1H_Melee_Attack_Slice_Diagonal"
		Fighter.Atk.OVERHEAD:
			return pre + "_Melee_Attack_Chop"
		Fighter.Atk.STAB:
			return pre + "_Melee_Attack_Stab"
		Fighter.Atk.KICK:
			return "Unarmed_Melee_Attack_Kick"
	return "Idle"


var _snap := false


func _play(anim: String, blend := -1.0, speed := 1.0, restart := false) -> void:
	# andar/correr com a arma em guarda (versões próprias)
	if G6_KINDS.has(kind) and ap.has_animation(_m(anim)):
		anim = _m(anim)
	if not ap.has_animation(anim):
		return
	if anim != _anim or restart:
		ap.play(anim, 0.07 if _snap else blend)
		if restart:
			ap.seek(0.0, true)
		_anim = anim
	ap.speed_scale = speed


## Toca uma animação curta por cima do estado atual (ex.: defesa atingida).
func flash(anim: String, duration: float) -> void:
	if anim == "Block_Hit" and G6_KINDS.has(kind):
		anim = _m("BlockHit")
	elif G6_KINDS.has(kind) and ap.has_animation(_m(anim)):
		anim = _m(anim)
	if not ap.has_animation(anim):
		return
	_flash_anim = anim
	_flash_time = duration
	_play(anim, 0.05, ap.get_animation(anim).length / maxf(duration, 0.05), true)


func hit_flash() -> void:
	_hit_flash = 1.0


func spawn_rise(duration: float) -> void:
	if G6_KINDS.has(kind):
		return
	_spawn_time = duration
	for a in ["Spawn_Ground_Skeletons", "Skeletons_Awaken_Standing", "Spawn_Ground"]:
		if ap.has_animation(a):
			_play(a, 0.0, ap.get_animation(a).length / duration, true)
			return


## As animações de morte vêm de outro esqueleto: deitado, o corpo de blocos
## ficaria flutuando. Abaixa o esqueleto até o ponto mais baixo encostar no chão.
const _GROUND_BONES := ["pelvis", "torso", "head", "leg_lower_L", "leg_lower_R", "foot_L", "foot_R", "arm_lower_L", "arm_lower_R"]

func _settle_on_ground(delta: float) -> void:
	var base_y := global_position.y
	var low := INF
	for b in _GROUND_BONES:
		var i := skeleton.find_bone(b)
		if i >= 0:
			low = minf(low, (skeleton.global_transform * skeleton.get_bone_global_pose(i)).origin.y - base_y)
	if low == INF:
		return
	# meia espessura dos blocos (~0.08 m) acima do chão
	var want := skeleton.position.y - (low - 0.08)
	want = minf(want, BlockyBody.LIFT)
	skeleton.position.y = lerpf(skeleton.position.y, want, minf(1.0, 12.0 * delta))


func set_cheering(on: bool) -> void:
	_cheering = on


func animate(f: Fighter, delta: float) -> void:
	if not G6_KINDS.has(kind):
		_animate(f, delta)
		return
	# a animação é avançada aqui, para as pernas poderem ser sobrepostas
	if ap.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_update_loco_choice(f, delta)
	_animate(f, delta)
	var sp := ap.speed_scale
	ap.speed_scale = sp * f.anim_rate
	ap.advance(delta)
	ap.speed_scale = sp
	_apply_crossfade(f, delta)
	_overlay_legs(f, delta)
	_dynamic_lean(f, delta)
	_look_at_target(f, delta)


# ---------------------------------------------------------------- Pernas em camada
# Golpes, defesa e reações são animações do corpo todo com os pés parados.
# Se o lutador está se movendo, as pernas (e o quadril) passam a seguir a
# animação de andar/correr, e o tronco continua no golpe: nada de deslizar.

var _leg_bones: Array[int] = []
var _pelvis := -1
var _loco_w := 0.0
var _leg_anim := ""         # animação de passos atual da camada das pernas
var _leg_prev := ""         # animação anterior, ainda saindo (transição)
var _leg_xf := 1.0          # progresso da transição (0 = só a anterior, 1 = só a nova)
const LEG_XF_TIME := 0.2
var _leg_cyc := 0.0         # ritmo atual do ciclo de passos (ciclos por segundo)
var _leg_prev_cyc := 0.0    # ritmo da animação anterior no momento da troca
var _loco_phase := 0.0   # fase do ciclo de passos (0..1), igual para todas as animações de passo
var _loco_tracks := {}   # nome da animação -> {osso: trilha}


var _look := Vector2.ZERO       # (giro, inclinação) atuais da cabeça
var _head_bone := -2


## A cabeça acompanha o alvo (só a cabeça: o tronco e a arma seguem a
## animação, para não mudar onde o golpe acerta).
func _look_at_target(f: Fighter, delta: float) -> void:
	if _head_bone == -2:
		_head_bone = skeleton.find_bone("head")
	if _head_bone < 0:
		return
	var want := Vector2.ZERO
	var lp := f.look_point()
	if lp != Vector3.INF and not f.is_dead() and f.state != Fighter.State.STAGGER:
		var head_pos := skeleton.global_transform * skeleton.get_bone_global_pose(_head_bone).origin
		var rel := f.global_transform.basis.inverse() * (lp - head_pos)
		var flat := Vector2(rel.x, rel.z).length()
		if flat > 0.3:
			want.x = clampf(atan2(-rel.x, -rel.z), -1.0, 1.0)
			want.y = clampf(atan2(rel.y, flat), -0.45, 0.45)
	_look = _look.lerp(want, minf(1.0, delta * 6.0))
	if _look.length() < 0.005:
		return
	var sk_inv := skeleton.global_transform.basis.inverse()
	var up_s := (sk_inv * Vector3.UP).normalized()
	var right_s := (sk_inv * f.global_transform.basis.x).normalized()
	var gp := skeleton.get_bone_global_pose(_head_bone)
	var q := Quaternion(up_s, _look.x) * Quaternion(right_s, _look.y)
	var new_b := Basis(q) * gp.basis
	var parent := skeleton.get_bone_parent(_head_bone)
	var pb := skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis()
	skeleton.set_bone_pose_rotation(_head_bone, (pb.inverse() * new_b).get_rotation_quaternion())


var _lean_v := Vector3.ZERO     # velocidade local suavizada (para a aceleração)
var _lean := Vector2.ZERO       # inclinação atual: x = frente/trás, y = lado


## Inclinação dinâmica (estilo jogos modernos): o corpo pende para a frente ao
## acelerar, para trás ao frear e para dentro da curva, como quem tem peso.
func _dynamic_lean(f: Fighter, delta: float) -> void:
	if delta <= 0.0:
		return
	var target := Vector2.ZERO
	if not f.is_dead() and (f.is_on_floor() or f.test_grounded):
		var v := f.global_transform.basis.inverse() * f.velocity
		v.y = 0.0
		var acc := (v - _lean_v) / delta
		_lean_v = _lean_v.lerp(v, minf(1.0, delta * 12.0))
		var spd := v.length()
		# frente/trás: aceleração na direção do olhar (-Z é frente)
		target.x = clampf(acc.z * 0.012, -0.12, 0.12)   # rotação x negativa = topo para a frente
		# curva: giro × velocidade, inclina para dentro
		target.y = clampf(_turn_rate * spd * 0.022, -0.16, 0.16) + clampf(acc.x * -0.008, -0.06, 0.06)
	# finta: o corpo dá um "puxão" para trás e o ombro da arma recua
	var since := f.clock - f.feint_clock
	if since < 0.3:
		var kf := sin(PI * since / 0.3)
		target.x += 0.1 * kf
		target.y += -0.06 * kf
	_lean = _lean.lerp(target, minf(1.0, delta * (14.0 if since < 0.3 else 7.0)))
	rotation = Vector3(_lean.x, 0.0, _lean.y)


var _last_yaw := -100.0
var _turn_rate := 0.0


func _overlay_legs(f: Fighter, delta: float) -> void:
	if _pelvis < 0:
		_pelvis = skeleton.find_bone("pelvis")
		for side in ["L", "R"]:
			_collect_bones(skeleton.find_bone("leg_upper_" + side))
	var yaw := f.global_rotation.y
	if _last_yaw > -99.0 and delta > 0.0:
		var r := wrapf(yaw - _last_yaw, -PI, PI) / delta
		_turn_rate = lerpf(_turn_rate, r, minf(1.0, delta * 10.0))
	_last_yaw = yaw
	var pick := _loco_pick(f)
	var target := 0.0 if pick.is_empty() or f.is_dead() else 1.0
	_loco_w = move_toward(_loco_w, target, delta * 6.0)
	if pick.is_empty():
		# parado: a camada não está sendo aplicada; ao voltar a andar não há
		# pose anterior de passos para misturar
		_leg_anim = ""
		_leg_xf = 1.0
		return
	var a_name: String = pick[0]
	if not ap.has_animation(a_name):
		return
	var a := ap.get_animation(a_name)
	# troca de animação de passos: a anterior continua sendo lida na mesma fase
	# e sai aos poucos (antes a nova entrava com peso total num só quadro)
	if a_name != _leg_anim:
		if _leg_anim != "" and ap.has_animation(_leg_anim) and _loco_w > 0.001:
			_leg_prev = _leg_anim
			_leg_prev_cyc = _leg_cyc
			_leg_xf = 0.0
		_leg_anim = a_name
	# fase normalizada: ao trocar de animação (andar/correr/lado), o pé de
	# apoio continua o mesmo, mesmo com ciclos de durações diferentes.
	# Durante a transição o ritmo também é misturado: tocar a animação antiga
	# no ritmo da nova (passada longa em ritmo rápido) arrastava o pé apoiado.
	var cyc := float(pick[1]) / a.length
	if _leg_xf < 1.0:
		var e := minf(1.0, _leg_xf + delta / LEG_XF_TIME)
		cyc = lerpf(_leg_prev_cyc, cyc, e * e * (3.0 - 2.0 * e))
	_leg_cyc = cyc
	_loco_phase = fmod(_loco_phase + delta * cyc, 1.0)
	if _loco_w <= 0.001:
		return
	var pa: Animation = null
	var pk := 1.0   # peso da animação nova dentro da camada
	if _leg_xf < 1.0:
		_leg_xf = minf(1.0, _leg_xf + delta / LEG_XF_TIME)
		pa = ap.get_animation(_leg_prev)
		pk = _leg_xf * _leg_xf * (3.0 - 2.0 * _leg_xf)
	var t := _loco_phase * a.length
	var tracks := _tracks_for(a_name, a)
	var ptracks := _tracks_for(_leg_prev, pa) if pa else {}
	var pt := _loco_phase * pa.length if pa else 0.0
	var w := _loco_w * _loco_w * (3.0 - 2.0 * _loco_w)
	for b in _leg_bones + [_pelvis]:
		var tr: int = tracks.get(b, -1)
		if tr >= 0:
			var q: Quaternion = a.rotation_track_interpolate(tr, t)
			var ptr: int = ptracks.get(b, -1)
			if ptr >= 0:
				q = (pa.rotation_track_interpolate(ptr, pt) as Quaternion).slerp(q, pk)
			skeleton.set_bone_pose_rotation(b, skeleton.get_bone_pose_rotation(b).slerp(q, w))
	var tp: int = tracks.get(-_pelvis - 10, -1)
	if tp >= 0:
		var pp: Vector3 = a.position_track_interpolate(tp, t)
		var ptp: int = ptracks.get(-_pelvis - 10, -1)
		if ptp >= 0:
			pp = (pa.position_track_interpolate(ptp, pt) as Vector3).lerp(pp, pk)
		skeleton.set_bone_pose_position(_pelvis, skeleton.get_bone_pose_position(_pelvis).lerp(pp, w))


func _collect_bones(b: int) -> void:
	if b < 0:
		return
	_leg_bones.append(b)
	for c in skeleton.get_bone_children(b):
		_collect_bones(c)


func _tracks_for(a_name: String, a: Animation) -> Dictionary:
	if _loco_tracks.has(a_name):
		return _loco_tracks[a_name]
	var d := {}
	for i in a.get_track_count():
		var path := String(a.track_get_path(i))
		var bone := skeleton.find_bone(path.get_slice(":", 1))
		if bone < 0:
			continue
		if a.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			d[bone] = i
		elif a.track_get_type(i) == Animation.TYPE_POSITION_3D and bone == _pelvis:
			d[-_pelvis - 10] = i
	_loco_tracks[a_name] = d
	return d


# ---------------------------------------------------------------- Escolha com margem
# Direção (frente / lado / trás) e andar/correr com limites de entrada e saída
# diferentes (histerese), para a animação não ficar piscando quando a direção
# oscila perto do limite. Limites de antes: 50,2° (|lado| > 1,2 × |frente|) e
# 129,8°; 4,2 m/s de lado e 5,2 m/s para a frente (entrada na corrida).
var _loco_cat := "F"            # F, B, L, R
var _loco_run := false
var _loco_dir := Vector2.ZERO   # direção local filtrada (x = lado, y = frente)
const DIR_EDGE := 50.2          # limites de antes (sem margem)
const DIR_BACK := 129.8
# margem assimétrica, sempre a favor da animação mais fiel à direção real:
# sai da frente para o lado só 1,8° depois do limite antigo, e volta do lado
# para a frente a 45° (onde as duas animações erram igual). Trás: espelhado.
const FWD_TO_SIDE := 52.0
const SIDE_TO_FWD := 45.0
const BACK_TO_SIDE := 128.0
const SIDE_TO_BACK := 135.0
const DIR_FILTER := 0.1         # s; só tira o tremor da direção
const DIR_SNAP := 15.0          # mudança maior que isso é real: responde na hora
## Ritmo máximo do passo lateral (velocidade de referência 2,4 m/s).
const LAT_RATE_MAX := 2.0
const RUN_EXIT := 0.4           # volta a andar 0,4 m/s abaixo do limite de correr


func _update_loco_choice(f: Fighter, delta: float) -> void:
	var v := f.global_transform.basis.inverse() * f.velocity
	var d := Vector2(v.x, -v.z)
	var spd := d.length()
	if spd < 0.35:
		_loco_dir = Vector2.ZERO   # parado: ao voltar a andar, começa da direção real
		return
	d /= spd
	if _loco_dir == Vector2.ZERO or delta <= 0.0 or _loco_dir.dot(d) < cos(deg_to_rad(DIR_SNAP)):
		_loco_dir = d
	else:
		_loco_dir = _loco_dir.lerp(d, 1.0 - exp(-delta / DIR_FILTER)).normalized()
	var a := rad_to_deg(atan2(_loco_dir.x, _loco_dir.y))   # 0 = frente, ±90 = lado, 180 = trás
	var lat := _loco_cat == "L" or _loco_cat == "R"
	var b1 := FWD_TO_SIDE if _loco_cat == "F" else (SIDE_TO_FWD if lat else DIR_EDGE)
	var b2 := BACK_TO_SIDE if _loco_cat == "B" else (SIDE_TO_BACK if lat else DIR_BACK)
	var cat := "F" if absf(a) < b1 else ("B" if absf(a) > b2 else ("R" if a > 0.0 else "L"))
	var was_lat := lat
	_loco_cat = cat
	lat = cat == "L" or cat == "R"
	var edge := 4.2 if lat else 5.2
	if cat == "B" or lat:
		_loco_run = false   # não se corre de lado nem de costas
	else:
		# começa a correr no limite de antes; só volta a andar um pouco abaixo dele.
		# (a corrida aceita velocidade menor sem escorregar; a caminhada tem ritmo
		# limitado e não acompanha o corpo acima do limite)
		if lat != was_lat:
			_loco_run = spd > edge   # mudou de direção: decide pelo limite de antes
		else:
			_loco_run = spd > edge - RUN_EXIT if _loco_run else spd > edge


## Qual animação de passos combina com a velocidade (vazio = parado).
func _loco_pick(f: Fighter) -> Array:
	var v := f.global_transform.basis.inverse() * f.velocity
	v.y = 0.0
	var spd := v.length()
	if not (f.is_on_floor() or f.test_grounded) and absf(f.velocity.y) > 1.0:
		return []
	if spd < 0.35:
		# girando parado: passinhos laterais para os pés não escorregarem
		# golpeando: mantém a base firme do golpe (o corpo gira sobre os pés);
		# só dá passinhos se o giro for muito rápido
		var swinging := f.state == Fighter.State.WINDUP or f.state == Fighter.State.RELEASE
		var turn_min := 4.5 if swinging else 1.6
		if absf(_turn_rate) > turn_min and not f.is_dead():
			var n2 := "Walking_Strafe_Left" if _turn_rate > 0.0 else "Walking_Strafe_Right"
			return [_m(n2), clampf(absf(_turn_rate) / 3.0, 0.6, 1.5)]
		return []
	var n := ""
	var rate := 1.0
	if _loco_cat == "L" or _loco_cat == "R":
		var side := 1.0 if _loco_cat == "R" else -1.0
		# sem corrida lateral: o passo de lado acompanha a velocidade pelo ritmo
		n = "Walking_Strafe_Right" if side > 0.0 else "Walking_Strafe_Left"
		rate = clampf(spd / 2.4, 0.5, LAT_RATE_MAX)
	elif _loco_cat == "B":
		n = "Walking_Backwards"
		rate = clampf(spd / 2.2, 0.6, 1.6)
	elif _loco_run:
		n = "Running_A"
		rate = clampf(spd / 6.0, 0.7, 1.4)
	else:
		n = "Walking_A"
		rate = clampf(spd / 2.3, 0.6, 1.8)
	return [_m(n), rate]


func _animate(f: Fighter, delta: float) -> void:
	_hit_flash = maxf(0.0, _hit_flash - delta * 5.0)
	_hit_overlay.albedo_color.a = _hit_flash * 0.22

	if _spawn_time > 0.0:
		_spawn_time -= delta
		return

	if f.state == Fighter.State.DEAD:
		if _death_anim == "":
			_death_anim = "Death_A" if randf() < 0.5 else "Death_B"
			if G6_KINDS.has(kind) and randf() < 0.5:
				_death_anim = "g6/human_male_death"
			if BlockyBody.has(kind):
				# cai para o lado contrário ao golpe
				var dn: String = {"L": "R", "R": "L", "Top": "Fwd", "Stab": "Back"}.get(f.last_hit_kind, "Back")
				if randf() < 0.25:
					dn = ["Fwd", "Back", "L", "R"][randi() % 4]
				_death_anim = _m("Death_" + dn) if ap.has_animation(_m("Death_" + dn)) else "Death_B"
				_drop_weapon(f)
			_play(_death_anim, 0.1, 1.0, true)
		if BlockyBody.has(kind):
			_settle_on_ground(delta)
		return

	if _flash_time > 0.0 and f.state == Fighter.State.IDLE:
		_flash_time -= delta
		return
	_flash_time = 0.0

	var st := int(f.state)
	match f.state:
		Fighter.State.RECOVERY when f.impact_stop:
			# arma de impacto: congela no corpo do alvo e volta à guarda sem continuação
			if f.state_time < Fighter.IMPACT_HOLD:
				ap.speed_scale = 0.0
			elif ap.has_animation(_m("Rebound")):
				# quica no alvo: a arma volta para trás e para cima e retorna à guarda
				# (mesmo caminho do golpe defendido, sem cortar pela frente do corpo)
				if _anim != _m("Rebound"):
					var left := maxf(f.state_duration - f.state_time, 0.2)
					_play(_m("Rebound"), 0.1, ap.get_animation(_m("Rebound")).length / left, true)
			else:
				_play(_m("Guard"), maxf(f.state_duration - f.state_time, 0.15) * 0.8, 1.0)
		Fighter.State.RECOVERY when f.rebound and ap.has_animation(_m("Rebound")):
			if st != _last_state or _anim != _m("Rebound"):
				_play(_m("Rebound"), 0.06, ap.get_animation(_m("Rebound")).length / maxf(f.state_duration, 0.1), true)
		Fighter.State.WINDUP, Fighter.State.RELEASE, Fighter.State.RECOVERY:
			var anim := _attack_anim(f.attack, f.slash_dir)
			var tm := get_timing(anim)
			var seg := 0.0
			match f.state:
				Fighter.State.WINDUP:
					seg = tm["start"]
				Fighter.State.RELEASE:
					seg = tm["end"] - tm["start"]
				Fighter.State.RECOVERY:
					seg = tm["len"] - tm["end"]
			var spd := clampf(seg / maxf(f.state_duration, 0.05), 0.15, 4.0)
			var restart := f.state == Fighter.State.WINDUP and (st != _last_state or _last_attack != f.attack)
			if restart and _last_state == Fighter.State.RECOVERY:
				# golpe encadeado: sai da pose atual (meio da recuperação) em vez de
				# pular para o início da preparação. Termina bem antes do golpe,
				# então a lâmina usada no acerto (RELEASE) não muda.
				_capture_crossfade(minf(0.18, f.state_duration * 0.55))
				_play(anim, 0.0, spd, true)
			elif restart:
				_play(anim, 0.08, spd, true)
			else:
				_play(anim, 0.08, spd)
			_last_attack = f.attack
		Fighter.State.STAGGER:
			if st != _last_state:
				var a := _m("Hit") if G6_KINDS.has(kind) else ("Hit_A" if randf() < 0.5 else "Hit_B")
				if f.was_parried and ap.has_animation(_m("Parried")):
					a = _m("Parried")
				elif ap.has_animation(_m("Hit_" + f.last_hit_kind)):
					a = _m("Hit_" + f.last_hit_kind)
				_play(a, 0.05, ap.get_animation(a).length / maxf(f.state_duration, 0.1), true)
		Fighter.State.IDLE:
			if f.blocking:
				_play(_m("Block") if G6_KINDS.has(kind) else "Blocking", 0.12)
			elif _cheering:
				_play("Cheer", 0.3)
			elif not (f.is_on_floor() or f.test_grounded):
				_play("Jump_Idle", 0.2)
			else:
				# finta: volta à guarda bem rápido em vez da troca suave
				_snap = st != _last_state and f.clock - f.feint_clock < 0.05
				_locomotion(f)
				_snap = false
	_last_state = st


# ---------------------------------------------------------------- Transição por "foto"
# O AnimationPlayer não faz transição ao reiniciar a mesma animação, e 0,08 s
# a partir do meio da recuperação é curto demais: a arma "teleportava".
# Aqui guardamos a pose atual do esqueleto e a misturamos com a animação nova.
var _xf_rot: Array[Quaternion] = []
var _xf_prev: Array[Quaternion] = []   # rotação da animação nova no quadro anterior
var _xf_pelvis := Vector3.ZERO
var _xf_t := 0.0
var _xf_dur := 0.0


func _capture_crossfade(duration: float) -> void:
	var n := skeleton.get_bone_count()
	_xf_rot.resize(n)
	for i in n:
		_xf_rot[i] = skeleton.get_bone_pose_rotation(i)
	var pel := skeleton.find_bone("pelvis")
	_xf_pelvis = skeleton.get_bone_pose_position(pel) if pel >= 0 else Vector3.ZERO
	_xf_prev.clear()
	_xf_t = 0.0
	_xf_dur = duration


func _apply_crossfade(f: Fighter, delta: float) -> void:
	if _xf_dur <= 0.0:
		return
	if f.state != Fighter.State.WINDUP:
		_xf_dur = 0.0   # golpe interrompido (defesa, atordoado, morte): a outra animação assume
		return
	_xf_t += delta
	var k := clampf(_xf_t / _xf_dur, 0.0, 1.0)
	var w := 1.0 - k * k * (3.0 - 2.0 * k)   # peso da pose antiga: 1 -> 0, suave nas pontas
	# o caminho de cada osso é escolhido no primeiro quadro e mantido (slerpni):
	# com slerp, um osso que passa de 180° de diferença trocava de lado no meio
	var first := _xf_prev.is_empty()
	var n := mini(_xf_rot.size(), skeleton.get_bone_count())
	if first:
		_xf_prev.resize(n)
	for i in n:
		var q := skeleton.get_bone_pose_rotation(i)
		if first:
			if _xf_rot[i].dot(q) < 0.0:
				_xf_rot[i] = -_xf_rot[i]
		elif q.dot(_xf_prev[i]) < 0.0:
			q = -q
		_xf_prev[i] = q
		skeleton.set_bone_pose_rotation(i, _xf_rot[i].slerpni(q, 1.0 - w))
	var pel := skeleton.find_bone("pelvis")
	if pel >= 0:
		skeleton.set_bone_pose_position(pel, skeleton.get_bone_pose_position(pel).lerp(_xf_pelvis, w))
	if k >= 1.0:
		_xf_dur = 0.0


func _locomotion(f: Fighter) -> void:
	if G6_KINDS.has(kind):
		var pick := _loco_pick(f)
		if not pick.is_empty() and ap.has_animation(pick[0]):
			var a_name: String = pick[0]
			if _anim != a_name:
				_play(a_name, 0.2, float(pick[1]))
				ap.seek(_loco_phase * ap.get_animation(a_name).length, false)
			ap.speed_scale = float(pick[1])
			return
	var v := f.global_transform.basis.inverse() * f.velocity
	v.y = 0.0
	var spd := v.length()
	if spd < 0.35:
		_play(_idle_anim(), 0.2)
		return
	var fwd := -v.z
	var side := v.x
	if absf(side) > absf(fwd) * 1.2:
		if ap.has_animation("Walking_Strafe_Left"):
			_play("Walking_Strafe_Right" if side > 0.0 else "Walking_Strafe_Left", 0.2, clampf(spd / 2.4, 0.5, LAT_RATE_MAX))
		else:
			_play("Running_Strafe_Right" if side > 0.0 else "Running_Strafe_Left", 0.2, clampf(spd / 4.5, 0.5, 1.4))
	elif fwd < 0.0:
		_play("Walking_Backwards", 0.2, clampf(spd / 2.2, 0.6, 1.6))
	elif spd > 5.2:
		_play("Running_A", 0.2, clampf(spd / 6.0, 0.7, 1.4))
	else:
		_play("Walking_A", 0.2, clampf(spd / 2.3, 0.6, 1.8))


# ---------------------------------------------------------------- Medição dos golpes

## Mede, na própria animação, quando a mão se move mais rápido: esse
## trecho vira a fase de "golpe" (que causa dano). Feito uma vez por animação.
func get_timing(anim: String) -> Dictionary:
	if timing.has(anim):
		return timing[anim]
	# o tempo é o mesmo para qualquer esqueleto: as animações G6 vêm do KayKit
	var a := ap.get_animation(anim)
	var length := a.length
	var result := {"start": length * 0.38, "end": length * 0.58, "len": length}
	if a.has_marker("release_start"):
		result["start"] = a.get_marker_time("release_start")
		result["end"] = a.get_marker_time("release_end")
		timing[anim] = result
		return result
	var bone := skeleton.find_bone("handslot.r")
	if bone < 0:
		bone = skeleton.find_bone("palm_R")
	if bone >= 0:
		var samples := 48
		var prev := Vector3.ZERO
		var speeds: Array[float] = []
		var saved_anim := ap.current_animation
		var saved_pos := ap.current_animation_position if saved_anim != "" else 0.0
		for i in samples + 1:
			var t := length * i / samples
			ap.play(anim, 0.0)
			ap.seek(t, true)
			var p := skeleton.get_bone_global_pose(bone).origin
			if i > 0:
				speeds.append((p - prev).length())
			prev = p
		if saved_anim != "":
			ap.play(saved_anim, 0.0)
			ap.seek(saved_pos, true)
		_anim = saved_anim
		var peak := 0
		for i in speeds.size():
			if speeds[i] > speeds[peak]:
				peak = i
		var limit := speeds[peak] * 0.4
		var s := peak
		while s > 0 and speeds[s - 1] > limit:
			s -= 1
		var e := peak
		while e < speeds.size() - 1 and speeds[e + 1] > limit:
			e += 1
		var dt := length / samples
		result["start"] = clampf(s * dt, length * 0.1, length * 0.7)
		result["end"] = clampf((e + 1) * dt, result["start"] + length * 0.08, length * 0.92)
	timing[anim] = result
	return result
