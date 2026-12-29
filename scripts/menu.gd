extends Node3D
## Main menu, stage select, wardrobe (3D preview), gunsmith (3D gun + attachments), settings, dev panel.

var screen := "main"
var ui: Control
var layer: CanvasLayer
var content: Control
var pinto: PintoModel
var cam: Camera3D
var gun_holder: Node3D
var gun_node: Node3D
var smith_weapon := "kernel9"
var popup: Control = null
var cam_target := Transform3D()
var spin := 0.0
var drag_spin := 0.0
var money_label: Label

func _init(start := "main") -> void:
	screen = start

func _ready() -> void:
	_build_world()
	layer = CanvasLayer.new(); add_child(layer)
	ui = Control.new(); ui.set_anchors_preset(Control.PRESET_FULL_RECT); ui.theme = UI.theme(); ui.mouse_filter = Control.MOUSE_FILTER_PASS; layer.add_child(ui)
	ui.gui_input.connect(_on_bg_input)
	Sfx.play_music("music_menu"); Sfx.play_ambience("")
	show_screen(screen)

func _build_world() -> void:
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.02, 0.02, 0.025)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.35, 0.38, 0.45); e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_white = 6.0
	e.glow_enabled = true; e.glow_intensity = 0.5; e.glow_hdr_threshold = 1.2
	e.fog_enabled = true; e.fog_light_color = Color(0.25, 0.2, 0.18); e.fog_density = 0.02
	e.adjustment_enabled = true; e.adjustment_contrast = 1.1; e.adjustment_saturation = 1.1
	we.environment = e; add_child(we)
	var lv := Level.new(0)   # borrow material + prop helpers without running a stage
	lv.geo = Node3D.new(); add_child(lv.geo)
	lv.box(Vector3(0, -0.25, 0), Vector3(30, 0.5, 20), lv.pbr("cracked_concrete", 0.3, Color(0.8, 0.78, 0.76), 0.6), false)
	lv.box(Vector3(0, 1.25, -4.2), Vector3(30, 2.5, 0.3), lv.pbr("rough_concrete", 0.4), false)
	lv.box(Vector3(0, 6.0, -4.3), Vector3(30, 7.0, 0.2), lv.pbr("rusty_corrugated_iron", 0.33, Color.WHITE, 1.0, 0.3), false)
	lv.prop("rollershutter_door", Vector3(2.6, 0, -4.0), 0.0, 1.0, false)
	lv.prop("wooden_crate_01", Vector3(-2.6, 0, -2.6), 0.3, 1.6, false)
	lv.prop("wooden_crate_01", Vector3(-2.5, 0.8, -2.6), 0.1, 1.5, false)
	lv.prop("old_tyre", Vector3(-1.4, 0, -3.3), 0.2, 1.0, false)
	lv.prop("Barrel_01", Vector3(4.6, 0, -3.0), 0.0, 1.0, false)
	lv.prop("Barrel_01", Vector3(5.4, 0, -2.4), 0.7, 1.0, false)
	lv.prop("propane_tank", Vector3(3.8, 0, -3.4), 0.0, 1.0, false)
	lv.prop("security_light", Vector3(0.2, 3.4, -4.0), 0.0, 1.0, false)
	lv.free()
	var key := SpotLight3D.new(); key.light_color = Color(1.0, 0.8, 0.6); key.light_energy = 9.0; key.spot_range = 12; key.spot_angle = 30; key.shadow_enabled = true
	add_child(key); key.position = Vector3(-1.8, 3.8, 3.0); key.look_at(Vector3(0, 0.9, 0))
	var rim := SpotLight3D.new(); rim.light_color = Color(0.45, 0.65, 1.0); rim.light_energy = 10.0; rim.spot_range = 10; rim.spot_angle = 30
	add_child(rim); rim.position = Vector3(2.2, 2.6, -2.5); rim.look_at(Vector3(0, 1.0, 0))
	var sec := SpotLight3D.new(); sec.light_color = Color(1.0, 0.6, 0.3); sec.light_energy = 6.0; sec.spot_range = 9; sec.spot_angle = 40; sec.shadow_enabled = true
	add_child(sec); sec.position = Vector3(0.2, 3.3, -3.5); sec.look_at(Vector3(0.5, 0, -1))
	var fill := OmniLight3D.new(); fill.light_color = Color(0.6, 0.7, 0.9); fill.light_energy = 0.6; fill.omni_range = 8; add_child(fill); fill.position = Vector3(1.5, 1.5, 2.5)
	var stove := OmniLight3D.new(); stove.light_color = Color(1.0, 0.45, 0.15); stove.light_energy = 2.0; stove.omni_range = 6; add_child(stove); stove.position = Vector3(-3.5, 1.0, -2.0)
	pinto = PintoModel.new(); add_child(pinto)
	pinto.enable_tree()
	pinto.apply_outfit(Game.data["wardrobe"])
	pinto.set_weapon("kernel9", Game.data["attachments"]["kernel9"])
	pinto.locomote(0.0)
	pinto.rotation.y = PI + deg_to_rad(-20)
	gun_holder = Node3D.new(); add_child(gun_holder); gun_holder.position = Vector3(0, 1.05, 1.2)
	var gl := OmniLight3D.new(); gl.light_energy = 1.4; gl.omni_range = 3.0; gl.light_color = Color(1, 0.95, 0.9); gun_holder.add_child(gl); gl.position = Vector3(0.4, 0.5, 0.6)
	cam = Camera3D.new(); add_child(cam); cam.fov = 40; cam.current = true

func _cam_for(s: String) -> Transform3D:
	var t := Transform3D()
	match s:
		"wardrobe":
			t.origin = Vector3(-1.35, 1.25, 3.4); return t.looking_at(Vector3(-0.55, 0.85, 0), Vector3.UP)
		"gunsmith":
			t.origin = Vector3(0.0, 1.25, 2.35); return t.looking_at(Vector3(0.18, 1.06, 1.2), Vector3.UP)
		"stages":
			t.origin = Vector3(-2.0, 1.6, 5.4); return t.looking_at(Vector3(-0.2, 1.0, 0), Vector3.UP)
	t.origin = Vector3(-1.9, 1.3, 4.0)
	return t.looking_at(Vector3(-0.9, 0.95, 0), Vector3.UP)

func _process(delta: float) -> void:
	cam.global_transform = cam.global_transform.interpolate_with(cam_target, clamp(delta * 4.0, 0, 1))
	if screen == "wardrobe":
		pinto.rotation.y += (0.25 * delta) + drag_spin; drag_spin *= 0.85
	elif screen == "gunsmith" and gun_node:
		spin += delta * 0.5 + drag_spin; drag_spin *= 0.85
		gun_node.rotation.y = PI / 2 + sin(spin) * 0.6
	else:
		pinto.rotation.y = lerp_angle(pinto.rotation.y, PI + deg_to_rad(-20), delta * 3.0)
	if money_label: money_label.text = "$%d" % int(Game.data["money"])
	if Input.is_action_just_pressed("dev"): open_dev()

func _on_bg_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		drag_spin += e.relative.x * 0.004
	if e is InputEventScreenDrag:
		drag_spin += e.relative.x * 0.004

func _clear() -> void:
	for c in ui.get_children(): c.queue_free()
	popup = null

func _topbar(title: String, back := true) -> void:
	var bar := HBoxContainer.new(); bar.set_anchors_preset(Control.PRESET_TOP_WIDE); bar.offset_left = 28; bar.offset_right = -28; bar.offset_top = 20; bar.offset_bottom = 84
	ui.add_child(bar)
	if back:
		var b := UI.button("<  Back", func(): show_screen("main"), 22, 60); b.custom_minimum_size.x = 140; bar.add_child(b)
	var t := UI.label(title, 44, true); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bar.add_child(t)
	var mp := PanelContainer.new(); mp.add_theme_stylebox_override("panel", UI.sb(Color(0.05, 0.06, 0.075, 0.85), 12, 1, Color(0.4, 1, 0.4, 0.3), 14))
	money_label = UI.label("$0", 26, true, Color(0.55, 1, 0.55)); mp.add_child(money_label); bar.add_child(mp)
	var dv := UI.button("DEV", open_dev, 20, 60); dv.custom_minimum_size.x = 90; dv.add_theme_color_override("font_color", UI.ACCENT); bar.add_child(dv)

func show_screen(s: String) -> void:
	screen = s
	_clear()
	cam_target = _cam_for(s)
	if cam.global_transform.origin == Vector3.ZERO: cam.global_transform = cam_target
	pinto.visible = s != "gunsmith"
	gun_holder.visible = s == "gunsmith"
	match s:
		"main": _main_screen()
		"stages": _stage_screen()
		"wardrobe": _wardrobe_screen()
		"gunsmith": _gunsmith_screen()

func _main_screen() -> void:
	_topbar("", false)
	var v := VBoxContainer.new(); v.set_anchors_preset(Control.PRESET_LEFT_WIDE); v.offset_left = 64; v.offset_top = 90; v.offset_right = 540; v.offset_bottom = -30
	v.add_theme_constant_override("separation", 14); ui.add_child(v)
	var t := UI.label("AGENT PINTO", 84, true, UI.TEXT); v.add_child(t)
	v.add_child(UI.label("A BEAN ACTION SHOOTER", 24, true, UI.ACCENT))
	var sp := Control.new(); sp.custom_minimum_size.y = 4; v.add_child(sp)
	v.add_child(UI.accent_button("PLAY", func(): show_screen("stages"), 34, 80))
	v.add_child(UI.button("Wardrobe", func(): show_screen("wardrobe"), 26, 64))
	v.add_child(UI.button("Gunsmith", func(): show_screen("gunsmith"), 26, 64))
	v.add_child(UI.button("Settings", open_settings, 26, 64))

func _stage_screen() -> void:
	_topbar("SELECT STAGE")
	var h := HBoxContainer.new(); h.set_anchors_preset(Control.PRESET_FULL_RECT); h.offset_left = 40; h.offset_right = -40; h.offset_top = 120; h.offset_bottom = -40
	h.add_theme_constant_override("separation", 24); ui.add_child(h)
	var tints := [Color(0.55, 0.3, 0.12), Color(0.2, 0.18, 0.45), Color(0.12, 0.32, 0.42)]
	for i in Game.STAGES.size():
		var st: Dictionary = Game.STAGES[i]
		var unlocked := i < int(Game.data["unlocked"])
		var cleared: bool = st["id"] in Game.data["cleared"]
		var card := PanelContainer.new(); card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UI.sb(Color(0.07, 0.075, 0.09, 0.94), 18, 2, (Color(1, 0.48, 0.1, 0.7) if unlocked and not cleared else Color(1, 1, 1, 0.08)), 0))
		h.add_child(card)
		var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); card.add_child(v)
		var thumb_path := "res://assets/ui/stage_%s.jpg" % st["id"]
		var top := Control.new(); top.custom_minimum_size = Vector2(0, 230); top.clip_contents = true; v.add_child(top)
		if ResourceLoader.exists(thumb_path):
			var tr := TextureRect.new(); tr.texture = load(thumb_path); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.set_anchors_preset(Control.PRESET_FULL_RECT); top.add_child(tr)
			if not unlocked: tr.modulate = Color(0.25, 0.25, 0.28)
		else:
			var cr := ColorRect.new(); cr.color = tints[i]; cr.set_anchors_preset(Control.PRESET_FULL_RECT); top.add_child(cr)
		var num := UI.label("0%d" % (i + 1), 64, true, Color(1, 1, 1, 0.9)); num.position = Vector2(18, 4); top.add_child(num)
		if not unlocked:
			var lk := UI.label("LOCKED", 34, true, Color(1, 1, 1, 0.85)); lk.set_anchors_preset(Control.PRESET_CENTER); lk.position = Vector2(-60, -24); top.add_child(lk)
		elif cleared:
			var ck := PanelContainer.new(); ck.add_theme_stylebox_override("panel", UI.sb(Color(0.2, 0.7, 0.3, 0.9), 10, 0, Color(0, 0, 0, 0), 10))
			ck.add_child(UI.label("CLEARED", 20, true, Color.WHITE)); ck.position = Vector2(14, 186); top.add_child(ck)
		else:
			var nw := PanelContainer.new(); nw.add_theme_stylebox_override("panel", UI.sb(UI.ACCENT, 10, 0, Color(0, 0, 0, 0), 10))
			nw.add_child(UI.label("NEW", 20, true, Color(0.1, 0.05, 0.02))); nw.position = Vector2(14, 186); top.add_child(nw)
		var inner := VBoxContainer.new(); inner.add_theme_constant_override("separation", 6)
		var mc := MarginContainer.new()
		for side in ["left", "right", "bottom"]: mc.add_theme_constant_override("margin_" + side, 18)
		mc.add_child(inner); v.add_child(mc)
		inner.add_child(UI.label(st["name"].to_upper(), 30, true))
		inner.add_child(UI.label(st["subtitle"], 18, false, UI.MUTED))
		inner.add_child(UI.label("Boss: " + st["boss"], 18, false, Color(1, 0.7, 0.55)))
		inner.add_child(UI.label("Reward: $%d" % st["reward"], 18, false, Color(0.55, 1, 0.55)))
		if cleared and Game.data["best"].has(st["id"]):
			var bt: float = Game.data["best"][st["id"]]
			inner.add_child(UI.label("Best time %d:%02d" % [int(bt) / 60, int(bt) % 60], 18, false, UI.MUTED))
		var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; inner.add_child(sp)
		var b: Button
		if unlocked: b = UI.accent_button("PLAY", func(): _main().start_stage(i), 26, 64)
		else: b = UI.button("Clear stage %d to unlock" % i, func(): pass, 18, 64); b.disabled = true
		inner.add_child(b)

func _main() -> Node:
	return get_tree().get_first_node_in_group("main")

# ------------------------------------------------------------------ wardrobe
func _wardrobe_screen() -> void:
	_topbar("WARDROBE")
	var p := PanelContainer.new(); p.set_anchors_preset(Control.PRESET_LEFT_WIDE); p.offset_left = 28; p.offset_top = 104; p.offset_right = 640; p.offset_bottom = -24
	ui.add_child(p)
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; p.add_child(sc)
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 6); sc.add_child(v)
	var w: Dictionary = Game.data["wardrobe"]
	for key in ["bandana", "vest_style", "vest_color", "eyes", "hat", "hat_color", "skin"]:
		var cat: Dictionary = Game.WARDROBE[key]
		v.add_child(UI.label(cat["label"].to_upper(), 18, true, UI.MUTED))
		var flow := HFlowContainer.new(); flow.add_theme_constant_override("h_separation", 8); flow.add_theme_constant_override("v_separation", 8); v.add_child(flow)
		for op in cat["options"]:
			var b := Button.new(); b.text = op[1]; b.toggle_mode = true; b.button_pressed = w.get(key, "") == op[0]
			b.custom_minimum_size = Vector2(0, 50); b.add_theme_font_override("font", UI.bold()); b.add_theme_font_size_override("font_size", 18)
			if op[2] is Color:
				var sw := op[2] as Color
				b.icon = _swatch(sw)
			b.pressed.connect(_pick_wardrobe.bind(key, op[0]))
			flow.add_child(b)
	var hint := UI.label("Drag to spin Agent Pinto", 18, false, UI.MUTED)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); hint.position = Vector2(-280, -50); ui.add_child(hint)

func _swatch(c: Color) -> ImageTexture:
	var img := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	var cc := Color(min(c.r, 1.0), min(c.g, 1.0), min(c.b, 1.0))
	if c == Color(1, 1, 1): cc = Color(0.82, 0.68, 0.5)
	for y in 22:
		for x in 22:
			var d := Vector2(x - 10.5, y - 10.5).length()
			img.set_pixel(x, y, Color(cc.r, cc.g, cc.b, clamp(10.5 - d, 0, 1)) if d < 10.5 else Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)

func _pick_wardrobe(key: String, val: String) -> void:
	Game.data["wardrobe"][key] = val
	Game.save_game()
	pinto.apply_outfit(Game.data["wardrobe"])
	Sfx.play("ui_select", -10.0)
	show_screen("wardrobe")

# ------------------------------------------------------------------ gunsmith
func _gunsmith_screen() -> void:
	_topbar("GUNSMITH")
	var tabs := HBoxContainer.new(); tabs.set_anchors_preset(Control.PRESET_TOP_WIDE); tabs.offset_left = 28; tabs.offset_right = -28; tabs.offset_top = 96; tabs.offset_bottom = 152
	ui.add_child(tabs)
	for wid in Game.WEAPON_ORDER:
		var owned := Game.is_owned(wid)
		var b := Button.new(); b.text = Game.WEAPONS[wid]["name"] + ("" if owned else "  $%d" % Game.WEAPONS[wid]["price"])
		b.toggle_mode = true; b.button_pressed = wid == smith_weapon; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size.y = 52
		b.add_theme_font_override("font", UI.bold()); b.add_theme_font_size_override("font_size", 17)
		if not owned: b.add_theme_color_override("font_color", UI.MUTED)
		b.pressed.connect(func(): smith_weapon = wid; Sfx.play("ui_click", -6.0); show_screen("gunsmith"))
		tabs.add_child(b)
	_show_gun()
	var p := PanelContainer.new(); p.set_anchors_preset(Control.PRESET_RIGHT_WIDE); p.offset_left = -470; p.offset_top = 166; p.offset_right = -28; p.offset_bottom = -24
	ui.add_child(p)
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; p.add_child(sc)
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 6); sc.add_child(v)
	var info: Dictionary = Game.WEAPONS[smith_weapon]
	if not Game.is_owned(smith_weapon):
		v.add_child(UI.label(info["name"].to_upper(), 30, true))
		var can := int(Game.data["money"]) >= int(info["price"])
		var bb := UI.accent_button("BUY  $%d" % info["price"], func(): _buy_weapon(smith_weapon), 26, 66); bb.disabled = not can; v.add_child(bb)
		if not can: v.add_child(UI.label("Clear stages to earn cash", 18, false, UI.MUTED))
	var att: Dictionary = Game.data["attachments"][smith_weapon]
	var names := {"sight": "Optic", "muzzle": "Muzzle", "mag": "Magazine", "laser": "Laser", "paint": "Paint"}
	for cat in ["paint", "sight", "muzzle", "mag", "laser"]:
		v.add_child(UI.label(names[cat].to_upper(), 18, true, UI.MUTED))
		var flow := HFlowContainer.new(); flow.add_theme_constant_override("h_separation", 8); flow.add_theme_constant_override("v_separation", 8); v.add_child(flow)
		for o in Game.ATTACHMENTS[cat]:
			var key: String = cat + ":" + o["id"]
			var builtin: bool = o["id"] in info["builtin"]
			var owned_a := Game.att_owned(key) or builtin
			var b := Button.new(); b.toggle_mode = true; b.button_pressed = att.get(cat, "none") == o["id"]
			b.text = o["name"] + ("  (built-in)" if builtin else ("" if owned_a else "  $%d" % o["price"]))
			b.custom_minimum_size = Vector2(0, 48); b.add_theme_font_override("font", UI.bold()); b.add_theme_font_size_override("font_size", 16)
			if cat == "paint" and Game.PAINTS.has(o["id"]): b.icon = _swatch(Game.PAINTS[o["id"]][0])
			b.disabled = not Game.is_owned(smith_weapon)
			b.pressed.connect(_pick_att.bind(cat, o["id"], key, int(o["price"]), owned_a))
			flow.add_child(b)
	# stats
	var sp := PanelContainer.new(); sp.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); sp.offset_left = 28; sp.offset_top = -270; sp.offset_right = 470; sp.offset_bottom = -24
	ui.add_child(sp)
	var sv := VBoxContainer.new(); sv.add_theme_constant_override("separation", 4); sp.add_child(sv)
	var st := Game.weapon_stats(smith_weapon)
	var base: Dictionary = Game.WEAPONS[smith_weapon]
	sv.add_child(UI.label(info["name"].to_upper(), 28, true, UI.ACCENT))
	_stat(sv, "Damage", float(st["dmg"]) * float(st["pellets"]) / 200.0, float(base["dmg"]) * float(base["pellets"]) / 200.0)
	_stat(sv, "Fire rate", float(st["rate"]) / 14.0, float(base["rate"]) / 14.0)
	_stat(sv, "Accuracy", 1.0 - float(st["spread"]) / 7.0, 1.0 - float(base["spread"]) / 7.0)
	_stat(sv, "Magazine", float(st["mag"]) / 60.0, float(base["mag"]) / 60.0)
	_stat(sv, "Reload speed", 1.0 - float(st["reload"]) / 3.5, 1.0 - float(base["reload"]) / 3.5)

func _stat(parent: Control, n: String, v: float, base: float) -> void:
	var row := HBoxContainer.new(); parent.add_child(row)
	var l := UI.label(n, 18, false, UI.MUTED); l.custom_minimum_size.x = 140; row.add_child(l)
	var bar := Control.new(); bar.custom_minimum_size = Vector2(250, 22); bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(bar)
	bar.draw.connect(func():
		var w := bar.size.x
		bar.draw_rect(Rect2(0, 6, w, 10), Color(1, 1, 1, 0.08))
		bar.draw_rect(Rect2(0, 6, w * clamp(min(v, base), 0.03, 1.0), 10), Color(0.9, 0.9, 0.9))
		if v > base + 0.005: bar.draw_rect(Rect2(w * clamp(base, 0, 1), 6, w * (clamp(v, 0, 1) - clamp(base, 0, 1)), 10), Color(0.4, 1.0, 0.45))
		elif v < base - 0.005: bar.draw_rect(Rect2(w * clamp(v, 0, 1), 6, w * (clamp(base, 0, 1) - clamp(v, 0, 1)), 10), Color(1.0, 0.35, 0.3)))

func _show_gun() -> void:
	if gun_node: gun_node.queue_free()
	gun_node = PintoModel.build_gun(smith_weapon, Game.data["attachments"][smith_weapon])
	gun_holder.add_child(gun_node)
	var meta: Dictionary = PintoModel.gun_meta()[Game.WEAPONS[smith_weapon]["node"]]
	var length: float = meta["length"]
	var s: float = 0.62 / max(length, 0.2)
	gun_node.scale = Vector3.ONE * s
	gun_node.rotation.y = PI / 2
	gun_node.position = Vector3(0.12, 0, 0)

func _buy_weapon(wid: String) -> void:
	var price := int(Game.WEAPONS[wid]["price"])
	if int(Game.data["money"]) < price: return
	Game.data["money"] = int(Game.data["money"]) - price
	Game.data["owned_weapons"].append(wid)
	Game.save_game(); Sfx.play("coins")
	show_screen("gunsmith")

func _pick_att(cat: String, id: String, key: String, price: int, owned: bool) -> void:
	if not owned:
		if int(Game.data["money"]) < price:
			Sfx.play("dry_fire", -6.0); show_screen("gunsmith"); return
		Game.data["money"] = int(Game.data["money"]) - price
		Game.data["owned_att"].append(key); Sfx.play("coins", -4.0)
	Game.data["attachments"][smith_weapon][cat] = id
	Game.save_game()
	Sfx.play("reload_rifle", -10.0, 0.05, 1.3)
	show_screen("gunsmith")

# ------------------------------------------------------------------ popups
func _popup(panel: Control, size: Vector2) -> void:
	if popup: popup.queue_free()
	popup = UI.center_popup(ui, panel, size)

func close_popup() -> void:
	if popup: popup.queue_free(); popup = null
	if screen == "gunsmith": show_screen("gunsmith")

func open_settings() -> void:
	_popup(UI.settings_panel(close_popup), Vector2(760, 0))

func open_dev() -> void:
	var s := ui.get_viewport_rect().size
	_popup(UI.dev_panel(null, close_popup), Vector2(min(s.x - 60, 1100), s.y - 60))
