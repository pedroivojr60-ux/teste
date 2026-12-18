extends Node3D
## Confere se o fio (+X da arma: lâmina, cabeça do machado) vai na frente do
## movimento durante o golpe, no boneco (3ª pessoa) e na pose de 1ª pessoa.
## Imprime a média de dot(direção do movimento da ponta, +X da arma):
## positivo = o fio corta; negativo = bate com as costas.
const DT := 1.0 / 60.0

func _ready() -> void:
	for w in [0, 2, 3, 4, 5]:
		for atk in [0, 1]:
			for sd in [1, -1]:
				if atk == 1 and sd == -1:
					continue
				var b := Bot.new()
				b.setup(w, 0.5, "cavaleiro", "t", 100.0)
				add_child(b)
				b.set_physics_process(false)
				b.test_grounded = true
				await get_tree().process_frame
				b.model.spawn_rise(0.0)
				b.try_attack(atk)
				if atk == 0:
					b.slash_dir = sd
				var prev3 := Vector3.INF
				var prevfp := Vector3.INF
				var s3 := 0.0
				var n3 := 0
				var sfp := 0.0
				var nfp := 0
				for i in 200:
					b.clock += DT
					b._update_combat(DT)
					b.model.animate(b, DT)
					await get_tree().process_frame
					if b.state == Fighter.State.RECOVERY or b.state == Fighter.State.IDLE and i > 5:
						break
					var t: Transform3D = b.model.weapon_node.global_transform
					var tip := t * Vector3(0, b.model.weapon_tip * 0.9, 0)
					var fpp := b.weapon_pose()
					var fptip := fpp * Vector3(0, 0.9, 0)
					if b.state == Fighter.State.RELEASE:
						if prev3 != Vector3.INF and (tip - prev3).length() > 0.001:
							s3 += (tip - prev3).normalized().dot(t.basis.x.normalized())
							n3 += 1
						if prevfp != Vector3.INF and (fptip - prevfp).length() > 0.001:
							sfp += (fptip - prevfp).normalized().dot(fpp.basis.x.normalized())
							nfp += 1
					prev3 = tip
					prevfp = fptip
				print("%-15s atk=%d dir=%2d  3ª pessoa: %+.2f   1ª pessoa: %+.2f" % [b.weapon["id"], atk, sd, s3 / maxf(n3, 1), sfp / maxf(nfp, 1)])
				b.queue_free()
	get_tree().quit()
