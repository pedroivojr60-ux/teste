class_name RigUtil
extends RefCounted
## Utilidades para transferir animações entre esqueletos (sem depender do jogo).

## Correção da pose de descanso: o esqueleto G6 fica em "A" (braços a 45°)
## e o KayKit em "T". Para cada osso, a rotação que alinha a direção do
## osso G6 (até o filho) com a direção do osso KayKit equivalente.
const REST_DIR := {
	# osso G6: [filho G6, osso KayKit, filho KayKit]  (ou "=osso" para copiar a correção)
	"pelvis": ["torso", "hips", "chest"], "torso": ["head", "chest", "head"],
	"arm_upper_L": ["arm_lower_L", "upperarm.l", "lowerarm.l"], "arm_lower_L": ["palm_L", "lowerarm.l", "hand.l"],
	"arm_upper_R": ["arm_lower_R", "upperarm.r", "lowerarm.r"], "arm_lower_R": ["palm_R", "lowerarm.r", "hand.r"],
	"palm_L": "=arm_lower_L", "palm_R": "=arm_lower_R",
	"leg_upper_L": ["leg_lower_L", "upperleg.l", "lowerleg.l"], "leg_lower_L": ["foot_L", "lowerleg.l", "foot.l"],
	"leg_upper_R": ["leg_lower_R", "upperleg.r", "lowerleg.r"], "leg_lower_R": ["foot_R", "lowerleg.r", "foot.r"],
	"foot_L": ["toes_L", "foot.l", "toes.l"], "foot_R": ["toes_R", "foot.r", "toes.r"],
	"toes_L": "=foot_L", "toes_R": "=foot_R",
}


static func rest_fix(ssk: Skeleton3D, s_xf: Transform3D, dsk: Skeleton3D, d_xf: Transform3D, bone: String) -> Quaternion:
	if not REST_DIR.has(bone):
		return Quaternion.IDENTITY
	var e = REST_DIR[bone]
	if e is String:
		return RigUtil.rest_fix(ssk, s_xf, dsk, d_xf, String(e).substr(1))
	var dd: Vector3 = (d_xf * dsk.get_bone_global_rest(dsk.find_bone(e[0]))).origin - (d_xf * dsk.get_bone_global_rest(dsk.find_bone(bone))).origin
	var sd: Vector3 = (s_xf * ssk.get_bone_global_rest(ssk.find_bone(e[2]))).origin - (s_xf * ssk.get_bone_global_rest(ssk.find_bone(e[1]))).origin
	return Quaternion(dd.normalized(), sd.normalized())


