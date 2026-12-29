extends Node3D
class_name Level
## Builds a stage (warehouse / rooftop / docks) from Poly Haven CC0 props + PBR textures, runs waves, objectives, boss and results.

var stage_idx := 0
var stage: Dictionary
var player: Player
var hud: Node
var enemies: Array = []
var cover_points: Array = []
var spawn_points: Array = []
var nav: NavigationRegion3D
var geo: Node3D
var waves: Array = []
var wave_i := -1
var spawn_queue: Array = []
var spawn_t := 0.0
var phase := "intro"
var phase_t := 2.0
var time := 0.0
var kills := 0
var killcam_t := 0.0
var boss: Enemy
var jammers: Array = []
var zones: Array = []
var zone_i := 0
var finished := false
var mats := {}
var prop_cache := {}
var objective := ""
var demo_mode := false

func _init(idx := 0) -> void:
	stage_idx = idx
	stage = Game.STAGES[idx]

func _ready() -> void:
	add_to_group("level")
	FX.root = self
	FX.decals.clear(); FX.gib_list.clear(); FX.splats.clear()
	geo = Node3D.new(); geo.name = "Geometry"
	nav = NavigationRegion3D.new(); nav.name = "Nav"; add_child(nav); nav.add_child(geo)
	match stage["id"]:
		"warehouse": _build_warehouse()
		"rooftop": _build_rooftop()
		"docks": _build_docks()
	_bake_nav()
	player = Player.new(); player.level = self; add_child(player)
	player.global_position = spawn_player_at
	player.yaw = spawn_player_yaw
	player.died.connect(_on_player_died)
	hud = load("res://scripts/hud.gd").new(); hud.level = self; add_child(hud)
	_setup_waves()
	Sfx.play_music("music_action")
	hud.banner(stage["name"].to_upper(), stage["objective"])

var spawn_player_at := Vector3.ZERO
var world_env: Environment
var spawn_player_yaw := 0.0

# ------------------------------------------------------------------ materials & geometry helpers
func pbr(tex: String, scale := 0.5, tint := Color.WHITE, rough := 1.0, metal := 0.0) -> ORMMaterial3D:
	var key := "%s_%s_%s" % [tex, scale, tint]
	if mats.has(key): return mats[key]
	var base := "res://assets/textures/%s/%s_" % [tex, tex]
	var m := ORMMaterial3D.new()
	m.albedo_texture = load(base + "diff_1k.jpg"); m.albedo_color = tint
	m.normal_enabled = true; m.normal_texture = load(base + "nor_gl_1k.jpg"); m.normal_scale = 1.0
	m.orm_texture = load(base + "arm_1k.jpg")
	m.roughness = rough; m.metallic = metal
	m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3(scale, scale, scale); m.uv1_triplanar_sharpness = 4.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mats[key] = m
	return m

func flat(col: Color, rough := 0.6, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var key := "flat_%s_%s_%s_%s" % [col, rough, metal, emit]
	if mats.has(key): return mats[key]
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough; m.metallic = metal
	if emit > 0.0: m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = emit
	mats[key] = m
	return m

# Material Maker (procedural, exported with the "Godot 4 ORM" preset) PBR materials: res://assets/textures/mm/<name>/
func mm(tex: String, scale := 0.5, tint := Color.WHITE, rough := 1.0, metal := 0.0, nscale := 1.0) -> ORMMaterial3D:
	var key := "mm_%s_%s_%s" % [tex, scale, tint]
	if mats.has(key): return mats[key]
	var base := "res://assets/textures/mm/%s/%s_" % [tex, tex]
	var m := ORMMaterial3D.new()
	m.albedo_texture = load(base + "albedo.png"); m.albedo_color = tint
	m.normal_enabled = true; m.normal_texture = load(base + "normal.png"); m.normal_scale = nscale
	m.orm_texture = load(base + "orm.png")
	m.roughness = rough; m.metallic = metal
	m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3(scale, scale, scale); m.uv1_triplanar_sharpness = 4.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mats[key] = m
	return m

# Kingston skyline from OpenStreetMap (ODbL) footprints, built in Blender (Blosm-style extrusion) -> assets/city/kingston_<stage>.glb
func _add_city(which: String, night_glow: float) -> void:
	var ps: PackedScene = load("res://assets/city/kingston_%s.glb" % which)
	if ps == null: return
	var c: Node3D = ps.instantiate(); c.name = "KingstonSkyline"; add_child(c)
	var sm := ShaderMaterial.new(); sm.shader = load("res://scripts/city.gdshader")
	sm.set_shader_parameter("atlas", load("res://assets/city/city_atlas_albedo.png"))
	sm.set_shader_parameter("emis", load("res://assets/city/city_atlas_emission.png"))
	sm.set_shader_parameter("emit_strength", night_glow)
	sm.set_shader_parameter("brightness", 1.0 if night_glow <= 0.0 else 0.8)
	var stack: Array = [c]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			mi.material_override = sm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

func box(pos: Vector3, size: Vector3, mat: Material, collide := true, rot_y := 0.0, cover := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; bm.material = mat; mi.mesh = bm
	if collide:
		var sb := StaticBody3D.new(); sb.collision_layer = 1; geo.add_child(sb)
		sb.position = pos; sb.rotation.y = rot_y
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh; sb.add_child(cs)
		sb.add_child(mi)
	else:
		geo.add_child(mi); mi.position = pos; mi.rotation.y = rot_y
	if cover: _add_cover(pos, size, rot_y)
	return mi

func cyl(pos: Vector3, r: float, h: float, mat: Material, collide := true) -> void:
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = h; cm.material = mat; cm.radial_segments = 20; mi.mesh = cm
	if collide:
		var sb := StaticBody3D.new(); geo.add_child(sb); sb.position = pos
		var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = r; sh.height = h; cs.shape = sh; sb.add_child(cs); sb.add_child(mi)
	else:
		geo.add_child(mi); mi.position = pos

func _add_cover(pos: Vector3, size: Vector3, rot_y := 0.0) -> void:
	var b := Basis(Vector3.UP, rot_y)
	for d in [Vector3(size.x / 2 + 0.8, 0, 0), Vector3(-size.x / 2 - 0.8, 0, 0), Vector3(0, 0, size.z / 2 + 0.8), Vector3(0, 0, -size.z / 2 - 0.8)]:
		var p: Vector3 = pos + b * d; p.y = 0.0
		cover_points.append(p)

func prop(pname: String, pos: Vector3, rot_y := 0.0, s := 1.0, collide := true, cover := false) -> Node3D:
	if not prop_cache.has(pname): prop_cache[pname] = load("res://assets/props/%s/%s.gltf" % [pname, pname])
	var n: Node3D = prop_cache[pname].instantiate()
	n.scale = Vector3.ONE * s
	var holder: Node3D
	if collide:
		holder = StaticBody3D.new()
	else:
		holder = Node3D.new()
	geo.add_child(holder); holder.position = pos; holder.rotation.y = rot_y
	holder.add_child(n)
	var aabb := _aabb(n)
	if collide:
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = aabb.size * s; cs.shape = sh; cs.position = (aabb.position + aabb.size / 2) * s
		holder.add_child(cs)
	if cover: _add_cover(pos, aabb.size * s, rot_y)
	return holder

func _aabb(n: Node) -> AABB:
	var out := AABB(); var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		var xf := Transform3D()
		var p: Node = mi
		while p != n and p != null:
			if p is Node3D: xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var a := xf * mi.get_aabb()
		if first: out = a; first = false
		else: out = out.merge(a)
	return out

func light_omni(pos: Vector3, col: Color, energy: float, rng: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = energy; l.omni_range = rng; l.shadow_enabled = shadow; l.omni_attenuation = 1.2
	add_child(l); l.position = pos; return l

func light_spot(pos: Vector3, target: Vector3, col: Color, energy: float, rng: float, angle: float, shadow := true) -> SpotLight3D:
	var l := SpotLight3D.new(); l.light_color = col; l.light_energy = energy; l.spot_range = rng; l.spot_angle = angle; l.shadow_enabled = shadow
	add_child(l); l.position = pos; l.look_at(target, Vector3.UP if abs((target - pos).normalized().y) < 0.99 else Vector3.RIGHT); return l

func env(hdri: String, sky_energy: float, amb: float, fog_col: Color, fog_density: float, exposure := 1.0, bg_energy := 1.0) -> void:
	var we := WorldEnvironment.new(); var e := Environment.new()
	var sky := Sky.new(); var pm := PanoramaSkyMaterial.new(); pm.panorama = load("res://assets/sky/%s_1k.hdr" % hdri); pm.energy_multiplier = bg_energy
	sky.sky_material = pm; e.sky = sky; e.background_mode = Environment.BG_SKY; e.background_energy_multiplier = 1.0
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = amb; e.ambient_light_sky_contribution = 1.0
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_exposure = exposure; e.tonemap_white = 6.0
	e.glow_enabled = true; e.glow_intensity = 0.6; e.glow_bloom = 0.08; e.glow_hdr_threshold = 1.2
	e.fog_enabled = fog_density > 0.0; e.fog_light_color = fog_col; e.fog_density = fog_density; e.fog_sky_affect = 0.3
	e.adjustment_enabled = true; e.adjustment_contrast = 1.08; e.adjustment_saturation = 1.1
	we.environment = e; add_child(we); world_env = e

func sun(rot: Vector3, col: Color, energy: float, shadow := true) -> DirectionalLight3D:
	var s := DirectionalLight3D.new(); s.rotation_degrees = rot; s.light_color = col; s.light_energy = energy; s.shadow_enabled = shadow
	s.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; s.directional_shadow_max_distance = 45.0; s.shadow_blur = 1.5
	add_child(s); return s

func _bake_nav() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.agent_radius = 0.5; nm.agent_height = 1.6; nm.agent_max_climb = 0.3; nm.cell_size = 0.25; nm.cell_height = 0.25
	nav.navigation_mesh = nm
	nav.bake_navigation_mesh(false)

# ------------------------------------------------------------------ STAGE 1: warehouse at sunset
func _build_warehouse() -> void:
	env("industrial_sunset_02_puresky", 1.0, 0.12, Color(0.35, 0.25, 0.18), 0.018, 0.9, 0.8)
	sun(Vector3(-14, -64, 0), Color(1.0, 0.58, 0.3), 3.2)
	var W := 34.0; var D := 26.0; var H := 9.0
	var floor_m := pbr("cracked_concrete", 0.3, Color(0.62, 0.6, 0.58), 0.55)
	box(Vector3(0, -0.25, 0), Vector3(W + 2, 0.5, D + 2), floor_m)
	var low := mm("rust_concrete", 0.3, Color(0.86, 0.78, 0.66))
	var iron := pbr("rusty_corrugated_iron", 0.33, Color(1, 1, 1), 1.0, 0.3)
	# walls: concrete base + corrugated iron upper; west wall has a window band (sun shafts)
	for side in [-1, 1]:
		box(Vector3(0, 1.25, side * D / 2), Vector3(W, 2.5, 0.4), low)
		box(Vector3(0, 5.75, side * D / 2), Vector3(W, 6.5, 0.3), iron)
		box(Vector3(side * W / 2, 1.25, 0), Vector3(0.4, 2.5, D), low)
	box(Vector3(W / 2, 5.75, 0), Vector3(0.3, 6.5, D), iron)
	# west wall with windows between 4.5 and 6.5 m
	box(Vector3(-W / 2, 3.5, 0), Vector3(0.3, 2.0, D), iron)
	box(Vector3(-W / 2, 7.75, 0), Vector3(0.3, 2.5, D), iron)
	var steel := flat(Color(0.62, 0.42, 0.06), 0.45, 0.6)
	for z in range(-12, 13, 3):
		box(Vector3(-W / 2, 5.5, z), Vector3(0.35, 2.0, 0.18), steel, false)
	# roof with skylight gaps
	var roof := mm("rust", 0.3, Color(0.75, 0.7, 0.66), 1.0, 0.3)
	for x in [-12.0, -3.0, 6.0, 14.0]:
		box(Vector3(x, H + 0.15, 0), Vector3(6.5, 0.3, D), roof, false)
	# yellow columns + beams (like the preview)
	for x in [-10.0, 0.0, 10.0]:
		for z in [-7.0, 7.0]:
			box(Vector3(x, H / 2, z), Vector3(0.45, H, 0.45), steel, true, 0.0, true)
		box(Vector3(x, H - 0.5, 0), Vector3(0.35, 0.5, D), steel, false)
	# props: crates, barrels, tyres, stove, propane, security lights, shutters
	prop("rollershutter_door", Vector3(-6, 0, -D / 2 + 0.3), 0.0, 1.0, false)
	prop("rollershutter_door", Vector3(8, 0, -D / 2 + 0.3), 0.0, 1.0, false)
	prop("rollershutter_door", Vector3(2, 0, D / 2 - 0.3), PI, 1.0, false)
	var crates := [Vector3(-8, 0, -3), Vector3(-7, 0, -3.2), Vector3(5, 0, 4), Vector3(5.9, 0, 4.4), Vector3(12, 0, -6), Vector3(-13, 0, 6), Vector3(-2, 0, 8)]
	for i in crates.size():
		var c: Vector3 = crates[i]
		prop("wooden_crate_01", c, randf() * 0.3, 1.6, true, true)
		if i % 2 == 0: prop("wooden_crate_01", c + Vector3(0, 0.8, 0), randf() * 0.4, 1.5, false)
	for p in [Vector3(3, 0, -6), Vector3(-4, 0, 3.5), Vector3(14, 0, 3)]:
		prop("wooden_military_crate", p, randf() * PI, 1.6, true, true)
	for p in [Vector3(-14, 0, -9), Vector3(-13.2, 0, -9.6), Vector3(15, 0, 10)]:
		prop("cardboard_box_01", p, randf() * PI, 2.2, true)
	var barrels := [Vector3(-1, 0, -10), Vector3(-0.2, 0, -10.6), Vector3(15, 0, -11), Vector3(-15, 0, 11), Vector3(9, 0, 10.5)]
	for p in barrels:
		prop("Barrel_01", p, randf() * PI, 1.0, true, true)
	for p in [Vector3(-9.5, 0, 8.5), Vector3(7.5, 0, -2)]:
		_explosive_barrel(p)
	prop("old_tyre", Vector3(-6.2, 0.0, -2.2), 0.4, 1.0, false)
	prop("old_tyre", Vector3(11, 0.0, 2), 1.2, 1.0, false)
	prop("concrete_road_barrier", Vector3(0, 0, 1.5), PI / 2, 1.2, true, true)
	prop("concrete_road_barrier", Vector3(-11, 0, -1), 0.1, 1.2, true, true)
	prop("worn_metal_rack", Vector3(W / 2 - 1.0, 0, -6), -PI / 2, 1.3, true)
	prop("worn_metal_rack", Vector3(W / 2 - 1.0, 0, 5), -PI / 2, 1.3, true)
	prop("propane_tank", Vector3(13.5, 0, -12), 0.0, 1.0, true)
	var stove := prop("barrel_stove", Vector3(-15.5, 0, -2), 0.0, 1.0, true)
	light_omni(Vector3(-15.5, 1.1, -2), Color(1.0, 0.45, 0.15), 2.5, 7.0)
	var fl := CPUParticles3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.4, 0.4)
	var fm := StandardMaterial3D.new(); fm.albedo_texture = load("res://assets/fx/smoke.png"); fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; fm.vertex_color_use_as_albedo = true; fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = fm; fl.mesh = q; fl.amount = 20; fl.lifetime = 0.8; fl.gravity = Vector3(0, 1.5, 0); fl.position = Vector3(-15.5, 0.95, -2)
	var fg := Gradient.new(); fg.set_color(0, Color(1, 0.7, 0.2, 0.9)); fg.set_color(1, Color(0.6, 0.1, 0.0, 0.0)); fl.color_ramp = fg
	add_child(fl)
	for p in [Vector3(-6, 4.2, -D / 2 + 0.5), Vector3(8, 4.2, -D / 2 + 0.5), Vector3(2, 4.2, D / 2 - 0.5)]:
		prop("security_light", p, 0.0 if p.z < 0 else PI, 1.0, false)
		light_spot(p + Vector3(0, -0.2, 0.4 * sign(-p.z)), Vector3(p.x, 0, p.z * 0.4), Color(1.0, 0.78, 0.5), 6.0, 16.0, 42.0, false)
	for x in [-10.0, 0.0, 10.0]:
		prop("hanging_industrial_lamp", Vector3(x, H - 2.6, 0), 0.0, 1.0, false)
		light_omni(Vector3(x, H - 3.0, 0), Color(1.0, 0.82, 0.6), 2.2, 11.0)
	light_omni(Vector3(0, 5, 0), Color(0.45, 0.55, 0.8), 0.5, 30.0)
	spawn_player_at = Vector3(-12, 0.1, 0); spawn_player_yaw = -PI / 2
	spawn_points = [Vector3(14, 0, -9), Vector3(14, 0, 9), Vector3(8, 0, -11), Vector3(2, 0, 11), Vector3(-6, 0, -11), Vector3(15, 0, 0)]

func _explosive_barrel(p: Vector3) -> void:
	var d := Destructible.new(); geo.add_child(d); d.position = p
	if not prop_cache.has("Barrel_01"): prop_cache["Barrel_01"] = load("res://assets/props/Barrel_01/Barrel_01.gltf")
	var v: Node3D = prop_cache["Barrel_01"].instantiate()
	var a := _aabb(v)
	d.setup("barrel", v, a.size)
	_add_cover(p, a.size)

# ------------------------------------------------------------------ STAGE 2: rooftop at night
func _build_rooftop() -> void:
	var city3d := GameConfig.use_kingston3d()   # GameConfig.skyline_mode: "kingston3d" (default) or "photo"
	env("modern_buildings_night", 0.6, 0.22, Color(0.04, 0.05, 0.1), 0.0035 if city3d else 0.012, 0.7, 0.3)
	if city3d:
		_add_city("rooftop", 3.2)
		# night sky over Kingston: the photo HDRI showed a foreign plaza on the horizon, so use a sky gradient with sodium-lit haze
		var nsky := ProceduralSkyMaterial.new()
		nsky.sky_top_color = Color(0.03, 0.06, 0.17); nsky.sky_horizon_color = Color(0.5, 0.32, 0.28)
		nsky.ground_horizon_color = Color(0.2, 0.13, 0.11); nsky.ground_bottom_color = Color(0.01, 0.01, 0.015)
		nsky.sky_curve = 0.12; nsky.sky_energy_multiplier = 1.0; nsky.sun_angle_max = 2.0
		world_env.sky.sky_material = nsky
		world_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; world_env.ambient_light_color = Color(0.36, 0.38, 0.52); world_env.ambient_light_energy = 1.0
		world_env.fog_light_color = Color(0.16, 0.11, 0.1); world_env.fog_sky_affect = 0.15
	sun(Vector3(-40, 30, 0), Color(0.5, 0.6, 1.0), 0.35)
	var W := 36.0; var D := 28.0
	box(Vector3(0, -0.25, 0), Vector3(W, 0.5, D), mm("gravel_roof", 0.22, Color(0.78, 0.78, 0.8), 1.0))
	if not city3d:   # photo mode: the original brick building body under the roof
		box(Vector3(0, -6, 0), Vector3(W - 0.2, 11.5, D - 0.2), mm("bricks", 0.35, Color(0.9, 0.86, 0.84)), false)
	var brick := mm("bricks", 0.45, Color(0.9, 0.86, 0.84))
	var cap := pbr("concrete_pavement", 0.6)
	for side in [-1, 1]:
		box(Vector3(0, 0.55, side * D / 2), Vector3(W, 1.1, 0.4), brick)
		box(Vector3(side * W / 2, 0.55, 0), Vector3(0.4, 1.1, D), brick)
		box(Vector3(0, 1.15, side * D / 2), Vector3(W + 0.2, 0.12, 0.55), cap, false)
		box(Vector3(side * W / 2, 1.15, 0), Vector3(0.55, 0.12, D + 0.2), cap, false)
	# stairwell hut
	box(Vector3(-12, 1.6, 9), Vector3(5, 3.2, 4), mm("peeling_paint", 0.45, Color(0.92, 0.95, 1.0)), true, 0.0, true)
	box(Vector3(-12, 3.3, 9), Vector3(5.4, 0.2, 4.4), cap, false)
	box(Vector3(-12, 1.1, 6.98), Vector3(1.2, 2.2, 0.05), flat(Color(0.18, 0.2, 0.22), 0.5, 0.7), false)
	light_omni(Vector3(-12, 2.6, 6.5), Color(1.0, 0.8, 0.5), 2.5, 7.0, true)
	# water tank on legs
	var metal := pbr("metal_plate", 0.6, Color(0.7, 0.72, 0.75), 1.0, 0.6)
	for lx in [-1.2, 1.2]:
		for lz in [-1.2, 1.2]:
			box(Vector3(12 + lx, 1.5, -8 + lz), Vector3(0.2, 3.0, 0.2), metal, true)
	cyl(Vector3(12, 4.6, -8), 1.9, 3.2, pbr("box_profile_metal_sheet", 0.6, Color(0.55, 0.6, 0.55), 1.0, 0.5), false)
	# AC units and ducts
	for p in [Vector3(-4, 0, -6), Vector3(-2.5, 0, -6), Vector3(6, 0, 5), Vector3(7.5, 0, 5), Vector3(-14, 0, -6), Vector3(14, 0, 8)]:
		prop("exterior_aircon_unit", p, (PI if p.z > 0 else 0.0), 1.5, true, true)
	prop("modular_airduct_rectangular_01", Vector3(2, 0, -2), PI / 2, 1.5, true, true)
	prop("modular_airduct_rectangular_01", Vector3(-6, 0, 3), 0.0, 1.5, true, true)
	for p in [Vector3(4, 0, 9), Vector3(-15, 0, 0), Vector3(15, 0, -2)]:
		prop("industrial_pastic_container", p, randf() * PI, 1.4, true, true)
	for p in [Vector3(-8, 0, -11), Vector3(9, 0, 11.5)]:
		prop("plastic_crate_02", p, randf(), 1.6, true)
	# flood lights on the parapet
	for p in [Vector3(-16.5, 1.2, -12.5), Vector3(16.5, 1.2, 12.5), Vector3(16.5, 1.2, -12.5)]:
		prop("flood_lights", p, atan2(p.x, p.z) + PI, 1.0, false)
		light_spot(p + Vector3(0, 1.2, 0), Vector3(p.x * 0.2, 0, p.z * 0.2), Color(0.85, 0.9, 1.0), 9.0, 30.0, 35.0, true)
	# neon sign
	var lbl := Label3D.new(); lbl.text = "BEAN BANK"; lbl.font = load("res://assets/fonts/Anton-Regular.ttf"); lbl.font_size = 220; lbl.pixel_size = 0.01
	lbl.modulate = Color(1.0, 0.25, 0.55) * 2.2; lbl.outline_size = 0; lbl.position = Vector3(0, 4.5, -D / 2 - 0.2); lbl.shaded = false
	add_child(lbl)
	box(Vector3(0, 2.6, -D / 2 - 0.1), Vector3(0.15, 3.0, 0.15), metal, false)
	light_omni(Vector3(0, 4.5, -D / 2 + 1.0), Color(1.0, 0.25, 0.55), 3.0, 10.0)
	light_omni(Vector3(0, 3, 0), Color(0.35, 0.45, 0.8), 0.8, 30.0)
	# radio jammers (objective)
	for p in [Vector3(10, 0, -1), Vector3(-2, 0, 10), Vector3(-15, 0, -11)]:
		var d := Destructible.new(); geo.add_child(d); d.position = p
		if not prop_cache.has("power_box_01"): prop_cache["power_box_01"] = load("res://assets/props/power_box_01/power_box_01.gltf")
		var v: Node3D = prop_cache["power_box_01"].instantiate(); v.scale = Vector3.ONE * 1.6
		var a := _aabb(v)
		d.setup("jammer", v, a.size * 1.6)
		d.destroyed.connect(_on_jammer_destroyed)
		jammers.append(d)
	spawn_player_at = Vector3(-2, 0.1, 5.5); spawn_player_yaw = -0.25
	spawn_points = [Vector3(14, 0, -12), Vector3(14, 0, 12), Vector3(-12, 0, 6.2), Vector3(0, 0, -12), Vector3(15, 0, 0)]

# ------------------------------------------------------------------ STAGE 3: docks
func _build_docks() -> void:
	var city3d := GameConfig.use_kingston3d()   # GameConfig.skyline_mode: "kingston3d" (default) or "photo"
	env("docklands_02", 1.0, 0.7, Color(0.6, 0.66, 0.72), 0.0022 if city3d else 0.008, 0.95, 1.0)
	if city3d:
		_add_city("docks", 0.0)
		# Kingston Harbour daytime sky (the photo HDRI put a European dock skyline behind the real Kingston buildings)
		var dsky := ProceduralSkyMaterial.new()
		dsky.sky_top_color = Color(0.22, 0.42, 0.75); dsky.sky_horizon_color = Color(0.68, 0.76, 0.84)
		dsky.ground_horizon_color = Color(0.55, 0.6, 0.62); dsky.ground_bottom_color = Color(0.2, 0.24, 0.26)
		dsky.sky_curve = 0.18; dsky.sky_energy_multiplier = 1.0
		world_env.sky.sky_material = dsky; world_env.ambient_light_energy = 0.9
	sun(Vector3(-28, -140, 0), Color(1.0, 0.86, 0.7), 1.8)
	var W := 48.0; var D := 30.0
	box(Vector3(0, -0.5, -3), Vector3(W, 1.0, D - 6), mm("stained_concrete", 0.2, Color(0.82, 0.8, 0.76), 0.9))
	box(Vector3(0, -0.15, D / 2 - 3), Vector3(W, 0.3, 6), mm("old_wood", 0.4, Color(1.0, 0.95, 0.9)))
	for x in range(-22, 23, 4):
		cyl(Vector3(x, -1.5, D / 2 + 0.1), 0.2, 3.0, mm("old_wood", 1.0, Color(0.6, 0.55, 0.5)), false)
	# water
	var water := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(220, 160); pm.subdivide_width = 1; pm.subdivide_depth = 1
	var wm := ShaderMaterial.new(); wm.shader = load("res://scripts/water.gdshader"); pm.material = wm; water.mesh = pm; water.position = Vector3(0, -1.2, 70); add_child(water)
	# invisible boundaries
	for side in [-1, 1]:
		box(Vector3(side * W / 2, 2, 0), Vector3(0.4, 4, D), flat(Color(0, 0, 0)), true).visible = false
	box(Vector3(0, 2, D / 2 + 0.2), Vector3(W, 4, 0.4), flat(Color(0, 0, 0)), true).visible = false
	box(Vector3(0, 2, -D / 2), Vector3(W, 4, 0.4), flat(Color(0, 0, 0)), true).visible = false
	# containers (tinted corrugated)
	var cols := [Color(0.75, 0.2, 0.12), Color(0.15, 0.32, 0.6), Color(0.2, 0.45, 0.25), Color(0.85, 0.5, 0.12), Color(0.7, 0.7, 0.72)]
	var spots := [[Vector3(-18, 0, -10), 0.0, 2], [Vector3(-12, 0, -2), PI / 2, 1], [Vector3(-4, 0, -11), 0.0, 2], [Vector3(3, 0, -3), 0.2, 1], [Vector3(10, 0, -10), 0.0, 2],
		[Vector3(-20, 0, 5), PI / 2, 1], [Vector3(15, 0, 1), PI / 2, 2], [Vector3(-6, 0, 6), 0.0, 1], [Vector3(20, 0, -6), PI / 2, 1]]
	var ci := 0
	for s in spots:
		for k in int(s[2]):
			var c: Color = cols[ci % cols.size()]; ci += 1
			_container(s[0] + Vector3(0, k * 2.6, 0), s[1], c, k == 0)
	# bollards, crates, buoys, lamps
	for x in range(-20, 21, 8):
		cyl(Vector3(x, 0.4, D / 2 - 0.8), 0.18, 0.8, flat(Color(0.15, 0.15, 0.15), 0.6, 0.7), true)
	for p in [Vector3(-9, 0, 9), Vector3(6, 0, 4), Vector3(18, 0, 7), Vector3(-2, 0, -6)]:
		prop("wooden_military_crate", p, randf() * PI, 1.6, true, true)
	for p in [Vector3(-14, 0, 9.5), Vector3(0, 0, 9)]:
		prop("old_military_crate", p, randf() * PI, 1.6, true, true)
	for p in [Vector3(-16, 0, 11), Vector3(12, 0, 11.5)]:
		prop("lifebuoy", p + Vector3(0, 0.6, 0), 0.0, 1.0, false)
	prop("ocean_buoy", Vector3(-6, -1.4, 24), 0.0, 1.5, false)
	prop("ocean_buoy", Vector3(14, -1.4, 30), 0.0, 1.5, false)
	for p in [Vector3(-22, 0, -12), Vector3(0, 0, -13), Vector3(22, 0, -12)]:
		prop("street_lamp_01", p, 0.0, 1.0, false)
		light_omni(p + Vector3(0, 5.5, 0.8), Color(1.0, 0.75, 0.45), 3.0, 14.0)
	for p in [Vector3(-3, 0, 1), Vector3(8, 0, 8)]:
		_explosive_barrel(p)
	for p in [Vector3(-17, 0, 0.5), Vector3(4, 0, 10.5)]:
		prop("Barrel_01", p, 0.0, 1.0, true, true)
	# extraction pier flare
	var flare := light_omni(Vector3(20, 1.0, 11.5), Color(0.2, 1.0, 0.4), 4.0, 9.0)
	zones = [Vector3(0, 0, 1.0), Vector3(20, 0, 11)]
	spawn_player_at = Vector3(-21, 0.1, 10); spawn_player_yaw = -PI / 2
	spawn_points = [Vector3(21, 0, -12), Vector3(8, 0, -13), Vector3(21, 0, 4), Vector3(-6, 0, -13), Vector3(14, 0, -5)]

func _container(p: Vector3, rot: float, c: Color, collide: bool) -> void:
	var m := pbr("box_profile_metal_sheet", 0.5, c * 1.5, 0.9, 0.4)
	box(p + Vector3(0, 1.3, 0), Vector3(6.0, 2.6, 2.45), m, true, rot, collide)
	var trim := flat(c * 0.6, 0.6, 0.5)
	for e in [-2.95, 2.95]:
		var off := Basis(Vector3.UP, rot) * Vector3(e, 0, 0)
		box(p + off + Vector3(0, 1.3, 0), Vector3(0.12, 2.62, 2.5), trim, false, rot)

# ------------------------------------------------------------------ waves / flow
func _setup_waves() -> void:
	match stage["id"]:
		"warehouse":
			waves = [["thug", "thug", "thug", "thug"], ["thug", "thug", "gunner", "gunner", "thug"], ["gunner", "heavy", "sniper", "thug", "gunner"], ["boss_garbanzo", "thug", "thug"]]
		"rooftop":
			waves = [["gunner", "thug", "thug", "sniper"], ["gunner", "gunner", "heavy", "sniper"], ["thug", "thug", "gunner", "sniper", "heavy"], ["boss_lima", "sniper", "gunner"]]
		"docks":
			waves = [["thug", "gunner", "gunner", "thug"], ["heavy", "gunner", "sniper", "thug", "thug"], ["heavy", "heavy", "gunner", "sniper", "thug"], ["boss_kidney", "heavy", "gunner"]]
	phase = "intro"; phase_t = 2.5

func _process(delta: float) -> void:
	if finished: return
	time += delta
	if killcam_t > 0.0: killcam_t -= delta / max(Engine.time_scale, 0.05)
	phase_t -= delta
	match phase:
		"intro":
			_set_obj(stage["objective"])
			if phase_t <= 0.0: _next_wave()
		"wave":
			_spawn_tick(delta)
			enemies = enemies.filter(func(e): return is_instance_valid(e) and not e.dead)
			if spawn_queue.is_empty() and enemies.is_empty():
				if stage["id"] == "docks" and wave_i < 2 and zone_i <= wave_i:
					phase = "zone"; _set_obj("Push to the %s" % ["crane yard", "extraction pier"][zone_i])
				elif wave_i + 1 >= waves.size():
					phase = "done"; phase_t = 2.2
				elif stage["id"] == "rooftop" and wave_i + 2 >= waves.size() and _jammers_left() > 0:
					wave_i -= 1; phase = "between"; phase_t = 2.5   # repeat until jammers are down
				else:
					phase = "between"; phase_t = 2.5
		"zone":
			var z: Vector3 = zones[zone_i]
			hud.set_marker(z)
			if player.global_position.distance_to(z) < 4.0:
				zone_i += 1; hud.set_marker(null); phase = "between"; phase_t = 0.5
		"between":
			if phase_t <= 0.0: _next_wave()
		"done":
			if phase_t <= 0.0: _complete()

func _jammers_left() -> int:
	var n := 0
	for j in jammers:
		if is_instance_valid(j) and not j.dead: n += 1
	return n

func _set_obj(t: String) -> void:
	if t != objective:
		objective = t
		if hud: hud.set_objective(t)

func _next_wave() -> void:
	wave_i += 1
	if wave_i >= waves.size(): phase = "done"; phase_t = 1.0; return
	var list: Array = waves[wave_i].duplicate()
	var mult := float(Game.dev["enemy_count"])
	if mult > 1.0:
		var extra := int(round((mult - 1.0) * list.size()))
		for i in extra: list.append(["thug", "gunner"][i % 2])
	elif mult < 1.0:
		var keep: int = max(1, int(round(list.size() * mult)))
		var boss_first := []
		for t in list:
			if String(t).begins_with("boss"): boss_first.append(t)
		for t in list:
			if not String(t).begins_with("boss"): boss_first.append(t)
		list = boss_first.slice(0, keep)
	spawn_queue = list
	spawn_t = 0.3
	phase = "wave"
	var is_boss := String(list[0]).begins_with("boss") if not list.is_empty() else false
	if is_boss:
		hud.banner("BOSS", Enemy.TYPES[list[0]]["name"].to_upper())
		Sfx.play("slowmo_in", -2.0)
	else:
		hud.banner("WAVE %d" % (wave_i + 1), "%d henchmen inbound" % list.size())
	if stage["id"] == "rooftop": _set_obj("Destroy the radio jammers (%d left)" % _jammers_left() if _jammers_left() > 0 else "Take down Lima the Sniper")
	elif is_boss: _set_obj("Defeat %s" % Enemy.TYPES[list[0]]["name"])
	else: _set_obj(stage["objective"] + " - wave %d/%d" % [wave_i + 1, waves.size()])

func _spawn_tick(delta: float) -> void:
	if spawn_queue.is_empty(): return
	spawn_t -= delta
	if spawn_t > 0.0: return
	spawn_t = 0.9
	spawn_enemy(spawn_queue.pop_front())

func spawn_enemy(t: String, at = null) -> Enemy:
	var e := Enemy.new(); e.setup(t, self)
	var best: Vector3 = spawn_points[0]; var bd := -1.0
	for sp in spawn_points:
		var d: float = (sp as Vector3).distance_to(player.global_position) + randf() * 6.0
		if d > bd: bd = d; best = sp
	add_child(e)
	e.global_position = (at if at is Vector3 else best) + Vector3(randf_range(-1, 1), 0.1, randf_range(-1, 1))
	e.player = player; e.alert = true
	e.killed.connect(_on_enemy_killed)
	enemies.append(e)
	if String(t).begins_with("boss"):
		boss = e; hud.show_boss(e)
	return e

func _on_enemy_killed(e: Enemy, _w: String) -> void:
	kills += 1
	player.bt_meter = min(100.0, player.bt_meter + 12.0)
	hud.killfeed("Agent Pinto", e.info["name"], Game.WEAPONS[player.cur_id()]["name"])
	var remaining := 0
	for x in enemies:
		if is_instance_valid(x) and not x.dead and x != e: remaining += 1
	if e == boss or (remaining == 0 and spawn_queue.is_empty()):
		killcam_t = 1.6 if e == boss else 0.9
	if randf() < 0.35:
		var p := Pickup.new(); p.setup("ammo" if randf() < 0.6 else "health"); add_child(p); p.global_position = e.global_position + Vector3(0, 0.05, 0)

func _on_jammer_destroyed(_j) -> void:
	hud.killfeed("Agent Pinto", "Radio Jammer", "")
	var left := _jammers_left() - 1
	_set_obj("Destroy the radio jammers (%d left)" % left if left > 0 else "Jammers down! Finish the assault")
	hud.banner("JAMMER DESTROYED", "%d left" % left if left > 0 else "Comms restored")

func explode(pos: Vector3, radius: float, dmg: float, from_player: bool) -> void:
	FX.explosion(pos, radius)
	for e in enemies.duplicate():
		if is_instance_valid(e) and not e.dead:
			var d: float = e.global_position.distance_to(pos)
			if d < radius:
				var f := 1.0 - d / radius
				e.take_damage(dmg * (0.35 + 0.65 * f) * (float(Game.dev["damage"]) if from_player else 1.0) * (99.0 if Game.dev["one_hit"] and from_player else 1.0), e.global_position + Vector3(0, 0.8, 0), (e.global_position - pos).normalized())
	var pd := player.global_position.distance_to(pos)
	if pd < radius:
		player.take_damage(dmg * (1.0 - pd / radius) * (0.3 if from_player else 0.8), pos)
	for j in geo.get_children():
		if j is Destructible and not j.dead and j.global_position.distance_to(pos) < radius and j.global_position.distance_to(pos) > 0.3:
			j.call_deferred("take_damage", 200.0, j.global_position + Vector3(0, 0.5, 0), Vector3.UP)

func _complete() -> void:
	finished = true
	Game.slowmo = 1.0
	var acc := 0.0 if player.shots_fired == 0 else float(player.shots_hit) / float(player.shots_fired)
	var money := int(stage["reward"]) + kills * 15
	var res := {"stage": stage_idx, "time": time, "kills": kills, "accuracy": acc, "money": money, "hp": player.hp}
	Game.stage_cleared(stage_idx, res)
	hud.show_complete(res)
	Sfx.play("coins", 0.0)

func _on_player_died() -> void:
	finished = true
	await get_tree().create_timer(1.2, false).timeout
	Game.slowmo = 1.0
	hud.show_fail()
