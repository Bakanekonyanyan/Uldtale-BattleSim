# res://scripts/autoload/Sound.gd
# Sound effects and music, by name:
#   Sound.play("hit")                 # audio/sfx/hit.wav (or .ogg); hit_2.wav etc. are picked at random
#   Sound.play("fire", -4.0)          # quieter
#   Sound.music("battle")             # audio/music/battle.ogg (or .wav), crossfaded; "" stops
#   Sound.set_volume("sfx", 0.8)      # "master" / "sfx" / "music", 0..1, saved to user://settings.cfg
# Missing files are silent (so music can be added later without code changes).
# tools/make_placeholder_sfx.py generates the placeholder effects.
# Buttons anywhere in the game click on press (see _on_node_added).
extends Node

const SFX_DIR := "res://audio/sfx/"
const MUSIC_DIR := "res://audio/music/"
const SETTINGS := "user://settings.cfg"
const VOICES := 12              # simultaneous effects
const PITCH_VARIETY := 0.06     # +-6% so repeats don't sound copy-pasted

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _cache: Dictionary = {}     # cue -> Array[AudioStream] (empty = no file)
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_name := ""
var volumes := {"master": 1.0, "sfx": 0.8, "music": 0.6}
var muted := false
## Other player settings kept in the same file (screen_shake, hit_pause...).
var settings := {}
var _last_played: Dictionary = {}   # cue -> msec, to avoid the same cue stacking in one frame

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("SFX")
	_ensure_bus("Music")
	for i in range(VOICES):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music_a = _music_player()
	_music_b = _music_player()
	_load_settings()
	get_tree().node_added.connect(_on_node_added)

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) == -1:
		AudioServer.add_bus()
		var i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
		AudioServer.set_bus_send(i, "Master")

func _music_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	p.volume_db = -80.0
	add_child(p)
	return p

# ------------------------------------------------------------------ effects

## Play a cue. `volume_db` adds to its volume; `pitch` 1.0 = as recorded.
func play(cue: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if cue == "":
		return
	var now = Time.get_ticks_msec()
	if now - int(_last_played.get(cue, -1000)) < 30:
		return
	_last_played[cue] = now
	var streams: Array = _streams(cue)
	if streams.is_empty():
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = streams[randi() % streams.size()]
	p.volume_db = volume_db
	p.pitch_scale = pitch * (1.0 + randf_range(-PITCH_VARIETY, PITCH_VARIETY))
	p.play()

func has_cue(cue: String) -> bool:
	return not _streams(cue).is_empty()

func _streams(cue: String) -> Array:
	if _cache.has(cue):
		return _cache[cue]
	var out: Array = []
	for name in [cue] + range(2, 6).map(func(i): return "%s_%d" % [cue, i]):
		for ext in ["ogg", "wav"]:
			var path = SFX_DIR + name + "." + ext
			if ResourceLoader.exists(path):
				out.append(load(path))
				break
	_cache[cue] = out
	return out

# ------------------------------------------------------------------ music

## Crossfade to a music track ("" or a missing file fades out).
func music(track: String, fade: float = 1.2) -> void:
	if track == _music_name:
		return
	_music_name = track
	var stream: AudioStream = null
	for ext in ["ogg", "wav", "mp3"]:
		var path = MUSIC_DIR + track + "." + ext
		if track != "" and ResourceLoader.exists(path):
			stream = load(path)
			break
	var old := _music_a if _music_a.playing else _music_b
	var new := _music_b if old == _music_a else _music_a
	if old.playing:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(old, "volume_db", -80.0, fade)
		tw.chain().tween_callback(old.stop)
	if stream:
		if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
			stream.loop = true
		new.stream = stream
		new.volume_db = -40.0
		new.play()
		create_tween().tween_property(new, "volume_db", 0.0, fade)

# ------------------------------------------------------------------ volume

func set_volume(bus: String, value: float) -> void:
	volumes[bus] = clampf(value, 0.0, 1.0)
	_apply_volumes()
	_save()

func set_muted(on: bool) -> void:
	muted = on
	_apply_volumes()
	_save()

## A saved player setting (defaults to `default` if never set).
func setting(key: String, default = null):
	return settings.get(key, default)

func set_setting(key: String, value) -> void:
	settings[key] = value
	_save()

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	for k in volumes:
		cfg.set_value("audio", k, volumes[k])
	cfg.set_value("audio", "muted", muted)
	for k in settings:
		cfg.set_value("game", k, settings[k])
	cfg.save(SETTINGS)

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		for k in volumes:
			volumes[k] = float(cfg.get_value("audio", k, volumes[k]))
		muted = bool(cfg.get_value("audio", "muted", false))
		if cfg.has_section("game"):
			for k in cfg.get_section_keys("game"):
				settings[k] = cfg.get_value("game", k)
	_apply_volumes()

func _apply_volumes() -> void:
	for pair in [["Master", "master"], ["SFX", "sfx"], ["Music", "music"]]:
		var i = AudioServer.get_bus_index(pair[0])
		if i != -1:
			var v: float = volumes[pair[1]]
			AudioServer.set_bus_volume_db(i, linear_to_db(max(v, 0.0001)))
			AudioServer.set_bus_mute(i, v <= 0.001 or (muted and pair[0] == "Master"))

# ------------------------------------------------------------------ ui clicks

## Every button in the game clicks when pressed (set meta "silent" to opt out).
func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.has_meta("silent"):
		node.pressed.connect(func(): play("ui_click", -6.0))
