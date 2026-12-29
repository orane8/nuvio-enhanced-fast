extends CharacterBody3D
class_name Enemy
## Bean henchman: takes cover, flanks, chases and shoots. Explodes into blood and gibs on death.

const TYPES := {
	"thug": {"name": "Suit Thug", "hp": 70.0, "speed": 3.6, "weapon": "kernel9", "dual": false, "range": 11.0, "burst": 3, "dmg": 6.0, "inacc": 4.5, "scale": 1.0, "rof": 3.0,
		"outfit": {"bandana": "none", "vest_style": "suit", "eyes": "shades", "hat": "fedora", "hat_color": "black", "skin": "black", "earpiece": false}},
	"gunner": {"name": "Sprout Gunner", "hp": 80.0, "speed": 4.0, "weapon": "sprout", "dual": false, "range": 9.0, "burst": 6, "dmg": 4.0, "inacc": 6.0, "scale": 1.0, "rof": 9.0,
		"outfit": {"bandana": "black", "vest_style": "tactical", "vest_color": "urban", "eyes": "none", "hat": "cap", "hat_color": "red", "skin": "kidney", "earpiece": false, "bandolier": false}},
	"heavy": {"name": "Armored Heavy", "hp": 260.0, "speed": 2.6, "weapon": "legume12", "dual": false, "range": 7.0, "burst": 1, "dmg": 4.0, "inacc": 7.0, "scale": 1.25, "rof": 1.2, "pellets": 6,
		"outfit": {"bandana": "none", "vest_style": "plate", "vest_color": "black", "eyes": "shades", "hat": "helmet", "skin": "cocoa", "earpiece": false}},
	"sniper": {"name": "Longpod Sniper", "hp": 55.0, "speed": 3.2, "weapon": "longpod", "dual": false, "range": 22.0, "burst": 1, "dmg": 22.0, "inacc": 0.8, "scale": 1.0, "rof": 0.4, "laser": true,
		"outfit": {"bandana": "none", "vest_style": "tactical", "vest_color": "black", "eyes": "shades", "hat": "beret", "hat_color": "green", "skin": "lima", "earpiece": false}},
	"boss_garbanzo": {"name": "Big Garbanzo", "boss": true, "hp": 1500.0, "speed": 2.8, "weapon": "harvester", "dual": false, "range": 9.0, "burst": 8, "dmg": 5.0, "inacc": 5.0, "scale": 1.7, "rof": 8.0, "grenades": true,
		"outfit": {"bandana": "gold", "vest_style": "plate", "vest_color": "tan", "eyes": "shades", "hat": "none", "skin": "navy", "earpiece": true}},
	"boss_lima": {"name": "Lima the Sniper", "boss": true, "hp": 1100.0, "speed": 4.2, "weapon": "longpod", "dual": false, "range": 18.0, "burst": 1, "dmg": 26.0, "inacc": 0.7, "scale": 1.45, "rof": 0.7, "laser": true,
		"outfit": {"bandana": "none", "vest_style": "tactical", "vest_color": "navy", "eyes": "shades", "hat": "beret", "hat_color": "red", "skin": "lima", "earpiece": true}},
	"boss_kidney": {"name": "Captain Kidney", "boss": true, "hp": 1800.0, "speed": 2.6, "weapon": "podrocket", "dual": false, "range": 14.0, "burst": 1, "dmg": 30.0, "inacc": 3.0, "scale": 1.8, "rof": 0.45, "rocket": true,
		"outfit": {"bandana": "none", "vest_style": "suit", "eyes": "shades", "hat": "cap", "hat_color": "white", "skin": "kidney", "earpiece": true}},
}

signal killed(e, by_weapon)
var type := "thug"
var info := {}
var hp := 70.0
var max_hp := 70.0
var scale_f := 1.0
var dead := false
var pinto: PintoModel
var agent: NavigationAgent3D
var level: Node
var player: Player
var state := "advance"
var think_t := 0.0
var fire_t := 1.5
var burst_left := 0
var goal := Vector3.ZERO
var stagger := 0.0
var flank_side := 1.0
var laser: MeshInstance3D
var aim_lock := 0.0
var alert := false
var grenade_t := 6.0
var skin_mat: Material
var cloth_mat: Material
var last_dmg := 0.0

func setup(t: String, lv: Node) -> void:
	type = t; info = TYPES[t]; level = lv
	hp = float(info["hp"]) * (1.0 + 0.0); max_hp = hp
	scale_f = float(info["scale"])

func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4; collision_mask = 1 | 2 | 4
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = 0.36 * scale_f; cap.height = 1.5 * scale_f; cs.shape = cap; cs.position.y = 0.75 * scale_f; add_child(cs)
	pinto = PintoModel.new(); add_child(pinto); pinto.scale = Vector3.ONE * scale_f
	pinto.enable_tree()
	pinto.apply_outfit(info["outfit"])
	pinto.set_weapon(info["weapon"], {"laser": "laser" if info.get("laser", false) else "none", "paint": "midnight" if info.get("boss", false) else "factory"})
	agent = NavigationAgent3D.new(); agent.path_desired_distance = 0.6; agent.target_desired_distance = 0.8; agent.radius = 0.4 * scale_f; agent.height = 1.5 * scale_f
	add_child(agent)
	flank_side = 1.0 if randf() < 0.5 else -1.0
	fire_t = randf_range(1.0, 2.2)
	think_t = randf_range(0.0, 0.5)
	# materials used for gibs
	var base: MeshInstance3D = pinto.skel.get_node("Pinto_Base")
	for i in base.mesh.get_surface_count():
		var m = base.get_surface_override_material(i) if base.get_surface_override_material(i) else base.mesh.surface_get_material(i)
		if m and String(m.resource_name) == "PintoSkin": skin_mat = m
	var vest: MeshInstance3D = pinto.skel.get_node("Pinto_Vest")
	cloth_mat = vest.get_surface_override_material(1) if vest.get_surface_override_material(1) else vest.mesh.surface_get_material(1)
	if info.get("laser", false):
		laser = MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.008; cm.bottom_radius = 0.008; cm.height = 1.0; cm.radial_segments = 4
		var lm := StandardMaterial3D.new(); lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; lm.albedo_color = Color(1, 0.05, 0.05, 0.6); lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; cm.material = lm; laser.mesh = cm; laser.top_level = true; laser.visible = false
		laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(laser)

func _accuracy() -> float:
	return max(0.05, float(Game.dev["enemy_accuracy"]))

func _physics_process(delta: float) -> void:
	if dead: return
	if player == null or not is_instance_valid(player): player = level.player
	var ppos := player.global_position
	var to_p := ppos - global_position
	var dist := to_p.length()
	var los := _los()
	if los and dist < 40.0: alert = true
	think_t -= delta
	if think_t <= 0.0 and alert:
		think_t = randf_range(1.6, 3.2)
		_choose_goal(dist, los)
	# movement
	var spd := float(info["speed"])
	var mv := Vector3.ZERO
	if stagger > 0.0:
		stagger -= delta
	elif alert and global_position.distance_to(goal) > 0.9:
		agent.target_position = goal
		var nxt := agent.get_next_path_position()
		var d := nxt - global_position; d.y = 0
		if d.length() > 0.05: mv = d.normalized() * spd
	velocity.x = move_toward(velocity.x, mv.x, 20.0 * delta)
	velocity.z = move_toward(velocity.z, mv.z, 20.0 * delta)
	velocity.y -= 14.0 * delta
	move_and_slide()
	# facing: toward player when alert
	var face_dir := to_p if alert else (mv if mv.length() > 0.1 else -global_transform.basis.z)
	var yaw := atan2(-face_dir.x, -face_dir.z)
	pinto.rotation.y = lerp_angle(pinto.rotation.y, yaw, clamp(delta * 8.0, 0, 1))
	var tilt: float = stagger * 2.0
	pinto.rotation.x = -tilt * 0.35
	var hv := Vector2(velocity.x, velocity.z).length()
	var back := false; var leg_yaw := 0.0
	if hv > 0.3:
		var fwd := Vector3(sin(pinto.rotation.y), 0, cos(pinto.rotation.y)) * -1.0
		var dv := Vector3(velocity.x, 0, velocity.z).normalized()
		var ang := atan2(fwd.cross(dv).y, fwd.dot(dv))
		back = absf(ang) > PI * 0.6
		leg_yaw = wrapf(ang + PI, -PI, PI) if back else ang
	pinto.locomote(hv / scale_f, back, "ground", leg_yaw)
	if alert and player:
		var aim_from := global_position + Vector3(0, 1.0 * scale_f, 0)
		var aim_to := player.global_position + Vector3(0, 0.9, 0)
		pinto.set_aim_pitch(atan2(aim_to.y - aim_from.y, Vector2(aim_to.x - aim_from.x, aim_to.z - aim_from.z).length()))
	# shooting
	if not alert or player.dead: 
		if laser: laser.visible = false
		return
	fire_t -= delta
	if info.get("laser", false):
		_update_laser(los)
	if los and dist < float(info["range"]) * 2.2 and fire_t <= 0.0 and stagger <= 0.0:
		if info.get("laser", false) and aim_lock < 0.9:
			pass
		else:
			_shoot()
			burst_left -= 1
			if burst_left <= 0:
				burst_left = int(info["burst"]); fire_t = randf_range(1.1, 2.2) / max(_accuracy(), 0.5)
				aim_lock = 0.0
			else:
				fire_t = 1.0 / float(info["rof"])
	if info.get("grenades", false):
		grenade_t -= delta
		if grenade_t <= 0.0 and dist < 16.0 and los:
			grenade_t = randf_range(5.0, 8.0)
			var g := Grenade.new(); g.owner_player = false; g.damage = 45.0; level.add_child(g)
			g.global_position = global_position + Vector3(0, 1.8 * scale_f, 0)
			var flat := Vector3(to_p.x, 0, to_p.z)
			g.linear_velocity = flat / 1.1 + Vector3(0, 6.0, 0)
			Sfx.play3d("throw_whoosh", global_position, -2.0)

func _update_laser(los: bool) -> void:
	if not los:
		laser.visible = false; aim_lock = max(0.0, aim_lock - 0.05); return
	aim_lock = min(1.0, aim_lock + get_physics_process_delta_time() * 0.75 * _accuracy())
	var a := pinto.muzzle_pos(0)
	var b := player.global_position + Vector3(0, 0.9, 0)
	laser.visible = true
	var len := a.distance_to(b)
	laser.global_position = (a + b) * 0.5
	laser.look_at(b, Vector3.UP); laser.rotate_object_local(Vector3.RIGHT, PI / 2)
	laser.scale = Vector3(1, len, 1)

func _los() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.2 * scale_f, 0), player.global_position + Vector3(0, 1.0, 0))
	q.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _choose_goal(dist: float, los: bool) -> void:
	var ppos := player.global_position
	var pref := float(info["range"])
	var r := randf()
	if type.begins_with("boss") or type == "heavy":
		state = "chase"
	elif not los or dist > pref * 1.6:
		state = "chase" if r < 0.6 else "flank"
	elif dist < pref * 0.5:
		state = "cover"
	else:
		state = ["cover", "flank", "strafe"][randi() % 3]
	match state:
		"chase":
			goal = ppos + (global_position - ppos).normalized() * pref * 0.7
		"flank":
			var ang := atan2(global_position.z - ppos.z, global_position.x - ppos.x) + flank_side * randf_range(0.7, 1.3)
			goal = ppos + Vector3(cos(ang), 0, sin(ang)) * pref
			flank_side *= -1.0 if randf() < 0.3 else 1.0
		"cover":
			goal = _best_cover(ppos, pref)
		"strafe":
			var side := (ppos - global_position).cross(Vector3.UP).normalized()
			goal = global_position + side * randf_range(2.0, 4.0) * (1.0 if randf() < 0.5 else -1.0)
	goal = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, goal)

func _best_cover(ppos: Vector3, pref: float) -> Vector3:
	var best := global_position; var best_s := -1e9
	for c in level.cover_points:
		var cp: Vector3 = c
		var d_me := cp.distance_to(global_position)
		var d_p := cp.distance_to(ppos)
		if d_me > 14.0: continue
		var s: float = -absf(d_p - pref) - d_me * 0.4 + randf() * 2.0
		# prefer spots where an obstacle sits between cover point and player
		var q := PhysicsRayQueryParameters3D.create(cp + Vector3(0, 0.6, 0), ppos + Vector3(0, 0.6, 0)); q.collision_mask = 1
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty(): s += 4.0
		for e in level.enemies:
			if is_instance_valid(e) and e != self and e.goal.distance_to(cp) < 1.5: s -= 6.0
		if s > best_s: best_s = s; best = cp
	return best

func _shoot() -> void:
	var a := pinto.muzzle_pos(burst_left % max(1, pinto.muzzles.size()))
	pinto.flash(burst_left)
	pinto.anim_fire()
	var snd: String = Game.WEAPONS[info["weapon"]]["sound"]
	if snd == "pistol_shot" and randf() < 0.5: snd = "pistol_alt"
	elif snd == "smg_shot" and burst_left % 3 == 0: snd = "smg_burst_alt"
	Sfx.play3d(snd, a, -3.0 if not type.begins_with("boss") else 1.0, 0.1)
	if info.get("rocket", false):
		var r := Rocket.new(); r.owner_player = false; r.damage = float(info["dmg"]); r.speed = 18.0; level.add_child(r)
		r.global_position = a
		var tgt := player.global_position + Vector3(0, 0.6, 0) + player.velocity * 0.3
		r.launch((tgt - a).normalized())
		return
	var pellets := int(info.get("pellets", 1))
	var hit_once := false
	for i in pellets:
		var tgt := player.global_position + Vector3(0, randf_range(0.5, 1.3), 0)
		var inacc := float(info["inacc"]) / _accuracy()
		if player.diving > 0.0 or Game.slowmo < 0.9: inacc *= 2.2
		inacc += Vector2(player.velocity.x, player.velocity.z).length() * 0.6
		var d := (tgt - a).normalized()
		var perp := d.cross(Vector3.UP).normalized().rotated(d, randf() * TAU)
		d = d.rotated(perp, deg_to_rad(randf() * inacc))
		var q := PhysicsRayQueryParameters3D.create(a, a + d * 80.0); q.collision_mask = 1 | 2
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		var end: Vector3 = h.position if h else a + d * 80.0
		if i < 2: FX.tracer(a, end, Color(1, 0.55, 0.35))
		if h:
			if h.collider is Player:
				if not hit_once or pellets > 1: player.take_damage(float(info["dmg"]), global_position)
				hit_once = true
			else:
				FX.sparks(h.position, h.normal)
	if pellets == 1 and info["weapon"] != "longpod": FX.shell(a, global_transform.basis.x)

func take_damage(dmg: float, pos: Vector3, dir: Vector3, head := false) -> void:
	if dead: return
	alert = true
	hp -= dmg
	FX.blood_hit(pos, dir)
	Sfx.play3d("flesh_hit", pos, -2.0, 0.15)
	if not type.begins_with("boss") or dmg > 100.0: stagger = 0.18
	last_dmg = dmg
	if hp - 0.0 > 0.0: pinto.anim_hit()
	velocity += dir * (1.5 if not type.begins_with("boss") else 0.3)
	if hp <= 0.0: die(dir, head)

func die(dir: Vector3, head := false) -> void:
	dead = true
	# rockets / sniper rounds / huge hits still blow the bean apart; everything else falls down and stays
	var instant := last_dmg >= 150.0 and not type.begins_with("boss") or type.begins_with("boss") and last_dmg >= 400.0
	if laser: laser.visible = false
	_drop_guns(dir)
	emit_signal("killed", self, "")
	if instant:
		_burst(global_position + Vector3(0, 0.9 * scale_f, 0), head)
		queue_free(); return
	collision_layer = 0; collision_mask = 1
	pinto.anim_die_dir(dir if Vector3(dir.x, 0, dir.z).length() > 0.1 else pinto.global_transform.basis * Vector3(0, 0, 1))
	FX.blood_hit(global_position + Vector3(0, 0.9 * scale_f, 0), dir)
	if head:
		# headshot: the head pops in a spray of blood, the body still drops
		FX.blood_burst(global_position + Vector3(0, 1.2 * scale_f, 0), scale_f * 0.8)
		Sfx.play3d("splat_cartoon", global_position, 0.0, 0.1)
	Sfx.play3d("body_fall", global_position, -4.0, 0.1)
	var flat := Vector3(dir.x, 0, dir.z)
	var tw := create_tween(); tw.tween_property(self, "global_position", global_position + (flat.normalized() * 0.6 if flat.length() > 0.01 else Vector3.ZERO), 0.5).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.7, false).timeout
	if not is_instance_valid(self): return
	FX.blood_hit(global_position + Vector3(0, 0.15, 0), Vector3.UP)     # blood pool splash where he lands
	await get_tree().create_timer(3.6, false).timeout
	if not is_instance_valid(self): return
	await pinto.fade_out(1.2).finished
	if is_instance_valid(self): queue_free()

func _burst(center: Vector3, head: bool) -> void:
	FX.blood_burst(center, scale_f * (1.4 if head else 1.0))
	FX.gibs(center, skin_mat, cloth_mat, scale_f)
	Sfx.play3d("splat_cartoon", center, 2.0, 0.1)
	Sfx.play3d("rip_flesh", center, -2.0, 0.15)
	Sfx.play3d("squish", center, -4.0, 0.2)
	FX.cam_shake = max(FX.cam_shake, 0.25)

func _drop_guns(dir: Vector3) -> void:
	# weapon flies off as debris
	for g in pinto.guns:
		if g.get_child_count() == 0: continue
		var rb := RigidBody3D.new(); rb.collision_layer = 8; rb.collision_mask = 1
		var gm = g.get_child(0)
		gm.owner = null; g.remove_child(gm); rb.add_child(gm); gm.transform = Transform3D.IDENTITY
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(0.06, 0.12, 0.3); cs.shape = bs; rb.add_child(cs)
		level.add_child(rb); rb.global_transform = g.global_transform
		rb.linear_velocity = dir * 3.0 + Vector3(randf_range(-2, 2), 5.0, randf_range(-2, 2)); rb.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		var tm := rb.create_tween(); tm.tween_interval(8.0); tm.tween_callback(rb.queue_free)
