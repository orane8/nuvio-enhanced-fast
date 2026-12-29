extends CanvasLayer
## In-game HUD: touch controls (joystick, look, action buttons), status, minimap, kill feed, banners, pause/dev/results panels.

var level: Node
var root: Control
var canvas: Control
var popup: Control = null
var banner_t := 0.0
var banner_a := ""
var banner_b := ""
var feed: Array = []
var hit_t := 0.0
var boss: Enemy = null
var marker = null
var obj_text := ""
var touch_ui := false
var joy_id := -1
var joy_origin := Vector2.ZERO
var joy_pos := Vector2.ZERO
var look_id := -1
var look_last := Vector2.ZERO
var fire_id := -1
var btn_down := {}
var fps_label: Label
var weapon_flash := 0.0
const BTN := [["fire", "FIRE", Vector2(-165, -165), 80.0], ["dive", "DIVE", Vector2(-330, -95), 52.0], ["jump", "JUMP", Vector2(-70, -315), 48.0],
	["reload", "RELOAD", Vector2(-205, -320), 42.0], ["grenade", "BOMB", Vector2(-345, -230), 42.0], ["switch", "SWAP", Vector2(-70, -440), 40.0], ["bullet_time", "SLO-MO", Vector2(-190, -440), 42.0]]

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	touch_ui = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or Game.capture_mode != ""
	root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.theme = UI.theme(); add_child(root)
	canvas = Control.new(); canvas.set_anchors_preset(Control.PRESET_FULL_RECT); canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(canvas)
	canvas.draw.connect(_draw_hud)
	var tb := HBoxContainer.new(); tb.set_anchors_preset(Control.PRESET_TOP_RIGHT); tb.position = Vector2(-206, 18); tb.size = Vector2(190, 56); root.add_child(tb)
	tb.anchor_left = 1.0; tb.anchor_right = 1.0; tb.offset_left = -206; tb.offset_right = -16; tb.offset_top = 16; tb.offset_bottom = 72
	var dev := UI.button("DEV", open_dev, 20, 56); dev.custom_minimum_size = Vector2(90, 56); dev.add_theme_color_override("font_color", UI.ACCENT); tb.add_child(dev)
	var pz := UI.button("II", open_pause, 22, 56); pz.custom_minimum_size = Vector2(90, 56); tb.add_child(pz)
	fps_label = UI.label("", 18, false, UI.MUTED); fps_label.position = Vector2(20, 120); root.add_child(fps_label)

func any_menu_open() -> bool:
	return popup != null

func _process(delta: float) -> void:
	var rd: float = delta / max(Engine.time_scale, 0.05) if not get_tree().paused else delta
	banner_t = max(0.0, banner_t - rd)
	hit_t = max(0.0, hit_t - rd)
	weapon_flash = max(0.0, weapon_flash - rd)
	for f in feed: f[3] -= rd
	feed = feed.filter(func(f): return f[3] > 0.0)
	fps_label.visible = Game.data["settings"]["show_fps"]
	fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	canvas.queue_redraw()
	if Input.is_action_just_pressed("pause"):
		if popup: close_popup()
		else: open_pause()
	if Input.is_action_just_pressed("dev"):
		if popup: close_popup()
		else: open_dev()

# ------------------------------------------------------------------ touch input
func _btn_center(b: Array, s: Vector2) -> Vector2:
	return s + b[2]

func _input(e: InputEvent) -> void:
	if not touch_ui or popup != null or level == null or level.finished: return
	var s := root.get_viewport_rect().size
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.position.y < 110 and e.position.x > s.x - 240: return
			for b in BTN:
				if e.position.distance_to(_btn_center(b, s)) < b[3] * 1.15:
					btn_down[b[0]] = e.index
					if b[0] == "fire":
						fire_id = e.index; look_last = e.position; Game.touch["fire"] = true
					else:
						Game.press(b[0])
					get_viewport().set_input_as_handled(); return
			if e.position.x < s.x * 0.42 and joy_id == -1:
				joy_id = e.index; joy_origin = e.position; joy_pos = e.position
			elif look_id == -1:
				look_id = e.index; look_last = e.position
			get_viewport().set_input_as_handled()
		else:
			if e.index == joy_id: joy_id = -1; Game.touch["move"] = Vector2.ZERO
			if e.index == look_id: look_id = -1
			if e.index == fire_id: fire_id = -1; Game.touch["fire"] = false
			for k in btn_down.keys():
				if btn_down[k] == e.index: btn_down.erase(k)
	elif e is InputEventScreenDrag:
		if e.index == joy_id:
			joy_pos = e.position
			var v: Vector2 = (joy_pos - joy_origin) / 90.0
			if v.length() > 1.0: v = v.normalized()
			Game.touch["move"] = v
		elif e.index == look_id or e.index == fire_id:
			Game.touch["look"] += e.position - look_last
			look_last = e.position
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ public API used by level/player
func banner(a: String, b: String) -> void:
	banner_a = a; banner_b = b; banner_t = 2.6

func set_objective(t: String) -> void:
	obj_text = t

func killfeed(killer: String, victim: String, weapon: String) -> void:
	feed.push_front([killer, victim, weapon, 4.0])
	if feed.size() > 5: feed.pop_back()

func hitmarker() -> void:
	hit_t = 0.14

func show_boss(e: Enemy) -> void:
	boss = e

func set_marker(p) -> void:
	marker = p

func on_weapon_changed() -> void:
	weapon_flash = 1.2

# ------------------------------------------------------------------ drawing
func _draw_hud() -> void:
	if level == null or level.player == null: return
	var c := canvas
	var s := c.size
	var p: Player = level.player
	var hf := UI.head(); var bf := UI.bold()
	# damage vignette & slow-mo tint
	if p.hurt_flash > 0.0:
		_vignette(c, s, Color(0.8, 0.0, 0.0, 0.45 * p.hurt_flash))
	if p.hp < 35.0 and not p.dead:
		_vignette(c, s, Color(0.6, 0.0, 0.0, 0.25 + 0.15 * sin(Time.get_ticks_msec() * 0.008)))
	if Game.slowmo < 0.9:
		_vignette(c, s, Color(0.1, 0.35, 0.9, 0.22))
		c.draw_string(hf, Vector2(s.x / 2 - 120, s.y - 150), "SLOW MOTION", HORIZONTAL_ALIGNMENT_CENTER, 240, 28, Color(0.6, 0.85, 1.0, 0.8))
	# crosshair
	var cc := s / 2
	var gap := 10.0 + (float(p.stats.get("spread", 2.0)) + p.spread_bloom) * 4.0
	var col := Color(1, 1, 1, 0.9)
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		c.draw_line(cc + d * gap, cc + d * (gap + 12), Color(0, 0, 0, 0.6), 4.0)
		c.draw_line(cc + d * gap, cc + d * (gap + 12), col, 2.0)
	c.draw_circle(cc, 2.0, col)
	if hit_t > 0.0:
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			c.draw_line(cc + d * 7, cc + d * 16, Color(1, 0.2, 0.15), 3.0)
	# health + bullet time (top-left)
	var x0 := 24.0; var y0 := 22.0
	c.draw_rect(Rect2(x0 - 8, y0 - 8, 372, 104), Color(0.03, 0.035, 0.045, 0.55), true)
	c.draw_string(hf, Vector2(x0, y0 + 26), "AGENT PINTO", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UI.TEXT)
	c.draw_string(bf, Vector2(x0 + 190, y0 + 24), "$%d" % int(Game.data["money"]), HORIZONTAL_ALIGNMENT_RIGHT, 160, 22, Color(0.55, 1.0, 0.55))
	_bar(c, Rect2(x0, y0 + 40, 356, 18), p.hp / p.max_hp, Color(0.9, 0.18, 0.12) if p.hp < 35.0 else Color(0.35, 0.85, 0.35))
	_bar(c, Rect2(x0, y0 + 66, 356, 10), p.bt_meter / 100.0, Color(0.35, 0.7, 1.0) if not p.bt_active else Color(0.6, 0.9, 1.0))
	if Game.dev["god"] or Game.dev["unlimited_ammo"] or Game.dev["one_hit"]:
		var tags := []
		if Game.dev["god"]: tags.append("GOD")
		if Game.dev["unlimited_ammo"]: tags.append("INF AMMO")
		if Game.dev["one_hit"]: tags.append("1-HIT")
		c.draw_string(bf, Vector2(x0, y0 + 104), "DEV: " + " · ".join(tags), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UI.ACCENT)
	# objective (top centre)
	if obj_text != "":
		var w: float = min(s.x - 2.0 * 420.0, 560.0)
		c.draw_rect(Rect2(s.x / 2 - w / 2, 16, w, 44), Color(0.03, 0.035, 0.045, 0.6), true)
		c.draw_rect(Rect2(s.x / 2 - w / 2, 16, 5, 44), UI.ACCENT, true)
		c.draw_string(bf, Vector2(s.x / 2 - w / 2 + 16, 46), obj_text, HORIZONTAL_ALIGNMENT_LEFT, w - 24, 21, UI.TEXT)
	if boss and is_instance_valid(boss) and not boss.dead:
		var bw: float = min(s.x - 2.0 * 420.0, 560.0)
		c.draw_string(hf, Vector2(s.x / 2 - bw / 2, 92), boss.info["name"].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.75, 0.6))
		_bar(c, Rect2(s.x / 2 - bw / 2, 100, bw, 14), boss.hp / boss.max_hp, Color(0.85, 0.12, 0.1))
	# minimap (top right)
	_minimap(c, Vector2(s.x - 108, 178), 88.0, p)
	# kill feed
	var fy := 290.0
	var fx_right := s.x - 16.0
	if touch_ui:
		fy = 88.0; fx_right = s.x - 214.0
	for f in feed:
		var a: float = clamp(f[3], 0.0, 1.0)
		var t: String = "%s  >  %s" % [f[0], f[1]]
		var tw := bf.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		c.draw_rect(Rect2(fx_right - tw - 20, fy - 22, tw + 20, 30), Color(0, 0, 0, 0.5 * a), true)
		c.draw_string(bf, Vector2(fx_right - tw - 10, fy), f[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.6, 0.9, 1.0, a))
		c.draw_string(bf, Vector2(fx_right - tw - 10 + bf.get_string_size(f[0] + "  ", HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, fy), ">  " + f[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.55, 0.45, a))
		fy += 34
	# weapon + ammo
	var id: String = p.cur_id()
	var am: Array = p.ammo[id]
	var ax := s.x * 0.5 if touch_ui else s.x - 260.0
	var ay := s.y - 34.0
	var wname: String = Game.WEAPONS[id]["name"].to_upper()
	var reload_txt := "RELOADING" if p.reload_t > 0.0 else ""
	c.draw_rect(Rect2(ax - 150, ay - 76, 300, 92), Color(0.03, 0.035, 0.045, 0.55 + 0.3 * weapon_flash), true)
	c.draw_string(hf, Vector2(ax - 140, ay - 44), wname, HORIZONTAL_ALIGNMENT_LEFT, 280, 24, UI.ACCENT if weapon_flash > 0.0 else UI.TEXT)
	var inf: bool = Game.dev["unlimited_ammo"]
	c.draw_string(hf, Vector2(ax - 140, ay + 4), "%d" % am[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(1, 0.3, 0.2) if am[0] <= int(p.stats["mag"]) / 4 else UI.TEXT)
	c.draw_string(bf, Vector2(ax - 60, ay - 2), "/ " + ("INF" if inf else str(am[1])), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UI.MUTED)
	c.draw_string(bf, Vector2(ax + 40, ay - 2), "BOMBS %s" % ("INF" if inf else str(p.grenades)), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.MUTED)
	if reload_txt != "": c.draw_string(hf, Vector2(s.x / 2 - 80, s.y / 2 + 70), reload_txt, HORIZONTAL_ALIGNMENT_CENTER, 160, 24, Color(1, 0.85, 0.4))
	# objective marker
	if marker is Vector3:
		var cam := get_viewport().get_camera_3d()
		if cam and not cam.is_position_behind(marker + Vector3(0, 1.5, 0)):
			var sp := cam.unproject_position(marker + Vector3(0, 1.5, 0))
			c.draw_circle(sp, 14, Color(0.2, 1.0, 0.45, 0.85)); c.draw_circle(sp, 6, Color(0, 0, 0, 0.6))
			c.draw_string(bf, sp + Vector2(-40, -22), "%dm" % int(p.global_position.distance_to(marker)), HORIZONTAL_ALIGNMENT_CENTER, 80, 18, Color(0.6, 1, 0.7))
	# touch controls
	if touch_ui and not level.finished:
		if joy_id != -1:
			c.draw_circle(joy_origin, 92, Color(1, 1, 1, 0.08)); c.draw_arc(joy_origin, 92, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0, true)
			var kp := joy_origin + (joy_pos - joy_origin).limit_length(90.0)
			c.draw_circle(kp, 42, Color(1, 1, 1, 0.35))
		else:
			var jo := Vector2(170, s.y - 170)
			c.draw_arc(jo, 92, 0, TAU, 48, Color(1, 1, 1, 0.22), 3.0, true); c.draw_circle(jo, 40, Color(1, 1, 1, 0.14))
			c.draw_string(bf, jo + Vector2(-60, 130), "MOVE", HORIZONTAL_ALIGNMENT_CENTER, 120, 16, Color(1, 1, 1, 0.45))
		for b in BTN:
			var bc := _btn_center(b, s)
			var down: bool = btn_down.has(b[0]) or (b[0] == "fire" and Game.touch["fire"]) or (b[0] == "bullet_time" and p.bt_active)
			var fill := Color(1, 0.48, 0.1, 0.85) if (b[0] == "fire" and down) else (Color(1, 1, 1, 0.32) if down else Color(0.05, 0.06, 0.08, 0.45))
			if b[0] == "fire" and not down: fill = Color(0.75, 0.15, 0.08, 0.55)
			c.draw_circle(bc, b[3], fill)
			c.draw_arc(bc, b[3], 0, TAU, 48, Color(1, 1, 1, 0.55), 2.5, true)
			var fs := 26 if b[0] == "fire" else 16
			c.draw_string(hf if b[0] == "fire" else bf, bc + Vector2(-b[3], fs * 0.36), b[1], HORIZONTAL_ALIGNMENT_CENTER, b[3] * 2, fs, Color(1, 1, 1, 0.95))
	elif not touch_ui and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and popup == null and not level.finished:
		c.draw_string(bf, Vector2(s.x / 2 - 300, s.y - 140), "Click to aim · WASD move · Shift dive · Space jump · R reload · Q swap · G bomb · T slow-mo · ` dev", HORIZONTAL_ALIGNMENT_CENTER, 600, 16, Color(1, 1, 1, 0.7))
	# banner
	if banner_t > 0.0:
		var a: float = clamp(banner_t * 2.0, 0.0, 1.0) * clamp((2.6 - banner_t) * 4.0, 0.0, 1.0)
		var by := s.y * 0.3
		c.draw_rect(Rect2(0, by - 64, s.x, 104), Color(0, 0, 0, 0.45 * a), true)
		c.draw_rect(Rect2(0, by - 64, s.x, 3), Color(1, 0.48, 0.1, a), true)
		c.draw_string(hf, Vector2(0, by), banner_a, HORIZONTAL_ALIGNMENT_CENTER, s.x, 58, Color(1, 1, 1, a))
		c.draw_string(bf, Vector2(0, by + 32), banner_b, HORIZONTAL_ALIGNMENT_CENTER, s.x, 22, Color(1, 0.8, 0.6, a))

func _vignette(c: Control, s: Vector2, col: Color) -> void:
	var w := 70.0
	for i in 6:
		var a := col.a * (1.0 - i / 6.0)
		var cc := Color(col.r, col.g, col.b, a * 0.5)
		var o := i * w / 6.0
		c.draw_rect(Rect2(o, 0, w / 6.0, s.y), cc); c.draw_rect(Rect2(s.x - o - w / 6.0, 0, w / 6.0, s.y), cc)
		c.draw_rect(Rect2(0, o, s.x, w / 6.0), cc); c.draw_rect(Rect2(0, s.y - o - w / 6.0, s.x, w / 6.0), cc)

func _bar(c: Control, r: Rect2, f: float, col: Color) -> void:
	c.draw_rect(r, Color(0, 0, 0, 0.55), true)
	c.draw_rect(Rect2(r.position, Vector2(r.size.x * clamp(f, 0.0, 1.0), r.size.y)), col, true)
	c.draw_rect(r, Color(1, 1, 1, 0.25), false, 1.5)

func _minimap(c: Control, ctr: Vector2, rad: float, p: Player) -> void:
	c.draw_circle(ctr, rad + 4, Color(0, 0, 0, 0.35))
	c.draw_circle(ctr, rad, Color(0.06, 0.08, 0.1, 0.72))
	c.draw_arc(ctr, rad, 0, TAU, 48, Color(1, 1, 1, 0.3), 2.0, true)
	c.draw_arc(ctr, rad * 0.5, 0, TAU, 32, Color(1, 1, 1, 0.08), 1.0, true)
	var scale := rad / 26.0
	var rot := -p.yaw
	var to_map := func(w: Vector3) -> Vector2:
		var d := Vector2(w.x - p.global_position.x, w.z - p.global_position.z).rotated(rot) * scale
		return ctr + d.limit_length(rad - 5)
	for cp in level.cover_points:
		c.draw_circle(to_map.call(cp), 1.5, Color(1, 1, 1, 0.12))
	for j in level.jammers:
		if is_instance_valid(j) and not j.dead: c.draw_rect(Rect2(to_map.call(j.global_position) - Vector2(5, 5), Vector2(10, 10)), Color(1, 0.8, 0.2))
	for e in level.enemies:
		if is_instance_valid(e) and not e.dead:
			c.draw_circle(to_map.call(e.global_position), 7.0 if e.type.begins_with("boss") else 4.5, Color(1, 0.25, 0.2))
	if marker is Vector3: c.draw_circle(to_map.call(marker), 6, Color(0.2, 1, 0.45))
	c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(0, -9), ctr + Vector2(6, 6), ctr + Vector2(-6, 6)]), Color(0.4, 0.85, 1.0))

# ------------------------------------------------------------------ panels
func _open(panel: Control, size: Vector2) -> void:
	close_popup()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.touch["fire"] = false; Game.touch["move"] = Vector2.ZERO
	popup = UI.center_popup(root, panel, size)

func close_popup() -> void:
	if popup:
		popup.queue_free(); popup = null
	if level and not level.finished: get_tree().paused = false

func open_pause() -> void:
	if level.finished: return
	var p := PanelContainer.new(); p.theme = UI.theme()
	var v := VBoxContainer.new(); p.add_child(v)
	v.add_child(UI.label("PAUSED", 48, true))
	v.add_child(UI.label(level.stage["name"] + "  ·  " + level.objective, 18, false, UI.MUTED))
	v.add_child(UI.accent_button("RESUME", close_popup))
	v.add_child(UI.button("Settings", open_settings))
	v.add_child(UI.button("Developer panel", open_dev))
	v.add_child(UI.button("Restart stage", func(): get_tree().paused = false; _main().start_stage(level.stage_idx)))
	v.add_child(UI.button("Quit to menu", func(): get_tree().paused = false; _main().go_menu("main")))
	_open(p, Vector2(520, 0))

func open_settings() -> void:
	_open(UI.settings_panel(close_popup), Vector2(760, 0))

func open_dev() -> void:
	var s := root.get_viewport_rect().size
	_open(UI.dev_panel(level, close_popup), Vector2(min(s.x - 60, 1100), s.y - 60))

func _main() -> Node:
	return get_tree().get_first_node_in_group("main")

func show_complete(res: Dictionary) -> void:
	await get_tree().create_timer(0.6, false).timeout
	close_popup()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p := PanelContainer.new(); p.theme = UI.theme()
	p.add_theme_stylebox_override("panel", UI.sb(Color(0.04, 0.045, 0.055, 0.94), 22, 2, Color(1, 0.48, 0.1, 0.5), 30))
	var v := VBoxContainer.new(); p.add_child(v)
	v.add_child(UI.label("STAGE CLEAR", 64, true, UI.ACCENT))
	v.add_child(UI.label(level.stage["name"], 26, false, UI.TEXT))
	var g := GridContainer.new(); g.columns = 5; g.add_theme_constant_override("h_separation", 26); v.add_child(g)
	var t: float = res["time"]
	var stats := [["TIME", "%d:%02d" % [int(t) / 60, int(t) % 60]], ["KILLS", str(res["kills"])], ["ACCURACY", "%d%%" % int(res["accuracy"] * 100.0)], ["HEALTH", "%d" % int(res["hp"])], ["CASH", "+$%d" % res["money"]]]
	for st in stats:
		var b := VBoxContainer.new(); b.add_theme_constant_override("separation", 0)
		b.add_child(UI.label(st[0], 16, false, UI.MUTED)); b.add_child(UI.label(st[1], 40, true, Color(0.55, 1, 0.55) if st[0] == "CASH" else UI.TEXT))
		g.add_child(b)
	var nxt: int = level.stage_idx + 1
	if nxt < Game.STAGES.size():
		var un := PanelContainer.new(); un.add_theme_stylebox_override("panel", UI.sb(Color(1, 0.48, 0.1, 0.14), 14, 1, Color(1, 0.48, 0.1, 0.6), 16))
		var h := HBoxContainer.new(); un.add_child(h)
		h.add_child(UI.label("UNLOCKED", 22, true, UI.ACCENT))
		h.add_child(UI.label("Stage %d: %s" % [nxt + 1, Game.STAGES[nxt]["name"]], 22, false, UI.TEXT))
		v.add_child(un)
		var row := HBoxContainer.new(); v.add_child(row)
		var b1 := UI.accent_button("NEXT STAGE", func(): get_tree().paused = false; _main().start_stage(nxt)); b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(b1)
		var b2 := UI.button("Stage select", func(): get_tree().paused = false; _main().go_menu("stages")); b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(b2)
	else:
		v.add_child(UI.label("All stages cleared. The bean underworld trembles.", 22, false, UI.TEXT))
		v.add_child(UI.accent_button("MAIN MENU", func(): get_tree().paused = false; _main().go_menu("main")))
	popup = UI.center_popup(root, p, Vector2(820, 0))

func show_fail() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p := PanelContainer.new(); p.theme = UI.theme()
	var v := VBoxContainer.new(); p.add_child(v)
	v.add_child(UI.label("MISSION FAILED", 56, true, Color(1, 0.3, 0.25)))
	v.add_child(UI.label("Agent Pinto got mashed. Try the dev panel if you need a hand.", 20, false, UI.MUTED))
	v.add_child(UI.accent_button("RETRY", func(): get_tree().paused = false; _main().start_stage(level.stage_idx)))
	v.add_child(UI.button("Quit to menu", func(): get_tree().paused = false; _main().go_menu("main")))
	popup = UI.center_popup(root, p, Vector2(620, 0))
