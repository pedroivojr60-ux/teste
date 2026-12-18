class_name Weapons
extends RefCounted
## Tabela de armas e construção dos modelos low-poly.
##
## Cada arma tem tempos (em segundos) para as três fases do golpe:
##   windup   -> preparação (dá para fintar e o inimigo pode ler o golpe)
##   release  -> o golpe está "vivo" e causa dano
##   recovery -> recuperação depois do golpe
## dmg = [corte, por cima, estocada]
## kind: "cut" (lâmina: atravessa o alvo e segue) ou "blunt" (impacto: para no alvo)
## weight: "L" leve, "" média, "H" pesada, "X" muito pesada (animações próprias)

const STEEL := Color(0.74, 0.76, 0.8)
const DARK_STEEL := Color(0.42, 0.44, 0.48)
const WOOD := Color(0.45, 0.3, 0.17)
const LEATHER := Color(0.27, 0.16, 0.1)
const GOLD := Color(0.85, 0.66, 0.24)

const LIST := [
	{
		"id": "espada_longa", "kind": "cut", "weight": "", "scene": "res://assets/armas/espada_longa.glb", "name": "Espada Longa", "two_handed": false,
		"desc": "Equilibrada e rápida. Boa em tudo.",
		"windup": 0.40, "release": 0.22, "recovery": 0.36,
		"dmg": [40.0, 50.0, 40.0], "reach": 1.90, "stamina": 12.0, "block_drain": 1.0,
	},
	{
		"id": "montante", "kind": "cut", "weight": "", "scene": "res://assets/armas/montante.glb", "name": "Montante", "two_handed": true,
		"desc": "Espada enorme de duas mãos. Alcance longo.",
		"windup": 0.50, "release": 0.26, "recovery": 0.46,
		"dmg": [52.0, 62.0, 48.0], "reach": 2.45, "stamina": 16.0, "block_drain": 1.2,
	},
	{
		"id": "machado_guerra", "kind": "cut", "weight": "H", "scene": "res://assets/armas/machado_guerra.glb", "name": "Machado de Guerra", "two_handed": true,
		"desc": "Lento e brutal. Cortes devastadores.",
		"windup": 0.56, "release": 0.26, "recovery": 0.5,
		"dmg": [62.0, 78.0, 28.0], "reach": 1.95, "stamina": 18.0, "block_drain": 1.4,
	},
	{
		"id": "machadinha", "kind": "cut", "weight": "L", "scene": "res://assets/armas/machadinha.glb", "name": "Machadinha", "two_handed": false,
		"desc": "Curta e muito rápida. Pressão constante.",
		"windup": 0.28, "release": 0.18, "recovery": 0.28,
		"dmg": [30.0, 38.0, 22.0], "reach": 1.40, "stamina": 9.0, "block_drain": 0.9,
	},
	{
		"id": "maca", "kind": "blunt", "weight": "H", "scene": "res://assets/armas/maca.glb", "name": "Maça", "two_handed": false,
		"desc": "Esmaga defesas: drena muito vigor de quem bloqueia.",
		"windup": 0.44, "release": 0.22, "recovery": 0.4,
		"dmg": [45.0, 58.0, 26.0], "reach": 1.80, "stamina": 14.0, "block_drain": 2.0,
	},
	{
		"id": "martelo", "kind": "blunt", "weight": "X", "scene": "res://assets/armas/martelo.glb", "name": "Martelo de Guerra", "two_handed": true,
		"desc": "Golpe por cima que quase derruba qualquer um.",
		"windup": 0.6, "release": 0.26, "recovery": 0.52,
		"dmg": [48.0, 90.0, 30.0], "reach": 1.95, "stamina": 19.0, "block_drain": 1.7,
	},
]


static func count() -> int:
	return LIST.size()


static func get_weapon(index: int) -> Dictionary:
	return LIST[clampi(index, 0, LIST.size() - 1)]


## Monta o modelo da arma. A empunhadura fica na origem e a arma
## aponta para +Y (lâmina/cabeça para cima).
static func find(id: String) -> Dictionary:
	for w in LIST:
		if w["id"] == id:
			return w
	return LIST[0]


## Comprimento até a ponta (eixo +Y), medido no próprio modelo.
static func tip_length(node: Node3D) -> float:
	return maxf(_max_y(node, Transform3D.IDENTITY), 0.3)


static func _max_y(n: Node, xf: Transform3D) -> float:
	var best := 0.0
	var t := xf
	if n is Node3D and n != null:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var b := t * (n as MeshInstance3D).mesh.get_aabb()
		best = b.end.y
	for c in n.get_children():
		best = maxf(best, _max_y(c, t))
	return best


## Monta a arma a partir do modelo 3D (feito no Blender, em metros, com o
## cabo na origem e a lâmina para +Y).
static func build_mesh(id: String, _first_person := false) -> Node3D:
	var w := find(id)
	if BlockyWeapons.has(id):
		var holder := Node3D.new()
		holder.name = "Weapon"
		holder.add_child(BlockyWeapons.build(id))
		return holder
	if w.has("scene"):
		var inst := (load(String(w["scene"])) as PackedScene).instantiate() as Node3D
		var holder := Node3D.new()
		holder.name = "Weapon"
		holder.add_child(inst)
		return holder
	var outer := Node3D.new()
	outer.name = "Weapon"
	var root := _build_procedural(id)
	root.scale = Vector3.ONE * 1.6
	outer.add_child(root)
	return outer


static func _build_procedural(id: String) -> Node3D:
	var root := Node3D.new()
	var g = Engine.get_main_loop().root.get_node("Game")
	var blade_mat: Material = g.iron(0.5)
	var dark: Material = g.iron(0.26)
	var mid: Material = g.iron(0.36)
	var grip: Material = g.leather_wrap()
	var haft: Material = g.mat(Color(0.24, 0.15, 0.09), 0.0, 0.9, 0.0, 4, Color(0.12, 0.07, 0.04), 30.0)
	var gem: Material = g.glow(Color(0.75, 0.05, 0.08), 1.5)
	match id:
		"espada_longa":
			root.add_child(g.cylinder(0.026, 0.27, grip, Vector3(0, -0.04, 0), 6))
			root.add_child(g.sphere(0.042, mid, Vector3(0, -0.2, 0)))
			root.add_child(_spike(g, 0.018, 0.06, dark, Vector3(0, -0.26, 0), PI))
			root.add_child(g.box(Vector3(0.3, 0.035, 0.045), mid, Vector3(0, 0.11, 0)))
			root.add_child(_spike(g, 0.02, 0.07, mid, Vector3(-0.16, 0.09, 0), PI * 0.75, true))
			root.add_child(_spike(g, 0.02, 0.07, mid, Vector3(0.16, 0.09, 0), -PI * 0.75, true))
			root.add_child(g.box(Vector3(0.06, 0.06, 0.05), dark, Vector3(0, 0.12, 0)))
			root.add_child(g.box(Vector3(0.026, 0.026, 0.056), gem, Vector3(0, 0.12, 0)))
			root.add_child(g.extrude(_blade(0.062, 1.0, 0.13, 0.13), 0.016, blade_mat))
			root.add_child(g.box(Vector3(0.012, 0.72, 0.018), dark, Vector3(0, 0.55, 0)))
		"montante":
			root.add_child(g.cylinder(0.028, 0.48, grip, Vector3(0, -0.12, 0), 6))
			root.add_child(g.sphere(0.05, mid, Vector3(0, -0.39, 0)))
			root.add_child(_spike(g, 0.02, 0.08, dark, Vector3(0, -0.46, 0), PI))
			root.add_child(g.box(Vector3(0.5, 0.045, 0.05), mid, Vector3(0, 0.14, 0)))
			for sx in [-1.0, 1.0]:
				root.add_child(_spike(g, 0.025, 0.1, mid, Vector3(sx * 0.27, 0.11, 0), -sx * PI * 0.7, true))
				root.add_child(_spike(g, 0.018, 0.08, dark, Vector3(sx * 0.07, 0.3, 0), -sx * PI * 0.5, true))
			root.add_child(g.box(Vector3(0.08, 0.08, 0.06), dark, Vector3(0, 0.16, 0)))
			root.add_child(g.box(Vector3(0.03, 0.03, 0.066), gem, Vector3(0, 0.16, 0)))
			root.add_child(g.extrude(_blade(0.08, 1.42, 0.18, 0.18), 0.018, blade_mat))
			root.add_child(g.box(Vector3(0.016, 1.0, 0.02), dark, Vector3(0, 0.75, 0)))
		"machado_guerra":
			root.add_child(g.cylinder(0.03, 1.4, haft, Vector3(0, 0.35, 0), 6))
			root.add_child(g.cylinder(0.034, 0.36, grip, Vector3(0, -0.12, 0), 6))
			for y in [-0.31, 0.08, 0.6, 0.82]:
				root.add_child(g.cylinder(0.037, 0.035, dark, Vector3(0, y, 0), 6))
			root.add_child(g.box(Vector3(0.09, 0.2, 0.08), dark, Vector3(0, 0.95, 0)))
			root.add_child(g.extrude(PackedVector2Array([Vector2(0.03, -0.08), Vector2(0.12, -0.12),
				Vector2(0.2, -0.22), Vector2(0.27, -0.25), Vector2(0.31, -0.12), Vector2(0.33, 0.0),
				Vector2(0.31, 0.12), Vector2(0.27, 0.25), Vector2(0.2, 0.22), Vector2(0.12, 0.12),
				Vector2(0.03, 0.08)]), 0.026, blade_mat, Vector3(0, 0.95, 0)))
			root.add_child(_spike(g, 0.035, 0.16, mid, Vector3(-0.1, 0.95, 0), PI * 0.5, true))
			root.add_child(_spike(g, 0.03, 0.14, mid, Vector3(0, 1.1, 0), 0.0))
		"machadinha":
			root.add_child(g.cylinder(0.025, 0.62, haft, Vector3(0, 0.12, 0), 6))
			root.add_child(g.cylinder(0.029, 0.2, grip, Vector3(0, -0.08, 0), 6))
			root.add_child(g.cylinder(0.031, 0.03, dark, Vector3(0, 0.03, 0), 6))
			root.add_child(g.box(Vector3(0.06, 0.12, 0.06), dark, Vector3(0, 0.4, 0)))
			root.add_child(g.extrude(PackedVector2Array([Vector2(0.025, -0.05), Vector2(0.09, -0.07),
				Vector2(0.15, -0.17), Vector2(0.2, -0.14), Vector2(0.21, 0.0), Vector2(0.19, 0.1),
				Vector2(0.1, 0.08), Vector2(0.025, 0.05)]), 0.022, blade_mat, Vector3(0, 0.4, 0)))
			root.add_child(_spike(g, 0.02, 0.07, mid, Vector3(-0.06, 0.4, 0), PI * 0.5, true))
		"maca":
			root.add_child(g.cylinder(0.026, 0.8, haft, Vector3(0, 0.15, 0), 6))
			root.add_child(g.cylinder(0.032, 0.3, grip, Vector3(0, -0.08, 0), 6))
			root.add_child(g.sphere(0.04, mid, Vector3(0, -0.26, 0)))
			root.add_child(g.cylinder(0.036, 0.05, dark, Vector3(0, 0.48, 0), 6))
			root.add_child(g.sphere(0.075, dark, Vector3(0, 0.62, 0)))
			for i in 6:
				var fl: MeshInstance3D = g.extrude(PackedVector2Array([Vector2(0.0, -0.1),
					Vector2(0.13, -0.05), Vector2(0.14, 0.06), Vector2(0.0, 0.13)]), 0.018, blade_mat, Vector3(0, 0.62, 0))
				fl.rotation.y = i * PI / 3.0
				root.add_child(fl)
			root.add_child(_spike(g, 0.03, 0.16, mid, Vector3(0, 0.8, 0), 0.0))
		"martelo":
			root.add_child(g.cylinder(0.03, 1.35, haft, Vector3(0, 0.3, 0), 6))
			root.add_child(g.cylinder(0.034, 0.34, grip, Vector3(0, -0.1, 0), 6))
			for sx in [-1.0, 1.0]:
				root.add_child(g.box(Vector3(0.012, 0.3, 0.05), dark, Vector3(sx * 0.03, 0.78, 0)))
			root.add_child(g.box(Vector3(0.24, 0.13, 0.13), dark, Vector3(0.05, 0.96, 0)))
			root.add_child(g.box(Vector3(0.03, 0.15, 0.15), mid, Vector3(0.18, 0.96, 0)))
			for k in 4:
				var off := Vector3(0.2, 0.96 + (0.035 if k < 2 else -0.035), 0.035 if k % 2 == 0 else -0.035)
				root.add_child(_spike(g, 0.022, 0.05, mid, off, -PI * 0.5, true))
			root.add_child(g.extrude(PackedVector2Array([Vector2(0.0, -0.04), Vector2(-0.18, -0.03),
				Vector2(-0.3, -0.1), Vector2(-0.22, 0.02), Vector2(0.0, 0.05)]), 0.03, blade_mat, Vector3(-0.06, 0.96, 0)))
			root.add_child(_spike(g, 0.03, 0.16, mid, Vector3(0.05, 1.1, 0), 0.0))
	return root


## Contorno de lâmina com ponta.
static func _blade(width: float, length: float, start: float, tip: float) -> PackedVector2Array:
	var w := width * 0.5
	return PackedVector2Array([
		Vector2(-w, start), Vector2(w, start), Vector2(w * 0.85, start + length - tip),
		Vector2(0, start + length), Vector2(-w * 0.85, start + length - tip)])


## Espeto (cone de 4 lados). rot gira em Z; side=true deita o espeto.
static func _spike(g, radius: float, height: float, m: Material, pos: Vector3, rot: float, _side := false) -> MeshInstance3D:
	var c: MeshInstance3D = g.cone(radius, height, m)
	var pivot := Transform3D(Basis(Vector3.BACK, rot), pos)
	c.transform = pivot * Transform3D(Basis.IDENTITY, Vector3(0, height * 0.5, 0))
	return c
