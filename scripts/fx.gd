extends RefCounted
class_name FX
## Effects: blood, gibs, decals, tracers, sparks, shells, explosions.

static var root: Node3D
static var decals: Array = []
static var gib_list: Array = []
static var tex := {}
static var mats := {}
static var cam_shake := 0.0

static func t(n: String) -> Texture2D:
	if not tex.has(n): tex[n] = load("res://assets/fx/%s.png" % n)
	return tex[n]

static func _particle_mat(key: String, texname: String, col: Color, unshaded := true, additive := false) -> StandardMaterial3D:
	if mats.has(key): return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = t(texname); m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	if unshaded: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if additive: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats[key] = m
	return m

static func _burst(pos: Vector3, amount: int, mat: Material, size: float, vel: Vector2, life: float, grav: float, dir := Vector3.UP, spread := 180.0, colors: Gradient = null, scale_curve := true) -> CPUParticles3D:
	if root == null or amount <= 0: return null
	var p := CPUParticles3D.new()
	var q := QuadMesh.new(); q.size = Vector2(size, size); q.material = mat
	p.mesh = q
	p.amount = amount; p.one_shot = true; p.explosiveness = 0.95; p.lifetime = life
	p.direction = dir; p.spread = spread; p.initial_velocity_min = vel.x; p.initial_velocity_max = vel.y
	p.gravity = Vector3(0, -grav, 0); p.damping_min = 0.5; p.damping_max = 2.0
	p.scale_amount_min = 0.4; p.scale_amount_max = 1.3
	if scale_curve:
		var c := Curve.new(); c.add_point(Vector2(0, 0.6)); c.add_point(Vector2(0.2, 1.0)); c.add_point(Vector2(1, 0.3)); p.scale_amount_curve = c
	if colors: p.color_ramp = colors
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(p); p.global_position = pos; p.emitting = true
	var tm := root.get_tree().create_timer(life + 0.3, false)
	tm.timeout.connect(p.queue_free)
	return p

# ---------------------------------------------------------------- blood & gore (cartoon "Killer Bean" style)
static var splats: Array = []
const MAX_SPLATS := 140
const SPLAT_LIFE := 45.0

static func _blood_drop_mat() -> StandardMaterial3D:
	if mats.has("blood_drop"): return mats["blood_drop"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1); m.vertex_color_use_as_albedo = true
	m.roughness = 0.4; m.metallic_specular = 0.35
	m.emission_enabled = true; m.emission = Color(0.16, 0.0, 0.01)
	mats["blood_drop"] = m
	return m

static func _drop_mesh(key: String, rad: float, length: float) -> Mesh:
	if mats.has("mesh_" + key): return mats["mesh_" + key]
	var s := SphereMesh.new(); s.radius = rad; s.height = length; s.radial_segments = 6; s.rings = 3
	s.material = _blood_drop_mat()
	mats["mesh_" + key] = s
	return s

static func _blood_grad(alpha_end := 1.0) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(0.62, 0.02, 0.03, 1)); g.add_point(0.5, Color(0.45, 0.0, 0.02, 1))
	g.set_color(g.get_point_count() - 1, Color(0.3, 0.0, 0.01, alpha_end))
	return g

## Streaky droplets: elongated wet blobs aligned to their velocity, falling with gravity.
static func blood_spray(pos: Vector3, dir: Vector3, amount: int, vel: Vector2, spread: float, size := 1.0, life := 1.1, stream := 0.0) -> CPUParticles3D:
	if root == null or amount <= 0: return null
	var p := CPUParticles3D.new()
	p.mesh = _drop_mesh("streak", 0.024, 0.22) if size < 1.4 else _drop_mesh("blob", 0.045, 0.24)
	p.particle_flag_align_y = true
	p.amount = amount; p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.92 if stream <= 0.0 else 0.0
	if stream > 0.0: p.lifetime = life; p.preprocess = 0.0
	p.direction = dir.normalized() if dir.length() > 0.01 else Vector3.UP
	p.spread = spread
	p.initial_velocity_min = vel.x; p.initial_velocity_max = vel.y
	p.gravity = Vector3(0, -13.0, 0)
	p.damping_min = 0.2; p.damping_max = 1.2
	p.scale_amount_min = 0.55 * size; p.scale_amount_max = 1.5 * size
	var c := Curve.new(); c.add_point(Vector2(0, 0.7)); c.add_point(Vector2(0.15, 1.0)); c.add_point(Vector2(0.8, 0.8)); c.add_point(Vector2(1, 0.0)); p.scale_amount_curve = c
	p.color_ramp = _blood_grad()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.06 * size
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(p); p.global_position = pos; p.emitting = true
	var tm := p.create_tween()
	if stream > 0.0:
		# a gushing jet (emits continuously for stream seconds)
		p.one_shot = false
		tm.tween_interval(stream); tm.tween_property(p, "emitting", false, 0.0)
	tm.tween_interval(life + 0.4); tm.tween_callback(p.queue_free)
	return p

## Soft billboard mist puff (dark red, expands and fades, not glowing).
static func blood_mist(pos: Vector3, dir: Vector3, amount: int, size: float, life := 0.7) -> void:
	var g := Gradient.new(); g.set_color(0, Color(0.36, 0.01, 0.02, 0.6)); g.add_point(0.4, Color(0.26, 0.0, 0.01, 0.35)); g.set_color(g.get_point_count() - 1, Color(0.25, 0.0, 0.0, 0.0))
	var p := _burst(pos, amount, _particle_mat("bloodmist2", "blood_mist", Color(1, 1, 1), true), size, Vector2(0.4, 1.8), life, 0.6, dir, 70.0, g, false)
	if p:
		var c := Curve.new(); c.add_point(Vector2(0, 0.45)); c.add_point(Vector2(1, 1.6)); p.scale_amount_curve = c

static func blood_hit(pos: Vector3, dir: Vector3) -> void:
	var g := Game.gore_level()
	if g <= 0.01:
		_burst(pos, 4, _particle_mat("puff", "smoke", Color(0.9, 0.85, 0.7, 0.5)), 0.2, Vector2(0.5, 1.5), 0.4, 0.0)
		return
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	# exit spray out the back plus a smaller back-spatter toward the shooter
	blood_spray(pos, (d + Vector3.UP * 0.35), int(16 * g), Vector2(2.5, 6.5), 28.0, 1.0, 0.9)
	blood_spray(pos, (-d + Vector3.UP * 0.5), int(6 * g), Vector2(1.5, 3.5), 40.0, 0.8, 0.7)
	if randf() < 0.5 * g: blood_spray(pos, d + Vector3.UP * 0.2, 2, Vector2(2, 4), 20.0, 1.6, 0.9)
	blood_mist(pos, d, int(2 + 2 * g), 0.35, 0.5)
	if randf() < 0.35: Sfx.play3d("splat3", pos, -8.0, 0.2)
	# wall splatter behind the target and drips on the floor
	_splat_ray(pos, d, 3.5, randf_range(0.5, 0.9) * (0.8 + 0.2 * g), true)
	if randf() < 0.7 * g: _splat_ray(pos + d * randf_range(0.3, 1.2), Vector3.DOWN, 3.0, randf_range(0.35, 0.7), false)

static func blood_burst(pos: Vector3, power := 1.0) -> void:
	var g := Game.gore_level()
	if g <= 0.01:
		_burst(pos, 26, _particle_mat("puff", "smoke", Color(0.9, 0.85, 0.7, 0.6)), 0.6, Vector2(1.0, 3.0), 0.9, 0.0)
		_burst(pos, 30, _particle_mat("confetti", "soft_dot", Color(1, 0.85, 0.4)), 0.08, Vector2(3, 7), 1.2, 9.8)
		return
	var gp: float = min(g * power, 3.5)
	# the pop: hundreds of streaky droplets in every direction, big blobs, a mist cloud
	blood_spray(pos, Vector3.UP, int(110 * gp), Vector2(3.5, 11.0), 180.0, 1.0, 1.4)
	blood_spray(pos, Vector3.UP, int(30 * gp), Vector2(2.0, 6.5), 120.0, 1.7, 1.3)
	blood_mist(pos, Vector3.UP, int(8 + 6 * g), 0.9 * power, 1.1)
	# gushing jets out of the stump for a moment (classic over-the-top fountain)
	for i in int(2 + g):
		var jd := Vector3(randf_range(-1, 1), randf_range(0.8, 1.6), randf_range(-1, 1)).normalized()
		blood_spray(pos + Vector3.UP * 0.2 * power, jd, int(40 * min(g, 2.0)), Vector2(4.0, 7.0), 9.0, 0.9, 1.0, 0.6 + 0.2 * g)
	# ring of splats on the floor and walls + a pool under the body
	_splat_ray(pos, Vector3.DOWN, 3.5, randf_range(1.6, 2.2) * power * (0.8 + 0.2 * min(g, 2.0)), false, "blood_pool", true)
	var n := int(5 + 6 * min(g, 2.0))
	for i in n:
		var a := randf() * TAU
		var hd := Vector3(cos(a), randf_range(-0.9, 0.15), sin(a)).normalized()
		_splat_ray(pos, hd, 3.0 + 2.0 * min(g, 2.0), randf_range(0.8, 1.6) * power, true)

## Raycast and leave a splat on whatever is hit (floor, wall, crate).
static func _splat_ray(from: Vector3, dir: Vector3, reach: float, size: float, directional: bool, texname := "", grow := false) -> void:
	if root == null or not root.is_inside_tree(): return
	var space := root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * reach)
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	if hit.is_empty(): return
	var tn := texname
	if tn == "":
		var wall: bool = abs(hit.normal.y) < 0.6
		tn = ("blood_streak_%d" % (randi() % 2)) if (wall and directional and randf() < 0.6) else ("blood_splat_%d" % (randi() % 4))
	splat(hit.position, hit.normal, tn, size, dir, grow)

static func splat_near(pos: Vector3, size: float, reach: float) -> void:
	_splat_ray(pos, Vector3.DOWN, reach, size, false)

static func _splat_mat(texname: String) -> StandardMaterial3D:
	var key := "splat_" + texname
	if mats.has(key): return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = t(texname)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.roughness = 0.55; m.metallic_specular = 0.25
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	if texname.begins_with("bullet") or texname == "scorch":
		m.roughness = 0.9; m.metallic_specular = 0.2
	m.render_priority = -1
	mats[key] = m
	return m

## Flat textured quad laid on the surface. (Real Decal nodes are capped at 8 per mesh on the Mobile renderer,
## which made floors lose their blood, so splats are cheap alpha quads instead.)
static func splat(pos: Vector3, normal: Vector3, texname: String, size: float, along := Vector3.ZERO, grow := false) -> void:
	if root == null: return
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(size, size); pm.material = _splat_mat(texname)
	mi.mesh = pm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var up := normal.normalized()
	var x: Vector3
	var a := along - up * along.dot(up)
	if a.length() > 0.05 and texname.begins_with("blood_streak"):
		x = a.normalized()   # streak points the way the blood was flying
	else:
		x = up.cross(Vector3(0.3, 0.1, 1).normalized())
		if x.length() < 0.01: x = up.cross(Vector3.RIGHT)
		x = x.normalized().rotated(up, randf() * TAU)
	var z := x.cross(up).normalized()
	x = up.cross(z).normalized()
	var off := 0.012 + 0.002 * float(splats.size() % 6)
	mi.global_transform = Transform3D(Basis(x, up, z), pos + up * off)
	if grow:
		mi.scale = Vector3(0.15, 1, 0.15)
		var tw := mi.create_tween(); tw.tween_property(mi, "scale", Vector3.ONE, 2.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	else:
		mi.scale = Vector3(0.5, 1, 0.5)
		var tw2 := mi.create_tween(); tw2.tween_property(mi, "scale", Vector3.ONE, 0.08)
	splats.append(mi)
	var tw3 := mi.create_tween(); tw3.tween_interval(SPLAT_LIFE + randf() * 10.0)
	tw3.tween_property(mi, "transparency", 1.0, 3.0); tw3.tween_callback(mi.queue_free)
	while splats.size() > MAX_SPLATS:
		var o = splats.pop_front()
		if is_instance_valid(o): o.queue_free()

static func decal(pos: Vector3, normal: Vector3, texname: String, size: float, _col := Color.WHITE) -> void:
	splat(pos, normal, texname, size)

static func _meat_mat() -> StandardMaterial3D:
	if mats.has("meat"): return mats["meat"]
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.42, 0.03, 0.04); m.roughness = 0.45; m.metallic_specular = 0.3
	mats["meat"] = m
	return m

static func gibs(pos: Vector3, skin: Material, cloth: Material, scale := 1.0) -> void:
	if root == null: return
	var g := Game.gore_level()
	var n := int(7 + 7 * min(g, 2.0)) if g > 0.01 else 6
	for i in n:
		var b := RigidBody3D.new()
		b.collision_layer = 8; b.collision_mask = 1
		var mi := MeshInstance3D.new()
		var r := randf_range(0.05, 0.12) * scale
		if i % 4 == 0 and cloth:
			var bm := BoxMesh.new(); bm.size = Vector3(r * 2.2, r * 0.5, r * 1.6); bm.material = cloth; mi.mesh = bm
		else:
			# torn bean-skin shells and red meaty chunks
			var sm := SphereMesh.new(); sm.radius = r; sm.height = r * randf_range(1.0, 1.8); sm.radial_segments = 7; sm.rings = 4
			sm.material = skin if (i % 4 == 1 or g <= 0.01) else _meat_mat()
			if i % 4 == 1: sm.is_hemisphere = true
			mi.mesh = sm
			mi.scale = Vector3(randf_range(0.7, 1.3), randf_range(0.6, 1.2), randf_range(0.7, 1.3))
		b.add_child(mi)
		var cs := CollisionShape3D.new(); var sh := SphereShape3D.new(); sh.radius = r * 0.8; cs.shape = sh; b.add_child(cs)
		root.add_child(b)
		b.global_position = pos + Vector3(randf_range(-0.25, 0.25), randf_range(0.0, 0.5), randf_range(-0.25, 0.25)) * scale
		b.linear_velocity = Vector3(randf_range(-1, 1), randf_range(0.6, 1.5), randf_range(-1, 1)).normalized() * randf_range(4, 10)
		b.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
		gib_list.append(b)
		if g > 0.01:
			if i % 2 == 0:
				# droplets trailing behind the flying chunk
				var trail := CPUParticles3D.new(); trail.mesh = _drop_mesh("streak", 0.024, 0.22); trail.particle_flag_align_y = true
				trail.amount = 14; trail.lifetime = 0.6; trail.gravity = Vector3(0, -13, 0); trail.local_coords = false
				trail.initial_velocity_max = 0.4; trail.color_ramp = _blood_grad(); trail.scale_amount_min = 0.5; trail.scale_amount_max = 0.9
				trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				b.add_child(trail)
				var tt := trail.create_tween(); tt.tween_interval(1.1); tt.tween_property(trail, "emitting", false, 0.0)
			# chunk leaves a splat where it lands
			var land := b.create_tween(); land.tween_interval(randf_range(0.7, 1.2))
			land.tween_callback(func(): _splat_ray(b.global_position + Vector3.UP * 0.3, Vector3.DOWN, 1.2, randf_range(0.35, 0.7) * scale, false))
		var tm := b.create_tween(); tm.tween_interval(9.0 + randf() * 3.0); tm.tween_callback(b.queue_free)
	while gib_list.size() > 70:
		var o = gib_list.pop_front()
		if is_instance_valid(o): o.queue_free()


static func tracer(from: Vector3, to: Vector3, col := Color(1, 0.85, 0.5), width := 0.018) -> void:
	if root == null: return
	var len := from.distance_to(to)
	if len < 0.3: return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(width, width, min(len, 3.5))
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = col; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.material = m; mi.mesh = bm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.global_position = from
	mi.look_at(to, Vector3.UP if abs((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	var tw := mi.create_tween()
	var dur: float = clamp(len / 160.0, 0.04, 0.5)
	tw.tween_property(mi, "global_position", to, dur)
	tw.tween_callback(mi.queue_free)

static func sparks(pos: Vector3, normal: Vector3, metal := true) -> void:
	var grad := Gradient.new(); grad.set_color(0, Color(1, 0.9, 0.5, 1)); grad.set_color(1, Color(1, 0.4, 0.1, 0))
	_burst(pos, 10 if metal else 5, _particle_mat("spark", "soft_dot", Color(1, 0.8, 0.4), true, true), 0.045, Vector2(3, 8), 0.35, 9.8, normal, 50.0, grad, false)
	_burst(pos, 3, _particle_mat("dust", "smoke", Color(0.7, 0.66, 0.6, 0.5)), 0.3, Vector2(0.3, 0.8), 0.6, -0.2, normal, 30.0)
	decal(pos, normal, "bullet_hole", 0.12)

static func shell(pos: Vector3, right: Vector3, big := false) -> void:
	if root == null: return
	var b := RigidBody3D.new(); b.collision_layer = 8; b.collision_mask = 1
	var mi := MeshInstance3D.new(); var c := CylinderMesh.new()
	c.top_radius = 0.009 if not big else 0.014; c.bottom_radius = c.top_radius; c.height = 0.03 if not big else 0.06; c.radial_segments = 6; c.rings = 1
	if not mats.has("brass"):
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.85, 0.6, 0.2) if not big else Color(0.7, 0.1, 0.08); m.metallic = 0.9; m.roughness = 0.3; mats["brass"] = m
	c.material = mats["brass"]; mi.mesh = c; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b.add_child(mi)
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(0.02, 0.03, 0.02); cs.shape = sh; b.add_child(cs)
	root.add_child(b); b.global_position = pos
	b.linear_velocity = right * randf_range(1.5, 2.5) + Vector3.UP * randf_range(1.5, 2.6)
	b.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
	var tm := b.create_tween(); tm.tween_interval(0.45)
	tm.tween_callback(func(): Sfx.play3d("casing1" if randf() < 0.5 else "casing2", b.global_position, -14.0, 0.2))
	tm.tween_interval(3.5); tm.tween_callback(b.queue_free)

static func explosion(pos: Vector3, radius: float) -> void:
	if root == null: return
	var fire := Gradient.new(); fire.set_color(0, Color(1, 0.95, 0.7, 1)); fire.add_point(0.25, Color(1, 0.55, 0.1, 1)); fire.add_point(0.6, Color(0.35, 0.1, 0.03, 0.8)); fire.set_color(fire.get_point_count() - 1, Color(0.05, 0.05, 0.05, 0))
	_burst(pos, 40, _particle_mat("fire", "smoke", Color.WHITE, true, false), radius * 0.7, Vector2(2, 6), 0.9, -1.0, Vector3.UP, 180, fire)
	var smoke := Gradient.new(); smoke.set_color(0, Color(0.2, 0.18, 0.16, 0.9)); smoke.set_color(1, Color(0.3, 0.3, 0.3, 0))
	_burst(pos + Vector3.UP * 0.5, 24, _particle_mat("smoke", "smoke", Color.WHITE, false), radius * 1.1, Vector2(1, 3), 2.6, -0.6, Vector3.UP, 120, smoke)
	sparks(pos + Vector3.UP * 0.3, Vector3.UP)
	_burst(pos, 40, _particle_mat("spark", "soft_dot", Color(1, 0.8, 0.4), true, true), 0.06, Vector2(6, 16), 0.9, 9.8, Vector3.UP, 180)
	var l := OmniLight3D.new(); l.light_color = Color(1, 0.6, 0.25); l.omni_range = radius * 3.0; l.light_energy = 8.0; root.add_child(l); l.global_position = pos + Vector3.UP
	var tw := l.create_tween(); tw.tween_property(l, "light_energy", 0.0, 0.6); tw.tween_callback(l.queue_free)
	var space := root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 2.0); q.collision_mask = 1
	var hit := space.intersect_ray(q)
	if hit: decal(hit.position, hit.normal, "scorch", radius * 1.6)
	Sfx.play3d("explosion_big" if radius > 3.0 else "grenade_expl", pos, 6.0, 0.1)
	Sfx.play3d("explosion", pos, -2.0, 0.15)
	cam_shake = max(cam_shake, 0.6)
