extends StaticBody3D
class_name Destructible
## Shootable objective (radio jammer) or explosive barrel.

signal destroyed(d)
var hp := 150.0
var max_hp := 150.0
var kind := "jammer"
var dead := false
var light: OmniLight3D

func setup(k: String, visual: Node3D, size: Vector3) -> void:
	kind = k
	collision_layer = 1 | 16; collision_mask = 0
	add_child(visual)
	var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = size; cs.shape = b; cs.position.y = size.y / 2; add_child(cs)
	if k == "jammer":
		hp = 160.0; max_hp = hp
		light = OmniLight3D.new(); light.light_color = Color(1, 0.15, 0.1); light.omni_range = 3.0; light.light_energy = 2.0; light.position.y = size.y + 0.2; add_child(light)
		var mi := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.06; sm.height = 0.12
		var m := StandardMaterial3D.new(); m.emission_enabled = true; m.emission = Color(1, 0.1, 0.05); m.emission_energy_multiplier = 4.0; m.albedo_color = Color(1, 0.1, 0.05)
		sm.material = m; mi.mesh = sm; mi.position.y = size.y + 0.1; add_child(mi)
		var ant := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.01; cm.bottom_radius = 0.015; cm.height = 1.2
		var am := StandardMaterial3D.new(); am.albedo_color = Color(0.1, 0.1, 0.1); am.metallic = 0.8; cm.material = am; ant.mesh = cm; ant.position = Vector3(0.15, size.y + 0.6, 0); add_child(ant)
	else:
		hp = 40.0; max_hp = hp

func _process(_d: float) -> void:
	if light: light.light_energy = 1.0 + 1.5 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008))

func take_damage(dmg: float, pos: Vector3, dir: Vector3, _head := false) -> void:
	if dead: return
	hp -= min(dmg, 80.0) if kind == "jammer" else dmg
	FX.sparks(pos, -dir)
	Sfx.play3d("metal_hit", pos, -6.0, 0.2)
	if hp <= 0.0:
		dead = true
		var lv = get_tree().get_first_node_in_group("level")
		if kind == "jammer": Sfx.play3d("glass_break", global_position, 0.0, 0.1)
		if lv: lv.explode(global_position + Vector3(0, 0.6, 0), 4.0 if kind == "barrel" else 3.0, 160.0, true)
		emit_signal("destroyed", self)
		queue_free()
