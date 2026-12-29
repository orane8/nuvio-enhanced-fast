extends Node3D
class_name PintoModel
## Agent Pinto / bean henchman visual: the approved Blender model + outfit, guns with attachments, animations.

static var _hero_scene: PackedScene
static var _arsenal_scene: PackedScene
static var _gun_meta: Dictionary = {}

var model: Node3D
var skel: Skeleton3D
var anim: AnimationPlayer
var guns: Array = []          # gun nodes (1 or 2)
var muzzles: Array = []
var weapon_id := ""
var outfit := {}
var hold := "pistol"
var cur_anim := ""
var flash_t := 0.0
var flash_mats: Array = []
var laser_beams: Array = []

const ACC := ["Acc_Beret", "Acc_Cap", "Acc_Fedora", "Acc_Helmet", "Acc_Plates", "Acc_SuitTie", "Acc_Sunglasses"]
const PAINTABLE := ["CeraOlive", "CeraSand", "Polymer", "Gunmetal", "BluedSteel", "Walnut", "Rubber"]

static func gun_meta() -> Dictionary:
	if _gun_meta.is_empty():
		var f := FileAccess.open("res://assets/weapons/gun_meta.json", FileAccess.READ)
		_gun_meta = JSON.parse_string(f.get_as_text())
	return _gun_meta

func _init() -> void:
	if _hero_scene == null: _hero_scene = load("res://assets/characters/agent_pinto.glb")
	if _arsenal_scene == null: _arsenal_scene = load("res://assets/weapons/arsenal.glb")
	model = _hero_scene.instantiate()
	add_child(model)
	model.rotation.y = PI     # glTF model faces +Z; game forward is -Z
	skel = model.find_child("Skeleton3D", true, false)
	anim = model.find_child("AnimationPlayer", true, false)
	for a in ["idle_pistol", "run_pistol", "idle_rifle", "run_rifle", "hero_idle"]:
		var an := anim.get_animation(a)
		if an: an.loop_mode = Animation.LOOP_LINEAR
	for mi in _meshes():
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_rigidify()

func _meshes() -> Array:
	var out := []
	for c in skel.get_children():
		if c is MeshInstance3D: out.append(c)
	return out

func _surface_mats(cb: Callable) -> void:
	for mi in _meshes():
		var m: Mesh = mi.mesh
		for i in m.get_surface_count():
			var mat = m.surface_get_material(i)
			if mat == null: continue
			var res = cb.call(mi.name, String(mat.resource_name), mat)
			if res != null: mi.set_surface_override_material(i, res)

func apply_outfit(o: Dictionary) -> void:
	outfit = o.duplicate()
	var W = Game.WARDROBE
	var bandana_col = _opt(W["bandana"], o.get("bandana", "red"))
	var vest_style: String = o.get("vest_style", "tactical")
	var vest_col = _opt(W["vest_color"], o.get("vest_color", "olive"))
	var skin_col = _opt(W["skin"], o.get("skin", "pinto"))
	var hat_col = _opt(W["hat_color"], o.get("hat_color", "black"))
	var hat: String = o.get("hat", "none")
	for n in ACC: skel.get_node(n).visible = false
	skel.get_node("Pinto_Bandana").visible = bandana_col != null
	skel.get_node("Pinto_Vest").visible = vest_style != "none"
	skel.get_node("Pinto_Bandolier").visible = vest_style in ["tactical", "plate"] and o.get("bandolier", true)
	skel.get_node("Pinto_Earpiece").visible = o.get("earpiece", true)
	skel.get_node("Acc_Plates").visible = vest_style == "plate"
	skel.get_node("Acc_SuitTie").visible = vest_style == "suit"
	skel.get_node("Acc_Sunglasses").visible = o.get("eyes", "none") == "shades"
	var hats := {"beret": "Acc_Beret", "cap": "Acc_Cap", "helmet": "Acc_Helmet", "fedora": "Acc_Fedora"}
	if hats.has(hat): skel.get_node(hats[hat]).visible = true
	if hat in ["helmet", "fedora", "cap"]: skel.get_node("Pinto_Bandana").visible = false
	var suit := vest_style == "suit"
	_surface_mats(func(_mesh_name, mname, mat):
		if mname == "Bandana" and bandana_col != null:
			var m: StandardMaterial3D = mat.duplicate(); m.albedo_texture = null; m.albedo_color = bandana_col; m.roughness = 0.75; return m
		if mname in ["VestOlive", "Webbing"]:
			var m: StandardMaterial3D = mat.duplicate()
			m.albedo_color = Color(0.12, 0.12, 0.14) if suit else vest_col
			if suit: m.roughness = 0.5
			return m
		if mname in ["PintoSkin", "PintoSkinPlain"]:
			var m: StandardMaterial3D = mat.duplicate(); m.albedo_color = skin_col; return m
		if mname == "AccHat":
			var m: StandardMaterial3D = mat.duplicate(); m.albedo_color = hat_col; return m
		return null)
	_sync_parts()

func _opt(cat: Dictionary, id: String):
	for op in cat["options"]:
		if op[0] == id: return op[2]
	return cat["options"][0][2]

# ---------------------------------------------------------------- weapons
static func build_gun(id: String, att: Dictionary) -> Node3D:
	var info: Dictionary = Game.WEAPONS[id]
	var src: Node3D = _arsenal_scene.instantiate()
	var root := Node3D.new(); root.name = "Gun_" + id
	var mesh: MeshInstance3D = src.get_node(info["node"])
	mesh.owner = null; src.remove_child(mesh); root.add_child(mesh); mesh.transform = Transform3D.IDENTITY
	var meta: Dictionary = gun_meta()[info["node"]]
	var mz: Array = meta["muzzle"]
	var muzzle := Marker3D.new(); muzzle.name = "Muzzle"; muzzle.position = Vector3(mz[0], mz[1], mz[2]); root.add_child(muzzle)
	var builtin: Array = info["builtin"]
	var add_att = func(nm: String, pos: Vector3):
		var a: MeshInstance3D = src.get_node(nm)
		a.owner = null; src.remove_child(a); root.add_child(a); a.transform = Transform3D(Basis(), pos)
		return a
	var rail: Array = meta["rail"]
	if att.get("sight", "none") == "scope" and not "scope" in builtin: add_att.call("ATT_Scope", Vector3(rail[0], rail[1], rail[2]))
	elif att.get("sight", "none") == "reddot" and not "reddot" in builtin and not "scope" in builtin: add_att.call("ATT_RedDot", Vector3(rail[0], rail[1], rail[2]))
	if att.get("muzzle", "none") == "suppressor" and not "suppressor" in builtin:
		add_att.call("ATT_Suppressor", muzzle.position)
		muzzle.position.z -= 0.21
	if att.get("laser", "none") == "laser":
		var lp := Vector3(0, mz[1] - 0.035, mz[2] * 0.55)
		add_att.call("ATT_Laser", lp)
		var beam := MeshInstance3D.new(); beam.name = "LaserBeam"
		var cm := CylinderMesh.new(); cm.top_radius = 0.004; cm.bottom_radius = 0.004; cm.height = 12.0; cm.radial_segments = 4; cm.rings = 1
		var lm := StandardMaterial3D.new(); lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; lm.albedo_color = Color(1, 0.1, 0.05, 0.55)
		lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; lm.emission_enabled = true; lm.emission = Color(1, 0.1, 0.05)
		cm.material = lm; beam.mesh = cm; beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = lp + Vector3(0, -0.016, -6.04); beam.rotation.x = PI / 2
		root.add_child(beam)
	if att.get("mag", "none") == "extmag" and id != "podrocket":
		var mg: Array = meta["mag"]
		add_att.call("ATT_ExtMag", Vector3(mg[0], mg[1] + 0.005, mg[2]))
	var paint: String = att.get("paint", "factory")
	if Game.PAINTS.has(paint):
		var p: Array = Game.PAINTS[paint]
		var m := mesh.mesh
		for i in m.get_surface_count():
			var mat = m.surface_get_material(i)
			if mat and String(mat.resource_name) in PAINTABLE:
				var nm: StandardMaterial3D = mat.duplicate()
				nm.albedo_texture = null
				nm.albedo_color = p[0] if String(mat.resource_name) != "Rubber" else p[0] * 0.45
				nm.metallic = p[1]; nm.roughness = p[2]
				mesh.set_surface_override_material(i, nm)
	src.queue_free()
	return root

func set_weapon(id: String, att: Dictionary) -> void:
	for g in guns: g.queue_free()
	guns.clear(); muzzles.clear(); laser_beams.clear()
	weapon_id = id
	var info: Dictionary = Game.WEAPONS[id]
	hold = info["hold"]
	var sides := ["Socket_R", "Socket_L"] if info["dual"] else ["Socket_R"]
	for s in sides:
		var ba := BoneAttachment3D.new(); ba.bone_name = s; skel.add_child(ba)
		var g := build_gun(id, att); ba.add_child(g)
		guns.append(ba); muzzles.append(g.get_node("Muzzle"))
		var lb = g.get_node_or_null("LaserBeam")
		if lb: laser_beams.append(lb)
		# muzzle flash sprite
		var fl := Sprite3D.new(); fl.name = "Flash"; fl.texture = load("res://assets/fx/muzzle_%d.png" % (randi() % 2))
		fl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; fl.pixel_size = 0.0016 if id != "podrocket" else 0.003; fl.shaded = false
		fl.modulate = Color(1, 0.9, 0.7); fl.visible = false; fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.get_node("Muzzle").add_child(fl)
		var ol := OmniLight3D.new(); ol.name = "FlashLight"; ol.light_color = Color(1, 0.7, 0.35); ol.omni_range = 3.5; ol.light_energy = 0.0; ol.shadow_enabled = false
		g.get_node("Muzzle").add_child(ol)
	_set_hold()
	play(cur_anim.split("_")[0] if cur_anim != "" else "idle", true)

func flash(i: int) -> void:
	if muzzles.is_empty(): return
	var m: Node3D = muzzles[i % muzzles.size()]
	var fl: Sprite3D = m.get_node("Flash")
	fl.visible = true; fl.rotation.z = randf() * TAU; fl.scale = Vector3.ONE * randf_range(0.8, 1.25)
	var ol: OmniLight3D = m.get_node("FlashLight"); ol.light_energy = 3.0
	flash_t = 0.05

func _process(delta: float) -> void:
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			for m in muzzles:
				m.get_node("Flash").visible = false
				m.get_node("FlashLight").light_energy = 0.0

func muzzle_pos(i: int) -> Vector3:
	if muzzles.is_empty(): return global_position + Vector3(0, 1.0, 0)
	return muzzles[i % muzzles.size()].global_position

func play(state: String, force := false, speed := 1.0) -> void:
	if tree != null: return
	var n := state
	if state in ["idle", "run", "jump"]: n = state + "_" + hold
	if n == cur_anim and not force:
		anim.speed_scale = speed; return
	cur_anim = n
	if anim.has_animation(n):
		anim.play(n, 0.15); anim.speed_scale = speed


# ================================================================ rigid parts + AnimationTree (Godot 4.6 / iOS Metal fix)
## On iPhone (Godot 4.6.3, Metal) the skinned bean mesh stopped deforming while the skeleton itself kept animating,
## so he stood in his rest pose and his guns floated where the animated hands were. Each skinned mesh is therefore
## split once into rigid pieces, one per bone, hung on BoneAttachment3D nodes. No GPU skinning is needed at all.
static var _rigid_cache := {}
var parts := {}          # original mesh name -> Array of rigid MeshInstance3D
var tree: AnimationTree
var aim_mod: PintoAim
var tree_enabled := false
var _speeds := {}
var _dead := false

func _rigidify() -> void:
	for mi in _meshes():
		var key: Mesh = mi.mesh
		if not _rigid_cache.has(key): _rigid_cache[key] = _split_mesh(mi)
		var list := []
		for p in _rigid_cache[key]:
			var ba := BoneAttachment3D.new(); ba.bone_name = p["bone"]; skel.add_child(ba)
			var r := MeshInstance3D.new(); r.name = String(mi.name) + "__" + p["bone"]; r.mesh = p["mesh"]
			r.set_meta("src_surf", p["src"]); r.cast_shadow = mi.cast_shadow
			ba.add_child(r); list.append(r)
		parts[String(mi.name)] = list
		mi.skin = null; mi.skeleton = NodePath(""); mi.layers = 0; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sync_parts()

static func _split_mesh(mi: MeshInstance3D) -> Array:
	var mesh: Mesh = mi.mesh
	var skin: Skin = mi.skin
	var sk: Skeleton3D = mi.get_parent() as Skeleton3D
	var groups := {}   # bind -> {surf -> [tri indices]}
	var arrs := []
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s); arrs.append(a)
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if idx.is_empty():
			idx = PackedInt32Array(range(verts.size())); a[Mesh.ARRAY_INDEX] = idx
		var nb: int = bones.size() / max(1, verts.size())
		var dom := PackedInt32Array(); dom.resize(verts.size())
		for v in verts.size():
			var best := 0; var bw := -1.0
			for k in nb:
				if w[v * nb + k] > bw: bw = w[v * nb + k]; best = bones[v * nb + k]
			dom[v] = best
		for t in range(0, idx.size(), 3):
			var c := {}
			for k in 3:
				var d := dom[idx[t + k]]; c[d] = c.get(d, 0) + 1
			var g: int = dom[idx[t]]
			for d in c:
				if c[d] >= 2: g = d
			if not groups.has(g): groups[g] = {}
			if not groups[g].has(s): groups[g][s] = PackedInt32Array()
			groups[g][s].append(t)
	var out := []
	for g in groups:
		var bind_pose: Transform3D = skin.get_bind_pose(g) if skin else Transform3D()
		var bone_name: String = skin.get_bind_name(g) if skin else ""
		if bone_name == "" and skin: bone_name = sk.get_bone_name(skin.get_bind_bone(g))
		var am := ArrayMesh.new(); var src := []
		for s in groups[g]:
			var a: Array = arrs[s]
			var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var tang: PackedFloat32Array = a[Mesh.ARRAY_TANGENT] if a[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
			var uv = a[Mesh.ARRAY_TEX_UV]; var uv2 = a[Mesh.ARRAY_TEX_UV2]; var col = a[Mesh.ARRAY_COLOR]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var remap := {}
			var nv := PackedVector3Array(); var nn := PackedVector3Array(); var nt := PackedFloat32Array()
			var nuv := PackedVector2Array(); var nuv2 := PackedVector2Array(); var ncol := PackedColorArray(); var ni := PackedInt32Array()
			var basis := bind_pose.basis
			for t in groups[g][s]:
				for k in 3:
					var v := idx[t + k]
					if not remap.has(v):
						remap[v] = nv.size()
						nv.append(bind_pose * verts[v])
						if norms.size() > 0: nn.append((basis * norms[v]).normalized())
						if tang.size() > 0:
							var tv := (basis * Vector3(tang[v * 4], tang[v * 4 + 1], tang[v * 4 + 2])).normalized()
							nt.append_array([tv.x, tv.y, tv.z, tang[v * 4 + 3]])
						if uv != null and uv.size() > 0: nuv.append(uv[v])
						if uv2 != null and uv2.size() > 0: nuv2.append(uv2[v])
						if col != null and col.size() > 0: ncol.append(col[v])
					ni.append(remap[v])
			var na := []; na.resize(Mesh.ARRAY_MAX)
			na[Mesh.ARRAY_VERTEX] = nv; na[Mesh.ARRAY_INDEX] = ni
			if nn.size() > 0: na[Mesh.ARRAY_NORMAL] = nn
			if nt.size() > 0: na[Mesh.ARRAY_TANGENT] = nt
			if nuv.size() > 0: na[Mesh.ARRAY_TEX_UV] = nuv
			if nuv2.size() > 0: na[Mesh.ARRAY_TEX_UV2] = nuv2
			if ncol.size() > 0: na[Mesh.ARRAY_COLOR] = ncol
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na)
			am.surface_set_material(am.get_surface_count() - 1, mesh.surface_get_material(s))
			src.append(s)
		out.append({"bone": bone_name, "mesh": am, "src": src})
	return out

## copy visibility + wardrobe material overrides from the (hidden) source meshes to their rigid pieces
func _sync_parts() -> void:
	for mi in _meshes():
		if not parts.has(String(mi.name)): continue
		for r in parts[String(mi.name)]:
			r.visible = mi.visible
			var src: Array = r.get_meta("src_surf")
			for i in src.size():
				r.set_surface_override_material(i, mi.get_surface_override_material(src[i]))

func _anim_node(n: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new(); a.animation = n; return a

func _track_prefix() -> String:
	var a := anim.get_animation("idle_pistol")
	for i in a.get_track_count():
		var p := String(a.track_get_path(i))
		if p.ends_with(":body"): return p.trim_suffix("body")
	return "Skeleton3D:"

func enable_tree() -> void:
	if tree != null: return
	tree_enabled = true
	if _speeds.is_empty() and FileAccess.file_exists("res://assets/characters/pinto_anim_speeds.json"):
		_speeds = JSON.parse_string(FileAccess.open("res://assets/characters/pinto_anim_speeds.json", FileAccess.READ).get_as_text())
	for n in ["idle_pistol", "walk_pistol", "run_pistol", "jump_pistol", "dive_pistol", "idle_rifle", "walk_rifle", "run_rifle", "jump_rifle", "dive_rifle"]:
		var an := anim.get_animation(n)
		if an: an.loop_mode = Animation.LOOP_LINEAR
	var pre := _track_prefix()
	var bt := AnimationNodeBlendTree.new()
	var sel := func(nm: String, a: String, b: String) -> void:
		var t := AnimationNodeTransition.new(); t.input_count = 2; t.set_input_name(0, "pistol"); t.set_input_name(1, "rifle"); t.xfade_time = 0.12
		bt.add_node(nm, t); bt.add_node(nm + "_a", _anim_node(a)); bt.add_node(nm + "_b", _anim_node(b))
		bt.connect_node(nm, 0, nm + "_a"); bt.connect_node(nm, 1, nm + "_b")
	for h in ["pistol", "rifle"]:
		var bs := AnimationNodeBlendSpace1D.new(); bs.min_space = 0.0; bs.max_space = 3.0
		bs.add_blend_point(_anim_node("idle_" + h), 0.0)
		bs.add_blend_point(_anim_node("walk_" + h), float(_speeds.get("walk_" + h, 0.75)))
		bs.add_blend_point(_anim_node("run_" + h), float(_speeds.get("run_" + h, 2.0)))
		bt.add_node("loco_" + h, bs)
	var hold := AnimationNodeTransition.new(); hold.input_count = 2; hold.set_input_name(0, "pistol"); hold.set_input_name(1, "rifle"); hold.xfade_time = 0.12
	bt.add_node("hold", hold); bt.connect_node("hold", 0, "loco_pistol"); bt.connect_node("hold", 1, "loco_rifle")
	bt.add_node("loco_ts", AnimationNodeTimeScale.new()); bt.connect_node("loco_ts", 0, "hold")
	sel.call("jump_sel", "jump_pistol", "jump_rifle")
	sel.call("dive_sel", "dive_pistol", "dive_rifle")
	var air := AnimationNodeTransition.new(); air.input_count = 3; air.set_input_name(0, "ground"); air.set_input_name(1, "jump"); air.set_input_name(2, "dive"); air.xfade_time = 0.12
	bt.add_node("air", air); bt.connect_node("air", 0, "loco_ts"); bt.connect_node("air", 1, "jump_sel"); bt.connect_node("air", 2, "dive_sel")
	var arms := []
	for b in ["upperarm.L", "forearm.L", "hand.L", "upperarm.R", "forearm.R", "hand.R", "Socket_L", "Socket_R"]: arms.append(NodePath(pre + b))
	var chain := "air"
	for spec in [["reload", "reload_sel", "reload_pistol", "reload_rifle", arms + []], ["fire", "fire_sel", "fire_pistol", "fire_rifle", arms + []],
			["hit", "hit_sel", "hit_pistol", "hit_rifle", arms + [NodePath(pre + "body")]]]:
		sel.call(spec[1], spec[2], spec[3])
		bt.add_node(spec[0] + "_ts", AnimationNodeTimeScale.new()); bt.connect_node(spec[0] + "_ts", 0, spec[1])
		var o := AnimationNodeOneShot.new(); o.fadein_time = 0.06; o.fadeout_time = 0.12; o.filter_enabled = true
		for p in spec[4]: o.set_filter_path(p, true)
		bt.add_node(spec[0], o); bt.connect_node(spec[0], 0, chain); bt.connect_node(spec[0], 1, spec[0] + "_ts")
		chain = spec[0]
	var dsel := AnimationNodeTransition.new(); dsel.input_count = 2; dsel.set_input_name(0, "a"); dsel.set_input_name(1, "b")
	bt.add_node("death_sel", dsel); bt.add_node("death_a", _anim_node("death_a")); bt.add_node("death_b", _anim_node("death_b"))
	bt.connect_node("death_sel", 0, "death_a"); bt.connect_node("death_sel", 1, "death_b")
	var life := AnimationNodeTransition.new(); life.input_count = 2; life.set_input_name(0, "alive"); life.set_input_name(1, "dead"); life.xfade_time = 0.1
	bt.add_node("life", life); bt.connect_node("life", 0, chain); bt.connect_node("life", 1, "death_sel")
	bt.connect_node("output", 0, "life")
	tree = AnimationTree.new(); tree.name = "AnimTree"
	model.add_child(tree)
	tree.root_node = tree.get_path_to(anim.get_node(anim.root_node))
	tree.anim_player = tree.get_path_to(anim)
	tree.tree_root = bt
	tree.active = true
	aim_mod = PintoAim.new(); skel.add_child(aim_mod)
	_set_hold()

func _set_hold() -> void:
	if tree == null: return
	var h := "rifle" if hold == "rifle" else "pistol"
	for n in ["hold", "jump_sel", "dive_sel", "reload_sel", "fire_sel", "hit_sel"]:
		tree.set("parameters/%s/transition_request" % n, h)

## speed in m/s (already divided by model scale by the caller), back = moving backwards, air = "ground"/"jump"/"dive"
func locomote(speed: float, back := false, air := "ground", leg_yaw := 0.0) -> void:
	if tree == null: return
	var run_n := float(_speeds.get("run_" + ("rifle" if hold == "rifle" else "pistol"), 2.0))
	var bp := clampf(speed, 0.0, run_n)
	var ts := 1.0
	if speed > run_n: ts = minf(speed / run_n, 2.4)
	tree.set("parameters/loco_" + ("rifle" if hold == "rifle" else "pistol") + "/blend_position", bp)
	tree.set("parameters/loco_ts/scale", -ts if back else ts)
	tree.set("parameters/air/transition_request", air)
	if aim_mod: aim_mod.leg_yaw = lerp_angle(aim_mod.leg_yaw, leg_yaw, 0.25)

func set_aim_pitch(p: float) -> void:
	if aim_mod: aim_mod.pitch = p

func anim_fire() -> void:
	if tree == null or _dead: return
	tree.set("parameters/fire_ts/scale", 2.2 if hold == "pistol" else 2.6)
	tree.set("parameters/fire/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func anim_reload(duration: float) -> void:
	if tree == null or _dead: return
	var a := anim.get_animation("reload_" + ("rifle" if hold == "rifle" else "pistol"))
	tree.set("parameters/reload_ts/scale", (a.length / maxf(duration, 0.2)) if a else 1.0)
	tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func anim_reload_cancel() -> void:
	if tree: tree.set("parameters/reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)

func anim_hit() -> void:
	if tree == null or _dead: return
	if tree.get("parameters/hit/active"): return
	tree.set("parameters/hit_ts/scale", 1.4)
	tree.set("parameters/hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func anim_die(which := -1) -> void:
	if tree == null: return
	_dead = true
	if aim_mod: aim_mod.pitch = 0.0; aim_mod.leg_yaw = 0.0
	tree.set("parameters/death_sel/transition_request", "a" if (which == 0 or (which < 0 and randf() < 0.5)) else "b")
	tree.set("parameters/life/transition_request", "dead")
