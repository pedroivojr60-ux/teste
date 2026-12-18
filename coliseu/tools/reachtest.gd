extends Node3D
## Mede o alcance real da lâmina (modelo 3ª pessoa) durante a fase de golpe.
const DT := 1.0 / 60.0

func _ready() -> void:
	await get_tree().process_frame
	for wi in Weapons.count():
		for atk in [0, 1, 2]:
			var b := Bot.new()
			b.setup(wi, 0.5, "cavaleiro", "t", 100.0)
			add_child(b)
			b.set_physics_process(false)
			b.test_grounded = true
			await get_tree().process_frame
			b.model.spawn_rise(0.0)
			for i in 20:
				b.model.animate(b, DT)
			b.try_attack(atk)
			var maxd := 0.0
			var mind := 99.0
			var miny := 99.0
			var maxy := -99.0
			var t := 0.0
			while t < 2.0 and b.state != Fighter.State.IDLE:
				b._update_combat(DT)
				b.model.animate(b, DT)
				await get_tree().process_frame
				if b.state == Fighter.State.RELEASE:
					var pts: Array = b.model.blade_points()
					var tip: Vector3 = b.to_local(pts[1])
					var d := Vector2(tip.x, tip.z).length()
					maxd = maxf(maxd, d)
					mind = minf(mind, d)
					miny = minf(miny, tip.y)
					maxy = maxf(maxy, tip.y)
				t += DT
			print("%-16s atk=%d  ponta: dist %.2f..%.2f  altura %.2f..%.2f  (reach tabela %.2f)" % [Weapons.get_weapon(wi)["id"], atk, mind, maxd, miny, maxy, b.reach()])
			b.queue_free()
	get_tree().quit()
