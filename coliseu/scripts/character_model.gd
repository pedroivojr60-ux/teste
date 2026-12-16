class_name CharacterModel
extends Node3D
## Boneco low-poly montado com caixas: pernas, tronco, cabeça, elmo,
## braços que seguem a mão e a arma. Animação feita por código.

const SKIN := Color(0.72, 0.55, 0.44)

## Aparência de um cavaleiro. Use CharacterModel.random_outfit() ou monte à mão.
## helmet: 0 grande elmo, 1 elmo coroado, 2 capuz, 3 chapéu de ferro, 4 elmo com chifres
class Outfit:
	var tabard := Color(0.1, 0.09, 0.1)
	var cross := Color(0.5, 0.06, 0.06)
	var has_cross := true
	var armor_tone := 0.42
	var helmet := 0
	var cape := true
	var cape_color := Color(0.25, 0.04, 0.05)
	var scarf := false
	var pauldrons := true

var hand: Node3D
var weapon_node: Node3D
var leg_l: Node3D
var leg_r: Node3D
var torso: Node3D
var cape_pivot: Node3D
var arm_r: MeshInstance3D
var arm_l: MeshInstance3D
var walk_phase := 0.0
var shoulder_r := Vector3(0.26, 1.48, 0.0)
var shoulder_l := Vector3(-0.26, 1.48, 0.0)


static func random_outfit(rng_seed := -1) -> Outfit:
	var rng := RandomNumberGenerator.new()
	if rng_seed >= 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	var o := Outfit.new()
	var tabards := [Color(0.08, 0.07, 0.08), Color(0.3, 0.04, 0.05), Color(0.7, 0.66, 0.58),
		Color(0.2, 0.14, 0.1), Color(0.14, 0.13, 0.17)]
	var crosses := [Color(0.55, 0.06, 0.06), Color(0.65, 0.62, 0.56), Color(0.08, 0.07, 0.08)]
	o.tabard = tabards[rng.randi() % tabards.size()]
	o.cross = crosses[rng.randi() % crosses.size()]
	if o.cross.is_equal_approx(o.tabard):
		o.cross = Color(0.55, 0.06, 0.06)
	o.has_cross = rng.randf() < 0.75
	o.armor_tone = rng.randf_range(0.34, 0.48)
	o.helmet = rng.randi() % 5
	o.cape = rng.randf() < 0.6
	o.cape_color = [Color(0.22, 0.03, 0.04), Color(0.07, 0.06, 0.07), Color(0.2, 0.13, 0.08)][rng.randi() % 3]
	o.scarf = o.helmet == 2 or o.helmet == 3
	o.pauldrons = rng.randf() < 0.8
	return o


func build(o: Outfit) -> void:
	var g := Game
	var armor: Material = g.iron(o.armor_tone)
	var armor_light: Material = g.iron(o.armor_tone + 0.1)
	var dark: Material = g.iron(o.armor_tone * 0.6)
	var mail: Material = g.mat(Color(0.2, 0.2, 0.22), 0.4, 0.7, 0.0, Game.Pat.COBBLE, Color(0.06, 0.06, 0.07), 60.0)
	var leather: Material = g.mat(Color(0.2, 0.12, 0.08), 0.0, 0.9)
	var tabard: Material = g.cloth(o.tabard)
	var crossm: Material = g.cloth(o.cross)

	leg_l = _leg(Vector3(-0.13, 0.9, 0), mail, armor, leather)
	leg_r = _leg(Vector3(0.13, 0.9, 0), mail, armor, leather)

	torso = Node3D.new()
	torso.position = Vector3(0, 0.9, 0)
	add_child(torso)
	# corpo: cota de malha + peitoral
	torso.add_child(g.box(Vector3(0.5, 0.66, 0.3), mail, Vector3(0, 0.33, 0)))
	torso.add_child(g.box(Vector3(0.46, 0.4, 0.33), armor, Vector3(0, 0.42, 0)))
	# tabardo frente e costas, com abas rasgadas
	torso.add_child(g.box(Vector3(0.38, 0.6, 0.02), tabard, Vector3(0, 0.3, -0.17)))
	torso.add_child(g.box(Vector3(0.38, 0.6, 0.02), tabard, Vector3(0, 0.3, 0.17)))
	var flap := g.extrude(g.tattered(0.34, 0.42, 3, 0.1, randi()), 0.02, tabard, Vector3(0, 0.02, -0.18))
	torso.add_child(flap)
	var flap_b := g.extrude(g.tattered(0.34, 0.42, 3, 0.1, randi()), 0.02, tabard, Vector3(0, 0.02, 0.18))
	torso.add_child(flap_b)
	if o.has_cross:
		torso.add_child(g.box(Vector3(0.06, 0.5, 0.025), crossm, Vector3(0, 0.27, -0.185)))
		torso.add_child(g.box(Vector3(0.26, 0.06, 0.025), crossm, Vector3(0, 0.4, -0.185)))
	# cinto com fivela
	torso.add_child(g.box(Vector3(0.54, 0.07, 0.36), leather, Vector3(0, 0.04, 0)))
	torso.add_child(g.box(Vector3(0.08, 0.07, 0.02), armor_light, Vector3(0, 0.04, -0.185)))
	torso.add_child(g.box(Vector3(0.08, 0.1, 0.06), leather, Vector3(0.2, -0.02, -0.12)))
	# gorjal
	torso.add_child(g.box(Vector3(0.34, 0.1, 0.32), dark, Vector3(0, 0.68, 0)))
	if o.pauldrons:
		for sx in [-1.0, 1.0]:
			var p1 := g.box(Vector3(0.24, 0.1, 0.32), armor, Vector3(sx * 0.3, 0.64, 0))
			p1.rotation.z = -sx * 0.35
			torso.add_child(p1)
			var p2 := g.box(Vector3(0.2, 0.08, 0.3), armor_light, Vector3(sx * 0.33, 0.56, 0))
			p2.rotation.z = -sx * 0.5
			torso.add_child(p2)
			torso.add_child(g.cone(0.025, 0.08, dark, Vector3(sx * 0.3, 0.72, 0)))
	if o.scarf:
		torso.add_child(g.extrude(g.tattered(0.36, 0.2, 2, 0.06, randi()), 0.03, g.cloth(Color(0.4, 0.04, 0.05)), Vector3(0, 0.72, -0.17)))
	_helmet(o, armor, armor_light, dark)

	if o.cape:
		cape_pivot = Node3D.new()
		cape_pivot.position = Vector3(0, 0.66, 0.2)
		torso.add_child(cape_pivot)
		cape_pivot.add_child(g.extrude(g.tattered(0.56, 1.25, 5, 0.16, randi()), 0.025, g.cloth(o.cape_color)))

	arm_r = _arm(armor)
	arm_l = _arm(armor)
	hand = Node3D.new()
	add_child(hand)
	hand.add_child(g.box(Vector3(0.11, 0.1, 0.12), dark, Vector3.ZERO))
	hand.add_child(g.box(Vector3(0.11, 0.1, 0.12), dark, Vector3(0, -0.14, 0)))


func _helmet(o: Outfit, armor: Material, light: Material, dark: Material) -> void:
	var g := Game
	var black := g.mat(Color(0.02, 0.02, 0.02))
	var h := Node3D.new()
	h.position = Vector3(0, 0.84, 0)
	torso.add_child(h)
	match o.helmet:
		0, 1, 4:
			h.add_child(g.box(Vector3(0.3, 0.34, 0.31), armor, Vector3.ZERO))
			h.add_child(g.box(Vector3(0.32, 0.06, 0.33), light, Vector3(0, 0.15, 0)))
			h.add_child(g.box(Vector3(0.22, 0.035, 0.02), black, Vector3(0, 0.04, -0.156)))
			h.add_child(g.box(Vector3(0.035, 0.2, 0.02), light, Vector3(0, -0.02, -0.16)))
			for k in 3:
				h.add_child(g.box(Vector3(0.02, 0.02, 0.02), black, Vector3(0.07, -0.06 - k * 0.04, -0.157)))
				h.add_child(g.box(Vector3(0.02, 0.02, 0.02), black, Vector3(-0.07, -0.06 - k * 0.04, -0.157)))
			if o.helmet == 1:
				for k in 5:
					var a := TAU * k / 5.0
					h.add_child(g.cone(0.035, 0.12, Game.mat(Color(0.5, 0.4, 0.2), 0.6, 0.5), Vector3(sin(a) * 0.12, 0.24, cos(a) * 0.12)))
			elif o.helmet == 4:
				for sx in [-1.0, 1.0]:
					var horn := g.cone(0.045, 0.26, light, Vector3(sx * 0.2, 0.18, 0), 5)
					horn.rotation.z = -sx * 0.6
					h.add_child(horn)
		2:
			var hood := g.cloth(o.cape_color.lightened(0.05))
			h.add_child(g.box(Vector3(0.34, 0.36, 0.34), hood, Vector3(0, 0.02, 0.01)))
			h.add_child(g.box(Vector3(0.2, 0.2, 0.04), black, Vector3(0, -0.01, -0.16)))
			h.add_child(g.box(Vector3(0.22, 0.1, 0.24), hood, Vector3(0, 0.2, 0.06)))
			h.add_child(g.box(Vector3(0.5, 0.12, 0.38), hood, Vector3(0, -0.18, 0.02)))
		3:
			h.add_child(g.box(Vector3(0.26, 0.28, 0.27), g.cloth(Color(0.06, 0.05, 0.06)), Vector3.ZERO))
			h.add_child(g.box(Vector3(0.16, 0.035, 0.02), black, Vector3(0, 0.03, -0.14)))
			h.add_child(g.cylinder(0.25, 0.03, armor, Vector3(0, 0.12, 0), 8))
			h.add_child(g.cylinder(0.15, 0.14, armor, Vector3(0, 0.2, 0), 8, 0.0, 0.9, 0.1))


func set_weapon(id: String) -> void:
	if weapon_node:
		weapon_node.queue_free()
	weapon_node = Weapons.build_mesh(id)
	hand.add_child(weapon_node)


func _leg(pos: Vector3, mail: Material, armor: Material, leather: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	add_child(pivot)
	pivot.add_child(Game.box(Vector3(0.18, 0.72, 0.2), mail, Vector3(0, -0.38, 0)))
	pivot.add_child(Game.box(Vector3(0.2, 0.22, 0.22), armor, Vector3(0, -0.2, 0)))
	pivot.add_child(Game.box(Vector3(0.2, 0.3, 0.06), armor, Vector3(0, -0.56, -0.09)))
	pivot.add_child(Game.box(Vector3(0.13, 0.08, 0.06), armor, Vector3(0, -0.4, -0.11)))
	pivot.add_child(Game.box(Vector3(0.21, 0.16, 0.3), leather, Vector3(0, -0.82, -0.04)))
	return pivot


func _arm(m: Material) -> MeshInstance3D:
	var mi := Game.box(Vector3(0.13, 0.13, 1.0), m)
	add_child(mi)
	return mi


func _place_arm(arm: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var d := to - from
	var length := d.length()
	if length < 0.01:
		return
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.FORWARD
	var b := Basis.looking_at(d, up) * Basis.from_scale(Vector3(1, 1, length))
	arm.transform = Transform3D(b, from + d * 0.5)


## Atualiza a animação a partir do estado do lutador.
func animate(f: Fighter, delta: float) -> void:
	# arma/mão
	var target := f.weapon_pose()
	var rate := 40.0 if f.state == Fighter.State.RELEASE else 18.0
	hand.transform = hand.transform.interpolate_with(target, minf(1.0, rate * delta))
	_place_arm(arm_r, shoulder_r, hand.position)
	_place_arm(arm_l, shoulder_l, hand.position - hand.transform.basis.y * 0.14)

	# pernas
	var flat := Vector2(f.velocity.x, f.velocity.z).length()
	walk_phase += delta * flat * 2.4
	var swing := sin(walk_phase) * clampf(flat / 4.0, 0.0, 1.0) * 0.7
	leg_l.rotation.x = swing
	leg_r.rotation.x = -swing
	if f.attack == Fighter.Atk.KICK and (f.state == Fighter.State.WINDUP or f.state == Fighter.State.RELEASE):
		var k := 0.4 if f.state == Fighter.State.WINDUP else 1.4
		leg_r.rotation.x = lerpf(leg_r.rotation.x, k, minf(1.0, 25.0 * delta))

	# tronco inclina no golpe por cima e no cambaleio
	var lean := 0.0
	if f.state == Fighter.State.RELEASE and f.attack == Fighter.Atk.OVERHEAD:
		lean = -0.25 * f.progress()
	elif f.state == Fighter.State.STAGGER:
		lean = 0.25
	torso.rotation.x = lerpf(torso.rotation.x, lean, minf(1.0, 10.0 * delta))

	# capa balança com o movimento
	if cape_pivot:
		var local_v := global_transform.basis.inverse() * f.velocity
		var target_x := clampf(local_v.z * 0.12, -0.7, 0.15) + sin(walk_phase * 0.5) * 0.04
		cape_pivot.rotation.x = lerpf(cape_pivot.rotation.x, target_x, minf(1.0, 6.0 * delta))


func fall() -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "rotation:x", PI * 0.5, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", 0.15, 0.7)
