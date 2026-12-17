class_name BlockyWeapons
extends RefCounted
## Armas "de blocos" no estilo BattleBit: caixas com textura de pixels.
## Medidas em metros; a empunhadura fica na origem e a arma aponta para +Y.
## A lâmina é larga em X e fina em Z; cabeças de machado/martelo apontam para +X.

const STEEL := Color8(150, 154, 162)
const STEEL_DARK := Color8(92, 94, 102)
const IRON := Color8(120, 122, 128)
const BRASS := Color8(196, 150, 64)
const LEATHER := Color8(92, 54, 32)
const LEATHER_RED := Color8(120, 34, 30)
const WOOD := Color8(112, 74, 42)
const GEM := Color8(200, 24, 32)
const PX_M := 150.0

static var _cache := {}


static func has(id: String) -> bool:
	return _parts(id).size() > 0


static func build(id: String) -> MeshInstance3D:
	if not _cache.has(id):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id)
		var mi := BlockMesh.build(_parts(id), PX_M, {}, rng)
		(mi.material_override as StandardMaterial3D).roughness = 0.6
		(mi.material_override as StandardMaterial3D).metallic_specular = 0.65
		_cache[id] = [mi.mesh, mi.material_override]
		mi.free()
	var out := MeshInstance3D.new()
	out.mesh = _cache[id][0]
	out.material_override = _cache[id][1]
	return out


static func _b(size: Vector3, center: Vector3, style: Array, bas := Basis.IDENTITY) -> Dictionary:
	return BlockMesh.box(size, center, style, "weapon", bas)


## Lâmina reta com ponta em degraus (de y0 até y0 + length).
static func _blade(es: Array, width: float, thick: float, y0: float, length: float, steps := 3) -> void:
	var body := length - 0.035 * steps
	es.append(_b(Vector3(width, body, thick), Vector3(0, y0 + body * 0.5, 0), ["blade", STEEL]))
	var y := y0 + body
	for i in steps:
		var f := 1.0 - float(i + 1) / float(steps + 1)
		es.append(_b(Vector3(width * f, 0.035, thick * (0.6 + 0.4 * f)), Vector3(0, y + 0.0175, 0), ["blade_tip", STEEL]))
		y += 0.035


static func _parts(id: String) -> Array:
	var es := []
	match id:
		"espada_longa":
			es.append(_b(Vector3(0.056, 0.05, 0.056), Vector3(0, -0.13, 0), ["metal", STEEL_DARK]))
			es.append(_b(Vector3(0.024, 0.024, 0.06), Vector3(0, -0.13, 0), ["gem", GEM]))
			es.append(_b(Vector3(0.034, 0.18, 0.034), Vector3(0, -0.015, 0), ["grip", LEATHER]))
			es.append(_b(Vector3(0.042, 0.02, 0.042), Vector3(0, 0.083, 0), ["metal", BRASS]))
			es.append(_b(Vector3(0.24, 0.032, 0.048), Vector3(0, 0.108, 0), ["metal", STEEL_DARK]))
			for sx in [-1.0, 1.0]:
				es.append(_b(Vector3(0.03, 0.05, 0.05), Vector3(sx * 0.133, 0.118, 0), ["metal", STEEL_DARK]))
			es.append(_b(Vector3(0.06, 0.05, 0.058), Vector3(0, 0.12, 0), ["metal", STEEL_DARK]))
			_blade(es, 0.064, 0.02, 0.135, 0.8)
		"montante":
			es.append(_b(Vector3(0.066, 0.06, 0.066), Vector3(0, -0.35, 0), ["metal", STEEL_DARK]))
			es.append(_b(Vector3(0.028, 0.028, 0.072), Vector3(0, -0.35, 0), ["gem", GEM]))
			es.append(_b(Vector3(0.038, 0.4, 0.038), Vector3(0, -0.12, 0), ["grip", LEATHER_RED]))
			es.append(_b(Vector3(0.044, 0.02, 0.044), Vector3(0, 0.09, 0), ["metal", BRASS]))
			es.append(_b(Vector3(0.42, 0.04, 0.054), Vector3(0, 0.118, 0), ["metal", STEEL_DARK]))
			for sx in [-1.0, 1.0]:
				es.append(_b(Vector3(0.036, 0.07, 0.056), Vector3(sx * 0.228, 0.1, 0), ["metal", STEEL_DARK]))
				es.append(_b(Vector3(0.032, 0.026, 0.022), Vector3(sx * 0.05, 0.3, 0), ["metal", STEEL_DARK]))
			es.append(_b(Vector3(0.07, 0.06, 0.06), Vector3(0, 0.13, 0), ["metal", STEEL_DARK]))
			es.append(_b(Vector3(0.05, 0.15, 0.02), Vector3(0, 0.215, 0), ["grip", LEATHER_RED]))
			_blade(es, 0.08, 0.022, 0.29, 1.05, 4)
		"machado_guerra":
			es.append(_b(Vector3(0.04, 1.42, 0.04), Vector3(0, -0.06, 0), ["wood", WOOD]))
			es.append(_b(Vector3(0.048, 0.3, 0.048), Vector3(0, -0.02, 0), ["grip", LEATHER]))
			es.append(_b(Vector3(0.05, 0.05, 0.05), Vector3(0, -0.76, 0), ["metal", STEEL_DARK]))
			for y in [0.18, 0.38]:
				es.append(_b(Vector3(0.048, 0.03, 0.048), Vector3(0, y, 0), ["metal", IRON]))
			es.append(_b(Vector3(0.075, 0.22, 0.075), Vector3(0, 0.55, 0), ["metal", STEEL_DARK]))
			es.append(_b(Vector3(0.08, 0.13, 0.024), Vector3(0.075, 0.55, 0), ["metal", IRON]))
			es.append(_b(Vector3(0.07, 0.24, 0.02), Vector3(0.145, 0.55, 0), ["blade", STEEL]))
			es.append(_b(Vector3(0.05, 0.34, 0.018), Vector3(0.2, 0.55, 0), ["blade", STEEL]))
			es.append(_b(Vector3(0.026, 0.4, 0.014), Vector3(0.237, 0.55, 0), ["edge", STEEL]))
			es.append(_b(Vector3(0.1, 0.045, 0.045), Vector3(-0.08, 0.56, 0), ["metal", IRON]))
			es.append(_b(Vector3(0.06, 0.028, 0.028), Vector3(-0.155, 0.555, 0), ["edge", STEEL]))
			es.append(_b(Vector3(0.032, 0.1, 0.032), Vector3(0, 0.71, 0), ["metal", IRON]))
			es.append(_b(Vector3(0.018, 0.05, 0.018), Vector3(0, 0.785, 0), ["edge", STEEL]))
		"machadinha":
			es.append(_b(Vector3(0.034, 0.64, 0.034), Vector3(0, 0.18, 0), ["wood", WOOD]))
			es.append(_b(Vector3(0.04, 0.17, 0.04), Vector3(0, -0.04, 0), ["grip", LEATHER]))
			es.append(_b(Vector3(0.042, 0.03, 0.042), Vector3(0, -0.14, 0), ["metal", IRON]))
			es.append(_b(Vector3(0.056, 0.11, 0.056), Vector3(0, 0.44, 0), ["metal", STEEL_DARK]))
			es.append(_b(Vector3(0.06, 0.07, 0.018), Vector3(0.055, 0.44, 0), ["metal", IRON]))
			es.append(_b(Vector3(0.045, 0.13, 0.016), Vector3(0.105, 0.44, 0), ["blade", STEEL]))
			es.append(_b(Vector3(0.022, 0.18, 0.012), Vector3(0.137, 0.44, 0), ["edge", STEEL]))
			es.append(_b(Vector3(0.045, 0.045, 0.045), Vector3(-0.048, 0.44, 0), ["metal", IRON]))
		"maca":
			es.append(_b(Vector3(0.05, 0.04, 0.05), Vector3(0, -0.15, 0), ["metal", STEEL_DARK]))
			es.append(_b(Vector3(0.032, 0.64, 0.032), Vector3(0, 0.19, 0), ["metal", IRON]))
			es.append(_b(Vector3(0.04, 0.22, 0.04), Vector3(0, -0.02, 0), ["grip", LEATHER]))
			es.append(_b(Vector3(0.05, 0.03, 0.05), Vector3(0, 0.49, 0), ["metal", BRASS]))
			es.append(_b(Vector3(0.068, 0.2, 0.068), Vector3(0, 0.6, 0), ["metal", STEEL_DARK]))
			for k in 4:
				var bas := Basis(Vector3.UP, k * PI / 4.0)
				es.append(_b(Vector3(0.15, 0.15, 0.016), Vector3(0, 0.6, 0), ["blade", STEEL], bas))
			es.append(_b(Vector3(0.03, 0.05, 0.03), Vector3(0, 0.72, 0), ["metal", IRON]))
			es.append(_b(Vector3(0.016, 0.04, 0.016), Vector3(0, 0.765, 0), ["edge", STEEL]))
		"martelo":
			es.append(_b(Vector3(0.04, 1.38, 0.04), Vector3(0, -0.05, 0), ["wood", WOOD]))
			es.append(_b(Vector3(0.048, 0.3, 0.048), Vector3(0, -0.02, 0), ["grip", LEATHER]))
			es.append(_b(Vector3(0.05, 0.05, 0.05), Vector3(0, -0.76, 0), ["metal", STEEL_DARK]))
			es.append(_b(Vector3(0.048, 0.26, 0.048), Vector3(0, 0.45, 0), ["metal", IRON]))
			es.append(_b(Vector3(0.2, 0.1, 0.1), Vector3(0.03, 0.6, 0), ["metal", STEEL_DARK]))
			es.append(_b(Vector3(0.04, 0.13, 0.13), Vector3(0.145, 0.6, 0), ["metal", STEEL]))
			es.append(_b(Vector3(0.012, 0.05, 0.05), Vector3(0.171, 0.6, 0), ["edge", STEEL]))
			es.append(_b(Vector3(0.09, 0.05, 0.036), Vector3(-0.115, 0.6, 0), ["metal", IRON]))
			es.append(_b(Vector3(0.07, 0.036, 0.026), Vector3(-0.19, 0.588, 0), ["edge", STEEL]))
			es.append(_b(Vector3(0.04, 0.02, 0.014), Vector3(-0.245, 0.575, 0), ["edge", STEEL]))
			es.append(_b(Vector3(0.03, 0.1, 0.03), Vector3(0, 0.7, 0), ["metal", IRON]))
			es.append(_b(Vector3(0.016, 0.04, 0.016), Vector3(0, 0.77, 0), ["edge", STEEL]))
	return es
