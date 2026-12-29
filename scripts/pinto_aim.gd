extends SkeletonModifier3D
class_name PintoAim
## Runs after the AnimationTree each frame: pitches both arms (and the guns in the hands) to the aim direction,
## and turns the legs toward the movement direction so strafing doesn't slide.

var pitch := 0.0        # radians, + = aim up
var leg_yaw := 0.0      # radians, legs turned relative to the body
var _ids := {}
var _up := Vector3.UP
var _right := Vector3.RIGHT

func _ready() -> void:
	var sk := get_skeleton()
	if sk == null: return
	for n in ["body", "upperarm.L", "upperarm.R", "thigh.L", "thigh.R"]:
		_ids[n] = sk.find_bone(n)
	var bb := sk.get_bone_global_rest(_ids["body"]).basis.orthonormalized()
	_up = (bb.inverse() * Vector3.UP).normalized()
	_right = (bb.inverse() * Vector3.RIGHT).normalized()

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _ids.is_empty(): return
	if absf(pitch) > 0.001:
		var q := Quaternion(_right, -clampf(pitch, -1.1, 1.1))
		for n in ["upperarm.L", "upperarm.R"]:
			var i: int = _ids[n]
			if i >= 0: sk.set_bone_pose_rotation(i, q * sk.get_bone_pose_rotation(i))
	if absf(leg_yaw) > 0.001:
		var q2 := Quaternion(_up, clampf(leg_yaw, -1.3, 1.3))
		for n in ["thigh.L", "thigh.R"]:
			var i: int = _ids[n]
			if i >= 0: sk.set_bone_pose_rotation(i, q2 * sk.get_bone_pose_rotation(i))
