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
		{"t": 0.22, "only2": true, "g": Vector3(-0.45, 1.4, 0.5), "g2": Vector3(-0.45, 1.4, 0.5), "d": Vector3(-0.6, 0.75, 0.3), "e": Vector3(0.5, 0.0, 0.85), "yaw": -0.3, "pitch": -0.02},
		{"t": 0.4, "g": Vector3(-0.62, 1.5, 0.05), "g2": Vector3(-0.55, 1.5, 0.25), "d2": Vector3(-0.85, 0.5, -0.3), "d": Vector3(-0.55, 0.45, -0.7), "e": Vector3(0.6, 0.3, 0.6), "yaw": -0.55, "pitch": -0.05, "pole": Vector3(-1, 0.1, -0.4)},
		{"t": 0.47, "g": Vector3(-0.45, 1.42, 0.55), "d": Vector3(-0.85, 0.2, 0.5), "e": Vector3(0.45, 0.0, 1.0), "yaw": -0.25, "pitch": 0.05},
		{"t": 0.53, "g": Vector3(-0.05, 1.36, 0.82), "d": Vector3(0.1, 0.12, 1.0), "e": Vector3(1.0, 0.0, -0.1), "yaw": 0.1, "pitch": 0.12},
		{"t": 0.62, "g": Vector3(0.42, 1.3, 0.55), "d": Vector3(0.95, 0.05, 0.1), "e": Vector3(0.1, 0.0, -1.0), "yaw": 0.55, "pitch": 0.15},
		{"t": 0.68, "only2": true, "g": Vector3(0.5, 1.28, 0.6), "g2": Vector3(0.5, 1.28, 0.6), "d": Vector3(0.95, 0.15, 0.15), "e": Vector3(0.1, 0.0, -1.0), "yaw": 0.55, "pitch": 0.12},
		{"t": 0.75, "g": Vector3(0.35, 1.2, 0.5), "g2": Vector3(0.42, 1.18, 0.62), "d2": Vector3(0.8, 0.25, 0.35), "d": Vector3(0.8, 0.25, 0.2), "e": Vector3(-0.2, 0.0, -1.0), "yaw": 0.5, "pitch": 0.1},
		{"t": 1.0, "pose": "guard"},
	],
	# corte horizontal: da esquerda para a direita (com as costas da mão)
	"Slash_L": [
		{"t": 0.0, "pose": "guard"},
		{"t": 0.4, "g": Vector3(0.38, 1.48, 0.25), "g2": Vector3(0.52, 1.5, 0.42), "d": Vector3(0.6, 0.45, -0.65), "e": Vector3(-0.6, 0.3, 0.6), "yaw": 0.5, "pitch": -0.05, "pole": Vector3(-0.3, -0.6, -1.0)},
		{"t": 0.47, "g": Vector3(0.3, 1.42, 0.6), "d": Vector3(0.85, 0.2, 0.5), "e": Vector3(-0.45, 0.0, 1.0), "yaw": 0.25, "pitch": 0.05},
		{"t": 0.53, "g": Vector3(-0.1, 1.36, 0.82), "d": Vector3(-0.1, 0.12, 1.0), "e": Vector3(-1.0, 0.0, -0.1), "yaw": -0.1, "pitch": 0.12},
		{"t": 0.62, "g": Vector3(-0.6, 1.3, 0.45), "d": Vector3(-0.95, 0.05, 0.1), "e": Vector3(-0.1, 0.0, -1.0), "yaw": -0.5, "pitch": 0.12},
		{"t": 0.75, "g": Vector3(-0.55, 1.2, 0.35), "d": Vector3(-0.75, 0.35, -0.2), "e": Vector3(0.6, 0.0, -0.7), "yaw": -0.45, "pitch": 0.08},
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

## Reações (a partir da guarda): dg = deslocamento do cabo, tip = giro da
## lâmina para trás (rad), yaw/pitch do tronco. Pitch negativo = para trás.
const REACTIONS := {
	# levou um golpe: tronco joga para trás e de lado, arma sai da linha
	"Hit": [
		{"t": 0.0, "dg": Vector3.ZERO},
		{"t": 0.14, "dg": Vector3(-0.12, 0.1, -0.28), "tip": 0.5, "yaw": 0.55, "pitch": -0.6, "head_keep": 0.0},
		{"t": 0.4, "dg": Vector3(-0.08, 0.04, -0.16), "tip": 0.3, "yaw": 0.3, "pitch": -0.32, "head_keep": 0.4},
		{"t": 1.0, "dg": Vector3.ZERO},
	],
	# levou golpe pela esquerda: o corpo verga para a direita
	"Hit_L": [
		{"t": 0.0, "dg": Vector3.ZERO},
		{"t": 0.14, "dg": Vector3(-0.22, 0.04, -0.16), "tip": 0.3, "yaw": -0.35, "pitch": -0.1, "roll": 0.38, "head_keep": 0.2},
		{"t": 0.45, "dg": Vector3(-0.12, 0.02, -0.08), "tip": 0.15, "yaw": -0.18, "pitch": -0.05, "roll": 0.2, "head_keep": 0.5},
		{"t": 1.0, "dg": Vector3.ZERO},
	],
	# levou golpe pela direita: verga para a esquerda
	"Hit_R": [
		{"t": 0.0, "dg": Vector3.ZERO},
		{"t": 0.14, "dg": Vector3(0.18, 0.04, -0.16), "tip": 0.3, "yaw": 0.35, "pitch": -0.1, "roll": -0.38, "head_keep": 0.2},
		{"t": 0.45, "dg": Vector3(0.1, 0.02, -0.08), "tip": 0.15, "yaw": 0.18, "pitch": -0.05, "roll": -0.2, "head_keep": 0.5},
		{"t": 1.0, "dg": Vector3.ZERO},
	],
	# golpe por cima: cabeça e ombros afundam
	"Hit_Top": [
		{"t": 0.0, "dg": Vector3.ZERO},
		{"t": 0.14, "dg": Vector3(0.0, -0.22, -0.05), "tip": -0.2, "yaw": 0.05, "pitch": 0.42, "head_keep": 0.0},
		{"t": 0.45, "dg": Vector3(0.0, -0.12, -0.03), "tip": -0.1, "pitch": 0.22, "head_keep": 0.4},
		{"t": 1.0, "dg": Vector3.ZERO},
	],
	# estocada ou chute na barriga: dobra para a frente
	"Hit_Stab": [
		{"t": 0.0, "dg": Vector3.ZERO},
		{"t": 0.16, "dg": Vector3(0.05, -0.2, -0.12), "tip": -0.35, "pitch": 0.55, "head_keep": 0.3},
		{"t": 0.5, "dg": Vector3(0.03, -0.12, -0.06), "tip": -0.2, "pitch": 0.3, "head_keep": 0.5},
		{"t": 1.0, "dg": Vector3.ZERO},
	],
	# o golpe bateu na defesa do outro: a arma quica para trás e volta
	"Rebound": [
		{"t": 0.0, "dg": Vector3(-0.12, 0.28, -0.22), "tip": 0.95, "yaw": -0.28, "pitch": -0.22, "head_keep": 0.6},
		{"t": 0.3, "dg": Vector3(-0.1, 0.22, -0.18), "tip": 0.75, "yaw": -0.22, "pitch": -0.18, "head_keep": 0.7},
		{"t": 1.0, "dg": Vector3.ZERO},
	],
	# foi aparado: a arma é jogada longe e o corpo perde o equilíbrio
	"Parried": [
		{"t": 0.0, "dg": Vector3(-0.48, 0.12, -0.2), "tip": 0.95, "yaw": -0.62, "pitch": -0.34, "head_keep": 0.3},
		{"t": 0.45, "dg": Vector3(-0.36, 0.08, -0.16), "tip": 0.7, "yaw": -0.42, "pitch": -0.24, "head_keep": 0.5},
		{"t": 1.0, "dg": Vector3.ZERO},
	],
	# defendeu: a arma recua com o impacto e volta
	"BlockHit": [
		{"t": 0.0, "block": true, "dg": Vector3.ZERO},
		{"t": 0.12, "block": true, "dg": Vector3(0.04, -0.06, -0.2), "yaw": -0.1, "pitch": -0.16},
		{"t": 1.0, "block": true, "dg": Vector3.ZERO},
	],
}

## Defesa: a lâmina atravessada na frente do rosto/ombro.
const BLOCK_1H := {"g": Vector3(-0.4, 1.4, 0.74), "d": Vector3(0.35, 0.92, 0.1), "e": Vector3(-0.1, 0.0, 1.0), "yaw": 0.2, "pitch": 0.06, "pole": Vector3(-1.0, -0.8, -0.2), "lh": Vector3(0.26, 1.22, 0.48)}
const BLOCK_2H := {"g": Vector3(-0.3, 1.32, 0.74), "d": Vector3(0.34, 0.92, 0.14), "e": Vector3(-0.1, 0.0, 1.0), "yaw": 0.16, "pitch": 0.06, "pole": Vector3(-1.0, -0.8, -0.2)}

## Locomoção procedural com a arma em guarda: passos feitos por IK das pernas.
## v = velocidade (m/s) com a animação em velocidade 1 (casa com kay_character),
## t = duração do ciclo, duty = fração do ciclo com o pé no chão,
## dir = direção do movimento (+Z frente, -X direita), h = altura do passo,
## drop = quanto o quadril desce, bob = sobe-desce, lean = inclinação do tronco.
## Passo lateral: largura mínima entre os pés (pés juntos, sem encostar), em
## metros; a passada por ciclo é v·t. Parte do ciclo com o pé no ar.
const STEP_W0 := 0.22
const STEP_T := 0.3
const STEP_SWING := 0.36
const GAITS := {
	"Walking_A": {"v": 2.3, "t": 0.66, "duty": 0.56, "dir": Vector3(0, 0, 1), "h": 0.12, "drop": 0.05, "bob": 0.03, "lean": 0.07, "sway": 0.13},
	"Walking_Backwards": {"v": 2.2, "t": 0.7, "duty": 0.58, "dir": Vector3(0, 0, -1), "h": 0.08, "drop": 0.06, "bob": 0.02, "lean": -0.03, "sway": 0.08},
	# passo lateral "abre-e-junta": o pé do lado do movimento abre, o outro vem
	# fechar; sempre um pé no chão, com apoio duplo entre os passos (sem pulinho)
	"Walking_Strafe_Left": {"step": true, "v": 2.4, "t": STEP_T, "dir": Vector3(1, 0, 0), "h": 0.06, "drop": 0.11, "bob": 0.03, "lean": 0.02, "sway": 0.0, "roll": 0.025},
	"Walking_Strafe_Right": {"step": true, "v": 2.4, "t": STEP_T, "dir": Vector3(-1, 0, 0), "h": 0.06, "drop": 0.11, "bob": 0.03, "lean": 0.02, "sway": 0.0, "roll": 0.025},
	"Running_A": {"v": 6.0, "t": 0.6, "duty": 0.34, "dir": Vector3(0, 0, 1), "h": 0.32, "drop": 0.13, "bob": 0.07, "lean": 0.26, "sway": 0.22, "tuck": 0.18},
	"Running_Strafe_Left": {"v": 4.5, "t": 0.42, "duty": 0.45, "lag": 0.88, "dir": Vector3(1, 0, 0), "h": 0.15, "drop": 0.12, "bob": 0.06, "lean": 0.06, "sway": 0.0, "roll": 0.1},
	"Running_Strafe_Right": {"v": 4.5, "t": 0.42, "duty": 0.45, "lag": 0.88, "dir": Vector3(-1, 0, 0), "h": 0.15, "drop": 0.12, "bob": 0.06, "lean": 0.06, "sway": 0.0, "roll": 0.1},
}
const FOOT_X := 0.17   # afastamento lateral dos pés (unidades do esqueleto)

var sk: Skeleton3D
var ap: AnimationPlayer
var parents := []
var skel_path := ""
var wep_r: Transform3D
var wep_l: Transform3D
var g := {}        # rotações globais (Quaternion) por osso
var hips := Vector3.ZERO
var chest0: Transform3D   # peito na pose de guarda (referência das chaves)
var gait_swing := 0.0     # -1..1: pé esquerdo atrás..à frente (para o balanço dos braços)
var gait_bob := 0.0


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
		_add(lib, "M_Guard" + sfx, _bake(stance, 2.0, true, _breathe.bind(guard), two))
		# defesa
		var blk: Dictionary = BLOCK_2H if two else BLOCK_1H
		_add(lib, "M_Block" + sfx, _bake(stance, 1.0, true, _const.bind(blk), two))
		# golpes
		for name in ATTACKS:
			var keys: Array = _resolve(ATTACKS[name], guard, two)
			var a := _bake(stance, 1.0, false, _sample_at.bind(keys), two)
			a.add_marker("release_start", 0.4)
			a.add_marker("release_end", 0.62)
			_add(lib, "M_" + name + sfx, a)
			# variações de peso: L = leve, H = pesada, X = muito pesada
			for wsfx in (["H", "X"] if two else ["L", "H"]):
				var vk := _weighted(keys, guard, WEIGHT_K[wsfx])
				var av := _bake(stance, 1.0, false, _sample_at.bind(vk), two)
				av.add_marker("release_start", 0.4)
				av.add_marker("release_end", 0.62)
				_add(lib, "M_" + name + sfx + wsfx, av)
		# reações
		for name in REACTIONS:
			var rk := []
			for k in REACTIONS[name]:
				var base_k: Dictionary = (blk if k.has("block") else guard).duplicate()
				base_k["t"] = k["t"]
				base_k["g"] = (base_k["g"] as Vector3) + (k["dg"] as Vector3)
				if k.has("tip"):
					base_k["d"] = Basis(Vector3.RIGHT, -float(k["tip"])) * (base_k["d"] as Vector3)
					base_k["e"] = Basis(Vector3.RIGHT, -float(k["tip"])) * (base_k["e"] as Vector3)
				base_k["yaw"] = float(base_k.get("yaw", 0.0)) + float(k.get("yaw", 0.0))
				base_k["pitch"] = float(base_k.get("pitch", 0.0)) + float(k.get("pitch", 0.0))
				base_k["head_keep"] = float(k.get("head_keep", 1.0))
				base_k["roll"] = float(base_k.get("roll", 0.0)) + float(k.get("roll", 0.0))
				rk.append(base_k)
			_add(lib, "M_" + name + sfx, _bake(stance, 0.6, false, _sample_at.bind(rk), two))
		# mortes: cai para o lado do golpe (frente, trás, esquerda, direita)
		for dn in DEATHS:
			_add(lib, "M_Death_" + dn + sfx, _bake_death(stance, DEATHS[dn], two))
		# chute frontal com a perna direita (arma continua em guarda)
		var kick := _bake(stance, 0.8, false, _const.bind(guard), two, {"kick": true})
		kick.add_marker("release_start", 0.3)
		kick.add_marker("release_end", 0.45)
		_add(lib, "M_Kick" + sfx, kick)
		# locomoção com a arma em guarda
		for loco in GAITS:
			var gp: Dictionary = GAITS[loco]
			_add(lib, "M_" + loco + sfx, _bake(stance, float(gp["t"]), true, _const.bind(guard), two, gp))
	if OS.has_environment("MDEBUG"):
		ap.add_animation_library("m", lib)
		for an in ["m/M_Guard_1H", "m/M_Guard_2H", "m/M_Block_2H"]:
			ap.play(an)
			ap.seek(0.0, true)
			print("CHECK ", an, " ", sk.get_bone_global_pose(sk.find_bone("wep_pos_R")).basis.y)
	ResourceSaver.save(lib, OUT)
	print("salvo ", OUT, ": ", lib.get_animation_list())
	quit()


func _add(lib: AnimationLibrary, n: String, a: Animation) -> void:
	lib.add_animation(n, a)
	if OS.has_environment("MCHECK"):
		print("  ^ ", n)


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
## Exagera (k > 0, arma pesada) ou encurta (k < 0, arma leve) um golpe:
## preparação mais para trás, tronco girando mais e continuação mais longa.
const WEIGHT_K := {"L": -1.0, "H": 1.0, "X": 1.6}


func _weighted(keys: Array, guard: Dictionary, k: float) -> Array:
	var out := _weighted_shape(keys, guard, k)
	if k <= 0.0:
		return out
	# armas pesadas: a arma chega quase no alto cedo e "carrega" ali
	# (pausa no topo antes de descer), em vez de ir direto ao golpe
	for i in range(1, out.size()):
		if absf(float(out[i]["t"]) - 0.4) < 0.001:
			var hang := _lerp_key(out[i - 1], out[i], 0.88)
			hang["t"] = 0.4 - 0.08 * minf(k, 1.5)
			if hang["t"] > float(out[i - 1]["t"]) + 0.04:
				out.insert(i, hang)
			break
	# corpo inteiro no golpe: na preparação o tronco vai para trás e a arma
	# desce atrás das costas; no golpe os joelhos dobram e o tronco mergulha
	var kb := k if k > 0.0 else k * 0.5   # leves: só um pouco menos de corpo
	for r in out:
		var t: float = r["t"]
		if t <= 0.0 or t >= 1.0:
			continue
		if t <= 0.4:
			var w := smoothstep(0.0, 0.4, t)
			r["pitch"] = float(r.get("pitch", 0.0)) - 0.14 * kb * w
			r["drop"] = maxf(0.035 * kb * w, 0.0)
			var tilt := Basis(Vector3.RIGHT, -0.28 * kb * w)
			r["d"] = tilt * (r["d"] as Vector3)
			r["e"] = tilt * (r["e"] as Vector3)
		else:
			r["pitch"] = float(r.get("pitch", 0.0)) + (0.16 if t <= 0.62 else 0.22) * minf(kb, 1.15)
			r["drop"] = maxf((0.1 if t <= 0.75 else 0.05) * kb, 0.0)
	return out


func _lerp_key(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var r := b.duplicate()
	r["g"] = (a["g"] as Vector3).lerp(b["g"], w)
	r["d"] = (a["d"] as Vector3).normalized().slerp((b["d"] as Vector3).normalized(), w)
	r["e"] = (a["e"] as Vector3).normalized().slerp((b["e"] as Vector3).normalized(), w)
	for f in ["yaw", "pitch", "roll"]:
		r[f] = lerpf(float(a.get(f, 0.0)), float(b.get(f, 0.0)), w)
	if a.has("pole") or b.has("pole"):
		var pa: Vector3 = a.get("pole", Vector3(-1.0, -0.8, -0.3))
		var pb: Vector3 = b.get("pole", Vector3(-1.0, -0.8, -0.3))
		r["pole"] = pa.lerp(pb, w)
	return r


func _weighted_shape(keys: Array, guard: Dictionary, k: float) -> Array:
	var out := []
	var g0: Vector3 = guard["g"]
	for key in keys:
		var r: Dictionary = key.duplicate()
		var t: float = r["t"]
		if t > 0.0 and t < 1.0:
			var amt := 0.3 * k if t <= 0.4 else (0.22 * k if t >= 0.62 else 0.08 * k)
			var off := ((r["g"] as Vector3) - g0) * amt
			if t >= 0.62:
				off.y = maxf(off.y, 0.0)   # a continuação não enterra a arma no chão
			r["g"] = (r["g"] as Vector3) + off
			r["yaw"] = float(r.get("yaw", 0.0)) * (1.0 + 0.45 * k)
			r["pitch"] = float(r.get("pitch", 0.0)) * (1.0 + (0.4 if t < 0.62 else 0.1) * k)
		out.append(r)
	return out


func _resolve(keys: Array, guard: Dictionary, two: bool) -> Array:
	var out := []
	for k in keys:
		if k.get("only2", false) and not two:
			continue
		var r: Dictionary = guard.duplicate() if k.has("pose") else k.duplicate()
		r["t"] = k["t"]
		if two and k.has("g2"):
			r["g"] = k["g2"]   # pose própria das armas de duas mãos (o cabo é longo)
			if k.has("d2"):
				r["d"] = k["d2"]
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
	out["roll"] = lerpf(float(k1.get("roll", 0.0)), float(k2.get("roll", 0.0)), s)
	out["drop"] = lerpf(float(k1.get("drop", 0.0)), float(k2.get("drop", 0.0)), s)
	out["head_keep"] = lerpf(float(k1.get("head_keep", 1.0)), float(k2.get("head_keep", 1.0)), s)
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
func _bake(body_anim: String, length: float, loop: bool, pose_at: Callable, two: bool, gait := {}) -> Animation:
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
		if not gait.is_empty():
			k = k.duplicate()
			var lean := _kick(time / length) if gait.has("kick") else _gait(gait, time / length)
			k["pitch"] = float(k.get("pitch", 0.0)) + lean.x
			k["yaw"] = float(k.get("yaw", 0.0)) + lean.y
			if not gait.has("kick"):
				k = _gait_arms(k, gait, two)
		_apply_pose(k, two)
		if OS.has_environment("MCHECK"):
			var pr := sk.find_bone("palm_R")
			var pq: Quaternion = g[pr]
			var bpen := _blade_pen(_pos(pr) + pq * wep_r.origin, Basis(pq) * wep_r.basis)
			if bpen > 0.03:
				print("  lâmina %.3f em t=%.2f" % [bpen * BlockyBody.S, time / length])
			worst_blade = maxf(worst_blade, bpen)
		for i in n:
			var p: int = parents[i]
			var pr: Quaternion = Quaternion.IDENTITY if p < 0 else g[p]
			out.rotation_track_insert_key(tracks[i], time, (pr.inverse() * (g[i] as Quaternion)).normalized())
		out.position_track_insert_key(pos_t, time, hips)
	if OS.has_environment("MCHECK"):
		print("PEN braço %.3f m  lâmina %.3f m" % [worst_pen * BlockyBody.S, worst_blade * BlockyBody.S])
		worst_pen = 0.0
		worst_blade = 0.0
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
	var drop := float(k.get("drop", 0.0))
	if drop > 0.001:
		# agacha: o quadril desce e os pés continuam plantados
		var fl := _pos(sk.find_bone("foot_L"))
		var fr := _pos(sk.find_bone("foot_R"))
		hips.y -= drop
		_leg("L", fl, 0.0)
		_leg("R", fr, 0.0)
	var torso := sk.find_bone("torso")
	var head := sk.find_bone("head")
	var yaw := float(k.get("yaw", 0.0))
	var pitch := float(k.get("pitch", 0.0))
	var roll := float(k.get("roll", 0.0))
	# tronco: giro e inclinação (a cabeça compensa para continuar olhando o alvo)
	_rotate_tree(torso, Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pitch) * Quaternion(Vector3.BACK, roll))
	var keep := float(k.get("head_keep", 1.0))
	_rotate_tree(head, Quaternion(Vector3.RIGHT, -pitch * 0.7 * keep) * Quaternion(Vector3.UP, -yaw * 0.75 * keep))
	# chaves relativas ao peito (que acompanha andar/girar)
	var xf := _chest() * chest0.affine_inverse()
	var wb := xf.basis * _wbasis(k)
	var grip: Vector3 = xf * (k["g"] as Vector3)
	var pole: Vector3 = xf.basis * (k.get("pole", Vector3(-1.0, -0.8, -0.3)) as Vector3)
	var g0 := g.duplicate()
	_arm("R", grip, wb, wep_r, pole)
	# braço atravessando o corpo? empurra a mão para a frente (e para fora)
	# até o antebraço passar por fora do peito/quadril/cabeça
	var fwd := xf.basis * Vector3(0, 0, 1)
	for it in 14:
		var pen := maxf(_penetration("R"), _blade_pen(grip, wb))
		if pen < 0.004:
			break
		grip += fwd * clampf(pen, 0.02, 0.08)
		g = g0.duplicate()
		_arm("R", grip, wb, wep_r, pole)
	if OS.has_environment("MCHECK"):
		worst_pen = maxf(worst_pen, _penetration("R"))
	if OS.has_environment("MDEBUG"):
		var pr := sk.find_bone("palm_R")
		print("two=", two, " chest=", _chest().basis.get_euler(), " xf=", xf.basis.get_euler(), " want_d=", wb.y, " got_d=", ((g[pr] as Quaternion) * wep_r.basis.get_rotation_quaternion()) * Vector3.UP, " grip=", grip, " got=", _pos(pr) + (g[pr] as Quaternion) * wep_r.origin)
	if two:
		var lgrip := grip - wb.y * 0.27
		_arm("L", lgrip, wb * Basis(Vector3.UP, PI), wep_l, Vector3(1.0, -0.8, -0.2))
		for it in 16:
			var pen := maxf(maxf(_penetration("L"), _penetration("R")), _blade_pen(grip, wb))
			if pen < 0.004:
				break
			grip += fwd * clampf(pen, 0.02, 0.08)
			g = g0.duplicate()
			_arm("R", grip, wb, wep_r, pole)
			lgrip = grip - wb.y * 0.27
			_arm("L", lgrip, wb * Basis(Vector3.UP, PI), wep_l, Vector3(1.0, -0.8, -0.2))
		if OS.has_environment("MCHECK") and _penetration("L") > 0.03:
			print("  L=%.3f R=%.3f" % [_penetration("L") * BlockyBody.S, _penetration("R") * BlockyBody.S])
		if OS.has_environment("MCHECK"):
			worst_pen = maxf(worst_pen, _penetration("L"))
		if OS.has_environment("MDEBUG"):
			var pr := sk.find_bone("palm_R")
			print("AFTER_L got_d=", ((g[pr] as Quaternion) * wep_r.basis.get_rotation_quaternion()) * Vector3.UP, " wepnode=", (g[sk.find_bone("wep_pos_R")] as Quaternion) * Vector3.UP)
	else:
		var lh: Vector3 = xf * (k.get("lh", GUARD_1H["lh"]) as Vector3)
		var gl := g.duplicate()
		_arm("L", lh, Basis(), Transform3D(), Vector3(1.0, -0.9, -0.3), false)
		for it in 12:
			var pen := _penetration("L")
			if pen < 0.004:
				break
			lh += xf.basis * Vector3(0.03, 0.0, 1.0) * clampf(pen, 0.02, 0.08)
			g = gl.duplicate()
			_arm("L", lh, Basis(), Transform3D(), Vector3(1.0, -0.9, -0.3), false)
		if OS.has_environment("MCHECK"):
			worst_pen = maxf(worst_pen, _penetration("L"))


## Caixas do corpo que os braços não podem atravessar: osso, tamanho e
## início ao longo do osso (em metros, como no BlockyBody).
const SOLIDS := [["torso", Vector3(0.38, 0.47, 0.22), 0.0], ["pelvis", Vector3(0.34, 0.24, 0.21), -0.08], ["head", Vector3(0.29, 0.31, 0.29), 0.025]]
const LIMB_R := 0.05   # meia espessura do antebraço (m)
var worst_pen := 0.0
var worst_blade := 0.0

## Quanto (unidades do esqueleto) o braço `side` entra nas caixas do corpo.
func _penetration(side: String) -> float:
	var up := sk.find_bone("arm_upper_" + side)
	var lo := sk.find_bone("arm_lower_" + side)
	var pa := sk.find_bone("palm_" + side)
	var sh := _pos(up)
	var el := _pos(lo)
	var wr := _pos(pa)
	var hand := wr + (g[pa] as Quaternion) * Vector3(0, 0.09 / BlockyBody.S, 0)
	var pts := []
	for i in 5:
		pts.append(sh.lerp(el, 0.55 + i * 0.1))
	for i in 7:
		pts.append(el.lerp(wr, i / 6.0))
	pts.append(wr.lerp(hand, 0.5))
	pts.append(hand)
	return _pts_pen(pts, LIMB_R)


func _blade_pen(grip: Vector3, wb: Basis) -> float:
	var bp := []
	for i in range(2, 10):
		bp.append(grip + wb.y * (i * 0.1 / BlockyBody.S))
	return _pts_pen(bp, 0.02)


func _pts_pen(pts: Array, radius: float) -> float:
	var worst := 0.0
	var r := radius / BlockyBody.S
	for so in SOLIDS:
		var b := sk.find_bone(so[0])
		var q: Quaternion = g[b]
		var size: Vector3 = (so[1] as Vector3) / BlockyBody.S
		var c: Vector3 = _pos(b) + q * Vector3(0, float(so[2]) / BlockyBody.S + size.y * 0.5, 0)
		var half := size * 0.5 + Vector3(r, r, r)
		var qi := q.inverse()
		for p in pts:
			var l: Vector3 = qi * ((p as Vector3) - c)
			var d := minf(minf(half.x - absf(l.x), half.y - absf(l.y)), half.z - absf(l.z))
			worst = maxf(worst, d)
	return worst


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


# ---------------------------------------------------------------- Passos

## Põe quadril e pernas na fase `u` (0..1) do ciclo de passos. Devolve
## (inclinação, giro) extras para o tronco.
func _gait(gp: Dictionary, u: float) -> Vector2:
	if gp.get("step", false):
		return _side_step(gp, u)
	var pel := sk.find_bone("pelvis")
	var dir: Vector3 = gp["dir"]
	var duty: float = gp["duty"]
	var t: float = gp["t"]
	var amp := float(gp["v"]) * duty * t * 0.5 / BlockyBody.S   # meia passada (unidades do esqueleto)
	var rest_y := sk.get_bone_global_rest(pel).origin.y
	# quadril: desce um pouco e sobe-desce duas vezes por ciclo
	var lag := float(gp.get("lag", 0.5))
	var lateral := absf(dir.x) > 0.5
	# passo lateral "arrastado": o pé de trás segue o da frente (não cruza);
	# o corpo dá um pulinho por ciclo e tomba para o lado do passo
	var bob := float(gp["bob"]) * (cos(TAU * (u - duty * 0.6)) if lateral else cos(4.0 * PI * (u - duty * 0.5)))
	gait_bob = bob
	hips = Vector3(0, rest_y - float(gp["drop"]) + bob, 0)
	var sway := float(gp["sway"]) * sin(TAU * u)
	var roll := float(gp.get("roll", 0.0)) * signf(dir.x) * (0.6 + 0.4 * sin(TAU * u))
	var pel_rot := Quaternion(Vector3.FORWARD, roll) * Quaternion(Vector3.UP, sway) * sk.get_bone_global_rest(pel).basis.get_rotation_quaternion()
	g[pel] = pel_rot
	var ankle_y := sk.get_bone_global_rest(sk.find_bone("foot_L")).origin.y
	for side in ["L", "R"]:
		var lead: bool = (side == "L") == (dir.x > 0.0)
		var phase := fposmod(u + (0.0 if side == "L" else 0.5), 1.0)
		if lateral:
			phase = fposmod(u + (0.0 if lead else lag), 1.0)
		var s := 0.0
		var lift := 0.0
		var pitch := 0.0
		var fwd_gait := dir.z > 0.5
		if phase < duty:
			var st := phase / duty
			s = lerpf(amp, -amp, st)                 # pé no chão, indo para trás
			if fwd_gait:
				# rola do calcanhar para a ponta: ponta para cima ao tocar, calcanhar sobe ao sair
				pitch = lerpf(-0.22, 0.0, smoothstep(0.0, 0.2, st)) + 0.45 * smoothstep(0.7, 1.0, st)
				lift = 0.035 * smoothstep(0.75, 1.0, st)
		else:
			var w := (phase - duty) / (1.0 - duty)            # pé no ar, voltando à frente
			var e := w * w * (3.0 - 2.0 * w)
			s = lerpf(-amp, amp, e)
			lift = float(gp["h"]) * sin(PI * pow(w, 0.8))
			# corrida: o calcanhar sobe atrás logo depois de sair do chão
			var tuck := float(gp.get("tuck", 0.0))
			if tuck > 0.0:
				lift += tuck * sin(PI * minf(1.0, w * 1.8)) * (1.0 - w)
				s -= tuck * 0.5 * sin(PI * minf(1.0, w * 1.8)) * (1.0 - w)
			pitch = 0.5 * sin(PI * minf(1.0, w * 1.6)) * (1.0 if dir.z >= 0.0 else -0.4)
		if side == "L":
			gait_swing = clampf(s / maxf(amp, 0.001), -1.0, 1.0) * signf(dir.z if absf(dir.z) > 0.1 else 1.0)
		var fx := FOOT_X + (0.03 if lateral else 0.0)
		var base := Vector3(fx * (1.0 if side == "L" else -1.0), ankle_y + lift, 0.02)
		var target := base + dir * s
		_leg(side, target, pitch)
	# o tronco gira ao contrário do quadril e inclina no sentido do movimento
	return Vector2(float(gp["lean"]) * (1.0 if dir.z >= 0.0 else 1.0), -sway * 0.8)


## Posição (ao longo da direção do passo, em metros, no mundo) dos pés no
## passo abre-e-junta: o pé da frente abre de 0 a STEP_SWING do ciclo, o de
## trás fecha de 0,5 a 0,5+STEP_SWING; no resto, os dois ficam apoiados.
func _step_world(u: float, d: float) -> Vector2:
	var e1 := smoothstep(0.0, 1.0, clampf(u / STEP_SWING, 0.0, 1.0))
	var e2 := smoothstep(0.0, 1.0, clampf((u - 0.5) / STEP_SWING, 0.0, 1.0))
	return Vector2(STEP_W0 * 0.5 + d * e1, -STEP_W0 * 0.5 + d * e2)


func _side_step(gp: Dictionary, u: float) -> Vector2:
	var pel := sk.find_bone("pelvis")
	var dir: Vector3 = gp["dir"]
	var d := float(gp["v"]) * float(gp["t"])          # passada por ciclo (m)
	var rest_y := sk.get_bone_global_rest(pel).origin.y
	# o corpo anda em velocidade constante; centraliza os pés sob o quadril
	var c := 0.0
	for i in 64:
		var q := (i + 0.5) / 64.0
		var w := _step_world(q, d)
		c += (w.x + w.y) * 0.5 - d * q
	c /= 64.0
	var fw := _step_world(u, d)
	var lead_x := fw.x - d * u - c
	var trail_x := fw.y - d * u - c
	# o quadril desce um pouco quando os pés estão abertos (geometria da perna)
	var open := (fw.x - fw.y - STEP_W0) / maxf(d, 0.001)
	var bob := -float(gp["bob"]) * open
	gait_bob = bob
	hips = Vector3(0, rest_y - float(gp["drop"]) + bob, 0)
	# o peso passa para o pé de apoio: leve inclinação lateral do quadril
	var roll := float(gp.get("roll", 0.0)) * signf(dir.x) * (open - 0.5)
	g[pel] = Quaternion(Vector3.FORWARD, roll) * sk.get_bone_global_rest(pel).basis.get_rotation_quaternion()
	var ankle_y := sk.get_bone_global_rest(sk.find_bone("foot_L")).origin.y
	var h := float(gp["h"])
	for side in ["L", "R"]:
		var lead: bool = (side == "L") == (dir.x > 0.0)
		var x := lead_x if lead else trail_x
		var w := clampf((u if lead else u - 0.5) / STEP_SWING, 0.0, 1.0)
		var lift := h * sin(PI * w) if w > 0.0 and w < 1.0 else 0.0
		# fica levemente escalonado: o pé de trás um pouco recuado (base de luta)
		var z := 0.02 + (0.04 if lead else -0.04)   # unidades do esqueleto
		var target := Vector3(x * signf(dir.x) / BlockyBody.S, ankle_y + lift, z)
		_leg(side, target, 0.0)
		if side == "L":
			gait_swing = clampf(x / maxf(d * 0.5, 0.001), -1.0, 1.0)
	return Vector2(float(gp["lean"]), 0.0)


## Braços na locomoção: o braço livre balança ao contrário da perna, a arma
## acompanha o passo; correndo, a arma vai para a "pose de carregar".
func _gait_arms(k: Dictionary, gp: Dictionary, two: bool) -> Dictionary:
	var sw := gait_swing
	var dir: Vector3 = gp["dir"]
	var run := float(gp["v"]) > 4.0 and dir.z > 0.5
	var walk_fwd := not run and dir.z > 0.5
	var g0: Vector3 = k["g"]
	if two:
		if run:
			# arma atravessada no peito (cabeça para cima à esquerda), balança com o tronco
			k["g"] = Vector3(-0.14, 1.08, 0.44) + Vector3(0.0, 0.03 * absf(sw), 0.07 * sw)
			k["d"] = Vector3(0.75, 0.62, 0.05)
			k["e"] = Vector3(0.2, -0.25, 1.0)
			k["pole"] = Vector3(-1.0, -0.9, -0.2)
		elif walk_fwd:
			k["g"] = g0 + Vector3(0.0, gait_bob * 0.4, 0.05 * sw)
		else:
			k["g"] = g0 + Vector3(0.0, gait_bob * 0.3, 0.025 * sw)
		return k
	var lh: Vector3 = k.get("lh", GUARD_1H["lh"])
	if run:
		# arma baixa, lâmina para trás; braço livre bombeando
		k["g"] = Vector3(-0.48, 0.7, 0.1) + Vector3(0.0, 0.05 * maxf(sw, 0.0), 0.24 * sw)
		k["d"] = Vector3(-0.12, -0.42, -0.9)
		k["e"] = Vector3(0.0, 1.0, 0.0)
		k["pole"] = Vector3(-0.6, -0.2, -1.0)
		k["lh"] = Vector3(0.34, 1.0 + 0.08 * maxf(-sw, 0.0), 0.18) + Vector3(0.0, 0.0, -0.32 * sw)
	elif walk_fwd:
		k["g"] = g0 + Vector3(0.0, gait_bob * 0.4, 0.06 * sw)
		k["lh"] = lh + Vector3(0.0, -0.04, -0.14 * sw)
	else:
		k["lh"] = lh + Vector3(0.0, 0.0, -0.06 * sw)
	return k


## Direções de queda (espaço do esqueleto: frente = +Z, esquerda dele = +X).
const DEATHS := {"Fwd": Vector3(0, 0, 1), "Back": Vector3(0, 0, -1), "L": Vector3(1, 0, 0), "R": Vector3(-1, 0, 0)}
const DEATH_LEN := 1.3

func _bake_death(stance: String, dir: Vector3, two: bool) -> Animation:
	var n := sk.get_bone_count()
	var out := Animation.new()
	out.length = DEATH_LEN
	out.loop_mode = Animation.LOOP_NONE
	var tracks := {}
	for i in n:
		var tr := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(tr, NodePath("%s:%s" % [skel_path, sk.get_bone_name(i)]))
		tracks[i] = tr
	var pos_t := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(pos_t, NodePath("%s:%s" % [skel_path, "pelvis"]))
	var guard: Dictionary = GUARD_2H if two else GUARD_1H
	var pel := sk.find_bone("pelvis")
	var ankle_y := sk.get_bone_global_rest(sk.find_bone("foot_L")).origin.y
	var axis := Vector3.UP.cross(dir).normalized()
	var frames := int(ceil(DEATH_LEN * FPS))
	for f in frames + 1:
		var time := minf(DEATH_LEN, f / FPS)
		var u := time / DEATH_LEN
		_load_pose(stance, 0.0)
		chest0 = _chest()
		_apply_pose(guard, two)
		# 1) os joelhos cedem
		var a := smoothstep(0.0, 0.3, u)
		hips = sk.get_bone_global_rest(pel).origin - Vector3(0, 0.32 / BlockyBody.S * a, 0) + dir * (0.06 / BlockyBody.S) * a
		g[pel] = sk.get_bone_global_rest(pel).basis.get_rotation_quaternion()
		for side in ["L", "R"]:
			_leg(side, Vector3(FOOT_X * (1.0 if side == "L" else -1.0), ankle_y, 0.02), 0.0)
		# 2) o corpo tomba como um tronco (acelerando, feito gravidade) e quica
		var b := clampf((u - 0.18) / 0.55, 0.0, 1.0)
		b = b * b
		var bounce := 0.08 * sin(clampf((u - 0.73) / 0.2, 0.0, 1.0) * PI)
		var ang := 1.42 * b - bounce
		# os braços e a cabeça ficam para trás na queda (corpo mole)
		var limp := smoothstep(0.1, 0.6, u)
		for side in ["L", "R"]:
			var arm := sk.find_bone("arm_upper_" + side)
			_rotate_tree(arm, Quaternion(axis, -0.9 * limp) * Quaternion(Vector3.BACK, (0.5 if side == "L" else -0.5) * limp))
		_rotate_tree(sk.find_bone("head"), Quaternion(axis, -0.35 * limp))
		_rotate_tree(sk.find_bone("torso"), Quaternion(axis, 0.25 * a))
		var pivot := Vector3(0, ankle_y, 0) + dir * (0.05 / BlockyBody.S)
		var q := Quaternion(axis, ang)
		_rotate_tree(pel, q)
		hips = pivot + q * (hips - pivot)
		for i in n:
			var p: int = parents[i]
			var pr: Quaternion = Quaternion.IDENTITY if p < 0 else g[p]
			out.rotation_track_insert_key(tracks[i], time, (pr.inverse() * (g[i] as Quaternion)).normalized())
		out.position_track_insert_key(pos_t, time, hips)
	return out


## Chute frontal: joelho sobe, perna estica na altura da barriga e volta.
## Chaves do pé direito em metros (x, altura acima do chão, frente).
const KICK_KEYS := [
	[0.0, Vector3(0.0, 0.0, 0.02), 0.0, 0.0],
	[0.3, Vector3(0.02, 0.42, 0.22), 0.6, -0.08],
	[0.42, Vector3(0.04, 0.82, 0.78), -0.5, -0.3],
	[0.55, Vector3(0.04, 0.8, 0.74), -0.5, -0.28],
	[0.75, Vector3(0.02, 0.38, 0.2), 0.5, -0.06],
	[1.0, Vector3(0.0, 0.0, 0.02), 0.0, 0.0],
]

func _kick(u: float) -> Vector2:
	var pel := sk.find_bone("pelvis")
	hips = sk.get_bone_global_rest(pel).origin - Vector3(0, 0.03, 0)
	g[pel] = sk.get_bone_global_rest(pel).basis.get_rotation_quaternion()
	var ankle_y := sk.get_bone_global_rest(sk.find_bone("foot_L")).origin.y
	_leg("L", Vector3(FOOT_X, ankle_y, -0.06), 0.0)
	var i := 0
	while i < KICK_KEYS.size() - 2 and u > KICK_KEYS[i + 1][0]:
		i += 1
	var a: Array = KICK_KEYS[i]
	var b: Array = KICK_KEYS[i + 1]
	var w := clampf((u - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	w = w * w * (3.0 - 2.0 * w)
	var m: Vector3 = (a[1] as Vector3).lerp(b[1], w) / BlockyBody.S
	_leg("R", Vector3(-FOOT_X + m.x, ankle_y + m.y, m.z), lerpf(a[2], b[2], w))
	return Vector2(lerpf(a[3], b[3], w), 0.0)


## IK da perna: tornozelo em `target`, joelho para a frente, pé reto.
func _leg(side: String, target: Vector3, foot_pitch: float) -> void:
	var up := sk.find_bone("leg_upper_" + side)
	var lo := sk.find_bone("leg_lower_" + side)
	var ft := sk.find_bone("foot_" + side)
	var a := _pos(up)
	var l1 := sk.get_bone_rest(lo).origin.length()
	var l2 := sk.get_bone_rest(ft).origin.length()
	var to_t := target - a
	var d := clampf(to_t.length(), 0.05, (l1 + l2) * 0.999)
	var u := to_t.normalized()
	var pole := Vector3(0.12 * (1.0 if side == "L" else -1.0), 0.0, 1.0)
	var v := (pole - u * pole.dot(u)).normalized()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var knee := a + u * (l1 * cos_a) + v * (l1 * sqrt(1.0 - cos_a * cos_a))
	var ankle := a + u * d
	# coxa e canela: base de descanso girada pelo menor arco até a direção nova
	var thigh_rest := sk.get_bone_global_rest(up).basis.get_rotation_quaternion()
	g[up] = Quaternion(thigh_rest * Vector3.UP, (knee - a).normalized()) * thigh_rest
	var shin_rest := sk.get_bone_global_rest(lo).basis.get_rotation_quaternion()
	g[lo] = Quaternion(shin_rest * Vector3.UP, (ankle - knee).normalized()) * shin_rest
	# pé reto (com a ponta para baixo ao sair do chão) e dedos
	var foot_rest := sk.get_bone_global_rest(ft).basis.get_rotation_quaternion()
	g[ft] = Quaternion(Vector3.RIGHT, foot_pitch) * foot_rest
	for i in sk.get_bone_count():
		if parents[i] == ft:
			g[i] = (g[ft] as Quaternion) * sk.get_bone_rest(i).basis.get_rotation_quaternion()
