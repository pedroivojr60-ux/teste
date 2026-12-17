extends SceneTree
## Ferramenta de desenvolvimento: cria as animações de combate próprias
## (guarda, defesa, cortes, golpe por cima, estocada) para o esqueleto G6,
## e versões de andar/correr com a arma em guarda.
##
## Em vez de copiar animações de outro boneco, cada golpe é descrito por
## poses-chave da MÃO e da ARMA (posição do cabo, direção da lâmina, para
## onde aponta o fio) relativas ao peito. Os braços são resolvidos por IK de
## dois ossos, quadro a quadro. Assim a lâmina faz arcos limpos e os braços
## não atravessam o corpo.
##
## Uso: godot --headless --path . --script res://tools/melee_anims.gd
## Gera res://assets/g6/melee_anims.res

const OUT := "res://assets/g6/melee_anims.res"
const FPS := 30.0

## Unidades do esqueleto (1 u = 0,6 m). O personagem olha para +Z; a
## direita dele é -X. Posições relativas ao peito na pose de guarda.
##
## Cada chave: t (0..1), g = cabo (mão direita), d = direção da lâmina,
## e = para onde aponta o "fio" (eixo X da arma: o lado da cabeça do machado),
## yaw/pitch = giro e inclinação do tronco, pole = para onde vai o cotovelo.
const GUARD_1H := {"g": Vector3(-0.3, 1.2, 0.5), "d": Vector3(0.22, 0.85, 0.48), "e": Vector3(0.2, -0.45, 1.0), "lh": Vector3(0.3, 1.12, 0.38)}
const GUARD_2H := {"g": Vector3(-0.12, 1.16, 0.55), "d": Vector3(0.2, 0.88, 0.42), "e": Vector3(0.25, -0.4, 1.0)}

const ATTACKS := {
	# corte horizontal: da direita para a esquerda
	"Slash_R": [
		{"t": 0.0, "pose": "guard"},
		{"t": 0.4, "g": Vector3(-0.62, 1.5, 0.05), "d": Vector3(-0.55, 0.45, -0.7), "e": Vector3(0.6, 0.3, 0.6), "yaw": -0.55, "pitch": -0.05, "pole": Vector3(-1, 0.1, -0.4)},
		{"t": 0.47, "g": Vector3(-0.45, 1.42, 0.55), "d": Vector3(-0.85, 0.2, 0.5), "e": Vector3(0.45, 0.0, 1.0), "yaw": -0.25, "pitch": 0.05},
		{"t": 0.53, "g": Vector3(-0.05, 1.36, 0.82), "d": Vector3(0.1, 0.12, 1.0), "e": Vector3(1.0, 0.0, -0.1), "yaw": 0.1, "pitch": 0.12},
		{"t": 0.62, "g": Vector3(0.42, 1.3, 0.55), "d": Vector3(0.95, 0.05, 0.1), "e": Vector3(0.1, 0.0, -1.0), "yaw": 0.55, "pitch": 0.15},
		{"t": 0.75, "g": Vector3(0.35, 1.2, 0.4), "d": Vector3(0.7, 0.2, -0.6), "e": Vector3(-0.6, 0.0, -0.7), "yaw": 0.5, "pitch": 0.1},
		{"t": 1.0, "pose": "guard"},
	],
	# corte horizontal: da esquerda para a direita (com as costas da mão)
	"Slash_L": [
		{"t": 0.0, "pose": "guard"},
		{"t": 0.4, "g": Vector3(0.38, 1.48, 0.25), "g2": Vector3(0.52, 1.5, 0.42), "d": Vector3(0.6, 0.45, -0.65), "e": Vector3(-0.6, 0.3, 0.6), "yaw": 0.5, "pitch": -0.05, "pole": Vector3(-0.3, -0.6, -1.0)},
		{"t": 0.47, "g": Vector3(0.3, 1.42, 0.6), "d": Vector3(0.85, 0.2, 0.5), "e": Vector3(-0.45, 0.0, 1.0), "yaw": 0.25, "pitch": 0.05},
		{"t": 0.53, "g": Vector3(-0.1, 1.36, 0.82), "d": Vector3(-0.1, 0.12, 1.0), "e": Vector3(-1.0, 0.0, -0.1), "yaw": -0.1, "pitch": 0.12},
		{"t": 0.62, "g": Vector3(-0.6, 1.3, 0.45), "d": Vector3(-0.95, 0.05, 0.1), "e": Vector3(-0.1, 0.0, -1.0), "yaw": -0.5, "pitch": 0.12},
		{"t": 0.75, "g": Vector3(-0.55, 1.2, 0.3), "d": Vector3(-0.7, 0.2, -0.6), "e": Vector3(0.6, 0.0, -0.7), "yaw": -0.45, "pitch": 0.08},
		{"t": 1.0, "pose": "guard"},
	],
	# golpe por cima: arma sobe atrás da cabeça e desce na frente
	"Overhead": [
		{"t": 0.0, "pose": "guard"},
		{"t": 0.4, "g": Vector3(-0.4, 2.28, -0.02), "d": Vector3(0.1, 0.75, -1.0), "e": Vector3(0.0, 1.0, 0.3), "yaw": -0.2, "pitch": -0.2, "pole": Vector3(-1.0, 0.4, 0.2)},
		{"t": 0.47, "g": Vector3(-0.22, 2.22, 0.42), "d": Vector3(0.05, 1.0, 0.1), "e": Vector3(0.0, 0.1, 1.0), "yaw": -0.1, "pitch": -0.05, "pole": Vector3(-1.0, 0.0, 0.0)},
		{"t": 0.53, "g": Vector3(-0.12, 1.65, 0.85), "d": Vector3(0.05, 0.45, 1.0), "e": Vector3(0.0, -1.0, 0.45), "yaw": 0.05, "pitch": 0.25},
		{"t": 0.62, "g": Vector3(-0.1, 1.15, 0.75), "d": Vector3(0.05, -0.55, 1.0), "e": Vector3(0.0, -1.0, -0.55), "yaw": 0.1, "pitch": 0.4},
		{"t": 0.75, "g": Vector3(-0.15, 1.05, 0.6), "d": Vector3(0.1, -0.7, 0.7), "e": Vector3(0.0, -0.7, -0.7), "yaw": 0.1, "pitch": 0.32},
		{"t": 1.0, "pose": "guard"},
	],
	# estocada: recolhe o braço e empurra a ponta para a frente
	"Stab": [
		{"t": 0.0, "pose": "guard"},
		{"t": 0.4, "g": Vector3(-0.42, 1.28, 0.08), "g2": Vector3(-0.32, 1.22, 0.42), "d": Vector3(0.12, 0.1, 1.0), "e": Vector3(1.0, 0.0, 0.0), "yaw": -0.45, "pitch": -0.05, "pole": Vector3(-1.0, -0.5, -0.6)},
		{"t": 0.5, "g": Vector3(-0.22, 1.36, 0.7), "d": Vector3(0.06, 0.06, 1.0), "e": Vector3(1.0, 0.0, 0.0), "yaw": -0.1, "pitch": 0.15},
		{"t": 0.62, "g": Vector3(-0.06, 1.38, 1.02), "d": Vector3(0.02, 0.04, 1.0), "e": Vector3(1.0, 0.0, 0.0), "yaw": 0.15, "pitch": 0.3},
		{"t": 0.75, "g": Vector3(-0.1, 1.34, 0.95), "d": Vector3(0.02, 0.06, 1.0), "e": Vector3(1.0, 0.0, 0.0), "yaw": 0.12, "pitch": 0.25},
		{"t": 1.0, "pose": "guard"},
	],
}

## Defesa: a lâmina atravessada na frente do rosto/ombro.
const BLOCK_1H := {"g": Vector3(-0.38, 1.6, 0.6), "d": Vector3(1.0, 0.55, 0.12), "e": Vector3(0.0, 0.35, 1.0), "yaw": 0.12, "pitch": 0.05, "pole": Vector3(-1.0, -0.4, -0.2), "lh": Vector3(0.32, 1.15, 0.35)}
const BLOCK_2H := {"g": Vector3(-0.28, 1.55, 0.62), "d": Vector3(1.0, 0.42, 0.1), "e": Vector3(0.0, 0.35, 1.0), "yaw": 0.1, "pitch": 0.05, "pole": Vector3(-1.0, -0.6, -0.2)}

## Locomoção com a arma em guarda: pernas/quadril da animação original.
const LOCO := ["Walking_A", "Walking_Backwards", "Walking_Strafe_Left", "Walking_Strafe_Right",
	"Running_A", "Running_Strafe_Left", "Running_Strafe_Right"]

var sk: Skeleton3D
var ap: AnimationPlayer
var parents := []
var skel_path := ""
var wep_r: Transform3D
var wep_l: Transform3D
var g := {}        # rotações globais (Quaternion) por osso
var hips := Vector3.ZERO
var chest0: Transform3D   # peito na pose de guarda (referência das chaves)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var model: Node3D = (load("res://assets/g6/human_male.glb") as PackedScene).instantiate()
	root.add_child(model)
	await process_frame
	sk = model.find_child("Skeleton3D", true, false)
	BlockyBody.widen_shoulders(sk)
	var own: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	if own:
		own.get_parent().remove_child(own)
		own.free()
	ap = AnimationPlayer.new()
	model.add_child(ap)
	var base: AnimationLibrary = load("res://assets/g6/anims_male.res")
	ap.add_animation_library("", base)
	skel_path = String((base.get_animation("Guard_1H")).track_get_path(0)).split(":")[0]
	for i in sk.get_bone_count():
		parents.append(sk.get_bone_parent(i))
	wep_r = sk.get_bone_rest(sk.find_bone("wep_pos_R"))
	wep_l = sk.get_bone_rest(sk.find_bone("wep_pos_L"))

	var lib := AnimationLibrary.new()
	for two in [false, true]:
		var sfx := "_2H" if two else "_1H"
		var guard: Dictionary = GUARD_2H if two else GUARD_1H
		var stance := "Guard_2H" if two else "Guard_1H"
		# guarda (respiração leve)
		lib.add_animation("M_Guard" + sfx, _bake(stance, 2.0, true, _breathe.bind(guard), two))
		# defesa
		var blk: Dictionary = BLOCK_2H if two else BLOCK_1H
		lib.add_animation("M_Block" + sfx, _bake(stance, 1.0, true, _const.bind(blk), two))
		# golpes
		for name in ATTACKS:
			var keys: Array = _resolve(ATTACKS[name], guard, two)
			var a := _bake(stance, 1.0, false, _sample_at.bind(keys), two)
			a.add_marker("release_start", 0.4)
			a.add_marker("release_end", 0.62)
			lib.add_animation("M_" + name + sfx, a)
		# locomoção com a arma em guarda
		for loco in LOCO:
			var la: Animation = base.get_animation(loco)
			lib.add_animation("M_" + loco + sfx, _bake(loco, la.length, true, _const.bind(guard), two))
	if OS.has_environment("MDEBUG"):
		ap.add_animation_library("m", lib)
		for an in ["m/M_Guard_1H", "m/M_Guard_2H", "m/M_Block_2H"]:
			ap.play(an)
			ap.seek(0.0, true)
			print("CHECK ", an, " ", sk.get_bone_global_pose(sk.find_bone("wep_pos_R")).basis.y)
	ResourceSaver.save(lib, OUT)
	print("salvo ", OUT, ": ", lib.get_animation_list())
	quit()


func _breathe(t: float, guard: Dictionary) -> Dictionary:
	var k := guard.duplicate()
	var b := sin(t * TAU)
	k["g"] = (guard["g"] as Vector3) + Vector3(0, 0.012 * b, 0)
	k["pitch"] = 0.015 * b
	return k


func _const(_t: float, k: Dictionary) -> Dictionary:
	return k


func _sample_at(t: float, keys: Array) -> Dictionary:
	return _sample(keys, t)


## Chaves de golpe: troca "guard" pela pose de guarda e, nas armas de duas
## mãos, aproxima o cabo do centro do corpo.
func _resolve(keys: Array, guard: Dictionary, two: bool) -> Array:
	var out := []
	for k in keys:
		var r: Dictionary = guard.duplicate() if k.has("pose") else k.duplicate()
		r["t"] = k["t"]
		if two and k.has("g2"):
			r["g"] = k["g2"]   # pose própria das armas de duas mãos (o cabo é longo)
		elif two and not k.has("pose"):
			r["g"] = (r["g"] as Vector3) + Vector3(0.12, -0.04, -0.05)
		out.append(r)
	return out


## Interpola as chaves: cabo por Catmull-Rom, orientação da arma por slerp.
func _sample(keys: Array, t: float) -> Dictionary:
	var i := 0
	while i < keys.size() - 2 and t > float(keys[i + 1]["t"]):
		i += 1
	var k0: Dictionary = keys[maxi(i - 1, 0)]
	var k1: Dictionary = keys[i]
	var k2: Dictionary = keys[i + 1]
	var k3: Dictionary = keys[mini(i + 2, keys.size() - 1)]
	var u := clampf((t - float(k1["t"])) / maxf(float(k2["t"]) - float(k1["t"]), 0.001), 0.0, 1.0)
	# preparação e recuperação suavizadas; o golpe em si é quase linear
	var fast := float(k1["t"]) >= 0.4 and float(k2["t"]) <= 0.62
	var s := u if fast else u * u * (3.0 - 2.0 * u)
	var out := {}
	out["g"] = (k1["g"] as Vector3).cubic_interpolate(k2["g"], k0["g"], k3["g"], s)
	var q1 := _wq(k1)
	var q2 := _wq(k2)
	var q := q1.slerp(q2, s)
	var bas := Basis(q)
	out["d"] = bas.y
	out["e"] = bas.x
	out["yaw"] = lerpf(float(k1.get("yaw", 0.0)), float(k2.get("yaw", 0.0)), s)
	out["pitch"] = lerpf(float(k1.get("pitch", 0.0)), float(k2.get("pitch", 0.0)), s)
	var p1: Vector3 = k1.get("pole", Vector3(-1.0, -0.8, -0.3))
	var p2: Vector3 = k2.get("pole", Vector3(-1.0, -0.8, -0.3))
	out["pole"] = p1.lerp(p2, s)
	if k1.has("lh"):
		out["lh"] = k1["lh"]
	return out


## Base da arma: X = fio, Y = lâmina.
func _wbasis(k: Dictionary) -> Basis:
	var d := (k["d"] as Vector3).normalized()
	var e := (k["e"] as Vector3)
	e = (e - d * e.dot(d)).normalized()
	return Basis(e, d, e.cross(d)).orthonormalized()


func _wq(k: Dictionary) -> Quaternion:
	return _wbasis(k).get_rotation_quaternion()


## Gera uma animação: a cada quadro pega a pose do corpo de `body_anim`
## e coloca os braços conforme `pose_at(t)` (t de 0 a 1).
func _bake(body_anim: String, length: float, loop: bool, pose_at: Callable, two: bool) -> Animation:
	var n := sk.get_bone_count()
	var out := Animation.new()
	out.length = length
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var tracks := {}
	for i in n:
		var tr := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(tr, NodePath("%s:%s" % [skel_path, sk.get_bone_name(i)]))
		tracks[i] = tr
	var pos_t := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(pos_t, NodePath("%s:%s" % [skel_path, "pelvis"]))
	# peito de referência: pose de guarda, quadro 0
	_load_pose("Guard_2H" if two else "Guard_1H", 0.0)
	chest0 = _chest()
	var body_len := ap.get_animation(body_anim).length
	var frames := maxi(1, int(ceil(length * FPS)))
	for f in frames + 1:
		var time := minf(length, f / FPS)
		_load_pose(body_anim, fmod(time, body_len) if loop else 0.0)
		var k: Dictionary = pose_at.call(time / length)
		_apply_pose(k, two)
		for i in n:
			var p: int = parents[i]
			var pr: Quaternion = Quaternion.IDENTITY if p < 0 else g[p]
			out.rotation_track_insert_key(tracks[i], time, (pr.inverse() * (g[i] as Quaternion)).normalized())
		out.position_track_insert_key(pos_t, time, hips)
	return out


func _load_pose(anim: String, time: float) -> void:
	ap.play(anim)
	ap.seek(time, true)
	for i in sk.get_bone_count():
		g[i] = sk.get_bone_global_pose(i).basis.get_rotation_quaternion()
	hips = sk.get_bone_pose_position(sk.find_bone("pelvis"))
	# encaixes de arma na rotação de descanso (algumas animações do G6 os giram)
	for side in ["R", "L"]:
		var w := sk.find_bone("wep_pos_" + side)
		g[w] = (g[sk.find_bone("palm_" + side)] as Quaternion) * sk.get_bone_rest(w).basis.get_rotation_quaternion()


func _pos(bone: int) -> Vector3:
	var chain := []
	var b := bone
	while b >= 0:
		chain.push_front(b)
		b = parents[b]
	var p := hips
	for k in range(1, chain.size()):
		p += (g[chain[k - 1]] as Quaternion) * sk.get_bone_rest(chain[k]).origin
	return p


func _chest() -> Transform3D:
	var t := sk.find_bone("torso")
	# só o giro em Y do peito (a inclinação da guarda não entra na referência)
	var fwd: Vector3 = (g[t] as Quaternion) * Vector3(0, 0, 1)
	fwd.y = 0.0
	var yaw := atan2(fwd.x, fwd.z) if fwd.length() > 0.01 else 0.0
	return Transform3D(Basis(Vector3.UP, yaw), _pos(t))


## Gira um osso e todos os filhos (rotação global).
func _rotate_tree(bone: int, q: Quaternion) -> void:
	g[bone] = q * (g[bone] as Quaternion)
	for i in sk.get_bone_count():
		if parents[i] == bone:
			_rotate_tree(i, q)


func _apply_pose(k: Dictionary, two: bool) -> void:
	var torso := sk.find_bone("torso")
	var head := sk.find_bone("head")
	var yaw := float(k.get("yaw", 0.0))
	var pitch := float(k.get("pitch", 0.0))
	# tronco: giro e inclinação (a cabeça compensa para continuar olhando o alvo)
	_rotate_tree(torso, Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pitch))
	_rotate_tree(head, Quaternion(Vector3.RIGHT, -pitch * 0.7) * Quaternion(Vector3.UP, -yaw * 0.75))
	# chaves relativas ao peito (que acompanha andar/girar)
	var xf := _chest() * chest0.affine_inverse()
	var wb := xf.basis * _wbasis(k)
	var grip: Vector3 = xf * (k["g"] as Vector3)
	var pole: Vector3 = xf.basis * (k.get("pole", Vector3(-1.0, -0.8, -0.3)) as Vector3)
	_arm("R", grip, wb, wep_r, pole)
	if OS.has_environment("MDEBUG"):
		var pr := sk.find_bone("palm_R")
		print("two=", two, " chest=", _chest().basis.get_euler(), " xf=", xf.basis.get_euler(), " want_d=", wb.y, " got_d=", ((g[pr] as Quaternion) * wep_r.basis.get_rotation_quaternion()) * Vector3.UP, " grip=", grip, " got=", _pos(pr) + (g[pr] as Quaternion) * wep_r.origin)
	if two:
		var lgrip := grip - wb.y * 0.27
		_arm("L", lgrip, wb * Basis(Vector3.UP, PI), wep_l, Vector3(1.0, -0.8, -0.2))
		if OS.has_environment("MDEBUG"):
			var pr := sk.find_bone("palm_R")
			print("AFTER_L got_d=", ((g[pr] as Quaternion) * wep_r.basis.get_rotation_quaternion()) * Vector3.UP, " wepnode=", (g[sk.find_bone("wep_pos_R")] as Quaternion) * Vector3.UP)
	else:
		var lh: Vector3 = xf * (k.get("lh", GUARD_1H["lh"]) as Vector3)
		_arm("L", lh, Basis(), Transform3D(), Vector3(1.0, -0.9, -0.3), false)


## IK de dois ossos do braço; com `orient`, a mão gira para a arma ficar
## com a base `wb` e o encaixe `wep` exatamente no ponto `grip`.
func _arm(side: String, grip: Vector3, wb: Basis, wep: Transform3D, pole: Vector3, orient := true) -> void:
	var up := sk.find_bone("arm_upper_" + side)
	var lo := sk.find_bone("arm_lower_" + side)
	var pa := sk.find_bone("palm_" + side)
	var wrist := grip
	var palm_q := Quaternion.IDENTITY
	if orient:
		var pb := wb * wep.basis.inverse()
		palm_q = pb.get_rotation_quaternion()
		wrist = grip - pb * wep.origin
	var a := _pos(up)
	var l1 := sk.get_bone_rest(lo).origin.length()
	var l2 := sk.get_bone_rest(pa).origin.length()
	var to_t := wrist - a
	var d := clampf(to_t.length(), 0.05, (l1 + l2) * 0.995)
	var u := to_t.normalized()
	var v := pole - u * pole.dot(u)
	if v.length() < 0.001:
		v = Vector3(0, -1, 0) - u * (-u.y)
	v = v.normalized()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var elbow := a + u * (l1 * cos_a) + v * (l1 * sqrt(1.0 - cos_a * cos_a))
	var hand := a + u * d
	var cur := (_pos(lo) - a).normalized()
	_rotate_tree(up, Quaternion(cur, (elbow - a).normalized()))
	cur = (_pos(pa) - _pos(lo)).normalized()
	_rotate_tree(lo, Quaternion(cur, (hand - elbow).normalized()))
	if orient:
		_rotate_tree(pa, palm_q * (g[pa] as Quaternion).inverse())
