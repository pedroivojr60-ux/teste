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
	"andar_correr", "correr_andar", "mudancas_rapidas", "pos_combate"]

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
	return Vector3.ZERO


func _ready() -> void:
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
			data.append([fw, fl, an, ph, b.state])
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
		print("LOCO %-17s trocas=%3d  salto_fase=%.2f  pulo_pe=%5.1f cm  deslize=%5.1f cm/s" % [name, trocas, salto_fase, pulo * 100.0, 100.0 * slide_sum / maxf(slide_n, 1)])
	get_tree().quit()
