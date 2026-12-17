extends SceneTree
## Ferramenta de desenvolvimento: transfere (retarget) as animações do
## esqueleto KayKit (bonecos "gordinhos") para o esqueleto humano G6.
## Uso: godot --headless --path . --script res://tools/retarget.gd -- <dst.glb> <saida.res> <src1.glb> [src2.glb...]
##
## Como funciona, quadro a quadro:
##  1. Copia a rotação global de cada osso (corrigindo a pose de descanso:
##     o G6 fica em "A" e o KayKit em "T").
##  2. Fecha um pouco os braços (o boneco KayKit abre os braços para não
##     atravessar a barriga).
##  3. Pernas com IK de dois ossos: os pés seguem a passada original, em
##     escala humana, e o quadril fica numa altura natural (sem agachar).
##  4. Algumas animações só de "tronco" (defesa, levar golpe...) usam as
##     pernas da postura de guarda do próprio G6.

const MAP := {
	"hips": "pelvis", "chest": "torso", "head": "head",
	"upperarm.l": "arm_upper_L", "lowerarm.l": "arm_lower_L", "hand.l": "palm_L",
	"upperarm.r": "arm_upper_R", "lowerarm.r": "arm_lower_R", "hand.r": "palm_R",
	"upperleg.l": "leg_upper_L", "lowerleg.l": "leg_lower_L", "foot.l": "foot_L", "toes.l": "toes_L",
	"upperleg.r": "leg_upper_R", "lowerleg.r": "leg_lower_R", "foot.r": "foot_R", "toes.r": "toes_R",
}
const FPS := 30.0
const ARM_IN := 22.0
const ARM_BONES := {"arm_upper_R": 1, "arm_lower_R": 1, "palm_R": 1, "arm_upper_L": -1, "arm_lower_L": -1, "palm_L": -1}
const LEGS := [["leg_upper_L", "leg_lower_L", "foot_L", "foot.l"], ["leg_upper_R", "leg_lower_R", "foot_R", "foot.r"]]
const LOWER := ["pelvis", "leg_upper_L", "leg_lower_L", "foot_L", "toes_L", "heel_L",
	"leg_upper_R", "leg_lower_R", "foot_R", "toes_R", "heel_R"]
## Animações "de tronco": pernas e quadril vêm desta animação do G6.
const UPPER_ONLY := {
	"Blocking": "human_male_idle_combat_main_hand_melee",
	"Block": "human_male_idle_combat_main_hand_melee",
	"Block_Hit": "human_male_idle_combat_main_hand_melee",
	"Block_Attack": "human_male_idle_combat_main_hand_melee",
	"Hit_A": "human_male_idle_combat_main_hand_melee",
	"Hit_B": "human_male_idle_combat_main_hand_melee",
	"Cheer": "human_male_idle",
	"Taunt": "human_male_idle",
}
## Quanto da subida/descida do quadril original manter (0 = quadril fixo).
const HIP_BOB := 0.55
## Animações que precisam de quadril livre (morrer, sentar, pular...).
const FREE_HIPS := ["Death", "Lie", "Sit", "Jump", "Spawn", "Skeletons_", "Dodge", "Throw", "PickUp", "Interact"]
## Variantes com passada menor (andar de lado devagar, rodeando o oponente).
const DERIVED := {
	"Running_Strafe_Left": [["Walking_Strafe_Left", 0.42]],
	"Running_Strafe_Right": [["Walking_Strafe_Right", 0.42]],
}
var stride := 1.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var dst_scene: Node3D = (load(args[0]) as PackedScene).instantiate()
	root.add_child(dst_scene)
	await process_frame
	var dsk: Skeleton3D = dst_scene.find_child("Skeleton3D", true, false)
	var dap: AnimationPlayer = dst_scene.find_child("AnimationPlayer", true, false)
	var skel_path := String(dst_scene.get_path_to(dsk))
	var lib := AnimationLibrary.new()
	var done := {}
	# dedos fechados (mão segurando a arma), tirados da postura de guarda do G6
	var fist := {}
	if dap and dap.has_animation("human_male_idle_combat_two_handed_melee"):
		dap.play("human_male_idle_combat_two_handed_melee")
		dap.seek(0.0, true)
		for i in dsk.get_bone_count():
			var bn := dsk.get_bone_name(i)
			for w in ["thumb", "index", "middle", "ring", "pinky"]:
				if bn.begins_with(w):
					fist[i] = dsk.get_bone_pose_rotation(i)
		dap.stop()
	var n_bones := dsk.get_bone_count()
	var parents := []
	for i in n_bones:
		parents.append(dsk.get_bone_parent(i))
	# comprimentos das pernas do G6
	var hip_rest_y := dsk.get_bone_global_rest(dsk.find_bone("pelvis")).origin.y
	for src_path in args.slice(2):
		var src: Node3D = (load(src_path) as PackedScene).instantiate()
		root.add_child(src)
		await process_frame
		var ssk: Skeleton3D = src.find_child("Skeleton3D", true, false)
		var sap: AnimationPlayer = src.find_child("AnimationPlayer", true, false)
		var s_xf := ssk.global_transform
		var d_xf := Transform3D.IDENTITY
		var hips_s := ssk.find_bone("hips")
		var s_hip_rest_y := (s_xf * ssk.get_bone_global_rest(hips_s)).origin.y
		var ratio := hip_rest_y / s_hip_rest_y
		# correções de pose de descanso (por osso G6)
		var fix := {}
		var src_of := {}
		for k in MAP:
			src_of[MAP[k]] = k
		for i in n_bones:
			var bname := dsk.get_bone_name(i)
			fix[i] = RigUtil.rest_fix(ssk, s_xf, dsk, d_xf, bname)
		var jobs := []
		for an in sap.get_animation_list():
			jobs.append([an, an, 1.0])
			for d in DERIVED.get(an, []):
				jobs.append([an, d[0], d[1]])
		for job in jobs:
			var anim_name: String = job[0]
			var out_name: String = job[1]
			stride = job[2]
			if done.has(out_name):
				continue
			done[out_name] = true
			var a := sap.get_animation(anim_name)
			var free_hips := false
			for w in FREE_HIPS:
				if anim_name.contains(w):
					free_hips = true
			var lower_src := String(UPPER_ONLY.get(anim_name, ""))
			var out := Animation.new()
			out.length = a.length
			var tracks := {}
			for i in n_bones:
				var t := out.add_track(Animation.TYPE_ROTATION_3D)
				out.track_set_path(t, NodePath("%s:%s" % [skel_path, dsk.get_bone_name(i)]))
				tracks[i] = t
			var pos_t := out.add_track(Animation.TYPE_POSITION_3D)
			out.track_set_path(pos_t, NodePath("%s:%s" % [skel_path, "pelvis"]))
			var frames := maxi(1, int(ceil(a.length * FPS)))
			for f in frames + 1:
				var time := minf(a.length, f / FPS)
				sap.play(anim_name)
				sap.seek(time, true)
				var g := {}       # rotação global de cada osso G6
				for i in n_bones:
					var bname := dsk.get_bone_name(i)
					var parent: int = parents[i]
					var parent_rot: Quaternion = Quaternion.IDENTITY if parent < 0 else g[parent]
					var sname := String(src_of.get(bname, ""))
					if sname != "" and ssk.find_bone(sname) >= 0:
						var sb := ssk.find_bone(sname)
						var rs := (s_xf.basis * ssk.get_bone_global_pose(sb).basis).get_rotation_quaternion()
						var rrs := (s_xf.basis * ssk.get_bone_global_rest(sb).basis).get_rotation_quaternion()
						var rrd := (fix[i] as Quaternion) * dsk.get_bone_global_rest(i).basis.get_rotation_quaternion()
						var q := rs * rrs.inverse() * rrd
						if ARM_BONES.has(bname):
							var cb := ssk.find_bone("chest")
							var d := (s_xf.basis * ssk.get_bone_global_pose(cb).basis).get_rotation_quaternion() * (s_xf.basis * ssk.get_bone_global_rest(cb).basis).get_rotation_quaternion().inverse()
							var fwd := (d * Vector3(0, 0, 1)).normalized()
							q = Quaternion(fwd, deg_to_rad(ARM_IN) * float(ARM_BONES[bname])) * q
						g[i] = q
					elif fist.has(i):
						g[i] = parent_rot * (fist[i] as Quaternion)
					else:
						g[i] = parent_rot * dsk.get_bone_rest(i).basis.get_rotation_quaternion()
				# variantes de passada curta: tronco menos inclinado também
				if stride < 1.0:
					for bn in ["pelvis", "torso", "head"]:
						var bi := dsk.find_bone(bn)
						var rq := dsk.get_bone_global_rest(bi).basis.get_rotation_quaternion()
						var old: Quaternion = g[bi]
						g[bi] = rq.slerp(old, stride * 0.6)
						# filhos diretos que foram herdados (sem fonte) seguem o novo pai
				# quadril
				var hp := s_xf * ssk.get_bone_global_pose(hips_s).origin
				var hips_pos := Vector3(hp.x * ratio * stride, hip_rest_y + (hp.y - s_hip_rest_y) * ratio * HIP_BOB * stride, hp.z * ratio * stride)
				if free_hips:
					hips_pos = hp * ratio
				if lower_src != "" and dap and dap.has_animation(lower_src):
					# pernas e quadril da postura de guarda do G6
					var la := dap.get_animation(lower_src)
					dap.play(lower_src)
					dap.seek(fmod(time, la.length), true)
					var pel := dsk.find_bone("pelvis")
					hips_pos = dsk.get_bone_global_pose(pel).origin
					for bn in LOWER:
						var bi := dsk.find_bone(bn)
						if bi >= 0:
							g[bi] = dsk.get_bone_global_pose(bi).basis.get_rotation_quaternion()
					_raise_hips(dsk, g, parents, hips_pos, hip_rest_y)
					hips_pos = _raised(hips_pos, hip_rest_y)
				elif not free_hips:
					_leg_ik(dsk, ssk, s_xf, g, parents, hips_pos, ratio)
				# global -> local
				for i in n_bones:
					var parent: int = parents[i]
					var parent_rot: Quaternion = Quaternion.IDENTITY if parent < 0 else g[parent]
					out.rotation_track_insert_key(tracks[i], time, (parent_rot.inverse() * (g[i] as Quaternion)).normalized())
				out.position_track_insert_key(pos_t, time, hips_pos)
			lib.add_animation(out_name, out)
		src.queue_free()
	# posturas de guarda do próprio G6, menos agachadas
	for pair in [["human_male_idle_combat_main_hand_melee", "Guard_1H"], ["human_male_idle_combat_two_handed_melee", "Guard_2H"]]:
		if not dap.has_animation(pair[0]):
			continue
		var ga := dap.get_animation(pair[0])
		var out := Animation.new()
		out.length = ga.length
		out.loop_mode = Animation.LOOP_LINEAR
		var tracks := {}
		for i in n_bones:
			var t := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(t, NodePath("%s:%s" % [skel_path, dsk.get_bone_name(i)]))
			tracks[i] = t
		var pos_t := out.add_track(Animation.TYPE_POSITION_3D)
		out.track_set_path(pos_t, NodePath("%s:%s" % [skel_path, "pelvis"]))
		var frames := maxi(1, int(ceil(ga.length * FPS)))
		for f in frames + 1:
			var time := minf(ga.length, f / FPS)
			dap.play(pair[0])
			dap.seek(time, true)
			var g := {}
			for i in n_bones:
				g[i] = dsk.get_bone_global_pose(i).basis.get_rotation_quaternion()
			var hips_pos := dsk.get_bone_global_pose(dsk.find_bone("pelvis")).origin
			_raise_hips(dsk, g, parents, hips_pos, hip_rest_y)
			hips_pos = _raised(hips_pos, hip_rest_y)
			# cabeça olhando para a frente (o G6 vira a cabeça de lado na guarda)
			var hb := dsk.find_bone("head")
			var old_head: Quaternion = g[hb]
			g[hb] = (g[dsk.find_bone("torso")] as Quaternion) * dsk.get_bone_rest(hb).basis.get_rotation_quaternion()
			var dq: Quaternion = (g[hb] as Quaternion) * old_head.inverse()
			for i in n_bones:
				if parents[i] == hb:
					g[i] = dq * (g[i] as Quaternion)
			for i in n_bones:
				var parent: int = parents[i]
				var parent_rot: Quaternion = Quaternion.IDENTITY if parent < 0 else g[parent]
				out.rotation_track_insert_key(tracks[i], time, (parent_rot.inverse() * (g[i] as Quaternion)).normalized())
			out.position_track_insert_key(pos_t, time, hips_pos)
		lib.add_animation(pair[1], out)
	ResourceSaver.save(lib, args[1])
	print("salvo ", args[1], " com ", lib.get_animation_list().size(), " animações; skel_path=", skel_path)
	quit()


## Guarda menos agachada: o quadril sobe e as pernas esticam, pés no lugar.
const CROUCH_KEEP := 0.4

func _raised(hips_pos: Vector3, rest_y: float) -> Vector3:
	return Vector3(hips_pos.x, rest_y - (rest_y - hips_pos.y) * CROUCH_KEEP, hips_pos.z)


func _raise_hips(dsk: Skeleton3D, g: Dictionary, parents: Array, hips_pos: Vector3, rest_y: float) -> void:
	var up := _raised(hips_pos, rest_y)
	for leg in LEGS:
		var ankle := _fk_pos(dsk, g, parents, dsk.find_bone(leg[2]), hips_pos)
		_solve_leg(dsk, g, parents, up, leg, ankle)


## Posição global de um osso G6 dadas as rotações globais (cinemática direta).
func _fk_pos(dsk: Skeleton3D, g: Dictionary, parents: Array, bone: int, hips_pos: Vector3) -> Vector3:
	var chain := []
	var b := bone
	while b >= 0:
		chain.push_front(b)
		b = parents[b]
	var pos := hips_pos
	for k in range(1, chain.size()):
		var parent: int = chain[k - 1]
		pos += (g[parent] as Quaternion) * dsk.get_bone_rest(chain[k]).origin
	return pos


## IK de duas juntas para cada perna: o tornozelo vai até a posição do pé
## original (em escala humana), dobrando o joelho na mesma direção.
func _leg_ik(dsk: Skeleton3D, ssk: Skeleton3D, s_xf: Transform3D, g: Dictionary, parents: Array, hips_pos: Vector3, ratio: float) -> void:
	for leg in LEGS:
		var hu := dsk.find_bone(leg[0])
		var kn := dsk.find_bone(leg[1])
		var ft := dsk.find_bone(leg[2])
		var a := _fk_pos(dsk, g, parents, hu, hips_pos)
		var k_fk := _fk_pos(dsk, g, parents, kn, hips_pos)
		var f_fk := _fk_pos(dsk, g, parents, ft, hips_pos)
		var l1 := dsk.get_bone_rest(kn).origin.length()
		var l2 := dsk.get_bone_rest(ft).origin.length()
		var sp := s_xf * ssk.get_bone_global_pose(ssk.find_bone(leg[3])).origin
		var hp := s_xf * ssk.get_bone_global_pose(ssk.find_bone("hips")).origin
		# pés um pouco mais juntos (o boneco KayKit tem a base larga)
		# altura do tornozelo: a de descanso do G6 + o quanto o pé original subiu
		var s_ankle_rest := (s_xf * ssk.get_bone_global_rest(ssk.find_bone(leg[3]))).origin.y
		var d_ankle_rest := dsk.get_bone_global_rest(ft).origin.y
		var lift := maxf(0.0, sp.y - s_ankle_rest) * ratio * stride
		var rest_x := dsk.get_bone_global_rest(ft).origin.x
		var off_x := (sp.x - hp.x) * ratio * 0.72
		off_x = rest_x + (off_x - rest_x) * stride
		var target := Vector3(hips_pos.x + off_x, d_ankle_rest + lift, hips_pos.z + (sp.z * ratio - hips_pos.z) * stride)
		_solve_leg(dsk, g, parents, hips_pos, leg, target)


## Dobra coxa e canela para o tornozelo chegar em `target` (joelho no mesmo plano).
func _solve_leg(dsk: Skeleton3D, g: Dictionary, parents: Array, hips_pos: Vector3, leg: Array, target: Vector3) -> void:
	var hu := dsk.find_bone(leg[0])
	var kn := dsk.find_bone(leg[1])
	var ft := dsk.find_bone(leg[2])
	var a := _fk_pos(dsk, g, parents, hu, hips_pos)
	var k_fk := _fk_pos(dsk, g, parents, kn, hips_pos)
	var f_fk := _fk_pos(dsk, g, parents, ft, hips_pos)
	var l1 := dsk.get_bone_rest(kn).origin.length()
	var l2 := dsk.get_bone_rest(ft).origin.length()
	var to_t := target - a
	var d := clampf(to_t.length(), 0.05, (l1 + l2) * 0.999)
	var u := to_t.normalized()
	var pole := (k_fk - a) - u * (k_fk - a).dot(u)
	if pole.length() < 0.001:
		pole = Vector3(0, 0, 1) - u * u.z
	var v := pole.normalized()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var knee := a + u * (l1 * cos_a) + v * (l1 * sqrt(1.0 - cos_a * cos_a))
	var ankle := a + u * d
	# coxa
	var q1 := Quaternion((k_fk - a).normalized(), (knee - a).normalized())
	g[hu] = q1 * (g[hu] as Quaternion)
	# canela (depois de girar a coxa)
	var shin_dir := (q1 * (f_fk - k_fk)).normalized()
	var q2 := Quaternion(shin_dir, (ankle - knee).normalized())
	g[kn] = q2 * q1 * (g[kn] as Quaternion)
