extends Area3D
class_name Pickup
## Ammo / health pickups (Poly Haven ammo_box and medical_box models).

var kind := "ammo"
var t := 0.0
var vis: Node3D

func setup(k: String) -> void:
	kind = k
	collision_layer = 0; collision_mask = 2
	var path := "res://assets/props/ammo_box/ammo_box.gltf" if k == "ammo" else "res://assets/props/medical_box/medical_box.gltf"
	vis = load(path).instantiate(); add_child(vis)
	vis.scale = Vector3.ONE * (1.2 if k == "ammo" else 1.0)
	var cs := CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = 0.8; cs.shape = s; add_child(cs)
	var l := OmniLight3D.new(); l.light_color = Color(1, 0.85, 0.3) if k == "ammo" else Color(0.4, 1, 0.5); l.omni_range = 1.6; l.light_energy = 1.2; l.position.y = 0.4; add_child(l)
	body_entered.connect(_on_body)

func _process(delta: float) -> void:
	t += delta
	vis.rotation.y = t * 1.5; vis.position.y = 0.15 + sin(t * 3.0) * 0.06

func _on_body(b) -> void:
	if b is Player:
		if kind == "ammo":
			for w in b.ammo.keys():
				var s: Dictionary = Game.weapon_stats(w); b.ammo[w][1] = min(int(b.ammo[w][1]) + int(s["mag"]) * 2, int(s["reserve"]) * 2)
			b.grenades = min(b.grenades + 1, 5)
		else:
			b.hp = min(b.max_hp, b.hp + 40.0)
		Sfx.play("reload_rifle", -10.0, 0.05, 1.4)
		queue_free()
