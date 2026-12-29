extends Node
## Global state: weapon/stage data, save file, settings, developer cheats, slow-motion.

const SAVE_PATH := "user://agent_pinto_save.json"

const WEAPONS := {
	"kernel9": {"name": "Kernel-9 x2", "node": "GUN_Kernel9", "dual": true, "dmg": 24.0, "rate": 6.5, "mag": 30, "reserve": 180, "reload": 1.5, "spread": 1.6, "recoil": 1.0, "pellets": 1, "range": 60.0, "sound": "pistol_shot", "reload_sound": "reload_pistol", "price": 0, "hold": "pistol", "auto": true, "builtin": []},
	"sprout": {"name": "Sprout SMG", "node": "GUN_Sprout", "dual": false, "dmg": 15.0, "rate": 13.0, "mag": 40, "reserve": 280, "reload": 1.8, "spread": 3.2, "recoil": 0.55, "pellets": 1, "range": 45.0, "sound": "smg_shot", "reload_sound": "reload_rifle", "price": 0, "hold": "rifle", "auto": true, "builtin": ["suppressor", "reddot"]},
	"harvester": {"name": "POD-7 Harvester", "node": "GUN_Harvester", "dual": false, "dmg": 28.0, "rate": 9.0, "mag": 30, "reserve": 210, "reload": 2.0, "spread": 1.8, "recoil": 1.2, "pellets": 1, "range": 80.0, "sound": "rifle_shot", "reload_sound": "reload_rifle", "price": 600, "hold": "rifle", "auto": true, "builtin": ["reddot"]},
	"legume12": {"name": "Legume-12", "node": "GUN_Legume12", "dual": false, "dmg": 15.0, "rate": 1.4, "mag": 6, "reserve": 42, "reload": 2.4, "spread": 6.5, "recoil": 3.0, "pellets": 9, "range": 30.0, "sound": "shotgun_shot", "reload_sound": "shotgun_pump", "price": 700, "hold": "rifle", "auto": true, "builtin": []},
	"longpod": {"name": "Longpod", "node": "GUN_Longpod", "dual": false, "dmg": 160.0, "rate": 0.9, "mag": 5, "reserve": 30, "reload": 2.6, "spread": 0.15, "recoil": 4.0, "pellets": 1, "range": 160.0, "sound": "sniper_shot", "reload_sound": "bolt_cycle", "price": 1000, "hold": "rifle", "auto": true, "builtin": ["scope"]},
	"podrocket": {"name": "Podrocket", "node": "GUN_PodRocket", "dual": false, "dmg": 190.0, "rate": 0.8, "mag": 1, "reserve": 10, "reload": 2.0, "spread": 0.5, "recoil": 5.0, "pellets": 1, "range": 120.0, "sound": "rocket_launch", "reload_sound": "reload_rifle", "price": 1400, "hold": "rifle", "auto": true, "builtin": [], "rocket": true},
}
const WEAPON_ORDER := ["kernel9", "sprout", "harvester", "legume12", "longpod", "podrocket"]

const ATTACHMENTS := {
	"sight": [{"id": "none", "name": "Iron sights", "price": 0}, {"id": "reddot", "name": "Red-dot sight", "price": 200}, {"id": "scope", "name": "4x scope", "price": 350}],
	"muzzle": [{"id": "none", "name": "Bare muzzle", "price": 0}, {"id": "suppressor", "name": "Suppressor", "price": 300}],
	"mag": [{"id": "none", "name": "Standard mag", "price": 0}, {"id": "extmag", "name": "Extended mag", "price": 250}],
	"laser": [{"id": "none", "name": "No laser", "price": 0}, {"id": "laser", "name": "Laser sight", "price": 200}],
	"paint": [{"id": "factory", "name": "Factory", "price": 0}, {"id": "jungle", "name": "Jungle", "price": 100}, {"id": "desert", "name": "Desert", "price": 100},
		{"id": "arctic", "name": "Arctic", "price": 150}, {"id": "midnight", "name": "Midnight", "price": 150}, {"id": "crimson", "name": "Crimson", "price": 200},
		{"id": "beanpink", "name": "Bean Pink", "price": 200}, {"id": "gold", "name": "24K Gold", "price": 800}],
}
const PAINTS := {"jungle": [Color(0.18, 0.24, 0.12), 0.1, 0.6], "desert": [Color(0.62, 0.5, 0.33), 0.05, 0.7], "arctic": [Color(0.86, 0.88, 0.9), 0.05, 0.55],
	"midnight": [Color(0.04, 0.05, 0.08), 0.6, 0.35], "crimson": [Color(0.5, 0.03, 0.04), 0.4, 0.35], "beanpink": [Color(0.95, 0.5, 0.62), 0.1, 0.45], "gold": [Color(1.0, 0.72, 0.25), 1.0, 0.22]}

const WARDROBE := {
	"bandana": {"label": "Bandana", "options": [["red", "Classic Red", Color(0.75, 0.16, 0.16)], ["black", "Black Ops", Color(0.06, 0.06, 0.07)], ["blue", "Navy", Color(0.1, 0.2, 0.55)], ["green", "Jungle", Color(0.16, 0.4, 0.14)], ["gold", "Gold", Color(0.9, 0.65, 0.1)], ["white", "White", Color(0.92, 0.92, 0.9)], ["none", "None", null]]},
	"vest_style": {"label": "Vest style", "options": [["tactical", "Tactical vest", null], ["plate", "Plate carrier", null], ["suit", "Agent suit", null], ["none", "Bare bean", null]]},
	"vest_color": {"label": "Vest colour", "options": [["olive", "Olive", Color(1, 1, 1)], ["black", "Black", Color(0.18, 0.18, 0.2)], ["tan", "Desert tan", Color(1.45, 1.2, 0.85)], ["urban", "Urban grey", Color(0.9, 0.95, 1.1)], ["navy", "Navy", Color(0.45, 0.55, 1.2)]]},
	"eyes": {"label": "Eyewear", "options": [["none", "None", null], ["shades", "Sunglasses", null]]},
	"hat": {"label": "Headwear", "options": [["none", "None", null], ["beret", "Beret", null], ["cap", "Cap", null], ["helmet", "Helmet", null], ["fedora", "Fedora", null]]},
	"hat_color": {"label": "Hat colour", "options": [["black", "Black", Color(0.08, 0.08, 0.09)], ["red", "Red", Color(0.6, 0.08, 0.08)], ["green", "Green", Color(0.15, 0.28, 0.13)], ["tan", "Tan", Color(0.6, 0.48, 0.32)], ["white", "White", Color(0.85, 0.85, 0.83)]]},
	"skin": {"label": "Bean", "options": [["pinto", "Pinto", Color(1, 1, 1)], ["kidney", "Kidney", Color(0.85, 0.5, 0.42)], ["black", "Black bean", Color(0.38, 0.3, 0.3)], ["navy", "Navy bean", Color(1.15, 1.12, 1.05)], ["lima", "Lima", Color(0.85, 1.05, 0.6)], ["cocoa", "Cocoa", Color(0.62, 0.45, 0.34)]]},
}

const STAGES := [
	{"id": "warehouse", "name": "Warehouse Showdown", "subtitle": "Dockside warehouse, sunset", "boss": "Big Garbanzo", "reward": 500, "objective": "Clear the warehouse"},
	{"id": "rooftop", "name": "Rooftop Run", "subtitle": "Downtown rooftop, night", "boss": "Lima the Sniper", "reward": 750, "objective": "Destroy the 3 radio jammers"},
	{"id": "docks", "name": "Dockside Payback", "subtitle": "Container port, dusk", "boss": "Captain Kidney", "reward": 1000, "objective": "Break through to the boat"},
]

var data := {}
var dev := {"unlimited_ammo": false, "god": false, "one_hit": false, "time_scale": 1.0, "player_speed": 1.0, "jump": 1.0, "damage": 1.0, "enemy_count": 1.0, "enemy_accuracy": 1.0, "gore": 1.0, "fov": 70.0}
var slowmo := 1.0
var hitstop := 0.0
var current_stage := 0
var last_result := {}
var capture_mode := ""

var touch := {"move": Vector2.ZERO, "look": Vector2.ZERO, "fire": false, "pressed": {}}
var bot := {}   # scripted pilot used for capture/demo

func press(action: String) -> void:
	touch["pressed"][action] = true

func consume(action: String) -> bool:
	if touch["pressed"].get(action, false):
		touch["pressed"][action] = false
		return true
	return false

func _setup_input() -> void:
	var keys := {"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN], "move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "dive": [KEY_SHIFT, KEY_CTRL], "reload": [KEY_R], "switch": [KEY_Q, KEY_E], "grenade": [KEY_G], "bullet_time": [KEY_T, KEY_F],
		"pause": [KEY_ESCAPE, KEY_P], "dev": [KEY_QUOTELEFT, KEY_F1]}
	var pads := {"jump": JOY_BUTTON_A, "dive": JOY_BUTTON_B, "reload": JOY_BUTTON_X, "switch": JOY_BUTTON_Y, "grenade": JOY_BUTTON_LEFT_SHOULDER,
		"bullet_time": JOY_BUTTON_RIGHT_SHOULDER, "pause": JOY_BUTTON_START, "dev": JOY_BUTTON_BACK}
	for a in keys.keys():
		if not InputMap.has_action(a): InputMap.add_action(a)
		for k in keys[a]:
			var e := InputEventKey.new(); e.physical_keycode = k; InputMap.action_add_event(a, e)
		if pads.has(a):
			var j := InputEventJoypadButton.new(); j.button_index = pads[a]; InputMap.action_add_event(a, j)
	if not InputMap.has_action("fire"): InputMap.add_action("fire")
	var mb := InputEventMouseButton.new(); mb.button_index = MOUSE_BUTTON_LEFT; InputMap.action_add_event("fire", mb)
	var rt := InputEventJoypadMotion.new(); rt.axis = JOY_AXIS_TRIGGER_RIGHT; rt.axis_value = 1.0; InputMap.action_add_event("fire", rt)
	for pair in [["move_left", JOY_AXIS_LEFT_X, -1.0], ["move_right", JOY_AXIS_LEFT_X, 1.0], ["move_forward", JOY_AXIS_LEFT_Y, -1.0], ["move_back", JOY_AXIS_LEFT_Y, 1.0]]:
		var jm := InputEventJoypadMotion.new(); jm.axis = pair[1]; jm.axis_value = pair[2]; InputMap.action_add_event(pair[0], jm)
	var wu := InputEventMouseButton.new(); wu.button_index = MOUSE_BUTTON_WHEEL_UP; InputMap.action_add_event("switch", wu)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	load_game()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="): capture_mode = a.substr(10)

func default_data() -> Dictionary:
	var att := {}
	for w in WEAPON_ORDER: att[w] = {"sight": "none", "muzzle": "none", "mag": "none", "laser": "none", "paint": "factory"}
	return {"money": 300, "unlocked": 1, "cleared": [], "best": {}, "owned_weapons": ["kernel9", "sprout"], "owned_att": [], "attachments": att,
		"wardrobe": {"bandana": "red", "vest_style": "tactical", "vest_color": "olive", "eyes": "none", "hat": "none", "hat_color": "black", "skin": "pinto"},
		"settings": {"gore": 2, "music": 0.7, "sfx": 0.9, "sens": 1.0, "invert_y": false, "aim_assist": true, "show_fps": false, "res_scale": 1.0}}

func load_game() -> void:
	data = default_data()
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			for k in d.keys():
				if data.has(k) and data[k] is Dictionary and d[k] is Dictionary:
					for kk in d[k].keys(): data[k][kk] = d[k][kk]
				else:
					data[k] = d[k]
	if data.has("dev") and data["dev"] is Dictionary:
		for k in data["dev"].keys(): dev[k] = data["dev"][k]

func save_game() -> void:
	data["dev"] = dev
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, " "))

func weapon_stats(id: String) -> Dictionary:
	var s: Dictionary = WEAPONS[id].duplicate()
	var a: Dictionary = data["attachments"][id]
	if a["sight"] == "reddot": s["spread"] *= 0.8
	if a["sight"] == "scope": s["spread"] *= 0.55; s["rate"] *= 0.92; s["zoom"] = true
	if a["muzzle"] == "suppressor": s["dmg"] *= 0.88; s["spread"] *= 0.9; s["suppressed"] = true
	if a["mag"] == "extmag": s["mag"] = int(ceil(s["mag"] * 1.5)); s["reload"] *= 1.12
	if a["laser"] == "laser": s["spread"] *= 0.75
	if "suppressor" in s["builtin"]: s["suppressed"] = true
	if "scope" in s["builtin"]: s["zoom"] = true
	return s

func is_owned(id: String) -> bool:
	return id in data["owned_weapons"]

func att_owned(key: String) -> bool:
	return key in data["owned_att"] or key.ends_with(":none") or key.ends_with(":factory")

func add_money(n: int) -> void:
	data["money"] = int(data["money"]) + n
	save_game()

func gore_level() -> float:
	return float(data["settings"]["gore"]) / 2.0 * float(dev["gore"])

func update_time_scale() -> void:
	var t := float(dev["time_scale"]) * slowmo
	if hitstop > 0.0: t *= 0.05
	Engine.time_scale = clamp(t, 0.02, 4.0)

func _process(delta: float) -> void:
	if hitstop > 0.0:
		hitstop -= delta / max(Engine.time_scale, 0.01)
	update_time_scale()

func stage_cleared(idx: int, result: Dictionary) -> void:
	last_result = result
	var id: String = STAGES[idx]["id"]
	if not id in data["cleared"]: data["cleared"].append(id)
	var newly := false
	if idx + 1 < STAGES.size() and int(data["unlocked"]) < idx + 2:
		data["unlocked"] = idx + 2; newly = true
	result["unlocked_new"] = newly
	data["best"][id] = result.get("time", 0.0)
	add_money(int(result.get("money", 0)))
	save_game()
