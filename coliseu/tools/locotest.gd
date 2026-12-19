extends Node3D
## Teste de locomoção: um boneco é movido por cenários (frente, trás, lados,
## diagonais, andar<->correr, mudanças rápidas, logo após golpe) e o teste
## mede, quadro a quadro:
##  - trocas: quantas vezes a animação de passos trocou (piscar = muitas)
##  - salto_fase: maior salto de fase (0..1) do ciclo de passos numa troca
##  - pulo_pe: maior deslocamento de um pé num quadro, relativo ao corpo (cm)
##  - deslize: velocidade média do pé apoiado no chão (cm/s; 0 = bem plantado)
## Uso: ... res://tools/locotest.tscn
const DT := 1.0 / 60.0
const SCEN := ["frente", "tras", "lado_esq", "lado_dir", "diag_frente", "diag_tras",
	"andar_correr", "correr_andar", "mudancas_rapidas", "pos_combate", "circulo",
	"lado_rapido", "lado_acelera", "circulo_rapido"]

func _target(name: String, t: float) -> Vector3:
	match name:
		"frente": return Vector3(0, 0, -2.3)
		"tras": return Vector3(0, 0, 2.2)
		"lado_esq": return Vector3(-2.4, 0, 0)
		"lado_dir": return Vector3(2.4, 0, 0)
		"diag_frente", "diag_tras":
			# perto do limite frente/lado, com a oscilação natural do mouse/IA
			var a := deg_to_rad(50.0 + 6.0 * sin(t * 7.0))
			var v := Vector3(sin(a), 0, -cos(a)) * 2.3
			if name == "diag_tras":
				v.z = -v.z
			return v
		"andar_correr", "correr_andar":
			var k := clampf((t - 0.8) / 2.0, 0.0, 1.0)
			if name == "correr_andar":
				k = 1.0 - k
			return Vector3(0, 0, -(lerpf(2.3, 6.5, k) + 0.25 * sin(t * 9.0)))
		"mudancas_rapidas":
			var dirs := [Vector3(0, 0, -2.3), Vector3(-2.4, 0, 0), Vector3(0, 0, 2.2), Vector3(2.4, 0, 0), Vector3(1.7, 0, -1.7)]
			return dirs[int(t / 0.35) % dirs.size()]
		"pos_combate":
			return Vector3(0, 0, -2.3)
		"lado_rapido":
			# velocidade lateral dos bots e do jogador (sem sprint): 4,4 m/s
			return Vector3(4.4 + 0.2 * sin(t * 6.0), 0, 0)
		"lado_acelera":
			# de lado, 2,4 -> 4,6 m/s e volta (antes cruzava o limite da corrida lateral)
			var q := clampf((t - 0.5) / 1.5, 0.0, 1.0) - clampf((t - 2.5) / 1.2, 0.0, 1.0)
			return Vector3(-lerpf(2.4, 4.6, q), 0, 0)
		"circulo", "circulo_rapido":
			return Vector3.ZERO   # calculado no laço (depende da posição)
	return Vector3.ZERO


func _ready() -> void:
	var shots := OS.get_environment("LOCO_SHOTS")   # pasta: grava cada quadro (vídeo)
	var cam: Camera3D = null
	if shots != "":
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.55, 0.62, 0.7)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.7, 0.68, 0.65)
		add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-55, 140, 0)
		add_child(sun)
		add_child(Game.box(Vector3(40, 0.1, 40), Color(0.78, 0.7, 0.55), Vector3(0, -0.05, 0)))
		# grade no chão a cada 0,5 m: deixa ver se o pé apoiado escorrega
		for gi in range(-40, 41):
			add_child(Game.box(Vector3(40, 0.012, 0.025), Color(0.35, 0.3, 0.24), Vector3(0, 0.002, gi * 0.5)))
			add_child(Game.box(Vector3(0.025, 0.012, 40), Color(0.35, 0.3, 0.24), Vector3(gi * 0.5, 0.002, 0)))
		cam = Camera3D.new()
		add_child(cam)
		cam.current = true
		cam.fov = 38
	var b := Bot.new()
	b.setup(0, 0.5, "cavaleiro", "a", 100.0)
	add_child(b)
	b.set_physics_process(false)
	await get_tree().process_frame
	b.test_grounded = true
	b.model.spawn_rise(0.0)
	if b.is_in_group("fighters"):
		b.remove_from_group("fighters")
	var sk: Skeleton3D = b.model.skeleton
	var feet := [sk.find_bone("foot_L"), sk.find_bone("foot_R")]
	var ap: AnimationPlayer = b.model.ap
	var only := OS.get_environment("LOCO_ONLY")
	for name in SCEN:
		if only != "" and name != only:
			continue
		b.position = Vector3.ZERO
		b.rotation = Vector3.ZERO
		b.velocity = Vector3.ZERO
		b.stamina = 1e6
		for i in 30:
			b.model.animate(b, DT)
			await get_tree().process_frame
		var t := 0.0
		var data := []   # por quadro: [pés no mundo, pés no corpo, anim, fase]
		var attacked := false
		while t < 4.0:
			var want := _target(name, t)
			if name == "circulo" or name == "circulo_rapido":
				var c := Vector3(0, 0, -2.5)
				var rad := b.position - c
				rad.y = 0.0
				var r := maxf(rad.length(), 0.01)
				var tang := Vector3(-rad.z, 0, rad.x) / r
				var r_want := 2.5 + 0.5 * sin(t * 2.3)
				want = tang * (4.6 if name == "circulo_rapido" else 4.1) + rad / r * clampf((r_want - r) * 3.0, -1.5, 1.5)
				b.rotation.y = atan2(-(c - b.position).x, -(c - b.position).z)
			var k := 1.0 - exp(-12.0 * DT)
			b.velocity.x = lerpf(b.velocity.x, want.x, k)
			b.velocity.z = lerpf(b.velocity.z, want.z, k)
			b.position += b.velocity * DT
			b.stamina = 1e6
			if name == "pos_combate" and not attacked and t > 0.6:
				b.try_attack(Fighter.Atk.OVERHEAD)
				attacked = true
			b._update_combat(DT)
			b.model.animate(b, DT)
			await get_tree().process_frame
			var fw := []
			var fl := []
			for fb in feet:
				var p: Vector3 = sk.global_transform * sk.get_bone_global_pose(fb).origin
				fw.append(p)
				fl.append(p - b.global_position)
			var an := ap.current_animation
			var ph := ap.current_animation_position / maxf(ap.current_animation_length, 0.001) if an != "" else -1.0
			var lv := b.global_transform.basis.inverse() * b.velocity
			var mov_a := rad_to_deg(atan2(lv.x, -lv.z)) if Vector2(lv.x, lv.z).length() > 0.5 else INF
			var anim_a := INF
			if an.contains("Strafe_Right"): anim_a = 90.0
			elif an.contains("Strafe_Left"): anim_a = -90.0
			elif an.contains("Backwards"): anim_a = 180.0
			elif an.contains("Walking_A") or an.contains("Running_A"): anim_a = 0.0
			var err := absf(wrapf(mov_a - anim_a, -180.0, 180.0)) if mov_a != INF and anim_a != INF else -1.0
			data.append([fw, fl, an, ph, b.state, err])
			if cam:
				# LOCO_CAM=frente: câmera de frente para o corpo (vê o passo lateral)
				if OS.get_environment("LOCO_CAM") == "frente":
					cam.position = b.position + b.global_transform.basis * Vector3(0.6, 1.2, -4.2)
				else:
					cam.position = b.position + Vector3(3.4, 1.3, 2.3)
				cam.look_at(b.position + Vector3(0, 0.75, 0))
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(shots.path_join("f_%04d.png" % data.size()))
			if OS.get_environment("LOCO_DUMP") != "":
				print("D %.3f %s %.3f L=(%.3f,%.3f,%.3f) R=(%.3f,%.3f,%.3f)" % [t, an, ph, fw[0].x, fw[0].y, fw[0].z, fw[1].x, fw[1].y, fw[1].z])
			t += DT
		# análise
		var trocas := 0
		var salto_fase := 0.0
		var pulo := 0.0
		# "pé no chão": até 2 cm acima da altura típica do pé apoiado
		# (percentil 20 das alturas do cenário, que é robusto a quadros soltos)
		var ys: Array[float] = []
		for d in data:
			for p in d[0]:
				ys.append(p.y)
		ys.sort()
		var min_y := ys[int(ys.size() * 0.2)] - 0.01
		var slide_sum := 0.0
		var slide_n := 0
		for i in range(1, data.size()):
			var a0: Array = data[i - 1]
			var a1: Array = data[i]
			var loco0: bool = String(a0[2]).contains("Walk") or String(a0[2]).contains("Run")
			var loco1: bool = String(a1[2]).contains("Walk") or String(a1[2]).contains("Run")
			if a0[2] != a1[2] and loco0 and loco1:
				trocas += 1
				var dp := absf(float(a1[3]) - float(a0[3]))
				salto_fase = maxf(salto_fase, minf(dp, 1.0 - dp))
			for j in 2:
				pulo = maxf(pulo, ((a1[1][j] as Vector3) - (a0[1][j] as Vector3)).length())
				var p0: Vector3 = a0[0][j]
				var p1: Vector3 = a1[0][j]
				if p0.y < min_y + 0.03 and p1.y < min_y + 0.03:
					slide_sum += Vector2(p1.x - p0.x, p1.z - p0.z).length() / DT
					slide_n += 1
		# quanto o pé de apoio anda em volta de cada troca (do quadro anterior
		# até 0,3 s depois): pulo + deslize juntos, em cm por troca
		var troca_cm := 0.0
		var n_trocas := 0
		for i in range(1, data.size()):
			if data[i][2] == data[i - 1][2] or not (String(data[i][2]).contains("Walk") or String(data[i][2]).contains("Run")):
				continue
			n_trocas += 1
			for k2 in range(i, mini(i + 18, data.size())):
				for j in 2:
					var q0: Vector3 = data[k2 - 1][0][j]
					var q1: Vector3 = data[k2][0][j]
					if q0.y < min_y + 0.03 and q1.y < min_y + 0.03:
						troca_cm += Vector2(q1.x - q0.x, q1.z - q0.z).length() * 100.0
		var e_sum := 0.0
		var e_n := 0
		var e_max := 0.0
		var e_bad := 0.0
		for d in data:
			if float(d[5]) >= 0.0:
				e_sum += float(d[5])
				e_n += 1
				e_max = maxf(e_max, float(d[5]))
				if float(d[5]) > 55.0:
					e_bad += DT
		print("DIRECAO %-17s erro_medio=%4.1f°  erro_max=%4.1f°  tempo_erro_acima_55=%.2f s" % [name, e_sum / maxf(e_n, 1), e_max, e_bad])
		print("APOIO %-17s pe_apoio_por_troca=%5.1f cm" % [name, troca_cm / maxf(n_trocas, 1)])
		print("LOCO %-17s trocas=%3d  salto_fase=%.2f  pulo_pe=%5.1f cm  deslize=%5.1f cm/s" % [name, trocas, salto_fase, pulo * 100.0, 100.0 * slide_sum / maxf(slide_n, 1)])
	get_tree().quit()
