extends Node
## Simulação automática de combate (sem jogador): os bots do menu lutam entre
## si e o script mede acertos, defesas, aparadas, golpes no vazio e travadas.
## Uso: godot --headless --path . res://tools/sim.tscn -- --secs=240

var secs := 240.0
var t := 0.0
var stats := {"golpes": 0, "acertos": 0, "defesas": 0, "aparadas": 0, "mortes": 0, "vazio_perto": 0, "vazio_longe": 0, "chutes": 0}
var by_atk := {}
var hooked := {}
var prev_state := {}
var stuck := {}
var fight_start := {}
var fight_lens := []
var anomalies := []
var whiffs := []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.substr(7))
	Engine.time_scale = 1.0
	Engine.max_fps = 0
	add_child(load("res://scenes/main.tscn").instantiate())


func _physics_process(delta: float) -> void:
	t += delta
	for n in get_tree().get_nodes_in_group("fighters"):
		var f := n as Fighter
		if f == null:
			continue
		var id := f.get_instance_id()
		if not hooked.has(id):
			hooked[id] = true
			fight_start[id] = t
			f.landed_hit.connect(func(_a, _t, _d): stats["acertos"] += 1)
			f.hit_blocked.connect(func(_d, _a, parried): stats["aparadas" if parried else "defesas"] += 1)
			f.died.connect(func(_f, _k):
				stats["mortes"] += 1
				fight_lens.append(t - fight_start[id]))
		var st: int = f.state
		var ps: int = prev_state.get(id, -1)
		var tgt: Fighter = (f as Bot).target_override if f is Bot else null
		if ps == Fighter.State.RELEASE and st != Fighter.State.RELEASE and not f.did_hit and f.attack != Fighter.Atk.KICK:
			if st == Fighter.State.RECOVERY and f.state_duration > 0.0:
				var d := 99.0
				if tgt and is_instance_valid(tgt):
					d = f.global_position.distance_to(tgt.global_position)
				if d < f.reach():
					stats["vazio_perto"] += 1
					var loc := f.to_local(tgt.global_position)
					var ang := rad_to_deg(atan2(-loc.x, -loc.z))
					var k2: String = ["corte", "por_cima", "estocada", "chute"][f.attack]
					whiffs.append("%s d=%.1f ang=%.0f alvo_estado=%d" % [k2, d, ang, tgt.state])
				else:
					stats["vazio_longe"] += 1
		if st == Fighter.State.WINDUP and ps != Fighter.State.WINDUP:
			stats["golpes"] += 1
			var k: String = ["corte", "por_cima", "estocada", "chute"][f.attack]
			by_atk[k] = by_atk.get(k, 0) + 1
		prev_state[id] = st
		# travado: alvo vivo, longe, e parado por 3 s
		if not f.is_dead() and tgt and is_instance_valid(tgt) and not tgt.is_dead():
			var far := f.global_position.distance_to(tgt.global_position) > f.reach() + 1.5
			if far and Vector2(f.velocity.x, f.velocity.z).length() < 0.2:
				stuck[id] = stuck.get(id, 0.0) + delta
				if stuck[id] > 3.0:
					anomalies.append("%.1fs %s parado longe do alvo" % [t, f.display_name])
					stuck[id] = -999.0
			else:
				stuck[id] = 0.0
		if f.global_position.y > 1.0 and not f.is_dead():
			anomalies.append("%.1fs %s no alto y=%.2f" % [t, f.display_name, f.global_position.y])
		if f.global_position.length() > 30.0:
			anomalies.append("%.1fs %s fora da arena %s morto=%s" % [t, f.display_name, str(f.global_position.snapped(Vector3.ONE*0.1)), f.is_dead()])
	if t >= secs:
		_report()
		get_tree().quit()


func _report() -> void:
	print("SIM %.0fs simulados" % t)
	for k in stats:
		print("  %s: %d" % [k, stats[k]])
	print("  por golpe: ", by_atk)
	if not fight_lens.is_empty():
		var s := 0.0
		for x in fight_lens:
			s += x
		print("  vida média de um bot: %.1fs" % (s / fight_lens.size()))
	var shown := {}
	for a in anomalies:
		if shown.size() < 15 and not shown.has(a):
			shown[a] = true
			print("  ANOMALIA ", a)
	print("  anomalias: ", anomalies.size())
	for w in whiffs.slice(0, 25):
		print("  VAZIO ", w)
