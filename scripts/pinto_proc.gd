extends SkeletonModifier3D
class_name PintoProc
## Procedural gameplay animation for the bean rig. Runs every frame on the skeleton and writes the whole pose:
##  - guns are placed in front of the body along the aim direction (dual pistols: both arms extended;
##    long guns: shouldered, right hand on the grip, left hand on the foregrip / pump) and both arms are solved
##    with two-bone IK so the hands really hold them (the guns hang off the hand Socket bones);
##  - legs walk / run / strafe / backpedal with IK foot targets on the ground (feet planted, knees bend),
##    body bob, sway, lean and counter-twist; jump tuck; dive pose (legs extended, arms forward with guns);
##  - firing recoil, shotgun pump, reload, hit flinch and a limp death pose.
## Only bone poses are written and every body part is a rigid mesh on a BoneAttachment3D, so nothing depends
## on GPU skinning (that broke on iPhone / Metal).

const ARM_LEN := 1.35          # arms are lengthened (and thickened by PintoModel) so the bean's hands reach his guns

var hold := "pistol"           # "pistol" = dual pistols, "rifle" = any two-handed gun
var gun_node := ""
var gun_scale := 1.0
var speed := 0.0               # model units / s
var move_ang := 0.0            # movement direction relative to facing, rad (0 forward, +PI/2 left)
var air := "ground"            # ground | jump | dive
var aim_world := Vector3.ZERO  # world-space aim direction
var dead := false
var kick := [0.0, 0.0]
var pump := 0.0
var hit_t := 0.0
var hit_side := 1.0
var reload_p := -1.0
var reload_len := 1.5

var _b := {}
var _lr := []                   # rest local transforms
var _spd := 0.0
var _phase := 0.0
var _jump_w := 0.0
var _dive_w := 0.0
var _dead_w := 0.0
var _md := Vector3(0, 0, 1)
var _aim := Vector3(0, 0, 1)

const GRIP := {"GUN_Harvester": 0.31, "GUN_Legume12": 0.40, "GUN_Sprout": 0.22, "GUN_Longpod": 0.42, "GUN_PodRocket": 0.30}

func _ready() -> void:
	var sk := get_skeleton()
	if sk == null: return
	for i in sk.get_bone_count():
		_b[sk.get_bone_name(i)] = i
		_lr.append(sk.get_bone_rest(i))

func _bi(n: String) -> int:
	return int(_b.get(n, -1))

static func _arc(cur: Vector3, want: Vector3) -> Basis:
	var a := cur.normalized(); var b := want.normalized()
	if a.dot(b) > 0.99999: return Basis.IDENTITY
	if a.dot(b) < -0.9999:
		var ax := a.cross(Vector3.RIGHT)
		if ax.length() < 0.01: ax = a.cross(Vector3.FORWARD)
		return Basis(ax.normalized(), PI)
	return Basis(Quaternion(a, b))

func _set_rot(sk: Skeleton3D, i: int, parent_b: Basis, want_b: Basis) -> void:
	sk.set_bone_pose_rotation(i, (parent_b.orthonormalized().inverse() * want_b.orthonormalized()).get_rotation_quaternion())

## two-bone chain a -> b -> c, with c's global basis = end_b; returns nothing, writes poses
func _chain(sk: Skeleton3D, a: String, b: String, c: String, parent_g: Transform3D, wrist: Vector3, end_b: Basis, pole: Vector3, len_k: float) -> void:
	var ia := _bi(a); var ib := _bi(b); var ic := _bi(c)
	if ia < 0 or ib < 0 or ic < 0: return
	var la: Transform3D = _lr[ia]; var lb: Transform3D = _lr[ib]; var lc: Transform3D = _lr[ic]
	var S := parent_g * la.origin
	var l1 := lb.origin.length() * len_k
	var l2 := lc.origin.length() * len_k
	var d := wrist - S
	var dist := d.length()
	var dir := d / maxf(dist, 0.0001)
	dist = clampf(dist, absf(l1 - l2) + 0.02, l1 + l2 - 0.003)
	var x := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(0.0, l1 * l1 - x * x))
	var pp := pole - dir * pole.dot(dir)
	if pp.length() < 0.001: pp = Vector3.DOWN
	pp = pp.normalized()
	var E := S + dir * x + pp * h
	var W := S + dir * dist
	var pa := parent_g.basis.orthonormalized()
	var ba_rest := pa * la.basis.orthonormalized()
	var ba := _arc(ba_rest * lb.origin, E - S) * ba_rest
	var bb_rest := ba * lb.basis.orthonormalized()
	var bb := _arc(bb_rest * lc.origin, W - E) * bb_rest
	_set_rot(sk, ia, pa, ba)
	_set_rot(sk, ib, ba, bb)
	_set_rot(sk, ic, bb, end_b)
	sk.set_bone_pose_position(ib, lb.origin * len_k)
	sk.set_bone_pose_position(ic, lc.origin * len_k)

## place the arm so that its Socket bone ends up at target (orientation + position)
func _arm(sk: Skeleton3D, side: String, body_g: Transform3D, target: Transform3D, pole: Vector3) -> void:
	var iso := _bi("Socket_" + side)
	if iso < 0: return
	var lso: Transform3D = _lr[iso]
	var rh := target.basis.orthonormalized() * lso.basis.orthonormalized().inverse()
	var wrist := target.origin - rh * lso.origin
	_chain(sk, "upperarm." + side, "forearm." + side, "hand." + side, body_g, wrist, rh, pole, ARM_LEN)

func _leg(sk: Skeleton3D, side: String, body_g: Transform3D, ankle: Vector3, foot_b: Basis, pole: Vector3) -> void:
	_chain(sk, "thigh." + side, "shin." + side, "foot." + side, body_g, ankle, foot_b, pole, 1.0)

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _b.is_empty(): return
	var dt := clampf(delta, 0.0, 0.1)
	var gb := sk.global_transform.basis.orthonormalized()
	var inv := gb.inverse()
	# ---------------------------------------------------------------- state smoothing
	_spd = lerpf(_spd, speed, clampf(dt * 10.0, 0, 1))
	var mdw := Vector3(sin(move_ang), 0, cos(move_ang))
	if _spd > 0.2:
		var nm := _md.lerp(mdw, clampf(dt * 12.0, 0, 1))
		_md = nm.normalized() if nm.length() > 0.05 else mdw
	_jump_w = move_toward(_jump_w, 1.0 if air == "jump" else 0.0, dt * 8.0)
	_dive_w = move_toward(_dive_w, 1.0 if air == "dive" else 0.0, dt * 9.0)
	_dead_w = move_toward(_dead_w, 1.0 if dead else 0.0, dt * 4.0)
	var gnd := (1.0 - _jump_w) * (1.0 - _dive_w)
	for k in 2: kick[k] = move_toward(kick[k], 0.0, dt * 9.0)
	pump = move_toward(pump, 0.0, dt * 3.5)
	hit_t = move_toward(hit_t, 0.0, dt * 4.5)
	if reload_p >= 0.0:
		reload_p += dt / maxf(reload_len, 0.2)
		if reload_p >= 1.0: reload_p = -1.0
	var rl := sin(PI * clampf(reload_p, 0.0, 1.0)) if reload_p >= 0.0 else 0.0
	var mv := clampf(_spd / 1.2, 0.0, 1.0) * gnd
	var run := clampf((_spd - 1.6) / 2.6, 0.0, 1.0)
	var stride := lerpf(0.75, 1.45, run)
	_phase = fposmod(_phase + TAU * (_spd / stride) * dt * (1.0 if mv > 0.01 else 0.0), TAU)
	var t := Time.get_ticks_msec() * 0.001
	var aw := aim_world if aim_world.length() > 0.1 else gb * Vector3(0, 0, 1)
	var want_aim := (inv * aw).normalized()
	if want_aim.z < -0.2: want_aim = (want_aim + Vector3(0, 0, 0.6)).normalized()     # never aim through his own back
	var na := _aim.lerp(want_aim, clampf(dt * 20.0, 0, 1))
	_aim = na.normalized() if na.length() > 0.05 else want_aim
	var up_ref := (inv * Vector3.UP).normalized()
	# ---------------------------------------------------------------- body
	var ib := _bi("body"); var ir := _bi("root")
	var lr_body: Transform3D = _lr[ib]
	var amp := lerpf(0.13, 0.31, run) * mv
	var leg_l := 0.515
	var drop := (leg_l - sqrt(maxf(0.01, leg_l * leg_l - amp * amp))) + 0.012 + 0.02 * run
	var bob := (lerpf(0.018, 0.045, run) * absf(sin(_phase)) - drop) * mv + 0.006 * sin(t * 2.2) * (1.0 - mv)
	var sway := 0.022 * sin(_phase) * mv
	var lean_axis := Vector3.UP.cross(_md).normalized()
	var lean := (0.06 + 0.16 * run) * mv
	var twist := 0.14 * sin(_phase) * mv
	var roll := 0.06 * sin(_phase) * mv
	var bb := Basis.IDENTITY
	if lean > 0.001 and lean_axis.length() > 0.5: bb = Basis(lean_axis, lean)
	bb = bb * Basis(Vector3.UP, twist) * Basis(Vector3(0, 0, 1), roll)
	bb = bb * Basis(Vector3.RIGHT, -0.38 * hit_t) * Basis(Vector3.UP, 0.3 * hit_side * hit_t)
	bb = bb * Basis(Vector3.RIGHT, 0.18 * _jump_w)
	var body_pos := lr_body.origin + Vector3(sway, bob - 0.06 * _jump_w, 0)
	var root_g: Transform3D = _lr[ir] if ir >= 0 else Transform3D()
	if ir >= 0: sk.set_bone_pose_rotation(ir, _lr[ir].basis.get_rotation_quaternion()); sk.set_bone_pose_position(ir, _lr[ir].origin)
	var body_g := Transform3D(root_g.basis.orthonormalized() * bb * lr_body.basis.orthonormalized(), root_g * body_pos)
	sk.set_bone_pose_position(ib, root_g.affine_inverse() * body_g.origin)
	_set_rot(sk, ib, root_g.basis, body_g.basis)
	# ---------------------------------------------------------------- guns + arms
	var A := Basis.looking_at(_aim, up_ref if absf(_aim.dot(up_ref)) < 0.97 else Vector3(0, 0, -1))   # A.x = his right, -A.z = aim
	A = A.orthonormalized()
	var P := body_g * Vector3(0, 0.30, 0.03)
	var gsway := A * Vector3(0.012 * sin(_phase), 0.014 * sin(2.0 * _phase), 0.0) * mv
	if _dead_w > 0.01:
		var limp := _dead_w
		for s in [["R", -1.0], ["L", 1.0]]:
			var sh: Vector3 = body_g * (_lr[_bi("upperarm." + s[0])] as Transform3D).origin
			var tgt := sh + Vector3(float(s[1]) * 0.42, 0.22, -0.08)
			var tb := Basis(Vector3.UP, float(s[1]) * 1.2)
			_arm(sk, s[0], body_g, Transform3D(tb, tgt), Vector3(0, -1, -0.5))
	elif hold == "pistol":
		for k in 2:
			var s := 1.0 if k == 0 else -1.0
			var kk: float = kick[k]
			var gbs := Basis(A.x.normalized(), 0.55 * kk + 1.1 * rl) * A * Basis(Vector3(0, 0, 1), -0.12 * s)
			var pos := P + A * Vector3(0.38 * s, 0.04 + 0.03 * kk + 0.06 * rl, -0.44 + 0.08 * kk + 0.2 * rl) + gsway
			_arm(sk, "R" if k == 0 else "L", body_g, Transform3D(gbs, pos), A * Vector3(0.9 * s, -1.0, 0.25))
	else:
		var gl := float(GRIP.get(gun_node, 0.3))
		var kk: float = kick[0]
		var high := 0.1 if gun_node == "GUN_PodRocket" else 0.0
		var gbs := Basis(A.x.normalized(), 0.3 * kk + 0.35 * rl) * Basis(A.z.normalized(), 0.55 * rl) * A
		var pos := P + A * Vector3(0.26, -0.04 + high - 0.08 * rl + 0.015 * kk, -0.26 + 0.09 * kk + 0.04 * rl) + gsway
		var tr := Transform3D(gbs, pos)
		_arm(sk, "R", body_g, tr, A * Vector3(1.0, -1.2, 0.3))
		# left hand: foregrip / pump (pulled back after a shotgun shot), the magazine while reloading
		var iso := _bi("Socket_R")
		var lso: Transform3D = _lr[iso]
		var socket_g := Transform3D(gbs.orthonormalized() * lso.basis.orthonormalized().inverse(), Vector3.ZERO)
		socket_g.origin = pos - socket_g.basis * lso.origin
		socket_g = socket_g * lso
		var fg := Vector3(0, -0.035, -gl + (0.12 * pump if gun_node == "GUN_Legume12" else 0.0))
		var meta: Dictionary = PintoModel.gun_meta().get(gun_node, {})
		if rl > 0.0 and meta.has("mag"):
			var mg: Array = meta["mag"]
			fg = fg.lerp(Vector3(mg[0], mg[1] - 0.05, mg[2]), clampf(rl * 1.6, 0, 1))
		var lt := Transform3D(gbs * Basis(Vector3(0, 0, 1), 0.9), socket_g * (fg * gun_scale))
		_arm(sk, "L", body_g, lt, A * Vector3(-0.3, -1.0, 0.0))
	# ---------------------------------------------------------------- legs
	for s in [["R", 0.0, -1.0], ["L", PI, 1.0]]:
		var side: String = s[0]
		var it := _bi("thigh." + side)
		var hip: Vector3 = body_g * (_lr[it] as Transform3D).origin
		var u := fposmod(_phase + float(s[1]), TAU) / TAU
		var duty := lerpf(0.58, 0.42, run)
		var f := 0.0; var lift := 0.0
		if u < duty:
			f = lerpf(amp, -amp, u / duty)
		else:
			var q := (u - duty) / (1.0 - duty)
			f = lerpf(-amp, amp, 0.5 - 0.5 * cos(PI * q))
			lift = lerpf(0.08, 0.2, run) * mv * sin(PI * q)
		var base_x: float = (_lr[it] as Transform3D).origin.x * 1.15
		var ground := Vector3(base_x, 0.125 + lift, 0.0) + _md * f
		ground.x += sway * 0.3
		var jump_t := hip + Vector3(0, -0.34 if side == "R" else -0.42, 0.12 if side == "R" else -0.02)
		var dive_t := hip + Vector3(float(s[2]) * 0.06, -0.48, -0.06)
		var dead_t := hip + Vector3(float(s[2]) * 0.1, -0.44, 0.1 if side == "R" else -0.05)
		var ankle := ground.lerp(jump_t, _jump_w).lerp(dive_t, _dive_w).lerp(dead_t, _dead_w)
		var ifo := _bi("foot." + side)
		var rest_fg := sk.get_bone_global_rest(ifo).basis.orthonormalized()
		var foot_b := rest_fg
		if lift > 0.001: foot_b = Basis(Vector3.RIGHT, -0.5 * lift / 0.2) * rest_fg
		if _dive_w > 0.01 or _jump_w > 0.01:
			foot_b = foot_b.slerp(body_g.basis.orthonormalized() * Basis(Vector3.RIGHT, -0.6) * rest_fg, maxf(_dive_w, _jump_w))
		_leg(sk, side, body_g, ankle, foot_b, Vector3(float(s[2]) * 0.12, 0.0, 1.0))
