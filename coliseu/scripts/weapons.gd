class_name Weapons
extends RefCounted
## Tabela de armas e construção dos modelos low-poly.
##
## Cada arma tem tempos (em segundos) para as três fases do golpe:
##   windup   -> preparação (dá para fintar e o inimigo pode ler o golpe)
##   release  -> o golpe está "vivo" e causa dano
##   recovery -> recuperação depois do golpe
## dmg = [corte, por cima, estocada]

const STEEL := Color(0.74, 0.76, 0.8)
const DARK_STEEL := Color(0.42, 0.44, 0.48)
const WOOD := Color(0.45, 0.3, 0.17)
const LEATHER := Color(0.27, 0.16, 0.1)
const GOLD := Color(0.85, 0.66, 0.24)

const LIST := [
	{
		"id": "espada_longa", "name": "Espada Longa",
		"desc": "Equilibrada e rápida. Boa em tudo.",
		"windup": 0.40, "release": 0.22, "recovery": 0.36,
		"dmg": [40.0, 50.0, 40.0], "reach": 2.0, "stamina": 12.0, "block_drain": 1.0,
	},
	{
		"id": "montante", "name": "Montante",
		"desc": "Espada enorme de duas mãos. Alcance longo.",
		"windup": 0.50, "release": 0.26, "recovery": 0.46,
		"dmg": [52.0, 62.0, 48.0], "reach": 2.55, "stamina": 16.0, "block_drain": 1.2,
	},
	{
		"id": "machado_guerra", "name": "Machado de Guerra",
		"desc": "Lento e brutal. Cortes devastadores.",
		"windup": 0.56, "release": 0.26, "recovery": 0.5,
		"dmg": [62.0, 78.0, 28.0], "reach": 2.15, "stamina": 18.0, "block_drain": 1.4,
	},
	{
		"id": "machadinha", "name": "Machadinha",
		"desc": "Curta e muito rápida. Pressão constante.",
		"windup": 0.28, "release": 0.18, "recovery": 0.28,
		"dmg": [30.0, 38.0, 22.0], "reach": 1.5, "stamina": 9.0, "block_drain": 0.9,
	},
	{
		"id": "maca", "name": "Maça",
		"desc": "Esmaga defesas: drena muito vigor de quem bloqueia.",
		"windup": 0.44, "release": 0.22, "recovery": 0.4,
		"dmg": [45.0, 58.0, 26.0], "reach": 1.7, "stamina": 14.0, "block_drain": 2.0,
	},
	{
		"id": "martelo", "name": "Martelo de Guerra",
		"desc": "Golpe por cima que quase derruba qualquer um.",
		"windup": 0.6, "release": 0.26, "recovery": 0.52,
		"dmg": [48.0, 90.0, 30.0], "reach": 2.2, "stamina": 19.0, "block_drain": 1.7,
	},
]


static func count() -> int:
	return LIST.size()


static func get_weapon(index: int) -> Dictionary:
	return LIST[clampi(index, 0, LIST.size() - 1)]


## Monta o modelo da arma. A empunhadura fica na origem e a arma
## aponta para +Y (lâmina/cabeça para cima).
static func build_mesh(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Weapon"
	var g = Engine.get_main_loop().root.get_node("Game")
	match id:
		"espada_longa":
			root.add_child(g.cylinder(0.025, 0.28, LEATHER, Vector3(0, -0.04, 0)))
			root.add_child(g.sphere(0.04, GOLD, Vector3(0, -0.2, 0), 0.6, 0.4))
			root.add_child(g.box(Vector3(0.3, 0.04, 0.05), GOLD, Vector3(0, 0.11, 0), 0.6, 0.4))
			root.add_child(g.box(Vector3(0.055, 0.95, 0.014), STEEL, Vector3(0, 0.6, 0), 0.7, 0.35))
			root.add_child(g.box(Vector3(0.03, 0.08, 0.014), STEEL, Vector3(0, 1.1, 0), 0.7, 0.35))
		"montante":
			root.add_child(g.cylinder(0.028, 0.5, LEATHER, Vector3(0, -0.12, 0)))
			root.add_child(g.sphere(0.05, DARK_STEEL, Vector3(0, -0.39, 0), 0.6, 0.4))
			root.add_child(g.box(Vector3(0.48, 0.05, 0.06), DARK_STEEL, Vector3(0, 0.15, 0), 0.6, 0.4))
			root.add_child(g.box(Vector3(0.07, 1.3, 0.016), STEEL, Vector3(0, 0.82, 0), 0.7, 0.35))
			root.add_child(g.box(Vector3(0.035, 0.1, 0.016), STEEL, Vector3(0, 1.5, 0), 0.7, 0.35))
		"machado_guerra":
			root.add_child(g.cylinder(0.03, 1.4, WOOD, Vector3(0, 0.35, 0)))
			root.add_child(g.box(Vector3(0.1, 0.14, 0.07), DARK_STEEL, Vector3(0, 0.95, 0), 0.6, 0.4))
			root.add_child(g.box(Vector3(0.3, 0.34, 0.025), STEEL, Vector3(0.18, 0.95, 0), 0.7, 0.35))
			root.add_child(g.box(Vector3(0.14, 0.06, 0.03), DARK_STEEL, Vector3(-0.1, 0.95, 0), 0.6, 0.4))
		"machadinha":
			root.add_child(g.cylinder(0.025, 0.62, WOOD, Vector3(0, 0.12, 0)))
			root.add_child(g.box(Vector3(0.07, 0.09, 0.05), DARK_STEEL, Vector3(0, 0.4, 0), 0.6, 0.4))
			root.add_child(g.box(Vector3(0.17, 0.2, 0.02), STEEL, Vector3(0.11, 0.4, 0), 0.7, 0.35))
		"maca":
			root.add_child(g.cylinder(0.026, 0.8, WOOD, Vector3(0, 0.15, 0)))
			root.add_child(g.cylinder(0.035, 0.12, LEATHER, Vector3(0, -0.12, 0)))
			root.add_child(g.sphere(0.1, DARK_STEEL, Vector3(0, 0.6, 0), 0.6, 0.4))
			for i in 4:
				var fl: MeshInstance3D = g.box(Vector3(0.24, 0.18, 0.025), STEEL, Vector3(0, 0.6, 0), 0.7, 0.35)
				fl.rotation.y = i * PI / 4.0
				root.add_child(fl)
		"martelo":
			root.add_child(g.cylinder(0.03, 1.35, WOOD, Vector3(0, 0.3, 0)))
			root.add_child(g.box(Vector3(0.3, 0.14, 0.14), DARK_STEEL, Vector3(0.04, 0.95, 0), 0.6, 0.4))
			root.add_child(g.box(Vector3(0.14, 0.05, 0.05), STEEL, Vector3(-0.17, 0.95, 0), 0.7, 0.35))
			root.add_child(g.box(Vector3(0.04, 0.16, 0.04), STEEL, Vector3(0, 1.1, 0), 0.7, 0.35))
	return root
