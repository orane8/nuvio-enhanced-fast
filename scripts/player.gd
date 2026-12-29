extends CharacterBody3D
class_name Player
## Agent Pinto: third-person controller, dual-wield / rifle shooting, dive with slow motion, bullet time, grenades.

signal died
var level: Node
var pinto: PintoModel
var pivot: Node3D
var pitch_node: Node3D
var arm: Node3D
var cam: Camera3D
var yaw := 0.0
var pitch := -0.08
var hp := 100.0
var max_hp := 100.0
var regen_wait := 0.0
var weapons: Array = []
var widx := 0
var ammo := {}      # id -> [mag, reserve]
var stats := {}
var cooldown := 0.0
var reload_t := 0.0
var shot_i := 0
var grenades := 3
var diving := 0.0
var dive_dir := Vector3.ZERO
var slow_t := 0.0
var bt_meter := 100.0
var bt_active := false
var step_t := 0.0
var recoil_kick := 0.0
var spread_bloom := 0.0
var dead := false
var shots_fired := 0
var shots_hit := 0
var model_tilt := Vector3.ZERO
var last_dmg_dir := Vector3.ZERO
var hurt_flash := 0.0
var aim_point := Vector3.ZERO
const CAM_SIDE := 1.0     # over the right shoulder
const CAM_UP := 0.05
const CAM_DIST := 2.75
var cam_probe: SphereShape3D
var cam_len := CAM_DIST
var cam_side := CAM_SIDE
var cam_rise := 0.0
var cam_excl: Array = []
var cam_excl_ready := false

func _ready() -> void:
	collision_layer = 2; collision_mask = 1 | 4
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.36; cap.height = 1.5; cs.shape = cap; cs.position.y = 0.75; add_child(cs)
	pinto = PintoModel.new(); add_child(pinto)
	pinto.enable_tree()
	pinto.apply_outfit(Game.data["wardrobe"])
	pivot = Node3D.new(); pivot.top_level = true; add_child(pivot)
	pitch_node = Node3D.new(); pivot.add_child(pitch_node); pitch_node.position = Vector3(0, 1.45, 0)
	# over-the-shoulder rig: the camera position is solved by sphere casts in _update_cam (see _cam_cast)
	arm = Node3D.new(); pitch_node.add_child(arm)
	cam_probe = SphereShape3D.new(); cam_probe.radius = 0.22
	cam = Camera3D.new(); arm.add_child(cam); cam.current = true; cam.near = 0.03; cam.far = 1500.0; cam.fov = float(Game.dev["fov"])
	weapons = []
	for w in Game.WEAPON_ORDER:
		if Game.is_owned(w): weapons.append(w)
	for w in weapons:
		var s := Game.weapon_stats(w); ammo[w] = [s["mag"], s["reserve"]]
	equip(0)

func equip(i: int) -> void:
	widx = (i + weapons.size()) % weapons.size()
	var id: String = weapons[widx]
	stats = Game.weapon_stats(id)
	pinto.set_weapon(id, Game.data["attachments"][id])
	pinto.anim_reload_cancel()
	reload_t = 0.0; cooldown = 0.25
	Sfx.play("reload_pistol" if stats["hold"] == "pistol" else "reload_rifle", -8.0, 0.05, 1.6)
	if level and level.hud: level.hud.on_weapon_changed()

func cur_id() -> String:
	return weapons[widx]

func _unhandled_input(e: InputEvent) -> void:
	if dead: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(e.relative * 0.0022 * float(Game.data["settings"]["sens"]))
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not DisplayServer.is_touchscreen_available() and Game.capture_mode == "":
		if level and level.hud and not level.hud.any_menu_open(): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _look(d: Vector2) -> void:
	var inv := -1.0 if Game.data["settings"]["invert_y"] else 1.0
	var zoom := 0.55 if stats.get("zoom", false) else 1.0
	yaw -= d.x * zoom
	pitch = clamp(pitch - d.y * inv * zoom, -1.1, 0.9)

func take_damage(amount: float, from: Vector3) -> void:
	if dead or Game.dev["god"]: return
	if diving > 0.0: amount *= 0.5
	hp -= amount; regen_wait = 4.0; hurt_flash = 1.0
	last_dmg_dir = (from - global_position).normalized()
	FX.blood_hit(global_position + Vector3(0, 1.0, 0), -last_dmg_dir)
	Sfx.play("flesh_hit", -6.0)
	pinto.anim_hit()
	if hp <= 0.0:
		hp = 0.0; dead = true
		Game.slowmo = 0.3
		FX.blood_burst(global_position + Vector3(0, 0.9, 0), 0.6)
		pinto.visible = true
		pinto.anim_die(0)
		emit_signal("died")

func _physics_process(delta: float) -> void:
	var rd: float = delta / max(Engine.time_scale, 0.05)   # real-time delta for camera & input feel
	if dead:
		velocity.y -= 14.0 * delta; move_and_slide(); _update_cam(rd); return
	var bot: Dictionary = Game.bot
	# ---------------- look
	var look := Vector2.ZERO
	var rs := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if rs.length() > 0.15: look += rs * 2.6 * rd
	var tl: Vector2 = Game.touch["look"]
	if tl != Vector2.ZERO:
		look += tl * 0.0045 * float(Game.data["settings"]["sens"]); Game.touch["look"] = Vector2.ZERO
	if look != Vector2.ZERO: _look(look)
	if bot.has("aim_at") and bot["aim_at"] is Vector3:
		var to: Vector3 = bot["aim_at"] - (global_position + Vector3(0, 1.45, 0))
		var ty := atan2(-to.x, -to.z); var tp := atan2(to.y, Vector2(to.x, to.z).length()) + 0.06
		var k: float = clamp(rd * float(bot.get("aim_speed", 6.0)), 0.0, 1.0)
		yaw = lerp_angle(yaw, ty, k); pitch = lerp(pitch, tp, k)
	elif bot.has("yaw"):
		yaw = lerp_angle(yaw, float(bot["yaw"]), clamp(rd * 3.0, 0, 1))
	# ---------------- move
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var tm: Vector2 = Game.touch["move"]
	if tm.length() > 0.1: mv = tm
	if bot.has("move"): mv = bot["move"]
	var basis_y := Basis(Vector3.UP, yaw)
	var wish := basis_y * Vector3(mv.x, 0, mv.y)
	if wish.length() > 1.0: wish = wish.normalized()
	var speed := 5.4 * float(Game.dev["player_speed"])
	if diving > 0.0:
		diving -= delta
		velocity.x = dive_dir.x * 8.5; velocity.z = dive_dir.z * 8.5
		if is_on_floor() and diving < 0.35: diving = 0.0
		if diving <= 0.0: _end_dive()
	else:
		var tgt := wish * speed
		var acc := 14.0 if is_on_floor() else 4.0
		velocity.x = move_toward(velocity.x, tgt.x, acc * speed * delta)
		velocity.z = move_toward(velocity.z, tgt.z, acc * speed * delta)
	velocity.y -= 14.0 * delta
	if (Input.is_action_just_pressed("jump") or Game.consume("jump")) and is_on_floor() and diving <= 0.0:
		velocity.y = 5.6 * float(Game.dev["jump"]); Sfx.play("jump_grunt", -10.0)
	if (Input.is_action_just_pressed("dive") or Game.consume("dive")) and diving <= 0.0:
		_start_dive(wish)
	move_and_slide()
	# ---------------- bullet time
	if Input.is_action_just_pressed("bullet_time") or Game.consume("bullet_time"):
		bt_active = not bt_active and bt_meter > 10.0
		if bt_active: Sfx.play("slowmo2", -4.0)
	if bt_active:
		bt_meter -= 22.0 * rd
		if bt_meter <= 0.0: bt_active = false
	else:
		bt_meter = min(100.0, bt_meter + 3.0 * rd)
	if slow_t > 0.0: slow_t -= rd
	Game.slowmo = 0.3 if (diving > 0.0 or slow_t > 0.0) else (0.4 if bt_active else 1.0)
	if level and level.killcam_t > 0.0: Game.slowmo = min(Game.slowmo, 0.25)
	# ---------------- weapons
	if Input.is_action_just_pressed("switch") or Game.consume("switch"): equip(widx + 1)
	if bot.has("weapon") and bot["weapon"] != cur_id() and bot["weapon"] in weapons: equip(weapons.find(bot["weapon"]))
	if Input.is_action_just_pressed("reload") or Game.consume("reload"): _start_reload()
	if Input.is_action_just_pressed("grenade") or Game.consume("grenade"): _throw_grenade()
	cooldown -= delta
	if reload_t > 0.0:
		reload_t -= delta
		if reload_t <= 0.0: _finish_reload()
	var firing := Input.is_action_pressed("fire") or bool(Game.touch["fire"]) or bool(bot.get("fire", false))
	if firing and Game.data["settings"]["aim_assist"] and (bool(Game.touch["fire"])): _aim_assist(rd)
	if firing and cooldown <= 0.0 and reload_t <= 0.0: _fire()
	spread_bloom = move_toward(spread_bloom, 0.0, 6.0 * delta)
	# regen
	regen_wait -= delta
	if regen_wait <= 0.0 and hp < max_hp: hp = min(max_hp, hp + 9.0 * delta)
	hurt_flash = max(0.0, hurt_flash - rd * 1.5)
	# ---------------- model + anim
	var hv := Vector2(velocity.x, velocity.z)
	var face := Basis(Vector3.UP, yaw)
	if diving > 0.0:
		var local := face.inverse() * dive_dir
		var axis := Vector3.UP.cross(local).normalized()
		if axis.length() < 0.1: axis = Vector3.RIGHT
		model_tilt = model_tilt.lerp(axis * deg_to_rad(72.0), clamp(delta * 12.0, 0, 1))
	else:
		model_tilt = model_tilt.lerp(Vector3.ZERO, clamp(delta * 10.0, 0, 1))
	var tilt_b := Basis.IDENTITY
	if model_tilt.length() > 0.001: tilt_b = Basis(model_tilt.normalized(), model_tilt.length())
	pinto.transform.basis = face * tilt_b * Basis(Vector3.RIGHT, -recoil_kick * 0.05)
	pinto.position.y = 0.55 * (model_tilt.length() / deg_to_rad(72.0)) * 0.6
	recoil_kick = move_toward(recoil_kick, 0.0, delta * 8.0)
	var air := "dive" if diving > 0.0 else ("jump" if not is_on_floor() else "ground")
	var back := false; var leg_yaw := 0.0
	if hv.length() > 0.3:
		var fwd := face * Vector3.FORWARD
		var d := Vector3(velocity.x, 0, velocity.z).normalized()
		var ang := atan2(fwd.cross(d).y, fwd.dot(d))
		back = absf(ang) > PI * 0.6
		leg_yaw = wrapf(ang + PI, -PI, PI) if back else ang
		if is_on_floor() and diving <= 0.0 and hv.length() > 0.6:
			step_t -= delta
			if step_t <= 0.0:
				step_t = clampf(1.6 / maxf(hv.length(), 1.0), 0.22, 0.45); Sfx.play3d("footstep_%d" % (randi() % 5), global_position, -14.0, 0.1)
	pinto.locomote(hv.length() if air == "ground" else 0.0, back, air, leg_yaw if air == "ground" else 0.0)
	# the guns aim where the crosshair is (a point 25 m down the camera ray)
	var aim_tgt := cam.global_position - cam.global_transform.basis.z * 25.0
	pinto.set_aim_world(aim_tgt - (global_position + Vector3(0, 1.0, 0)))
	for lb in pinto.laser_beams: lb.visible = true
	_update_cam(rd)

func _update_cam(rd: float) -> void:
	pivot.global_position = global_position
	pivot.rotation.y = yaw
	pitch_node.rotation.x = pitch + recoil_kick * 0.012
	var target_fov := float(Game.dev["fov"])
	if stats.get("zoom", false) and (Input.is_action_pressed("fire") or bool(Game.touch["fire"]) or bool(Game.bot.get("fire", false))): target_fov *= 0.62
	if Game.slowmo < 0.9: target_fov *= 0.94
	cam.fov = lerp(cam.fov, target_fov, clamp(rd * 8.0, 0, 1))
	var shake := FX.cam_shake
	if shake > 0.0:
		cam.h_offset = randf_range(-1, 1) * shake * 0.15; cam.v_offset = randf_range(-1, 1) * shake * 0.15
		FX.cam_shake = max(0.0, shake - rd * 2.0)
	else:
		cam.h_offset = 0.0; cam.v_offset = 0.0
	# camera collision: head -> shoulder, then shoulder -> back, both as sphere casts against the level, so the
	# camera never ends up inside crates, containers, AC units or walls; pulls in instantly, eases back out
	var space := get_world_3d().direct_space_state
	if not cam_excl_ready and level and level.get("geo") != null:
		# invisible stage boundaries (docks pier edge etc.) stop the player but not the camera
		cam_excl_ready = true
		for sb in level.geo.get_children():
			if sb is StaticBody3D:
				for c in sb.get_children():
					if c is MeshInstance3D and not c.visible: cam_excl.append(sb.get_rid()); break
	var head := pitch_node.global_position
	var b := pitch_node.global_transform.basis
	var want_side := maxf(0.0, _cam_cast(space, head, head + b * Vector3(CAM_SIDE, CAM_UP, 0)).distance_to(head) - 0.06) / Vector2(CAM_SIDE, CAM_UP).length()
	cam_side = want_side if want_side < cam_side else lerpf(cam_side, want_side, clampf(rd * 5.0, 0, 1))
	var sh := head + b * Vector3(CAM_SIDE, CAM_UP, 0) * cam_side
	var dist := (2.3 if diving > 0.0 else CAM_DIST)
	var want_len := _cam_cast(space, sh, sh + b * Vector3(0, 0, dist)).distance_to(sh)
	# backed against a wall: rise up and look down over his shoulder instead of ending up inside his head
	var want_rise := 0.0
	if want_len < 1.3:
		var up_pt := _cam_cast(space, sh, sh + Vector3(0, 1.1, 0))
		var up_len := _cam_cast(space, up_pt, up_pt + b * Vector3(0, 0, dist)).distance_to(up_pt)
		if up_len > want_len + 0.3:
			want_rise = up_pt.y - sh.y; want_len = up_len
	cam_rise = lerpf(cam_rise, want_rise, clampf(rd * 6.0, 0, 1))
	cam_len = want_len if want_len < cam_len else lerpf(cam_len, want_len, clampf(rd * 5.0, 0, 1))
	var sh2 := sh + Vector3(0, cam_rise, 0)
	cam.global_position = _cam_cast(space, sh, sh2) + b * Vector3(0, 0, cam_len) if cam_rise > 0.01 else sh + b * Vector3(0, 0, cam_len)
	cam.rotation.x = -atan2(cam_rise, maxf(cam_len, 0.3)) * 0.8
	var close := cam.global_position.distance_to(head) < 0.3
	if pinto.visible == close and not dead: pinto.visible = not close

func _cam_cast(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Vector3:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cam_probe; q.transform = Transform3D(Basis(), from); q.motion = to - from
	q.collision_mask = 1; q.exclude = [get_rid()] + cam_excl
	var r := space.cast_motion(q)
	if r.is_empty(): return to
	return from + (to - from) * r[0]

func _start_dive(wish: Vector3) -> void:
	if not is_on_floor() and diving > 0.0: return
	dive_dir = wish.normalized() if wish.length() > 0.2 else Basis(Vector3.UP, yaw) * Vector3.LEFT
	diving = 0.75; velocity.y = 4.2
	Sfx.play("slowmo_in", -3.0); Sfx.play("throw_whoosh", -6.0, 0.1, 0.7)

func _end_dive() -> void:
	diving = 0.0; slow_t = 0.25
	Sfx.play3d("body_fall", global_position, -6.0)

func _start_reload() -> void:
	var id := cur_id()
	var a: Array = ammo[id]
	if reload_t > 0.0 or a[0] >= stats["mag"] or (a[1] <= 0 and not Game.dev["unlimited_ammo"]): return
	reload_t = stats["reload"]
	pinto.anim_reload(reload_t)
	Sfx.play(stats["reload_sound"], -3.0, 0.03)

func _finish_reload() -> void:
	var id := cur_id()
	var a: Array = ammo[id]
	var need: int = int(stats["mag"]) - int(a[0])
	if Game.dev["unlimited_ammo"]: a[0] = stats["mag"]; return
	var take: int = min(need, int(a[1]))
	a[0] += take; a[1] -= take

func _aim_assist(rd: float) -> void:
	if level == null: return
	var best = null; var best_ang := deg_to_rad(7.0)
	var fwd := -cam.global_transform.basis.z
	for e in level.enemies:
		if not is_instance_valid(e) or e.dead: continue
		var to: Vector3 = (e.global_position + Vector3(0, 0.9 * e.scale_f, 0)) - cam.global_position
		var ang := fwd.angle_to(to)
		if ang < best_ang: best_ang = ang; best = e
	if best:
		var to2: Vector3 = (best.global_position + Vector3(0, 0.9 * best.scale_f, 0)) - (global_position + Vector3(0, 1.45, 0))
		yaw = lerp_angle(yaw, atan2(-to2.x, -to2.z), clamp(rd * 5.0, 0, 1))

func _fire() -> void:
	var id := cur_id()
	var a: Array = ammo[id]
	if a[0] <= 0:
		if Game.dev["unlimited_ammo"]: a[0] = stats["mag"]
		elif a[1] > 0: _start_reload(); return
		else:
			cooldown = 0.3; Sfx.play("dry_fire", -4.0); return
	if not Game.dev["unlimited_ammo"]: a[0] -= 1
	cooldown = 1.0 / float(stats["rate"])
	shots_fired += 1
	# aim point from camera centre
	var space := get_world_3d().direct_space_state
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from + dir * 1.0, from + dir * 200.0); q.collision_mask = 1 | 4
	var hit := space.intersect_ray(q)
	aim_point = hit.position if hit else from + dir * 200.0
	var mi := shot_i % pinto.muzzles.size(); shot_i += 1
	var mpos := pinto.muzzle_pos(mi)
	pinto.flash(mi)
	pinto.anim_fire()
	recoil_kick = min(recoil_kick + float(stats["recoil"]), 6.0)
	pitch += deg_to_rad(float(stats["recoil"]) * 0.35)
	yaw += deg_to_rad(randf_range(-0.3, 0.3) * float(stats["recoil"]))
	var snd: String = stats["sound"]
	Sfx.play3d(snd, mpos, -9.0 if stats.get("suppressed", false) else 0.0, 0.07, 1.25 if stats.get("suppressed", false) else 1.0)
	if id != "podrocket": FX.shell(mpos - (Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.15)), Basis(Vector3.UP, yaw) * Vector3.RIGHT, id == "legume12")
	if stats.get("rocket", false):
		var r := Rocket.new(); r.owner_player = true; r.damage = float(stats["dmg"]) * float(Game.dev["damage"]); level.add_child(r)
		r.global_position = mpos; r.launch((aim_point - mpos).normalized())
		return
	var base_spread := float(stats["spread"]) + spread_bloom + (2.0 if not is_on_floor() else 0.0) + (0.8 if Vector2(velocity.x, velocity.z).length() > 1.0 else 0.0)
	spread_bloom = min(spread_bloom + float(stats["recoil"]) * 0.4, 4.0)
	var hit_any := false
	for p in int(stats["pellets"]):
		var d := (aim_point - mpos).normalized()
		var sp := deg_to_rad(base_spread * randf())
		var perp := d.cross(Vector3.UP).normalized().rotated(d, randf() * TAU)
		d = d.rotated(perp, sp)
		var q2 := PhysicsRayQueryParameters3D.create(mpos, mpos + d * float(stats["range"])); q2.collision_mask = 1 | 4
		q2.exclude = [get_rid()]
		var h := space.intersect_ray(q2)
		var end: Vector3 = h.position if h else mpos + d * float(stats["range"])
		if p < 3: FX.tracer(mpos, end, Color(1, 0.8, 0.45) if not stats.get("suppressed", false) else Color(0.8, 0.8, 0.7, 0.6))
		if h:
			var c = h.collider
			if c is Enemy or c is Destructible:
				var dmg := float(stats["dmg"]) * float(Game.dev["damage"])
				if Game.dev["one_hit"]: dmg = 99999.0
				var head := false
				if c is Enemy:
					head = h.position.y > c.global_position.y + 1.05 * c.scale_f
					if head: dmg *= 1.8
				c.take_damage(dmg, h.position, d, head)
				hit_any = true
			else:
				FX.sparks(h.position, h.normal)
				if randf() < 0.35: Sfx.play3d((["ricochet", "metal_hit"][randi() % 2]) if h.normal.y < 0.7 else "ground_hit", h.position, -10.0, 0.2)
	if hit_any:
		shots_hits_add()
		if level and level.hud: level.hud.hitmarker()

func shots_hits_add() -> void:
	shots_hit += 1

func _throw_grenade() -> void:
	if grenades <= 0 and not Game.dev["unlimited_ammo"]: return
	if not Game.dev["unlimited_ammo"]: grenades -= 1
	var g := Grenade.new(); level.add_child(g)
	var dir := (-cam.global_transform.basis.z + Vector3(0, 0.35, 0)).normalized()
	g.global_position = global_position + Vector3(0, 1.4, 0) + Basis(Vector3.UP, yaw) * Vector3(0.3, 0, -0.5)
	g.linear_velocity = dir * 13.0 + velocity * 0.5
	Sfx.play("throw_whoosh", -4.0)
