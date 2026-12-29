extends Node3D
class_name Rocket
## Podrocket warhead: ray-stepped projectile with smoke trail; explodes on impact.

var dir := Vector3.FORWARD
var speed := 34.0
var damage := 190.0
var owner_player := true
var life := 5.0

func launch(d: Vector3) -> void:
	dir = d
	look_at(global_position + dir, Vector3.UP if abs(dir.y) < 0.99 else Vector3.RIGHT)

func _ready() -> void:
	var mi := MeshInstance3D.new(); var c := CapsuleMesh.new(); c.radius = 0.06; c.height = 0.42
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.85, 0.62, 0.45); m.roughness = 0.5; c.material = m
	mi.mesh = c; mi.rotation.x = PI / 2; add_child(mi)
	var tr := CPUParticles3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.35, 0.35)
	var sm := StandardMaterial3D.new(); sm.albedo_texture = load("res://assets/fx/smoke.png"); sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; sm.vertex_color_use_as_albedo = true; sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = sm; tr.mesh = q; tr.amount = 50; tr.lifetime = 1.2; tr.local_coords = false; tr.gravity = Vector3(0, 0.4, 0)
	var gr := Gradient.new(); gr.set_color(0, Color(1, 0.7, 0.3, 0.9)); gr.add_point(0.15, Color(0.6, 0.6, 0.6, 0.6)); gr.set_color(gr.get_point_count() - 1, Color(0.5, 0.5, 0.5, 0)); tr.color_ramp = gr
	tr.scale_amount_min = 0.6; tr.scale_amount_max = 1.6; tr.position.z = 0.25
	add_child(tr)
	var l := OmniLight3D.new(); l.light_color = Color(1, 0.6, 0.3); l.omni_range = 3.0; l.light_energy = 2.0; add_child(l)

func _physics_process(delta: float) -> void:
	life -= delta
	var step := dir * speed * delta
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step * 1.2)
	q.collision_mask = 1 | (4 if owner_player else 2)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h or life <= 0.0:
		var pos: Vector3 = h.position if h else global_position
		var lv = get_tree().get_first_node_in_group("level")
		if lv: lv.explode(pos, 4.5, damage, owner_player)
		queue_free(); return
	global_position += step
