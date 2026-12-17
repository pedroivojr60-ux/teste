class_name BlockyBody
extends RefCounted
## Corpo "de blocos" no estilo BattleBit: cada parte do corpo é uma caixa
## presa a um osso do esqueleto G6 (as animações continuam as mesmas), com
## textura de pixels pintada por código (rosto, armadura, pano, couro...).

const PX := 44.0   # pixels de textura por unidade do esqueleto

## Caixas do corpo: osso, tamanho (x, comprimento ao longo do osso, z),
## onde começa ao longo do osso e qual "peça" (slot) da roupa ela veste.
const BOXES := [
	["pelvis", Vector3(0.54, 0.42, 0.33), -0.14, "hips"],
	["torso", Vector3(0.62, 0.78, 0.36), 0.0, "chest"],
	["head", Vector3(0.17, 0.1, 0.17), -0.03, "neck"],
	["head", Vector3(0.4, 0.44, 0.4), 0.05, "head"],
	["arm_upper_L", Vector3(0.19, 0.44, 0.19), -0.04, "upper_arm"],
	["arm_upper_R", Vector3(0.19, 0.44, 0.19), -0.04, "upper_arm"],
	["arm_lower_L", Vector3(0.17, 0.35, 0.17), -0.01, "forearm"],
	["arm_lower_R", Vector3(0.17, 0.35, 0.17), -0.01, "forearm"],
	["palm_L", Vector3(0.15, 0.19, 0.11), -0.01, "hand"],
	["palm_R", Vector3(0.15, 0.19, 0.11), -0.01, "hand"],
	["leg_upper_L", Vector3(0.25, 0.76, 0.26), -0.05, "thigh"],
	["leg_upper_R", Vector3(0.25, 0.76, 0.26), -0.05, "thigh"],
	["leg_lower_L", Vector3(0.21, 0.66, 0.22), -0.02, "shin"],
	["leg_lower_R", Vector3(0.21, 0.66, 0.22), -0.02, "shin"],
	["foot_L", Vector3(0.21, 0.36, 0.17), -0.06, "boot"],
	["foot_R", Vector3(0.21, 0.36, 0.17), -0.06, "boot"],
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
		"thigh": ["mail", Color8(150, 154, 160)], "shin": ["plate", STEEL], "boot": ["sabaton", STEEL], "helmet": ["great_helm", STEEL]},
	"cavaleiro_negro": {"skin": 1, "hair": Color8(30, 26, 24), "eyes": Color8(120, 60, 40),
		"chest": ["tabard", Color8(36, 34, 40), Color8(200, 160, 60)], "hips": ["tabard_skirt", Color8(36, 34, 40), Color8(200, 160, 60)],
		"upper_arm": ["plate", STEEL_DARK], "forearm": ["plate", STEEL_DARK], "hand": ["gauntlet", STEEL_DARK],
		"thigh": ["plate", STEEL_DARK], "shin": ["plate", STEEL_DARK], "boot": ["sabaton", STEEL_DARK], "helmet": ["great_helm", STEEL_DARK]},
	"cavaleiro_sangue": {"skin": 0, "hair": Color8(120, 50, 30), "eyes": Color8(60, 120, 70),
		"chest": ["tabard", Color8(150, 28, 26), Color8(236, 210, 140)], "hips": ["tabard_skirt", Color8(150, 28, 26), Color8(236, 210, 140)],
		"upper_arm": ["mail", Color8(150, 154, 160)], "forearm": ["leather", Color8(90, 60, 40)], "hand": ["glove", Color8(70, 46, 32)],
		"thigh": ["mail", Color8(150, 154, 160)], "shin": ["plate", STEEL], "boot": ["boot", Color8(60, 40, 28)], "helmet": ["nasal", STEEL]},
	"mercenario": {"skin": 2, "hair": Color8(40, 30, 24), "eyes": Color8(70, 50, 30), "beard": true,
		"chest": ["jerkin", Color8(120, 82, 50)], "hips": ["pants", Color8(70, 66, 58)],
		"upper_arm": ["mail", Color8(140, 144, 150)], "forearm": ["leather", Color8(110, 76, 48)], "hand": ["glove", Color8(70, 46, 32)],
		"thigh": ["pants", Color8(70, 66, 58)], "shin": ["leather", Color8(90, 62, 40)], "boot": ["boot", Color8(56, 38, 26)], "helmet": ["coif", Color8(140, 144, 150)]},
	"carrasco": {"skin": 0, "hair": Color8(20, 18, 18), "eyes": Color8(40, 40, 40),
		"chest": ["bare", Color8(60, 40, 28)], "hips": ["pants", Color8(34, 30, 30)],
		"upper_arm": ["skin"], "forearm": ["leather", Color8(50, 36, 28)], "hand": ["glove", Color8(40, 30, 24)],
		"thigh": ["pants", Color8(34, 30, 30)], "shin": ["pants", Color8(34, 30, 30)], "boot": ["boot", Color8(30, 24, 20)], "helmet": ["exec_hood", Color8(70, 40, 38)]},
	"gladiador": {"skin": 2, "hair": Color8(30, 24, 20), "eyes": Color8(60, 40, 30),
		"chest": ["bare", Color8(120, 80, 44)], "hips": ["skirt", Color8(150, 40, 34), Color8(120, 80, 44)],
		"upper_arm": ["skin"], "forearm": ["leather", Color8(130, 90, 52)], "hand": ["skin"],
		"thigh": ["skin"], "shin": ["greave", BRONZE], "boot": ["sandal", Color8(110, 74, 44)], "helmet": ["gladiator", BRONZE]},
	"bandido": {"skin": 0, "hair": Color8(70, 50, 30), "eyes": Color8(60, 100, 60), "mask": Color8(50, 60, 44),
		"chest": ["jerkin", Color8(74, 86, 56)], "hips": ["pants", Color8(82, 66, 48)],
		"upper_arm": ["cloth", Color8(74, 86, 56)], "forearm": ["leather", Color8(100, 70, 44)], "hand": ["glove", Color8(64, 44, 30)],
		"thigh": ["pants", Color8(82, 66, 48)], "shin": ["wraps", Color8(150, 136, 110)], "boot": ["boot", Color8(56, 40, 28)], "helmet": ["hood", Color8(66, 78, 50)]},
	"barbaro": {"skin": 3, "hair": Color8(200, 150, 80), "eyes": Color8(80, 140, 200), "beard": true, "long_hair": true,
		"chest": ["bare", Color8(110, 74, 44)], "hips": ["fur", Color8(120, 96, 70)],
		"upper_arm": ["skin"], "forearm": ["wraps", Color8(170, 150, 120)], "hand": ["skin"],
		"thigh": ["pants", Color8(90, 70, 52)], "shin": ["fur", Color8(120, 96, 70)], "boot": ["boot", Color8(70, 50, 34)]},
}


static func has(kind: String) -> bool:
	return OUTFITS.has(kind)


## Monta o corpo no esqueleto e devolve as malhas criadas.
static func build(skeleton: Skeleton3D, kind: String) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var o: Dictionary = OUTFITS[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var attach := {}
	for b in BOXES:
		var bone: String = b[0]
		var slot: String = b[3]
		if not attach.has(bone):
			var ba := BoneAttachment3D.new()
			ba.bone_name = bone
			skeleton.add_child(ba)
			attach[bone] = ba
		var size: Vector3 = b[1]
		var style: Array = o.get(slot, ["skin"]) if slot != "neck" else ["skin"]
		if slot == "head":
			style = ["face"]
		var mi := _box_mesh(size, Vector3(0, b[2] + size.y * 0.5, 0), o, slot, style, rng, [])
		mi.transform = _align(skeleton, bone)
		attach[bone].add_child(mi)
		out.append(mi)
		# o pé ganha uma sola no chão (fica deitado ao longo do osso do pé)
	# capacete / capuz por cima da cabeça
	if o.has("helmet"):
		var h: Array = o["helmet"]
		var head_attach: Node3D = attach["head"]
		for piece in _helmet_pieces(h[0]):
			var mi := _box_mesh(piece[0], piece[1], o, "helmet", [h[0] + piece[2], h[1]], rng, piece[3])
			mi.transform = _align(skeleton, "head")
			head_attach.add_child(mi)
			out.append(mi)
	elif o.get("long_hair", false):
		var mi := _box_mesh(Vector3(0.42, 0.3, 0.12), Vector3(0, 0.27, -0.17), o, "hair", ["hair"], rng, [])
		mi.transform = _align(skeleton, "head")
		attach["head"].add_child(mi)
		out.append(mi)
	return out


## Na pose de descanso, a caixa fica de pé e de frente para o personagem:
## tronco, quadril e cabeça alinhados ao esqueleto; braços e pernas ao longo
## do osso, mas com a frente da caixa virada para a frente do corpo.
const UPRIGHT := ["pelvis", "torso", "head"]

static func _align(sk: Skeleton3D, bone: String) -> Transform3D:
	var rest := sk.get_bone_global_rest(sk.find_bone(bone)).basis.orthonormalized()
	var inv := rest.inverse()
	if bone in UPRIGHT:
		return Transform3D(inv, Vector3.ZERO)
	var y := Vector3.UP
	var fwd := inv * Vector3.BACK          # frente do corpo (+Z) vista do osso
	var z := (fwd - y * fwd.dot(y)).normalized()
	var x := y.cross(z).normalized()
	return Transform3D(Basis(x, y, z), Vector3.ZERO)


## Peças do capacete: [tamanho, centro, sufixo do estilo, faces omitidas].
static func _helmet_pieces(kind: String) -> Array:
	match kind:
		"great_helm":
			return [[Vector3(0.45, 0.5, 0.45), Vector3(0, 0.29, 0.0), "", []],
				[Vector3(0.47, 0.05, 0.47), Vector3(0, 0.33, 0.0), "_band", []]]
		"nasal":
			return [[Vector3(0.44, 0.24, 0.44), Vector3(0, 0.41, 0.0), "", []],
				[Vector3(0.05, 0.16, 0.03), Vector3(0, 0.25, 0.215), "_nose", []]]
		"coif":
			return [[Vector3(0.46, 0.5, 0.46), Vector3(0, 0.27, -0.005), "", ["front"]],
				[Vector3(0.36, 0.12, 0.42), Vector3(0, 0.03, 0.0), "", []]]
		"hood":
			return [[Vector3(0.46, 0.52, 0.46), Vector3(0, 0.29, -0.01), "", ["front"]],
				[Vector3(0.3, 0.3, 0.12), Vector3(0, 0.36, -0.28), "", []]]
		"exec_hood":
			return [[Vector3(0.44, 0.52, 0.44), Vector3(0, 0.29, 0.0), "", []]]
		"gladiator":
			return [[Vector3(0.44, 0.22, 0.44), Vector3(0, 0.42, 0.0), "", []],
				[Vector3(0.06, 0.2, 0.5), Vector3(0, 0.58, -0.02), "_crest", []],
				[Vector3(0.5, 0.04, 0.5), Vector3(0, 0.31, 0.0), "_brim", []]]
	return []


# ---------------------------------------------------------------- malha

const FACES := ["front", "back", "right", "left", "top", "bottom"]


## Mão e antebraço da primeira pessoa, com a roupa do tipo (medidas em metros).
static func fp_hand(kind: String) -> MeshInstance3D:
	var o: Dictionary = OUTFITS.get(kind, OUTFITS["cavaleiro"])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind + "fp")
	return _box_mesh(Vector3(0.09, 0.1, 0.11), Vector3(0.004, 0.0, -0.006), o, "hand", o.get("hand", ["skin"]), rng, [], 5.0)


static func fp_forearm(kind: String) -> MeshInstance3D:
	var o: Dictionary = OUTFITS.get(kind, OUTFITS["cavaleiro"])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind + "fpa")
	# ao longo de -Z (o antebraço olha para o cotovelo)
	return _box_mesh(Vector3(0.088, 0.088, 0.36), Vector3(0, 0, -0.17), o, "forearm", o.get("forearm", ["skin"]), rng, [], 5.0)


static func _box_mesh(size: Vector3, center: Vector3, o: Dictionary, slot: String, style: Array,
		rng: RandomNumberGenerator, skip: Array, px_mult := 1.0) -> MeshInstance3D:
	# tamanho de cada face na textura
	var dims := {
		"front": Vector2(size.x, size.y), "back": Vector2(size.x, size.y),
		"right": Vector2(size.z, size.y), "left": Vector2(size.z, size.y),
		"top": Vector2(size.x, size.z), "bottom": Vector2(size.x, size.z),
	}
	var rects := {}
	var x := 0
	var h := 0
	for f in FACES:
		var px := Vector2i(maxi(2, roundi(dims[f].x * PX * px_mult)), maxi(2, roundi(dims[f].y * PX * px_mult)))
		rects[f] = Rect2i(x, 0, px.x, px.y)
		x += px.x
		h = maxi(h, px.y)
	var img := Image.create(x, h, false, Image.FORMAT_RGBA8)
	for f in FACES:
		Painter.paint(img, rects[f], f, slot, style, o, rng)
	var tex := ImageTexture.create_from_image(img)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	# centro da face, direita, cima, meia-largura, meia-altura (vista de fora)
	var spec := {
		"front": [Vector3(0, 0, hz), Vector3.RIGHT, Vector3.UP, hx, hy],
		"back": [Vector3(0, 0, -hz), Vector3.LEFT, Vector3.UP, hx, hy],
		"right": [Vector3(hx, 0, 0), Vector3.FORWARD, Vector3.UP, hz, hy],
		"left": [Vector3(-hx, 0, 0), Vector3.BACK, Vector3.UP, hz, hy],
		"top": [Vector3(0, hy, 0), Vector3.RIGHT, Vector3.FORWARD, hx, hz],
		"bottom": [Vector3(0, -hy, 0), Vector3.RIGHT, Vector3.BACK, hx, hz],
	}
	var iw := float(img.get_width())
	var ih := float(img.get_height())
	for f in FACES:
		if f in skip:
			continue
		var s: Array = spec[f]
		var c: Vector3 = center + s[0]
		var r: Vector3 = s[1]
		var u: Vector3 = s[2]
		var a: float = s[3]
		var b: float = s[4]
		var n := r.cross(u)
		var rc: Rect2i = rects[f]
		var u0 := rc.position.x / iw
		var u1 := rc.end.x / iw
		var v0 := 0.0
		var v1 := rc.size.y / ih
		var tl := c - r * a + u * b
		var tr := c + r * a + u * b
		var br := c + r * a - u * b
		var bl := c - r * a - u * b
		for tri in [[tl, Vector2(u0, v0)], [tr, Vector2(u1, v0)], [br, Vector2(u1, v1)],
				[tl, Vector2(u0, v0)], [br, Vector2(u1, v1)], [bl, Vector2(u0, v1)]]:
			st.set_normal(n)
			st.set_uv(tri[1])
			st.add_vertex(tri[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.85
	if skip.size() > 0:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED   # capuz aberto: vê-se o lado de dentro
	mi.material_override = mat
	return mi
