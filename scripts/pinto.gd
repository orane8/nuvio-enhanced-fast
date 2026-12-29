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
	var n := state
	if state in ["idle", "run", "jump"]: n = state + "_" + hold
	if n == cur_anim and not force:
		anim.speed_scale = speed; return
	cur_anim = n
	if anim.has_animation(n):
		anim.play(n, 0.15); anim.speed_scale = speed
