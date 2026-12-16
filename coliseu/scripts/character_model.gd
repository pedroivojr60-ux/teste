class_name CharacterModel
extends Node3D
## Boneco low-poly montado com caixas: pernas, tronco, cabeça, elmo,
## braços que seguem a mão e a arma. Animação feita por código.

const SKIN := Color(0.85, 0.66, 0.5)
const PANTS := Color(0.3, 0.25, 0.2)
const BOOTS := Color(0.2, 0.13, 0.08)
const METAL := Color(0.55, 0.57, 0.6)

var hand: Node3D
var weapon_node: Node3D
var leg_l: Node3D
var leg_r: Node3D
var torso: Node3D
var arm_r: MeshInstance3D
var arm_l: MeshInstance3D
var walk_phase := 0.0
var shoulder_r := Vector3(0.26, 1.48, 0.0)
var shoulder_l := Vector3(-0.26, 1.48, 0.0)


func build(tunic: Color, helmet_style: int) -> void:
	var g := Game
	leg_l = _leg(Vector3(-0.13, 0.9, 0))
	leg_r = _leg(Vector3(0.13, 0.9, 0))

	torso = Node3D.new()
	torso.position = Vector3(0, 0.9, 0)
	add_child(torso)
	torso.add_child(g.box(Vector3(0.52, 0.66, 0.3), tunic, Vector3(0, 0.33, 0)))
	torso.add_child(g.box(Vector3(0.56, 0.1, 0.33), BOOTS, Vector3(0, 0.05, 0)))
	torso.add_child(g.box(Vector3(0.6, 0.14, 0.34), METAL, Vector3(0, 0.6, 0), 0.5, 0.5))
	torso.add_child(g.box(Vector3(0.26, 0.28, 0.27), SKIN, Vector3(0, 0.82, 0)))
	match helmet_style:
		0:
			torso.add_child(g.box(Vector3(0.31, 0.2, 0.31), METAL, Vector3(0, 0.92, 0), 0.6, 0.45))
			torso.add_child(g.box(Vector3(0.04, 0.16, 0.04), METAL, Vector3(0, 0.82, -0.16), 0.6, 0.45))
		1:
			torso.add_child(g.cylinder(0.19, 0.36, METAL, Vector3(0, 0.85, 0), 8, 0.6, 0.45))
			torso.add_child(g.box(Vector3(0.26, 0.03, 0.02), Color(0.08, 0.08, 0.08), Vector3(0, 0.86, -0.19)))
		2:
			torso.add_child(g.box(Vector3(0.32, 0.3, 0.32), tunic.darkened(0.3), Vector3(0, 0.88, 0.02)))
			torso.add_child(g.box(Vector3(0.2, 0.18, 0.02), Color(0.1, 0.07, 0.05), Vector3(0, 0.81, -0.16)))

	arm_r = _arm(tunic)
	arm_l = _arm(tunic)
	hand = Node3D.new()
	add_child(hand)


func set_weapon(id: String) -> void:
	if weapon_node:
		weapon_node.queue_free()
	weapon_node = Weapons.build_mesh(id)
	hand.add_child(weapon_node)


func _leg(pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	add_child(pivot)
	pivot.add_child(Game.box(Vector3(0.18, 0.72, 0.2), PANTS, Vector3(0, -0.38, 0)))
	pivot.add_child(Game.box(Vector3(0.2, 0.16, 0.28), BOOTS, Vector3(0, -0.82, -0.04)))
	return pivot


func _arm(color: Color) -> MeshInstance3D:
	var mi := Game.box(Vector3(0.12, 0.12, 1.0), color)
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


func fall() -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "rotation:x", PI * 0.5, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", 0.15, 0.7)
