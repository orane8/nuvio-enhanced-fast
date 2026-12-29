extends Node
## Sound manager. Every sound is a real CC0 recording (see ATTRIBUTION.md).

var streams := {}
var pool: Array = []
var pool3d: Array = []
var music: AudioStreamPlayer
var ambience: AudioStreamPlayer
const NAMES := ["pistol_shot", "pistol_alt", "smg_shot", "rifle_shot", "shotgun_shot", "sniper_shot", "rocket_launch", "explosion_big", "explosion", "grenade_expl",
	"reload_pistol", "reload_rifle", "shotgun_pump", "bolt_cycle", "casing1", "casing2", "splat_cartoon", "splat3", "squish", "flesh_hit", "rip_flesh", "ricochet",
	"metal_hit", "ground_hit", "ui_click", "ui_select", "coins", "dry_fire", "slowmo_in", "slowmo2", "jump_grunt", "body_fall", "glass_break", "throw_whoosh",
	"smg_burst_alt", "footstep_0", "footstep_1", "footstep_2", "footstep_3", "footstep_4"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NAMES:
		streams[n] = load("res://assets/audio/%s.ogg" % n)
	for i in 16:
		var p := AudioStreamPlayer.new(); p.bus = "Master"; add_child(p); pool.append(p)
	for i in 24:
		var p := AudioStreamPlayer3D.new(); p.unit_size = 6.0; p.max_db = 3.0; p.attenuation_filter_cutoff_hz = 9000; add_child(p); pool3d.append(p)
	music = AudioStreamPlayer.new(); add_child(music)
	ambience = AudioStreamPlayer.new(); add_child(ambience)

func vol() -> float:
	return float(Game.data["settings"]["sfx"])

var played := {}   # name -> count (debug / capture verification)

func play(n: String, db := 0.0, pitch_var := 0.06, pitch := 1.0) -> void:
	played[n] = int(played.get(n, 0)) + 1
	if not streams.has(n): return
	for p in pool:
		if not p.playing:
			p.stream = streams[n]; p.volume_db = db + linear_to_db(max(vol(), 0.001)); p.pitch_scale = pitch * randf_range(1.0 - pitch_var, 1.0 + pitch_var)
			p.play(); return

func play3d(n: String, pos: Vector3, db := 0.0, pitch_var := 0.08, pitch := 1.0) -> void:
	played[n] = int(played.get(n, 0)) + 1
	if not streams.has(n): return
	var best = null
	for p in pool3d:
		if not p.playing: best = p; break
	if best == null: best = pool3d[randi() % pool3d.size()]
	if not best.is_inside_tree(): return
	best.global_position = pos
	best.stream = streams[n]; best.volume_db = db + linear_to_db(max(vol(), 0.001)); best.pitch_scale = pitch * randf_range(1.0 - pitch_var, 1.0 + pitch_var)
	best.play()

func play_music(n: String) -> void:
	var s = load("res://assets/audio/%s.ogg" % n)
	if music.stream == s and music.playing: return
	s.loop = true
	music.stream = s; music.volume_db = linear_to_db(max(float(Game.data["settings"]["music"]) * 0.55, 0.001)); music.play()

func play_ambience(n: String) -> void:
	if n == "": ambience.stop(); return
	var s = load("res://assets/audio/%s.ogg" % n)
	s.loop = true
	ambience.stream = s; ambience.volume_db = linear_to_db(max(vol() * 0.5, 0.001)); ambience.play()

func update_volumes() -> void:
	music.volume_db = linear_to_db(max(float(Game.data["settings"]["music"]) * 0.55, 0.001))
	ambience.volume_db = linear_to_db(max(vol() * 0.5, 0.001))

func _process(_d: float) -> void:
	# pitch everything down a bit in slow motion, Killer-Bean style
	var ts: float = clamp(Engine.time_scale, 0.3, 1.0)
	music.pitch_scale = lerp(music.pitch_scale, 0.85 + 0.15 * ts if Engine.time_scale < 0.9 else 1.0, 0.1)
