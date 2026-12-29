extends Node
## Capture director (only active with --capture=...): drives menus and a scripted pilot for screenshots / video.
## Everything shown is the real running game; the pilot just presses the same inputs a player would.

var main: Node
var mode := ""
var pilot := false
var pilot_t := 0.0
var strafe := 1.0
var dive_every := 0.0
var shot_on_kill := ""
var kill_shots := 0
var OUT: String = (OS.get_environment("CAPTURE_OUT") if OS.get_environment("CAPTURE_OUT") != "" else "user://captures") + "/"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = get_parent()
	mode = Game.capture_mode
	run()

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, false).timeout

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT + "%s.png" % name)
	print("SHOT ", name)

func level() -> Level:
	return main.current as Level if main.current is Level else null

func fresh_save() -> void:
	Game.data = Game.default_data()
	for k in ["time_scale", "player_speed", "jump", "damage", "enemy_count", "enemy_accuracy", "gore"]: Game.dev[k] = 1.0
	Game.dev["unlimited_ammo"] = false; Game.dev["god"] = false; Game.dev["one_hit"] = false; Game.dev["fov"] = 70.0
	Game.save_game()

var manual := false
func _physics_process(_d: float) -> void:
	if manual: return
	var lv := level()
	if not pilot or lv == null or lv.player == null or lv.finished:
		Game.bot = {}
		return
	var p: Player = lv.player
	pilot_t += get_physics_process_delta_time()
	var target: Enemy = null; var best := 1e9
	for e in lv.enemies:
		if is_instance_valid(e) and not e.dead:
			var d: float = e.global_position.distance_to(p.global_position)
			if d < best: best = d; target = e
	var b := {}
	if target:
		b["aim_at"] = target.global_position + Vector3(0, 0.85 * target.scale_f, 0)
		b["aim_speed"] = 5.0
		var to: Vector3 = target.global_position - p.global_position
		var fwd := -p.cam.global_transform.basis.z
		var ang := fwd.angle_to((target.global_position + Vector3(0, 0.9, 0)) - p.cam.global_position)
		b["fire"] = ang < 0.12 and best < 30.0
		var mv := Vector2(strafe, 0.0)
		if best > 8.0: mv.y = -1.0
		elif best < 4.0: mv.y = 0.8
		if int(pilot_t / 2.2) % 2 == 0: strafe = 1.0
		else: strafe = -1.0
		b["move"] = mv.limit_length(1.0)
	elif lv.hud and lv.hud.marker is Vector3:
		var to2: Vector3 = lv.hud.marker - p.global_position
		b["yaw"] = atan2(-to2.x, -to2.z); b["move"] = Vector2(0, -1)
	else:
		b["move"] = Vector2(0, -0.6)
	Game.bot = b

func run() -> void:
	match mode:
		"check":
			for f in DirAccess.get_files_at("res://scripts"):
				if f.ends_with(".gd") and load("res://scripts/" + f) == null: print("FAILED ", f)
			print("CHECK DONE"); get_tree().quit()
		"smoke":
			main.go_menu("main"); await wait(2.0); await shot("smoke_menu")
			main.start_stage(0); await wait(6.0); await shot("smoke_stage")
			get_tree().quit()
		"shots": await run_shots()
		"stages": await run_stage_shots()
		"video": await run_video()
		"blood": await run_blood()
		"progress": await run_progress()
		"guns": await run_guns()
		"thumbs": await run_thumbs()
		"final": await run_final()
		"menus":
			fresh_save()
			main.go_menu("stages"); await wait(2.0); await shot("02_stage_select")
			Game.data["unlocked"] = 2; Game.data["cleared"] = ["warehouse"]; Game.data["best"] = {"warehouse": 43.0}; Game.data["money"] = 4415
			main.go_menu("stages"); await wait(2.0); await shot("09_stage_select_unlocked")
			get_tree().quit()
		"stage_shots":
			fresh_save(); Game.data["unlocked"] = 3; Game.dev["god"] = true; Game.dev["unlimited_ammo"] = true
			for i in [1, 2]:
				main.start_stage(i); await wait(3.6)
				var lv := level()
				_clear_far(lv)
				spawn_front("thug" if i == 1 else "heavy", 2, 5.0, true)
				pilot = true
				await _wait_kills(lv, 1, 25.0)
				await wait(0.12); await shot("%d_%s_stage" % [9 + i, Game.STAGES[i]["id"]])
				await wait(0.35); await shot("%d_%s_stage_b" % [9 + i, Game.STAGES[i]["id"]])
				pilot = false; Game.bot = {}
			get_tree().quit()
		"wardrobe_set":
			main.go_menu("wardrobe"); await wait(1.0)
			for pr in [["bandana", "black"], ["eyes", "shades"], ["hat", "beret"], ["hat_color", "red"], ["vest_style", "plate"], ["vest_color", "tan"]]:
				main.current._pick_wardrobe(pr[0], pr[1])
			main.current.smith_weapon = "harvester"; main.current.show_screen("gunsmith"); await wait(0.5)
			Game.add_money(5000); main.current._buy_weapon("harvester")
			for pr in [["sight", "scope"], ["muzzle", "suppressor"], ["mag", "extmag"], ["laser", "laser"], ["paint", "desert"]]:
				main.current._pick_att(pr[0], pr[1], pr[0] + ":" + pr[1], 0, true)
			await wait(0.5); print("SET DONE"); get_tree().quit()
		"fps": await run_fps()
		"animtest": await run_animtest()
		"compare": await run_compare()
		"aftervideo": await run_aftervideo()
		"posetest": await run_posetest()
		"cityview": await run_cityview()
		"animvideo": await run_animvideo()

func run_shots() -> void:
	fresh_save()
	main.go_menu("main"); await wait(2.5); await shot("01_main_menu")
	main.current.show_screen("stages"); await wait(1.5); await shot("02_stage_select")
	# wardrobe: try sunglasses + beret + navy bandana
	main.current.show_screen("wardrobe"); await wait(0.6)
	main.current._pick_wardrobe("eyes", "shades"); main.current._pick_wardrobe("hat", "beret"); main.current._pick_wardrobe("hat_color", "red")
	await wait(2.0); await shot("03_wardrobe")
	# gunsmith: buy the Harvester, fit scope + suppressor + extended mag + laser + desert paint
	Game.add_money(5000)
	main.current.smith_weapon = "harvester"; main.current.show_screen("gunsmith"); await wait(0.4)
	main.current._buy_weapon("harvester")
	for pr in [["sight", "scope"], ["muzzle", "suppressor"], ["mag", "extmag"], ["laser", "laser"], ["paint", "desert"]]:
		main.current._pick_att(pr[0], pr[1], pr[0] + ":" + pr[1], 0, true)
	await wait(2.0); await shot("04_gunsmith")
	Game.data["wardrobe"]["hat"] = "none"; Game.save_game()
	# gameplay
	Game.dev["god"] = true
	main.start_stage(0); await wait(3.0)
	pilot = true
	shot_on_kill = "05_combat_blood"
	await _wait_kill_shots(3, 40.0)
	# dev panel with unlimited ammo
	pilot = false; Game.bot = {}
	var lv := level()
	Game.dev["unlimited_ammo"] = true
	lv.hud.open_dev(); await wait(1.0); await shot("06_dev_panel_unlimited_ammo")
	lv.hud.close_popup()
	# more combat with dive slow motion
	pilot = true
	await wait(1.0)
	Game.press("dive"); await wait(0.35); await shot("07_dive_slowmo")
	await wait(2.0)
	# finish the stage quickly using the dev "kill all" button until the results screen shows
	Game.dev["one_hit"] = true
	var guard := 0
	while not lv.finished and guard < 400:
		guard += 1
		if lv.phase == "zone": lv.player.global_position = lv.zones[lv.zone_i] + Vector3(0, 0.2, 0)
		await wait(0.5)
		if lv.enemies.size() > 0 and guard % 4 == 0: UI.kill_all(lv)
	pilot = false
	await wait(2.5); await shot("08_stage_complete")
	main.go_menu("stages"); await wait(1.5); await shot("09_stage_select_unlocked")
	get_tree().quit()

func _wait_kill_shots(n: int, timeout: float) -> void:
	var lv := level()
	var t := 0.0
	kill_shots = 0
	var last_kills := lv.kills
	while t < timeout and kill_shots < n:
		await wait(0.05); t += 0.05
		if lv.kills > last_kills:
			last_kills = lv.kills
			await wait(0.1)
			await shot("%s_%d" % [shot_on_kill, kill_shots]); kill_shots += 1

func run_stage_shots() -> void:
	fresh_save()
	Game.data["unlocked"] = 3; Game.dev["god"] = true
	for i in [1, 2]:
		main.start_stage(i); await wait(3.0)
		pilot = true
		var lv := level()
		var last := lv.kills; var t := 0.0
		while t < 30.0 and lv.kills < last + 2:
			await wait(0.05); t += 0.05
		await wait(0.1)
		await shot("10_stage%d_%s" % [i + 1, Game.STAGES[i]["id"]])
		pilot = false
	get_tree().quit()

func run_video_old() -> void:
	pass

func run_blood() -> void:
	fresh_save()
	Game.dev["god"] = true
	main.start_stage(int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 0); await wait(3.6)
	var lv := level()
	var p: Player = lv.player
	for x in lv.enemies: if is_instance_valid(x): x.global_position += Vector3(0, -50, 0)
	var fwd := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var e := lv.spawn_enemy("thug", p.global_position + fwd * 4.0)
	e.alert = false; e.set_physics_process(false)
	await wait(0.3)
	pilot = true
	var hp0 := e.hp
	var t := 0.0
	while t < 20.0 and is_instance_valid(e) and e.hp >= hp0:
		await wait(0.03); t += 0.03
	await wait(0.12); await shot("t_blood_hit")
	while t < 30.0 and is_instance_valid(e) and not e.dead:
		await wait(0.03); t += 0.03
	pilot = false; Game.bot = {}
	await wait(0.08); await shot("t_blood_kill_a")
	await wait(0.3); await shot("t_blood_kill_b")
	await wait(1.5); await shot("t_blood_kill_c")
	get_tree().quit()

## Plays all three stages in order (dev kill-all speeds the waves up) to prove clearing one unlocks the next.
func run_progress() -> void:
	fresh_save()
	Game.dev["god"] = true
	var names := ["warehouse", "rooftop", "docks"]
	for i in 3:
		main.start_stage(i); await wait(4.0)
		var lv := level()
		pilot = true
		await wait(3.0); await shot("p%d_%s_combat" % [i, names[i]])
		var boss_shot := false
		var guard := 0
		while not lv.finished and guard < 600:
			guard += 1
			await wait(0.4)
			if lv.phase == "zone": lv.player.global_position = lv.zones[lv.zone_i] + Vector3(0, 0.3, 0)
			for j in lv.jammers:
				if is_instance_valid(j) and not j.dead and guard % 5 == 0: j.take_damage(999.0, j.global_position, Vector3.UP); break
			if is_instance_valid(lv.boss) and not lv.boss.dead:
				if not boss_shot:
					lv.player.global_position = lv.boss.global_position + Vector3(5, 0.3, 5)
					await wait(1.8); await shot("p%d_%s_boss" % [i, names[i]]); boss_shot = true
				if guard % 3 == 0: UI.kill_all(lv)
			elif lv.enemies.size() > 0 and guard % 3 == 0: UI.kill_all(lv)
		pilot = false; Game.bot = {}
		print("STAGE ", i, " finished=", lv.finished, " guard=", guard, " unlocked=", Game.data["unlocked"], " cleared=", Game.data["cleared"], " money=", Game.data["money"])
		await wait(2.0); await shot("p%d_%s_complete" % [i, names[i]])
	main.go_menu("stages"); await wait(2.0); await shot("p9_stage_select_all_unlocked")
	get_tree().quit()

## Loads the save left by the previous run (wardrobe persistence check), then fires every gun and throws a Beanbomb.
func run_guns() -> void:
	print("LOADED WARDROBE ", Game.data["wardrobe"])
	print("LOADED ATT harvester ", Game.data["attachments"]["harvester"])
	UI.unlock_all_guns()
	Game.dev["god"] = true; Game.dev["unlimited_ammo"] = false
	main.start_stage(0); await wait(3.6)
	var lv := level()
	var p: Player = lv.player
	print("PLAYER WEAPONS ", p.weapons)
	for i in p.weapons.size():
		p.equip(i); await wait(0.6)
		Sfx.played.clear()
		var f0 := p.shots_fired
		var a0: Array = p.ammo[p.cur_id()].duplicate()
		pilot = true
		await wait(2.2)
		await shot("g%d_%s" % [i, p.cur_id()])
		pilot = false; Game.bot = {}
		await wait(0.3)
		print("GUN ", p.cur_id(), " shots=", p.shots_fired - f0, " ammo ", a0, "->", p.ammo[p.cur_id()], " stats=", {"dmg": p.stats["dmg"], "mag": p.stats["mag"], "spread": snapped(p.stats["spread"], 0.01), "suppressed": p.stats.get("suppressed", false)}, " sounds=", Sfx.played)
	Sfx.played.clear()
	var g0 := p.grenades
	Game.press("grenade"); await wait(2.6)
	await shot("g9_beanbomb")
	print("BEANBOMB grenades ", g0, "->", p.grenades, " sounds=", Sfx.played)
	get_tree().quit()

## Measures real frame rate in each stage with the normal (non-capture) camera, 12 s each.
func run_fps() -> void:
	Game.dev["god"] = true
	for i in 3:
		main.start_stage(i); await wait(3.0)
		pilot = true
		var frames := 0; var t0 := Time.get_ticks_msec()
		var f0 := Engine.get_frames_drawn()
		while Time.get_ticks_msec() - t0 < 12000:
			await get_tree().process_frame
		var secs := (Time.get_ticks_msec() - t0) / 1000.0
		var info := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		print("FPS stage ", i, " ", snapped((Engine.get_frames_drawn() - f0) / secs, 0.01), " fps; primitives=", info, " draw_calls=", dc)
		pilot = false; Game.bot = {}
	get_tree().quit()

func seg(n: String) -> void:
	print("SEG %.2f %s" % [Engine.get_frames_drawn() / 30.0, n])

## Spawns henchmen in front of the player (used to stage close-up shots; freeze=true keeps them still for a screenshot).
func spawn_front(t: String, n: int, dist: float, freeze := false) -> Array:
	var lv := level(); var p: Player = lv.player
	var fwd := Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var right := Vector3(fwd.z, 0, -fwd.x)
	var out := []
	for i in n:
		var e := lv.spawn_enemy(t, p.global_position + fwd * (dist + i * 0.8) + right * (float(i) - (n - 1) * 0.5) * 1.6)
		if freeze: e.set_physics_process(false)
		out.append(e)
	return out

func _clear_far(lv: Level) -> void:
	for x in lv.enemies: if is_instance_valid(x): x.global_position += Vector3(0, -60, 0)
	UI.kill_all(lv)

func _wait_kills(lv: Level, n: int, timeout: float) -> void:
	var k0 := lv.kills; var t := 0.0
	while t < timeout and lv.kills < k0 + n:
		await wait(0.03); t += 0.03

func run_thumbs() -> void:
	fresh_save(); Game.dev["god"] = true
	for i in 3:
		main.start_stage(i); await wait(3.4)
		var lv := level()
		lv.hud.visible = false
		spawn_front("thug", 2, 6.0)
		pilot = true; await wait(1.6)
		await shot("thumb_" + Game.STAGES[i]["id"])
		pilot = false; Game.bot = {}
	get_tree().quit()

func run_final() -> void:
	fresh_save()
	main.go_menu("main"); await wait(2.5); await shot("01_main_menu")
	main.current.show_screen("stages"); await wait(1.5); await shot("02_stage_select")
	main.current.show_screen("wardrobe"); await wait(0.6)
	for pr in [["eyes", "shades"], ["hat", "beret"], ["hat_color", "red"], ["vest_style", "plate"], ["vest_color", "black"], ["bandana", "black"]]:
		main.current._pick_wardrobe(pr[0], pr[1])
	await wait(2.0); await shot("03_wardrobe")
	Game.add_money(6000)
	main.current.smith_weapon = "harvester"; main.current.show_screen("gunsmith"); await wait(0.4)
	main.current._buy_weapon("harvester")
	for pr in [["sight", "scope"], ["muzzle", "suppressor"], ["mag", "extmag"], ["laser", "laser"], ["paint", "desert"]]:
		main.current._pick_att(pr[0], pr[1], pr[0] + ":" + pr[1], 0, true)
	await wait(2.0); await shot("04_gunsmith")
	main.current._buy_weapon("legume12"); main.current._buy_weapon("podrocket")
	Game.dev["god"] = true
	main.start_stage(0); await wait(3.6)
	var lv := level(); var p: Player = lv.player
	_clear_far(lv)
	spawn_front("thug", 2, 4.5, true)
	pilot = true
	await _wait_kills(lv, 1, 20.0)
	await wait(0.06); await shot("05_combat_blood_a")
	await wait(0.3); await shot("05_combat_blood_b")
	p.equip(p.weapons.find("legume12"))
	await _wait_kills(lv, 1, 20.0)
	await wait(0.1); await shot("05_combat_blood_shotgun")
	await wait(1.2); await shot("05_combat_blood_aftermath")
	pilot = false; Game.bot = {}
	Game.dev["unlimited_ammo"] = true
	lv.hud.open_dev(); await wait(1.0); await shot("06_dev_panel_unlimited_ammo")
	lv.hud.close_popup()
	p.equip(0)
	spawn_front("gunner", 2, 7.0)
	pilot = true; await wait(1.0)
	Game.press("dive"); await wait(0.3); await shot("07_dive_slowmo")
	await wait(1.5)
	Game.dev["one_hit"] = true
	var guard := 0
	while not lv.finished and guard < 400:
		guard += 1
		await wait(0.5)
		if lv.enemies.size() > 0 and guard % 3 == 0: UI.kill_all(lv)
	pilot = false; Game.bot = {}
	await wait(2.5); await shot("08_stage_complete")
	main.go_menu("stages"); await wait(1.5); await shot("09_stage_select_unlocked")
	Game.dev["one_hit"] = false
	for i in [1, 2]:
		main.start_stage(i); await wait(3.6)
		lv = level()
		_clear_far(lv)
		spawn_front("thug" if i == 1 else "heavy", 2, 5.0, true)
		pilot = true
		await _wait_kills(lv, 1, 25.0)
		await wait(0.12); await shot("%d_%s_stage" % [9 + i, Game.STAGES[i]["id"]])
		pilot = false; Game.bot = {}
	get_tree().quit()

func run_video() -> void:
	fresh_save(); Game.add_money(4000); Game.dev["god"] = true
	main.go_menu("main"); seg("main menu"); await wait(3.0)
	var m = main.current
	m.show_screen("wardrobe"); seg("wardrobe"); await wait(0.8)
	for pr in [["bandana", "black"], ["eyes", "shades"], ["hat", "beret"], ["hat_color", "red"], ["vest_style", "plate"], ["skin", "kidney"], ["skin", "pinto"]]:
		m._pick_wardrobe(pr[0], pr[1]); await wait(0.55)
	m.smith_weapon = "legume12"; m.show_screen("gunsmith"); seg("gunsmith: buy Legume-12 shotgun + attachments"); await wait(0.8)
	m._buy_weapon("legume12"); await wait(0.7)
	for pr in [["sight", "reddot"], ["laser", "laser"], ["paint", "midnight"]]:
		m._pick_att(pr[0], pr[1], pr[0] + ":" + pr[1], 0, true); await wait(0.6)
	m.smith_weapon = "podrocket"; m.show_screen("gunsmith"); seg("gunsmith: buy Podrocket, crimson paint"); await wait(0.6)
	m._buy_weapon("podrocket"); await wait(0.6)
	m._pick_att("paint", "crimson", "paint:crimson", 0, true); await wait(0.8)
	m.show_screen("stages"); seg("stage select"); await wait(1.5)
	main.start_stage(0); seg("warehouse stage loads"); await wait(2.6)
	var lv := level(); var p: Player = lv.player
	spawn_front("thug", 3, 6.0)
	pilot = true; seg("combat: Kernel-9 x2"); await wait(4.0)
	Game.press("dive"); seg("slow-motion dive"); await wait(1.6)
	spawn_front("thug", 2, 5.0)
	p.equip(p.weapons.find("legume12")); seg("switch: Legume-12 shotgun"); await wait(2.8)
	spawn_front("gunner", 3, 8.0)
	p.equip(p.weapons.find("podrocket")); seg("switch: Podrocket"); await wait(2.8)
	pilot = false; Game.bot = {}
	lv.hud.open_dev(); seg("dev panel"); await wait(1.2)
	Game.dev["unlimited_ammo"] = true; lv.hud.close_popup(); lv.hud.open_dev(); seg("dev: unlimited ammo ON"); await wait(1.4)
	lv.hud.close_popup()
	p.equip(1); pilot = true; seg("Sprout SMG, unlimited ammo"); await wait(2.0)
	lv.wave_i = lv.waves.size() - 2; lv.spawn_queue.clear(); UI.kill_all(lv)
	var t := 0.0
	while t < 8.0 and not is_instance_valid(lv.boss):
		await wait(0.1); t += 0.1
	seg("boss wave: Big Garbanzo")
	p.equip(p.weapons.find("podrocket"))
	await wait(2.0)
	Game.dev["one_hit"] = true
	t = 0.0
	while not lv.finished and t < 10.0:
		await wait(0.25); t += 0.25
		if t > 3.0 and lv.enemies.size() > 0 and int(t * 4) % 4 == 0: UI.kill_all(lv)
	pilot = false; Game.bot = {}
	await wait(0.8); seg("stage clear screen"); await wait(3.4)
	get_tree().paused = false
	main.go_menu("stages"); seg("stage select: Rooftop unlocked"); await wait(2.4)
	Game.dev["one_hit"] = false
	main.start_stage(1); seg("rooftop (night)"); await wait(1.2)
	spawn_front("thug", 2, 6.0)
	pilot = true; await wait(3.0)
	pilot = false; Game.bot = {}
	main.start_stage(2); seg("docks (dusk)"); await wait(1.2)
	spawn_front("thug", 2, 6.0)
	pilot = true; await wait(3.4)
	seg("end")
	get_tree().quit()


# ---------------------------------------------------------------- animation verification (Godot 4.6.3 fix)
var side_cam: Camera3D
func _side(on: bool, lv: Level, dist := 3.2, h := 1.1, ang := 1.57) -> void:
	if side_cam == null:
		side_cam = Camera3D.new(); side_cam.fov = 50.0; lv.add_child(side_cam)
	if on:
		var p := lv.player.global_position
		var dirv := Vector3(sin(lv.player.yaw + ang), 0, cos(lv.player.yaw + ang))
		side_cam.global_position = p + dirv * dist + Vector3(0, h, 0)
		side_cam.look_at(p + Vector3(0, 0.75, 0), Vector3.UP)
		side_cam.current = true
	else:
		lv.player.cam.current = true

func _hold_level(lv: Level) -> void:
	lv.phase = "test"; lv.spawn_queue.clear()
	for x in lv.enemies: if is_instance_valid(x): x.queue_free()
	lv.enemies.clear()

func run_animtest() -> void:
	manual = true
	fresh_save(); Game.dev["god"] = true
	if OS.get_environment("RIFLE") != "": Game.data["owned_weapons"] = ["harvester"]
	main.start_stage(0); await wait(3.0)
	var lv := level(); _hold_level(lv)
	lv.hud.visible = OS.get_environment("NOHUD") == ""
	var p: Player = lv.player
	p.pitch = -0.08
	await wait(1.5); await shot("a_idle")
	_side(true, lv); await shot("a_idle_side"); _side(false, lv)
	Game.bot = {"move": Vector2(0, -0.3)}; await wait(1.2); await shot("a_walk")
	_side(true, lv); await wait(0.1); await shot("a_walk_side"); await wait(0.17); await shot("a_walk_side2"); _side(false, lv)
	Game.bot = {"move": Vector2(0, -1)}; await wait(1.0); await shot("a_run")
	_side(true, lv); await wait(0.05); await shot("a_run_side"); await wait(0.09); await shot("a_run_side2"); _side(false, lv)
	Game.bot = {"move": Vector2(1, 0)}; await wait(1.0); await shot("a_strafe")
	Game.bot = {"fire": true}; await wait(0.5); await shot("a_fire")
	_side(true, lv, 3.0, 1.2, 0.9); await wait(0.05); await shot("a_fire_side"); _side(false, lv)
	Game.bot = {}; await wait(0.2); Game.press("reload"); await wait(0.5); await shot("a_reload")
	_side(true, lv, 3.0, 1.2, 0.9); await wait(0.4); await shot("a_reload_side"); _side(false, lv)
	await wait(1.5)
	Game.bot = {"move": Vector2(-1, 0)}; Game.press("dive"); await wait(0.12); await shot("a_dive")
	await wait(1.5); Game.bot = {}
	Game.press("jump"); await wait(0.25); await shot("a_jump")
	await wait(1.0)
	# enemies: move, shoot, hit, die
	var es := spawn_front("gunner", 1, 7.0) + spawn_front("heavy", 1, 10.0)
	await wait(2.0); await shot("e_move")
	_side(true, lv, 7.0, 1.6, 0.6); await wait(0.05); await shot("e_move_side"); _side(false, lv)
	for e in es:
		if is_instance_valid(e): e.queue_free()
	await wait(0.2)
	p.global_position = Vector3(-12, 0.1, -6); p.yaw = -PI / 2; p.velocity = Vector3.ZERO
	await wait(0.3)
	var fwd := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var e0: Enemy = lv.spawn_enemy("thug", p.global_position + fwd * 4.5)
	e0.global_position = p.global_position + fwd * 4.5
	e0.set_physics_process(false); e0.pinto.rotation.y = p.yaw + PI
	await wait(0.6)
	var right := Vector3(fwd.z, 0, -fwd.x)
	if side_cam == null:
		side_cam = Camera3D.new(); side_cam.fov = 50.0; lv.add_child(side_cam)
	side_cam.global_position = e0.global_position + right * 3.6 - fwd * 1.2 + Vector3(0, 1.3, 0)
	side_cam.look_at(e0.global_position + Vector3(0, 0.6, 0), Vector3.UP); side_cam.current = true
	await shot("e_idle")
	e0.take_damage(30.0, e0.global_position + Vector3(0, 1, 0), fwd); await wait(0.12); await shot("e_hit")
	await wait(0.5)
	e0.take_damage(60.0, e0.global_position + Vector3(0, 1, 0), fwd)
	await wait(0.2); await shot("e_death_1")
	await wait(0.3); await shot("e_death_2")
	await wait(0.35); await shot("e_death_3")
	await wait(0.3); await shot("e_death_4")
	await wait(0.3); await shot("e_death_5")
	get_tree().quit()


func run_animvideo() -> void:
	manual = true
	fresh_save(); Game.dev["god"] = true
	Game.data["owned_weapons"] = ["kernel9", "harvester"]
	main.start_stage(0); await wait(2.6)
	var lv := level(); _hold_level(lv)
	var p: Player = lv.player
	p.global_position = Vector3(-14, 0.1, -6); p.yaw = -PI / 2; p.pitch = -0.1
	Game.bot = {}; await wait(1.0)
	Game.bot = {"move": Vector2(0, -0.3)}; await wait(1.6)           # walk
	Game.bot = {"move": Vector2(0, -1)}; await wait(1.4)             # run
	Game.bot = {"move": Vector2(1, -0.2)}; await wait(1.0)           # strafe run
	Game.bot = {}
	var es := spawn_front("thug", 2, 9.0) + spawn_front("gunner", 1, 12.0)
	await wait(1.0)
	manual = false; pilot = true
	await _wait_kills(lv, 2, 6.0)
	pilot = false; manual = true; Game.bot = {}
	Game.press("reload"); await wait(1.6)
	Game.bot = {"move": Vector2(-1, 0)}; Game.press("dive"); await wait(0.9)
	Game.bot = {}; await wait(0.4)
	manual = false; pilot = true
	await _wait_kills(lv, 1, 4.0)
	await wait(1.2)
	pilot = false; manual = true; Game.bot = {}
	Game.bot = {"weapon": "harvester"}; await wait(0.3); Game.bot = {}
	var es2 := spawn_front("heavy", 1, 8.0)
	await wait(0.6)
	manual = false; pilot = true
	await _wait_kills(lv, 1, 4.0)
	await wait(1.4)
	get_tree().quit()


# ---------------------------------------------------------------- before/after comparison shots (fixed cameras)
func _noskin(root: Node) -> void:
	# emulates the iPhone/Metal failure: skinned meshes drawn in their rest pose while bones (and gun attachments) still animate
	if OS.get_environment("SIMULATE_NOSKIN") == "": return
	var st: Array = [root]
	while st.size() > 0:
		var n: Node = st.pop_back(); st.append_array(n.get_children())
		if n is MeshInstance3D and (n as MeshInstance3D).skin != null:
			(n as MeshInstance3D).skeleton = NodePath("")

func _cam_shot(lv: Node, from: Vector3, to: Vector3, nm: String, fov := 60.0) -> void:
	if side_cam == null or not is_instance_valid(side_cam):
		side_cam = Camera3D.new(); lv.add_child(side_cam)
	side_cam.fov = fov; side_cam.far = 2500.0
	side_cam.global_position = from; side_cam.look_at(to, Vector3.UP); side_cam.current = true
	await wait(0.5); await shot(nm)

func run_compare() -> void:
	manual = true
	fresh_save(); Game.dev["god"] = true; Game.data["unlocked"] = 3
	main.go_menu("main"); await wait(1.0); _noskin(main.current); await wait(2.0); await shot("c_menu")
	main.current.show_screen("wardrobe"); await wait(2.5); await shot("c_wardrobe")
	var views := [
		[[Vector3(-14, 1.8, 10), Vector3(6, 1.2, -6)], [Vector3(12, 2.0, -9), Vector3(-10, 1.0, 6)], [Vector3(0, 1.7, 7), Vector3(-2, 1.6, 13)]],
		[[Vector3(-5, 2.4, 13), Vector3(10, 0.5, -10)], [Vector3(0, 3.5, 12), Vector3(0, -6, -120)], [Vector3(-16, 3.0, 0), Vector3(150, -10, 0)], [Vector3(15, 2.0, 12.5), Vector3(160, -25, 140)]],
		[[Vector3(-22, 2.2, 12), Vector3(10, 1, -6)], [Vector3(0, 7, 14), Vector3(0, 4, -160)], [Vector3(-23, 4, 13), Vector3(200, 8, -20)]],
	]
	for i in [0, 1, 2]:
		main.start_stage(i); await wait(2.5)
		var lv := level(); _hold_level(lv); _noskin(lv)
		side_cam = null
		lv.player.pitch = -0.08
		await wait(1.2); await shot("c_s%d_play" % i)
		lv.hud.visible = false
		var vs: Array = views[i]
		for k in vs.size():
			await _cam_shot(lv, vs[k][0], vs[k][1], "c_s%d_v%d" % [i, k])
	get_tree().quit()


func run_cityview() -> void:
	manual = true
	fresh_save(); Game.dev["god"] = true; Game.data["unlocked"] = 3
	for i in [1, 2]:
		main.start_stage(i); await wait(2.5)
		var lv := level(); _hold_level(lv); lv.hud.visible = false
		side_cam = null
		await _cam_shot(lv, Vector3(0, 700, 1), Vector3(0, 0, 0), "cv_s%d_top" % i, 70.0)
		await _cam_shot(lv, Vector3(-220, 160, 220), Vector3(0, -10, 0), "cv_s%d_obl" % i, 60.0)
		await _cam_shot(lv, Vector3(220, 160, -220), Vector3(0, -10, 0), "cv_s%d_obl2" % i, 60.0)
	get_tree().quit()


func run_aftervideo() -> void:
	manual = false
	fresh_save(); Game.add_money(4000); Game.dev["god"] = true; Game.data["unlocked"] = 3
	main.go_menu("main"); await wait(2.6)
	var m = main.current
	m.show_screen("wardrobe"); await wait(0.6)
	for pr in [["eyes", "shades"], ["hat", "beret"], ["hat_color", "red"], ["vest_style", "plate"]]:
		m._pick_wardrobe(pr[0], pr[1]); await wait(0.45)
	m.smith_weapon = "legume12"; m.show_screen("gunsmith"); await wait(0.5)
	m._buy_weapon("legume12"); m._buy_weapon("harvester"); await wait(1.0)
	main.start_stage(0); await wait(2.4)
	var lv := level(); var p: Player = lv.player
	spawn_front("thug", 3, 7.0)
	pilot = true; await wait(4.2)
	Game.press("dive"); await wait(1.5)
	spawn_front("thug", 2, 6.0)
	p.equip(p.weapons.find("legume12")); await wait(2.8)
	pilot = false; Game.bot = {}
	main.start_stage(1); await wait(1.0)
	lv = level(); p = lv.player
	pilot = false; manual = true
	Game.bot = {"move": Vector2(0, -0.5)}; await wait(1.6)                # walk toward the parapet: Kingston at night
	Game.bot = {}; manual = false
	spawn_front("thug", 2, 7.0); spawn_front("gunner", 1, 10.0)
	pilot = true; await wait(5.5)
	pilot = false; Game.bot = {}
	main.start_stage(2); await wait(1.0)
	lv = level(); p = lv.player
	p.equip(p.weapons.find("harvester"))
	manual = true; Game.bot = {"move": Vector2(0, -1)}; await wait(1.4)   # run along the Kingston Harbour pier
	Game.bot = {}; manual = false
	spawn_front("gunner", 2, 9.0); spawn_front("thug", 2, 7.0)
	pilot = true; await wait(6.5)
	pilot = false; Game.bot = {}
	await wait(0.6)
	get_tree().quit()


## close-up pose check for every hold type (gameplay camera + side camera): run, fire, dive, enemy death
func run_posetest() -> void:
	await wait(0.5)
	manual = true
	fresh_save(); Game.add_money(4000); Game.dev["god"] = true; Game.data["unlocked"] = 3
	Game.data["owned_weapons"] = ["kernel9", "legume12", "harvester"]
	var only := OS.get_environment("POSE_ONLY")
	for w in ["kernel9", "legume12", "harvester"]:
		if only != "" and only != w: continue
		main.start_stage(2); await wait(1.5)
		var lv := level(); _hold_level(lv); side_cam = null
		var p: Player = lv.player
		p.equip(p.weapons.find(w)); await wait(0.4)
		Game.bot = {"move": Vector2(0, -1)}; await wait(1.2)
		await shot("pt_%s_run" % w)
		print("CAMDBG run ", p.cam.global_position - p.global_position, " len=", p.cam_len, " side=", p.cam_side, " yaw=", p.yaw)
		_side(true, lv, 3.0, 1.0, 1.57); await shot("pt_%s_runside" % w); _side(false, lv)
		Game.bot = {"move": Vector2(1, 0)}; await wait(0.8)
		_side(true, lv, 3.0, 1.0, 0.0); await shot("pt_%s_strafe_front" % w); _side(false, lv)
		Game.bot = {}; await wait(0.8)
		await shot("pt_%s_idle" % w)
		print("CAMDBG idle ", p.cam.global_position - p.global_position, " len=", p.cam_len, " side=", p.cam_side, " yaw=", p.yaw)
		Game.bot = {"fire": true}; await wait(0.05); await shot("pt_%s_fire" % w); await wait(0.25); await shot("pt_%s_fire2" % w)
		Game.bot = {"move": Vector2(0, -1)}; Game.press("dive"); await wait(0.35); await shot("pt_%s_dive" % w)
		_side(true, lv, 3.0, 1.0, 1.57); await shot("pt_%s_diveside" % w); _side(false, lv)
		Game.bot = {}; await wait(1.5)
	if only == "docks":
		main.start_stage(2); await wait(1.0)
		var lv3 := level(); var p3: Player = lv3.player
		p3.equip(p3.weapons.find("harvester"))
		Game.bot = {"move": Vector2(0, -1)}
		for k in 6:
			await wait(0.25); print("DBG walk ", p3.global_position, " cam=", p3.cam.global_position, " vis=", p3.pinto.visible, " len=", p3.cam_len, " side=", p3.cam_side, " rise=", p3.cam_rise)
		Game.bot = {}; manual = false
		spawn_front("gunner", 2, 9.0); spawn_front("thug", 2, 7.0)
		pilot = true
		for k in 24:
			await wait(0.25); print("DBG pilot ", p3.global_position, " cam=", p3.cam.global_position, " vis=", p3.pinto.visible, " len=", p3.cam_len, " side=", p3.cam_side, " rise=", p3.cam_rise)
			if k == 12: await shot("dbg_docks")
		get_tree().quit(); return
	if only == "" or only == "death":
		main.start_stage(0); await wait(1.5)
		var lv2 := level(); _hold_level(lv2); side_cam = null
		var es := spawn_front("thug", 1, 5.0)
		await wait(1.0)
		var e: Enemy = es[0]
		e.last_dmg = 30.0; e.hp = 0.0
		var ep := e.global_position
		e.die(Vector3(0, 0, -1).rotated(Vector3.UP, lv2.player.yaw))
		await wait(0.2); await shot("pt_death_0")
		await wait(0.5); await shot("pt_death_1")
		_side(false, lv2)
		side_cam = Camera3D.new(); side_cam.fov = 50.0; lv2.add_child(side_cam)
		side_cam.global_position = ep + Vector3(0, 1.2, 0) + Vector3(1, 0, 0).rotated(Vector3.UP, lv2.player.yaw) * 3.5
		side_cam.look_at(ep + Vector3(0, 0.3, 0), Vector3.UP); side_cam.current = true
		await wait(0.1); await shot("pt_death_side")
		lv2.player.cam.current = true
		await wait(1.5); await shot("pt_death_2")
		await wait(2.4); await shot("pt_death_3")
		await wait(1.2); await shot("pt_death_4")
	get_tree().quit()
