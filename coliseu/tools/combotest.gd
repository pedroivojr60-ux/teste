extends Node3D
## Teste de combos (transições entre golpes): cada arma faz uma sequência de
## golpes encadeados na recuperação; mede, quadro a quadro, quanto a ponta da
## arma anda. Um "salto" grande num só quadro = arma teletransportando.
## Também grava o segmento de acerto em cada quadro de golpe (RELEASE), para
## provar que a área de acerto não mudou.
## Uso: ... res://tools/combotest.tscn -- [--trace=arquivo.csv]
const DT := 1.0 / 60.0
# SLASH=0 OVERHEAD=1 STAB=2 KICK=3 (o corte alterna o lado sozinho)
const SEQ := [1, 1, 2, 2, 0, 0, 1, 2, 0, 1]

func _ready() -> void:
	var trace_path := ""
	var shots := ""          # --shots=DIR: renderiza a 1ª transição encadeada de --weapon
	var only := -1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--trace="):
			trace_path = arg.substr(8)
		elif arg.begins_with("--shots="):
			shots = arg.substr(8)
		elif arg.begins_with("--weapon="):
			only = int(arg.substr(9))
	var cam: Camera3D = null
	if shots != "":
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.2, 0.22, 0.26)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.65, 0.63, 0.6)
		add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-45, 150, 0)
		add_child(sun)
		cam = Camera3D.new()
		add_child(cam)
		cam.current = true
		cam.fov = 40
	var trace := FileAccess.open(trace_path, FileAccess.WRITE) if trace_path != "" else null
	var bots := []
	for w in Weapons.LIST.size():
		if only >= 0 and w != only:
			continue
		var b := Bot.new()
		b.setup(w, 0.5, "cavaleiro", "a", 100.0)
		add_child(b)
		b.set_physics_process(false)
		b.position = Vector3(w * 4.0, 0, 0)
		bots.append(b)
	await get_tree().process_frame
	for b in bots:
		b.test_grounded = true
		b.model.spawn_rise(0.0)
		if b.is_in_group("fighters"):
			b.remove_from_group("fighters")
	for b: Bot in bots:
		for i in 20:
			b.model.animate(b, DT)
			await get_tree().process_frame
		var seq_i := 0
		b.stamina = 1e6
		b.try_attack(SEQ[0])
		var prev := Vector3.INF
		var frame := 0
		var worst_trans := 0.0     # maior salto nos primeiros quadros de um golpe encadeado
		var worst_first := 0.0     # preparação saindo da guarda (referência)
		var worst_swing := 0.0     # maior passo durante o golpe em si (referência)
		var since_start := 99
		var hit_sum := 0.0
		var last_state := -1
		var shot_from := -1
		if cam:
			cam.position = b.position + Vector3(3.2, 1.5, -1.2)
			cam.look_at(b.position + Vector3(0, 1.3, 0))
		while frame < 60 * 12:
			b.stamina = 1e6
			if b.state == Fighter.State.RECOVERY and b.state_time > b.state_duration * 0.36 and seq_i < SEQ.size() - 1:
				seq_i += 1
				b.try_attack(SEQ[seq_i])
				since_start = 0
				shot_from = frame if shot_from < 0 else shot_from
			elif b.state == Fighter.State.IDLE and seq_i >= SEQ.size() - 1:
				break
			b._update_combat(DT)
			b.model.animate(b, DT)
			await get_tree().process_frame
			var seg: Array = b.weapon_hit_segment()
			var tip: Vector3 = seg[1]
			if b.state == Fighter.State.RELEASE:
				hit_sum += (seg[0] as Vector3).length() + tip.length() * 1.7
			if prev != Vector3.INF:
				var step := (tip - prev).length()
				if since_start <= 8 and b.state == Fighter.State.WINDUP:
					worst_trans = maxf(worst_trans, step)
				elif b.state == Fighter.State.WINDUP and seq_i == 0:
					worst_first = maxf(worst_first, step)
				elif b.state == Fighter.State.RELEASE:
					worst_swing = maxf(worst_swing, step)
			if trace:
				trace.store_line("%d,%d,%d,%.4f,%.4f,%.4f" % [b.weapon_index if "weapon_index" in b else 0, frame, b.state, tip.x - b.position.x, tip.y, tip.z])
			prev = tip
			if cam and shot_from >= 0 and frame - shot_from <= 10 and (frame - shot_from) % 2 == 0:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(shots.path_join("c_%02d.png" % (frame - shot_from)))
			if cam and shot_from >= 0 and frame - shot_from > 10:
				break
			since_start += 1
			frame += 1
			last_state = b.state
		print("COMBO %-15s prep_encadeada=%5.1f cm/q  prep_da_guarda=%5.1f cm/q  golpe=%5.1f cm/q  assinatura_acerto=%.4f" % [b.weapon["id"], worst_trans * 100.0, worst_first * 100.0, worst_swing * 100.0, hit_sum])
	if trace:
		trace.close()
	get_tree().quit()
