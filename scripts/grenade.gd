extends RigidBody3D
class_name Grenade
## Beanbomb frag grenade (approved Blender model), 1.8 s fuse.

var fuse := 1.8
var owner_player := true
var damage := 220.0

func _ready() -> void:
	collision_layer = 8; collision_mask = 1
	var src: Node3D = load("res://assets/weapons/arsenal.glb").instantiate()
	var mesh: MeshInstance3D = src.get_node("GUN_BeanBomb"); mesh.owner = null; src.remove_child(mesh); add_child(mesh); mesh.scale = Vector3.ONE * 1.4
	src.queue_free()
	var cs := CollisionShape3D.new(); var sh := SphereShape3D.new(); sh.radius = 0.07; cs.shape = sh; add_child(cs)
	angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	physics_material_override = PhysicsMaterial.new(); physics_material_override.bounce = 0.35
	contact_monitor = true; max_contacts_reported = 1
	body_entered.connect(func(_b): Sfx.play3d("metal_hit", global_position, -16.0, 0.3))

func _physics_process(delta: float) -> void:
	fuse -= delta
	if fuse <= 0.0:
		var lv = get_tree().get_first_node_in_group("level")
		if lv: lv.explode(global_position, 5.0, damage, owner_player)
		queue_free()
