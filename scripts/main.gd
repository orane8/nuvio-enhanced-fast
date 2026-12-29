extends Node
## Root: switches between menu and stages; runs the capture director when launched with --capture=...

var current: Node = null

func _ready() -> void:
	add_to_group("main")
	get_tree().root.scaling_3d_scale = float(Game.data["settings"]["res_scale"])
	if Game.capture_mode != "":
		var d = load("res://scripts/director.gd").new(); d.name = "Director"; add_child(d)
	else:
		go_menu("main")

func _swap(n: Node) -> void:
	get_tree().paused = false
	Game.slowmo = 1.0; Game.touch["fire"] = false; Game.touch["move"] = Vector2.ZERO
	if current: current.queue_free()
	current = n
	add_child(n)

func go_menu(screen := "main") -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play_ambience("")
	_swap(load("res://scripts/menu.gd").new(screen))

func start_stage(i: int) -> void:
	Game.current_stage = i
	var amb := ["amb_warehouse", "amb_city_night", "amb_harbor"]
	Sfx.play_ambience(amb[i])
	_swap(Level.new(i))
