extends RefCounted
class_name UI
## Shared UI styling and reusable panels (settings, developer panel).

const ACCENT := Color(1.0, 0.48, 0.1)
const BG := Color(0.05, 0.06, 0.075, 0.9)
const CARD := Color(0.11, 0.12, 0.145, 0.95)
const TEXT := Color(0.94, 0.93, 0.9)
const MUTED := Color(0.62, 0.64, 0.68)
static var _head: Font
static var _body: Font
static var _theme: Theme

static func head() -> Font:
	if _head == null: _head = load("res://assets/fonts/Anton-Regular.ttf")
	return _head

static func body() -> Font:
	if _body == null:
		var f := FontVariation.new(); f.base_font = load("res://assets/fonts/Inter.ttf"); f.variation_opentype = {"wght": 560}; _body = f
	return _body

static func bold() -> Font:
	var f := FontVariation.new(); f.base_font = load("res://assets/fonts/Inter.ttf"); f.variation_opentype = {"wght": 760}; return f

static func sb(col: Color, radius := 14, border := 0, bcol := Color(0, 0, 0, 0), pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = col; s.set_corner_radius_all(radius)
	s.border_color = bcol; s.set_border_width_all(border)
	s.content_margin_left = pad; s.content_margin_right = pad; s.content_margin_top = pad * 0.6; s.content_margin_bottom = pad * 0.6
	s.anti_aliasing = true
	return s

static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new()
	t.default_font = body(); t.default_font_size = 22
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("normal", "Button", sb(Color(0.16, 0.17, 0.2, 0.96), 12, 1, Color(1, 1, 1, 0.06), 16))
	t.set_stylebox("hover", "Button", sb(Color(0.22, 0.23, 0.27, 0.98), 12, 1, Color(1, 1, 1, 0.12), 16))
	t.set_stylebox("pressed", "Button", sb(ACCENT, 12, 0, Color(0, 0, 0, 0), 16))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", sb(Color(0.12, 0.12, 0.13, 0.8), 12, 0, Color(0, 0, 0, 0), 16))
	t.set_color("font_color", "Button", TEXT); t.set_color("font_hover_color", "Button", Color.WHITE); t.set_color("font_pressed_color", "Button", Color(0.08, 0.05, 0.02))
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.45, 0.47))
	t.set_stylebox("panel", "PanelContainer", sb(BG, 20, 1, Color(1, 1, 1, 0.07), 22))
	var track := sb(Color(0.2, 0.21, 0.24), 6, 0, Color(0, 0, 0, 0), 0); track.content_margin_top = 5; track.content_margin_bottom = 5
	t.set_stylebox("slider", "HSlider", track)
	var fill := sb(ACCENT, 6, 0, Color(0, 0, 0, 0), 0); fill.content_margin_top = 5; fill.content_margin_bottom = 5
	t.set_stylebox("grabber_area", "HSlider", fill); t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _circle_tex(30, Color.WHITE)); t.set_icon("grabber_highlight", "HSlider", _circle_tex(30, Color(1, 0.85, 0.7)))
	t.set_icon("checked", "CheckButton", _switch_tex(true)); t.set_icon("unchecked", "CheckButton", _switch_tex(false))
	t.set_stylebox("normal", "CheckButton", StyleBoxEmpty.new()); t.set_stylebox("hover", "CheckButton", StyleBoxEmpty.new()); t.set_stylebox("pressed", "CheckButton", StyleBoxEmpty.new())
	t.set_stylebox("hover_pressed", "CheckButton", StyleBoxEmpty.new()); t.set_stylebox("focus", "CheckButton", StyleBoxEmpty.new())
	t.set_color("font_color", "CheckButton", TEXT); t.set_color("font_hover_color", "CheckButton", Color.WHITE); t.set_color("font_pressed_color", "CheckButton", TEXT); t.set_color("font_hover_pressed_color", "CheckButton", Color.WHITE)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	var vs := sb(Color(1, 1, 1, 0.05), 4, 0, Color(0, 0, 0, 0), 0); t.set_stylebox("scroll", "VScrollBar", vs)
	t.set_stylebox("grabber", "VScrollBar", sb(Color(1, 1, 1, 0.25), 4, 0, Color(0, 0, 0, 0), 0))
	t.set_constant("separation", "VBoxContainer", 10); t.set_constant("separation", "HBoxContainer", 10)
	_theme = t
	return t

static func _circle_tex(size: int, col: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x - c, y - c).length()
			var a: float = clamp(c - d, 0.0, 1.0)
			var sh: float = clamp(c + 1.5 - d, 0.0, 1.0) * 0.35
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a) if a > 0.0 else Color(0, 0, 0, sh))
	return ImageTexture.create_from_image(img)

static func _switch_tex(on: bool) -> ImageTexture:
	var w := 64; var h := 34
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r := h / 2.0
	var bg := ACCENT if on else Color(0.3, 0.31, 0.35)
	for y in h:
		for x in w:
			var cx: float = clamp(float(x), r, w - r)
			var d := Vector2(x - cx, y - r + 0.5).length()
			var a: float = clamp(r - d, 0.0, 1.0)
			var col := bg
			var kx := (w - r) if on else r
			var kd := Vector2(x - kx, y - r + 0.5).length()
			if kd < r - 2.0:
				col = bg.lerp(Color.WHITE, clamp(r - 3.0 - kd, 0.0, 1.0))
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	return ImageTexture.create_from_image(img)

static func label(text: String, size := 22, heading := false, col := TEXT) -> Label:
	var l := Label.new(); l.text = text
	l.add_theme_font_override("font", head() if heading else body()); l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

static func button(text: String, cb: Callable, size := 24, min_h := 64) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_override("font", bold()); b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(func(): Sfx.play("ui_click", -6.0); cb.call())
	return b

static func accent_button(text: String, cb: Callable, size := 28, min_h := 72) -> Button:
	var b := button(text, cb, size, min_h)
	b.add_theme_stylebox_override("normal", sb(ACCENT, 12, 0, Color(0, 0, 0, 0), 18))
	b.add_theme_stylebox_override("hover", sb(Color(1, 0.58, 0.25), 12, 0, Color(0, 0, 0, 0), 18))
	b.add_theme_color_override("font_color", Color(0.1, 0.05, 0.02)); b.add_theme_color_override("font_hover_color", Color(0.1, 0.05, 0.02))
	b.add_theme_font_override("font", head())
	return b

static func toggle(text: String, on: bool, cb: Callable) -> CheckButton:
	var c := CheckButton.new(); c.text = text; c.button_pressed = on; c.custom_minimum_size = Vector2(0, 54)
	c.add_theme_font_override("font", bold()); c.add_theme_font_size_override("font_size", 22)
	c.toggled.connect(func(v): Sfx.play("ui_click", -8.0); cb.call(v))
	return c

static func slider(text: String, v: float, lo: float, hi: float, step: float, cb: Callable, fmt := "%.2f") -> VBoxContainer:
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 2)
	var row := HBoxContainer.new()
	var l := label(text, 20, false, MUTED); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var val := label(fmt % v, 20, false, TEXT)
	row.add_child(l); row.add_child(val); box.add_child(row)
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = step; s.value = v; s.custom_minimum_size = Vector2(0, 40)
	s.value_changed.connect(func(x): val.text = fmt % x; cb.call(x))
	box.add_child(s)
	return box

static func section(text: String) -> Label:
	var l := label(text.to_upper(), 22, true, ACCENT); return l

static func dev_panel(level: Node, on_close: Callable) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme = theme()
	p.add_theme_stylebox_override("panel", sb(Color(0.04, 0.045, 0.055, 0.93), 22, 2, Color(1, 0.48, 0.1, 0.6), 24))
	var v := VBoxContainer.new(); p.add_child(v)
	var top := HBoxContainer.new(); v.add_child(top)
	var title := label("DEVELOPER PANEL", 36, true, ACCENT); title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(title)
	top.add_child(button("Close", on_close, 22, 54))
	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var cols := HBoxContainer.new(); cols.add_theme_constant_override("separation", 28); cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(cols)
	var c1 := VBoxContainer.new(); c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cols.add_child(c1)
	var c2 := VBoxContainer.new(); c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cols.add_child(c2)
	var d: Dictionary = Game.dev
	c1.add_child(section("Cheats"))
	c1.add_child(toggle("Unlimited bullets & grenades", d["unlimited_ammo"], func(x): d["unlimited_ammo"] = x; Game.save_game()))
	c1.add_child(toggle("God mode", d["god"], func(x): d["god"] = x; Game.save_game()))
	c1.add_child(toggle("One-hit kills", d["one_hit"], func(x): d["one_hit"] = x; Game.save_game()))
	c1.add_child(section("Actions"))
	var g1 := GridContainer.new(); g1.columns = 2; g1.add_theme_constant_override("h_separation", 10); g1.add_theme_constant_override("v_separation", 10); c1.add_child(g1)
	_gbtn(g1, "Unlock all stages", func(): Game.data["unlocked"] = Game.STAGES.size(); Game.save_game())
	_gbtn(g1, "Unlock all guns", unlock_all_guns)
	_gbtn(g1, "+ $5,000", func(): Game.add_money(5000); Sfx.play("coins"))
	if level:
		_gbtn(g1, "Spawn 3 enemies", func(): level.spawn_enemy("thug"); level.spawn_enemy("gunner"); level.spawn_enemy("heavy"))
		_gbtn(g1, "Spawn boss", func(): level.spawn_enemy(["boss_garbanzo", "boss_lima", "boss_kidney"][level.stage_idx]))
		_gbtn(g1, "Kill all enemies", func(): kill_all(level))
	_gbtn(g1, "Reset sliders", func(): reset_dev(); on_close.call())
	c2.add_child(section("Tuning"))
	c2.add_child(slider("Game speed", d["time_scale"], 0.1, 2.0, 0.05, func(x): d["time_scale"] = x, "%.2fx"))
	c2.add_child(slider("Player speed", d["player_speed"], 0.5, 3.0, 0.05, func(x): d["player_speed"] = x, "%.2fx"))
	c2.add_child(slider("Jump height", d["jump"], 0.5, 3.0, 0.05, func(x): d["jump"] = x, "%.2fx"))
	c2.add_child(slider("Damage multiplier", d["damage"], 0.25, 10.0, 0.25, func(x): d["damage"] = x, "%.2fx"))
	c2.add_child(slider("Enemy count", d["enemy_count"], 0.25, 3.0, 0.25, func(x): d["enemy_count"] = x, "%.2fx"))
	c2.add_child(slider("Enemy accuracy", d["enemy_accuracy"], 0.1, 3.0, 0.05, func(x): d["enemy_accuracy"] = x, "%.2fx"))
	c2.add_child(slider("Gore amount", d["gore"], 0.0, 3.0, 0.1, func(x): d["gore"] = x, "%.1fx"))
	c2.add_child(slider("Field of view", d["fov"], 50.0, 110.0, 1.0, func(x): d["fov"] = x, "%d"))
	p.tree_exiting.connect(func(): Game.save_game())
	return p

static func _gbtn(g: Control, t: String, f: Callable) -> void:
	var b := button(t, f, 20, 58); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(b)

static func unlock_all_guns() -> void:
	Game.data["owned_weapons"] = Game.WEAPON_ORDER.duplicate()
	for cat in Game.ATTACHMENTS.keys():
		for o in Game.ATTACHMENTS[cat]:
			var key: String = cat + ":" + o["id"]
			if not key in Game.data["owned_att"]: Game.data["owned_att"].append(key)
	Game.save_game()

static func kill_all(level: Node) -> void:
	for e in level.enemies.duplicate():
		if is_instance_valid(e) and not e.dead: e.take_damage(99999.0, e.global_position + Vector3(0, 0.9, 0), Vector3.UP)

static func reset_dev() -> void:
	for k in ["time_scale", "player_speed", "jump", "damage", "enemy_count", "enemy_accuracy", "gore"]: Game.dev[k] = 1.0
	Game.dev["fov"] = 70.0
	Game.save_game()

static func _set_gore(i: int, btns: Array) -> void:
	Game.data["settings"]["gore"] = i; Game.save_game()
	for j in btns.size(): btns[j].button_pressed = j == i

static func settings_panel(on_close: Callable) -> PanelContainer:
	var p := PanelContainer.new(); p.theme = theme()
	var v := VBoxContainer.new(); p.add_child(v)
	var top := HBoxContainer.new(); v.add_child(top)
	var title := label("SETTINGS", 36, true); title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(title)
	top.add_child(button("Done", func(): Game.save_game(); on_close.call(), 22, 54))
	var s: Dictionary = Game.data["settings"]
	var gore_row := HBoxContainer.new(); v.add_child(label("Gore", 20, false, MUTED)); v.add_child(gore_row)
	var names := ["Off", "Low", "Full", "Extra"]
	var btns := []
	for i in 4:
		var b := button(names[i], _set_gore.bind(i, btns), 20, 54)
		b.toggle_mode = true; b.button_pressed = int(s["gore"]) == i; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btns.append(b); gore_row.add_child(b)
	v.add_child(slider("Music volume", s["music"], 0.0, 1.0, 0.05, func(x): s["music"] = x; Sfx.update_volumes(), "%.2f"))
	v.add_child(slider("Effects volume", s["sfx"], 0.0, 1.0, 0.05, func(x): s["sfx"] = x; Sfx.update_volumes(), "%.2f"))
	v.add_child(slider("Look sensitivity", s["sens"], 0.2, 3.0, 0.05, func(x): s["sens"] = x, "%.2f"))
	v.add_child(slider("Render scale", s["res_scale"], 0.5, 1.0, 0.05, func(x): s["res_scale"] = x; Engine.get_main_loop().root.scaling_3d_scale = x, "%.2f"))
	var row := HBoxContainer.new(); v.add_child(row)
	row.add_child(toggle("Invert look", s["invert_y"], func(x): s["invert_y"] = x))
	row.add_child(toggle("Aim assist", s["aim_assist"], func(x): s["aim_assist"] = x))
	row.add_child(toggle("Show FPS", s["show_fps"], func(x): s["show_fps"] = x))
	return p

static func center_popup(parent: Control, panel: Control, size: Vector2) -> Control:
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.45); dim.set_anchors_preset(Control.PRESET_FULL_RECT); dim.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(dim)
	var cc := CenterContainer.new(); cc.set_anchors_preset(Control.PRESET_FULL_RECT); dim.add_child(cc)
	panel.custom_minimum_size = size
	cc.add_child(panel)
	return dim
