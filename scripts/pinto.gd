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
		if proc: g.scale = Vector3.ONE * (1.35 if info["hold"] == "pistol" else 1.12)   # chunky Killer-Bean-style guns in gameplay
		guns.append(ba); muzzles.append(g.get_node("Muzzle"))
		var lb = g.get_node_or_null("LaserBeam")
		if lb: laser_beams.append(lb)
		# muzzle flash sprite
		var fl := Sprite3D.new(); fl.name = "Flash"; fl.texture = load("res://assets/fx/muzzle_%d.png" % (randi() % 2))
		fl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; fl.pixel_size = (0.0024 if info["hold"] == "pistol" else 0.003) if id != "podrocket" else 0.0036; fl.shaded = false
		fl.modulate = Color(1, 0.9, 0.7); fl.visible = false; fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.get_node("Muzzle").add_child(fl)
		var ol := OmniLight3D.new(); ol.name = "FlashLight"; ol.light_color = Color(1, 0.7, 0.35); ol.omni_range = 3.5; ol.light_energy = 0.0; ol.shadow_enabled = false
		g.get_node("Muzzle").add_child(ol)
	_set_hold()
	play(cur_anim.split("_")[0] if cur_anim != "" else "idle", true)

func flash(i: int) -> void:
	if muzzles.is_empty(): return
	var m: Node3D = muzzles[i % muzzles.size()]
	if proc: proc.kick[i % 2] = 1.0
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
	if proc != null: return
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
	if not joint_caps.is_empty(): _refresh_caps()

## Gameplay animation: procedural pose driver (see pinto_proc.gd). The menu / wardrobe keep the baked clips.
var proc: PintoProc
var fall := 0.0: set = _set_fall
var _fall_axis := Vector3.RIGHT

func enable_tree() -> void:
	if proc != null: return
	tree_enabled = true
	anim.stop(); anim.active = false
	# longer, thicker arms and slightly bigger hands so the bean visibly holds his guns
	for key in parts:
		for r in parts[key]:
			var bn: String = (r.get_parent() as BoneAttachment3D).bone_name
			if bn.begins_with("upperarm") or bn.begins_with("forearm"): r.scale = Vector3(1.5, PintoProc.ARM_LEN, 1.5)
			elif bn.begins_with("hand"): r.scale = Vector3.ONE * 1.3
	_add_joint_caps()
	proc = PintoProc.new(); proc.name = "PintoProc"; skel.add_child(proc)
	_set_hold()

## round skin-coloured caps on shoulders, elbows and wrists hide the seams between the rigid arm pieces
var joint_caps: Array = []
func _add_joint_caps() -> void:
	for side in ["L", "R"]:
		for spec in [["upperarm." + side, 0.062], ["forearm." + side, 0.056], ["hand." + side, 0.05]]:
			var ba := BoneAttachment3D.new(); ba.bone_name = spec[0]; skel.add_child(ba)
			var mi := MeshInstance3D.new(); var sm := SphereMesh.new()
			sm.radius = spec[1]; sm.height = spec[1] * 2.0; sm.radial_segments = 16; sm.rings = 8
			mi.mesh = sm; ba.add_child(mi)
			joint_caps.append(mi)
	_refresh_caps()

## caps take the material of the arm piece on the same bone (follows the wardrobe skin colour)
func _refresh_caps() -> void:
	for mi in joint_caps:
		var bn: String = (mi.get_parent() as BoneAttachment3D).bone_name
		if bn.begins_with("hand"): bn = bn.replace("hand", "forearm")
		var r = _piece_on_bone("Pinto_Base", bn)
		if r == null: continue
		var mr: MeshInstance3D = r
		var best: Material = null; var best_n := -1
		for i in mr.mesh.get_surface_count():
			var n: int = mr.mesh.surface_get_array_len(i)
			if n > best_n:
				best_n = n
				best = mr.get_surface_override_material(i) if mr.get_surface_override_material(i) else mr.mesh.surface_get_material(i)
		mi.material_override = best

func _piece_on_bone(mesh_name: String, bone: String):
	for r in parts.get(mesh_name, []):
		if (r.get_parent() as BoneAttachment3D).bone_name == bone: return r
	return null

func _set_hold() -> void:
	if proc == null: return
	proc.hold = hold
	proc.gun_node = String(Game.WEAPONS[weapon_id]["node"]) if weapon_id != "" else ""
	proc.gun_scale = 1.35 if hold == "pistol" else 1.12

## speed in model units/s (already divided by model scale by the caller), back = moving backwards,
## air = "ground"/"jump"/"dive", leg_yaw = movement direction relative to facing (folded when back)
func locomote(speed: float, back := false, air := "ground", leg_yaw := 0.0) -> void:
	if proc == null: return
	proc.speed = speed
	proc.move_ang = wrapf(leg_yaw + PI, -PI, PI) if back else leg_yaw
	proc.air = air

func set_aim_pitch(p: float) -> void:
	if proc == null: return
	var f := global_transform.basis * Vector3(0, 0, -1)
	f.y = 0.0
	f = f.normalized() if f.length() > 0.01 else Vector3(0, 0, -1)
	proc.aim_world = (f * cos(p) + Vector3.UP * sin(p)).normalized()

func set_aim_world(d: Vector3) -> void:
	if proc: proc.aim_world = d.normalized()

func anim_fire() -> void:
	if proc and hold != "pistol" and weapon_id == "legume12": proc.pump = 1.0

func anim_reload(duration: float) -> void:
	if proc == null or _dead: return
	proc.reload_len = duration; proc.reload_p = 0.0

func anim_reload_cancel() -> void:
	if proc: proc.reload_p = -1.0

func anim_hit() -> void:
	if proc == null or _dead: return
	proc.hit_t = 1.0; proc.hit_side = 1.0 if randf() < 0.5 else -1.0

func anim_die(which := -1) -> void:
	var back := global_transform.basis * Vector3(0, 0, 1)
	if which == 1 or (which < 0 and randf() < 0.35): back = -back
	anim_die_dir(back)

## falls over toward world direction d over ~0.6 s (gravity ease + a small bounce), then lies there
func anim_die_dir(d: Vector3) -> void:
	if _dead: return
	_dead = true
	if proc: proc.dead = true; proc.reload_p = -1.0
	var local := (model.global_transform.basis.orthonormalized().inverse() * d)
	local.y = 0.0
	if local.length() < 0.01: local = Vector3(0, 0, -1)
	local = local.normalized().rotated(Vector3.UP, randf_range(-0.35, 0.35))
	_fall_axis = Vector3.UP.cross(local).normalized()
	var tw := create_tween()
	tw.tween_property(self, "fall", 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "fall", 0.9, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "fall", 1.0, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func _set_fall(v: float) -> void:
	fall = v
	if model == null: return
	model.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(_fall_axis, v * PI * 0.5), Vector3(0, 0.2 * v, 0))

## dead bodies: fade out (per-instance transparency works on the mobile renderer) and sink a little
func fade_out(t := 1.0) -> Tween:
	var tw := create_tween().set_parallel(true)
	for n in find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if gi.visible: tw.tween_property(gi, "transparency", 1.0, t)
	tw.tween_property(self, "position:y", position.y - 0.25, t)
	return tw
