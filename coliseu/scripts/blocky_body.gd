class_name BlockyBody
extends RefCounted
## Corpo "de blocos" no estilo BattleBit: cada parte do corpo é uma caixa
## presa a um osso do esqueleto G6 (as animações continuam as mesmas), com
## textura de pixels pintada por código (rosto, armadura, pano, couro...).
##
## O esqueleto G6 é bem maior que um humano; ele é encolhido por S e erguido
## para os pés ficarem no chão. Todas as medidas abaixo estão em METROS.

const S := 0.6                     # escala do esqueleto
const LIFT := 0.07 + 0.635 * S     # tornozelo do G6 (-0.635) a 7 cm do chão
const PX_M := 64.0                 # pixels de textura por metro

## Caixas do corpo: osso, tamanho (x, comprimento ao longo do osso, z),
## onde começa ao longo do osso e qual "peça" (slot) da roupa ela veste.
const BOXES := [
	["pelvis", Vector3(0.34, 0.24, 0.21), -0.08, "hips"],
	["torso", Vector3(0.38, 0.47, 0.22), 0.0, "chest"],
	["head", Vector3(0.12, 0.07, 0.12), -0.03, "neck"],
	["head", Vector3(0.29, 0.31, 0.29), 0.025, "head"],
	["arm_upper_L", Vector3(0.12, 0.27, 0.12), -0.03, "upper_arm"],
	["arm_upper_R", Vector3(0.12, 0.27, 0.12), -0.03, "upper_arm"],
	["arm_lower_L", Vector3(0.11, 0.21, 0.11), -0.005, "forearm"],
	["arm_lower_R", Vector3(0.11, 0.21, 0.11), -0.005, "forearm"],
	["palm_L", Vector3(0.095, 0.12, 0.07), -0.005, "hand"],
	["palm_R", Vector3(0.095, 0.12, 0.07), -0.005, "hand"],
	["leg_upper_L", Vector3(0.155, 0.45, 0.165), -0.03, "thigh"],
	["leg_upper_R", Vector3(0.155, 0.45, 0.165), -0.03, "thigh"],
	["leg_lower_L", Vector3(0.135, 0.42, 0.145), -0.005, "shin"],
	["leg_lower_R", Vector3(0.135, 0.42, 0.145), -0.005, "shin"],
	["foot_L", Vector3(0.135, 0.2, 0.1), -0.035, "boot"],
	["foot_R", Vector3(0.135, 0.2, 0.1), -0.035, "boot"],
]

const SKIN := [Color8(224, 172, 138), Color8(198, 142, 108), Color8(160, 108, 76), Color8(236, 192, 160)]
const STEEL := Color8(168, 172, 180)
const STEEL_DARK := Color8(74, 76, 84)
const BRONZE := Color8(176, 128, 66)

## Roupas: cada slot tem um estilo e cores. "helmet" é uma caixa extra na cabeça.
const OUTFITS := {
	"cavaleiro": {"skin": 0, "hair": Color8(92, 62, 40), "eyes": Color8(70, 110, 190),
		"chest": ["tabard", Color8(232, 228, 216), Color8(178, 32, 30)], "hips": ["tabard_skirt", Color8(232, 228, 216), Color8(178, 32, 30)],
		"upper_arm": ["plate", STEEL], "forearm": ["plate", STEEL], "hand": ["gauntlet", STEEL],
		"thigh": ["mail", Color8(150, 154, 160)], "shin": ["plate", STEEL], "boot": ["sabaton", STEEL], "helmet": ["great_helm", STEEL], "extras": ["pauldrons", "knees", "flap", "elbows"]},
	"cavaleiro_negro": {"skin": 1, "hair": Color8(30, 26, 24), "eyes": Color8(120, 60, 40),
		"chest": ["tabard", Color8(36, 34, 40), Color8(200, 160, 60)], "hips": ["tabard_skirt", Color8(36, 34, 40), Color8(200, 160, 60)],
		"upper_arm": ["plate", STEEL_DARK], "forearm": ["plate", STEEL_DARK], "hand": ["gauntlet", STEEL_DARK],
		"thigh": ["plate", STEEL_DARK], "shin": ["plate", STEEL_DARK], "boot": ["sabaton", STEEL_DARK], "helmet": ["great_helm", STEEL_DARK], "extras": ["pauldrons", "knees", "flap", "elbows"]},
	"cavaleiro_sangue": {"skin": 0, "hair": Color8(120, 50, 30), "eyes": Color8(60, 120, 70),
		"chest": ["tabard", Color8(150, 28, 26), Color8(236, 210, 140)], "hips": ["tabard_skirt", Color8(150, 28, 26), Color8(236, 210, 140)],
		"upper_arm": ["mail", Color8(150, 154, 160)], "forearm": ["leather", Color8(90, 60, 40)], "hand": ["glove", Color8(70, 46, 32)],
		"thigh": ["mail", Color8(150, 154, 160)], "shin": ["plate", STEEL], "boot": ["boot", Color8(60, 40, 28)], "helmet": ["nasal", STEEL], "extras": ["knees", "flap", "pouch"]},
	"mercenario": {"skin": 2, "hair": Color8(40, 30, 24), "eyes": Color8(70, 50, 30), "beard": true,
		"chest": ["jerkin", Color8(120, 82, 50)], "hips": ["pants", Color8(70, 66, 58)],
		"upper_arm": ["mail", Color8(140, 144, 150)], "forearm": ["leather", Color8(110, 76, 48)], "hand": ["glove", Color8(70, 46, 32)],
		"thigh": ["pants", Color8(70, 66, 58)], "shin": ["leather", Color8(90, 62, 40)], "boot": ["boot", Color8(56, 38, 26)], "helmet": ["coif", Color8(140, 144, 150)], "extras": ["pouch", "pauldron_l"]},
	"carrasco": {"skin": 0, "hair": Color8(20, 18, 18), "eyes": Color8(40, 40, 40),
		"chest": ["bare", Color8(60, 40, 28)], "hips": ["pants", Color8(34, 30, 30)],
		"upper_arm": ["skin"], "forearm": ["leather", Color8(50, 36, 28)], "hand": ["glove", Color8(40, 30, 24)],
		"thigh": ["pants", Color8(34, 30, 30)], "shin": ["pants", Color8(34, 30, 30)], "boot": ["boot", Color8(30, 24, 20)], "helmet": ["exec_hood", Color8(70, 40, 38)], "extras": ["apron"]},
	"gladiador": {"skin": 2, "hair": Color8(30, 24, 20), "eyes": Color8(60, 40, 30),
		"chest": ["bare", Color8(120, 80, 44)], "hips": ["skirt", Color8(150, 40, 34), Color8(120, 80, 44)],
		"upper_arm": ["skin"], "forearm": ["leather", Color8(130, 90, 52)], "hand": ["skin"],
		"thigh": ["skin"], "shin": ["greave", BRONZE], "boot": ["sandal", Color8(110, 74, 44)], "helmet": ["gladiator", BRONZE], "extras": ["manica", "pauldron_l"]},
	"bandido": {"skin": 0, "hair": Color8(70, 50, 30), "eyes": Color8(60, 100, 60), "mask": Color8(50, 60, 44),
		"chest": ["jerkin", Color8(74, 86, 56)], "hips": ["pants", Color8(82, 66, 48)],
		"upper_arm": ["cloth", Color8(74, 86, 56)], "forearm": ["leather", Color8(100, 70, 44)], "hand": ["glove", Color8(64, 44, 30)],
		"thigh": ["pants", Color8(82, 66, 48)], "shin": ["wraps", Color8(150, 136, 110)], "boot": ["boot", Color8(56, 40, 28)], "helmet": ["hood", Color8(66, 78, 50)], "extras": ["pouch", "quiver"]},
	"barbaro": {"skin": 3, "hair": Color8(200, 150, 80), "eyes": Color8(80, 140, 200), "beard": true, "long_hair": true,
		"chest": ["bare", Color8(110, 74, 44)], "hips": ["fur", Color8(120, 96, 70)],
		"upper_arm": ["skin"], "forearm": ["wraps", Color8(170, 150, 120)], "hand": ["skin"],
		"thigh": ["pants", Color8(62, 46, 36)], "shin": ["wraps", Color8(150, 128, 98)], "boot": ["boot", Color8(70, 50, 34)], "extras": ["fur_shoulders"]},
}


static func has(kind: String) -> bool:
	return OUTFITS.has(kind)


## Monta o corpo no esqueleto e devolve as malhas criadas (uma por osso).
static func build(skeleton: Skeleton3D, kind: String, variant := 0) -> Array[MeshInstance3D]:
	skeleton.transform = Transform3D(Basis.from_scale(Vector3.ONE * S), Vector3(0, LIFT, 0))
	widen_shoulders(skeleton)
	var o: Dictionary = OUTFITS[kind]
	if variant != 0:
		o = _vary(o, variant)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var per_bone := {}   # osso -> lista de caixas
	for b in BOXES:
		var slot: String = b[3]
		var size: Vector3 = b[1]
		var style: Array = o.get(slot, ["skin"])
		if slot == "neck":
			style = ["skin"]
		elif slot == "head":
			style = ["face"]
		_add(per_bone, b[0], BlockMesh.box(size, Vector3(0, b[2] + size.y * 0.5, 0), style, slot))
	# capacete / capuz por cima da cabeça
	if o.has("helmet"):
		var h: Array = o["helmet"]
		for piece in _helmet_pieces(h[0]):
			_add(per_bone, "head", BlockMesh.box(piece[0], piece[1], [h[0] + piece[2], h[1]], "helmet", Basis.IDENTITY, piece[3]))
	elif o.get("long_hair", false):
		_add(per_bone, "head", BlockMesh.box(Vector3(0.3, 0.2, 0.07), Vector3(0, 0.2, -0.165), ["hair"], "hair"))
	# polegares (a mão segura o cabo)
	for sd in ["L", "R"]:
		var hs: Array = o.get("hand", ["skin"])
		_add(per_bone, "palm_" + sd, BlockMesh.box(Vector3(0.035, 0.06, 0.04),
			Vector3(0.05 * (1.0 if sd == "L" else -1.0), 0.04, 0.03), hs, "hand"))
	for e in o.get("extras", []):
		_extras(per_bone, String(e), o)
	var out: Array[MeshInstance3D] = []
	for bone in per_bone:
		var ba := BoneAttachment3D.new()
		ba.bone_name = bone
		skeleton.add_child(ba)
		var mi := BlockMesh.build(per_bone[bone], PX_M, o, rng)
		mi.transform = Transform3D(_align(skeleton, bone) * Basis.from_scale(Vector3.ONE / S), Vector3.ZERO)
		ba.add_child(mi)
		out.append(mi)
	return out


## Ombros mais largos: o braço do G6 nasce dentro do peito; com caixas
## isso faz o braço atravessar o tronco. Só mexe na posição de descanso
## (as animações giram os ossos, não os movem).
const SHOULDER := Vector3(0.39, 1.6, 0.0)

static func widen_shoulders(sk: Skeleton3D) -> void:
	for side in ["L", "R"]:
		var arm := sk.find_bone("arm_upper_" + side)
		if arm < 0:
			continue
		var sh := sk.get_bone_parent(arm)
		var target := Vector3(SHOULDER.x * (1.0 if side == "L" else -1.0), SHOULDER.y, SHOULDER.z)
		var local := sk.get_bone_global_rest(sh).affine_inverse() * target
		var rest := sk.get_bone_rest(arm)
		rest.origin = local
		sk.set_bone_rest(arm, rest)
		sk.set_bone_pose_position(arm, local)


## Variação por lutador: tom de pele, cabelo, barba e cores das roupas de
## pano (os brasões dos cavaleiros ficam como estão).
const HAIRS := [Color8(30, 24, 20), Color8(70, 50, 30), Color8(110, 70, 40), Color8(160, 110, 60), Color8(200, 160, 90), Color8(120, 110, 100)]
const CLOTH := ["jerkin", "pants", "cloth", "hood", "skirt", "exec_hood", "wraps", "fur", "leather", "glove", "boot"]

## Elmos que podem trocar de lugar dentro do mesmo tipo ("" = sem elmo).
const HELM_SWAPS := {
	"great_helm": ["nasal"],
	"nasal": ["coif", ""],
	"coif": ["nasal", ""],
	"hood": [""],
}

static func _vary(base: Dictionary, variant: int) -> Dictionary:
	var o := base.duplicate(true)
	var r := RandomNumberGenerator.new()
	r.seed = variant
	o["skin"] = r.randi_range(0, SKIN.size() - 1)
	o["hair"] = HAIRS[r.randi_range(0, HAIRS.size() - 1)]
	if not o.has("mask"):
		var styles := ["", "", "stubble", "mustache", "goatee", "full"]
		if base.get("beard", false):
			styles = ["full", "full", "goatee", "stubble"]
		o["beard"] = styles[r.randi_range(0, styles.size() - 1)]
	o["scar"] = [0, 0, 0, -1, 1][r.randi_range(0, 4)]
	# elmos alternativos por tipo
	var helms: Array = HELM_SWAPS.get(o.get("helmet", [""])[0], [])
	if not helms.is_empty() and r.randf() < 0.5:
		var hc: Color = o["helmet"][1] if o["helmet"].size() > 1 else STEEL
		var pick: String = helms[r.randi_range(0, helms.size() - 1)]
		if pick == "":
			o.erase("helmet")
		else:
			o["helmet"] = [pick, hc]
	for slot in o:
		var v = o[slot]
		if v is Array and v.size() > 1 and v[0] in CLOTH and v[1] is Color:
			var c: Color = v[1]
			var h := fposmod(c.h + r.randf_range(-0.05, 0.05), 1.0)
			v[1] = Color.from_hsv(h, clampf(c.s * r.randf_range(0.8, 1.2), 0.0, 1.0), clampf(c.v * r.randf_range(0.82, 1.15), 0.0, 1.0))
	return o


static func _add(per_bone: Dictionary, bone: String, e: Dictionary) -> void:
	if not per_bone.has(bone):
		per_bone[bone] = []
	per_bone[bone].append(e)


## Detalhes extras: ombreiras, joelheiras, aba do tabardo, bolsa...
static func _extras(pb: Dictionary, e: String, o: Dictionary) -> void:
	var arm: Array = o.get("upper_arm", ["plate", STEEL])
	var metal: Color = arm[1] if arm[0] == "plate" else STEEL
	match e:
		"pauldrons", "pauldron_l":
			var sides := ["L", "R"] if e == "pauldrons" else ["L"]
			var c: Color = metal if e == "pauldrons" else (BRONZE if o.get("helmet", [""])[0] == "gladiator" else Color8(110, 76, 48))
			var st := "plate" if e == "pauldrons" or c == BRONZE else "leather"
			for sd in sides:
				_add(pb, "arm_upper_" + sd, BlockMesh.box(Vector3(0.155, 0.1, 0.155), Vector3(0, 0.035, 0), [st, c], "pauldron"))
				_add(pb, "arm_upper_" + sd, BlockMesh.box(Vector3(0.145, 0.05, 0.145), Vector3(0, 0.1, 0), [st, c.darkened(0.1)], "pauldron"))
		"elbows":
			for sd in ["L", "R"]:
				_add(pb, "arm_lower_" + sd, BlockMesh.box(Vector3(0.125, 0.05, 0.125), Vector3(0, 0.0, 0), ["plate", metal], "cop"))
		"knees":
			var shin: Array = o.get("shin", ["plate", STEEL])
			var kc: Color = shin[1] if shin[0] in ["plate", "greave"] else STEEL
			for sd in ["L", "R"]:
				_add(pb, "leg_lower_" + sd, BlockMesh.box(Vector3(0.15, 0.08, 0.06), Vector3(0, 0.02, 0.07), ["plate", kc], "cop"))
		"flap":
			var ch: Array = o["chest"]
			_add(pb, "pelvis", BlockMesh.box(Vector3(0.2, 0.2, 0.02), Vector3(0, -0.13, 0.115), ["tabard_flap", ch[1], ch[2]], "flap"))
			_add(pb, "pelvis", BlockMesh.box(Vector3(0.2, 0.2, 0.02), Vector3(0, -0.13, -0.115), ["tabard_flap", ch[1], ch[2]], "flap"))
		"pouch":
			_add(pb, "pelvis", BlockMesh.box(Vector3(0.07, 0.08, 0.05), Vector3(0.14, 0.0, 0.1), ["leather", Color8(110, 74, 44)], "pouch"))
		"apron":
			_add(pb, "pelvis", BlockMesh.box(Vector3(0.26, 0.26, 0.02), Vector3(0, -0.06, 0.115), ["leather", Color8(70, 44, 30)], "apron"))
		"manica":
			_add(pb, "arm_lower_R", BlockMesh.box(Vector3(0.125, 0.19, 0.125), Vector3(0, 0.1, 0), ["mail", BRONZE.lightened(0.1)], "manica"))
		"quiver":
			_add(pb, "torso", BlockMesh.box(Vector3(0.09, 0.32, 0.09), Vector3(-0.08, 0.26, -0.15), ["leather", Color8(96, 64, 40)], "quiver",
				Basis(Vector3.BACK, 0.45)))
		"fur_shoulders":
			_add(pb, "torso", BlockMesh.box(Vector3(0.44, 0.09, 0.27), Vector3(0, 0.44, 0), ["fur", Color8(140, 112, 80)], "fur"))


## Na pose de descanso, a caixa fica de pé e de frente para o personagem:
## tronco, quadril e cabeça alinhados ao esqueleto; braços e pernas ao longo
## do osso, mas com a frente da caixa virada para a frente do corpo.
const UPRIGHT := ["pelvis", "torso", "head"]

static func _align(sk: Skeleton3D, bone: String) -> Basis:
	var rest := sk.get_bone_global_rest(sk.find_bone(bone)).basis.orthonormalized()
	var inv := rest.inverse()
	if bone in UPRIGHT:
		return inv
	var y := Vector3.UP
	var fwd := inv * Vector3.BACK          # frente do corpo (+Z) vista do osso
	var z := (fwd - y * fwd.dot(y)).normalized()
	var x := y.cross(z).normalized()
	return Basis(x, y, z)


## Peças do capacete (metros, a partir do pescoço):
## [tamanho, centro, sufixo do estilo, faces omitidas].
static func _helmet_pieces(kind: String) -> Array:
	match kind:
		"great_helm":
			return [[Vector3(0.33, 0.35, 0.33), Vector3(0, 0.185, 0.0), "", []],
				[Vector3(0.345, 0.03, 0.345), Vector3(0, 0.225, 0.0), "_band", []],
				[Vector3(0.03, 0.2, 0.012), Vector3(0, 0.15, 0.17), "_ridge", []]]
		"nasal":
			return [[Vector3(0.32, 0.15, 0.32), Vector3(0, 0.29, 0.0), "", []],
				[Vector3(0.2, 0.06, 0.2), Vector3(0, 0.38, 0.0), "", []],
				[Vector3(0.035, 0.11, 0.02), Vector3(0, 0.18, 0.155), "_nose", []]]
		"coif":
			return [[Vector3(0.33, 0.35, 0.33), Vector3(0, 0.18, -0.005), "", ["front"]],
				[Vector3(0.26, 0.07, 0.3), Vector3(0, 0.0, 0.0), "", []]]
		"hood":
			return [[Vector3(0.335, 0.37, 0.335), Vector3(0, 0.19, -0.01), "", ["front"]],
				[Vector3(0.2, 0.2, 0.07), Vector3(0, 0.25, -0.19), "", []],
				[Vector3(0.34, 0.1, 0.34), Vector3(0, -0.01, 0.0), "", []]]
		"exec_hood":
			return [[Vector3(0.32, 0.36, 0.32), Vector3(0, 0.185, 0.0), "", []],
				[Vector3(0.12, 0.08, 0.12), Vector3(0, 0.39, -0.02), "", []]]
		"gladiator":
			return [[Vector3(0.32, 0.13, 0.32), Vector3(0, 0.3, 0.0), "", []],
				[Vector3(0.04, 0.13, 0.36), Vector3(0, 0.42, -0.02), "_crest", []],
				[Vector3(0.37, 0.025, 0.37), Vector3(0, 0.245, 0.0), "_brim", []],
				[Vector3(0.025, 0.19, 0.28), Vector3(0.155, 0.145, 0.0), "_cheek", []],
				[Vector3(0.025, 0.19, 0.28), Vector3(-0.155, 0.145, 0.0), "_cheek", []]]
	return []


## Mão e antebraço da primeira pessoa, com a roupa do tipo (medidas em metros).
static func fp_hand(kind: String) -> MeshInstance3D:
	var o: Dictionary = OUTFITS.get(kind, OUTFITS["cavaleiro"])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind + "fp")
	return BlockMesh.build([BlockMesh.box(Vector3(0.09, 0.1, 0.11), Vector3(0.004, 0.0, -0.006), o.get("hand", ["skin"]), "hand")],
		PX_M * 4.0, o, rng)


static func fp_forearm(kind: String) -> MeshInstance3D:
	var o: Dictionary = OUTFITS.get(kind, OUTFITS["cavaleiro"])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind + "fpa")
	# do pulso (0) ao cotovelo (-Z, 0,36): mais fino no pulso, mais grosso perto do cotovelo
	var fa: Array = o.get("forearm", ["skin"])
	var plate: bool = fa[0] == "plate"
	var st: Array = ["vambrace", fa[1]] if plate else fa
	var es := [
		BlockMesh.box(Vector3(0.072, 0.07, 0.19), Vector3(0, 0, -0.12), st, "forearm"),
		BlockMesh.box(Vector3(0.084, 0.08, 0.16), Vector3(0, -0.002, -0.285), st, "forearm"),
	]
	if plate:
		# punho da manopla (abre um pouco) e cotoveleira
		es.append(BlockMesh.box(Vector3(0.094, 0.09, 0.06), Vector3(0, 0, -0.02), ["plate", (fa[1] as Color).darkened(0.05)], "cuff"))
		es.append(BlockMesh.box(Vector3(0.1, 0.096, 0.05), Vector3(0, 0.004, -0.36), ["plate", fa[1]], "cop"))
	return BlockMesh.build(es, PX_M * 4.0, o, rng)


## Perna da primeira pessoa (para o chute): joelho na origem, canela para -Y,
## bico do pé para -Z. Medidas em metros.
static func fp_leg(kind: String) -> MeshInstance3D:
	var o: Dictionary = OUTFITS.get(kind, OUTFITS["cavaleiro"])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind + "fpl")
	var shin: Array = o.get("shin", ["skin"])
	var boot: Array = o.get("boot", ["boot", Color8(60, 40, 28)])
	var thigh: Array = o.get("thigh", shin)
	var es := [
		BlockMesh.box(Vector3(0.15, 0.2, 0.16), Vector3(0, 0.1, 0.0), thigh, "thigh"),
		BlockMesh.box(Vector3(0.13, 0.4, 0.14), Vector3(0, -0.2, 0.0), shin, "shin"),
		BlockMesh.box(Vector3(0.15, 0.08, 0.28), Vector3(0, -0.44, -0.06), boot, "boot"),
	]
	if String(shin[0]) == "plate":
		es.append(BlockMesh.box(Vector3(0.155, 0.1, 0.1), Vector3(0, 0.0, -0.035), shin, "knee"))
	return BlockMesh.build(es, PX_M * 4.0, o, rng)


## Braço (ombro ao cotovelo) da primeira pessoa: cotovelo na origem, ombro em -Z.
static func fp_upperarm(kind: String) -> MeshInstance3D:
	var o: Dictionary = OUTFITS.get(kind, OUTFITS["cavaleiro"])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind + "fpu")
	var ua: Array = o.get("upper_arm", ["skin"])
	var es := [BlockMesh.box(Vector3(0.1, 0.095, 0.4), Vector3(0, 0, -0.2), ua, "upper_arm")]
	return BlockMesh.build(es, PX_M * 4.0, o, rng)

