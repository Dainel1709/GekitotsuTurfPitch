extends Node

const MUSIC_TRACKS := {
	"menu": "res://assets/audio/bgm/menu_theme.ogg",
	"fight": "res://assets/audio/bgm/fight_theme.ogg",
}

const AMBIENCE_TRACKS := {
	"stadium": "res://assets/audio/sfx/football/stadium_ambience.ogg",
}

const SFX_PATHS := {
	"ui_click": "res://assets/audio/sfx/ui/ui_click.wav",
	"ui_confirm": "res://assets/audio/sfx/ui/ui_confirm.wav",
	"ui_back": "res://assets/audio/sfx/ui/ui_back.wav",
	"whoosh_light": "res://assets/audio/sfx/combat/whoosh_light.wav",
	"whoosh_heavy": "res://assets/audio/sfx/combat/whoosh_heavy.wav",
	"hit_light": "res://assets/audio/sfx/combat/hit_light.wav",
	"hit_heavy": "res://assets/audio/sfx/combat/hit_heavy.wav",
	"hit_slam": "res://assets/audio/sfx/combat/hit_slam.wav",
	"hit_block": "res://assets/audio/sfx/combat/hit_block.wav",
	"round_win": "res://assets/audio/sfx/combat/round_win.wav",
	"round_lose": "res://assets/audio/sfx/combat/round_lose.wav",
	"match_win": "res://assets/audio/sfx/combat/match_win.wav",
	"match_lose": "res://assets/audio/sfx/combat/match_lose.wav",
	"ball_pass_soft_1": "res://assets/audio/sfx/football/ball_pass_soft_1.wav",
	"ball_pass_soft_2": "res://assets/audio/sfx/football/ball_pass_soft_2.wav",
	"ball_pass_hard_1": "res://assets/audio/sfx/football/ball_pass_hard_1.wav",
	"ball_pass_hard_2": "res://assets/audio/sfx/football/ball_pass_hard_2.wav",
	"ball_lofted_1": "res://assets/audio/sfx/football/ball_lofted_1.wav",
	"ball_lofted_2": "res://assets/audio/sfx/football/ball_lofted_2.wav",
	"ball_kick_1": "res://assets/audio/sfx/football/ball_kick_1.wav",
	"ball_kick_2": "res://assets/audio/sfx/football/ball_kick_2.wav",
	"ball_header_1": "res://assets/audio/sfx/football/ball_header_1.wav",
	"net_hit_1": "res://assets/audio/sfx/football/net_hit_1.wav",
	"net_hit_2": "res://assets/audio/sfx/football/net_hit_2.wav",
	"slide_tackle_1": "res://assets/audio/sfx/football/slide_tackle_1.wav",
	"slide_tackle_2": "res://assets/audio/sfx/football/slide_tackle_2.wav",
	"player_collide_1": "res://assets/audio/sfx/football/player_collide_1.wav",
	"whistle_start": "res://assets/audio/sfx/football/whistle_start.wav",
	"whistle_foul": "res://assets/audio/sfx/football/whistle_foul.wav",
	"whistle_end": "res://assets/audio/sfx/football/whistle_end.wav",
	"crowd_goal": "res://assets/audio/sfx/football/crowd_goal.ogg",
}

const BACK_KEYWORDS := ["close", "cerrar", "back", "volver", "cancel", "cancelar", "exit", "salir", "quit", "quitno"]
const SFX_POOL_SIZE := 12
const HOVER_COOLDOWN_MS := 55
const PRESS_COOLDOWN_MS := 40

var _music_player: AudioStreamPlayer = null
var _ambience_player: AudioStreamPlayer = null
var _current_track: String = ""
var _current_ambience: String = ""
var _music_cache: Dictionary = {}
var _sfx_cache: Dictionary = {}
var _sfx_pool: Array = []
var _sfx_rr_idx: int = 0
var _rng := RandomNumberGenerator.new()
var _last_hover_ms: int = 0
var _last_press_ms: int = 0
var _suppress_hover_until_ms: int = 0

func _ready() -> void:
	pause_mode = Node.PAUSE_MODE_PROCESS
	_rng.randomize()
	_suppress_hover_until_ms = OS.get_ticks_msec() + 200

	var music_bus: String = "Music" if AudioServer.get_bus_index("Music") != -1 else "Master"
	var sfx_bus: String = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"

	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = music_bus
	_music_player.volume_db = -10.0
	add_child(_music_player)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.name = "AmbiencePlayer"
	_ambience_player.bus = sfx_bus
	_ambience_player.volume_db = -7.0
	add_child(_ambience_player)

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SFXPlayer_%d" % i
		p.bus = sfx_bus
		add_child(p)
		_sfx_pool.append(p)

	if get_tree():
		if get_tree().root:
			_wire_buttons_recursive(get_tree().root)
		get_tree().connect("node_added", self, "_on_tree_node_added")

func _wire_buttons_recursive(node: Node) -> void:
	if node is BaseButton:
		_wire_button(node)
	for child in node.get_children():
		_wire_buttons_recursive(child)

func _wire_button(btn: BaseButton) -> void:
	if not btn.is_connected("pressed", self, "_on_any_button_pressed"):
		btn.connect("pressed", self, "_on_any_button_pressed", [btn])
	if not btn.is_connected("focus_entered", self, "_on_any_button_hovered"):
		btn.connect("focus_entered", self, "_on_any_button_hovered", [btn])
	if not btn.is_connected("mouse_entered", self, "_on_any_button_hovered"):
		btn.connect("mouse_entered", self, "_on_any_button_hovered", [btn])

func _on_tree_node_added(node: Node) -> void:
	if node is BaseButton:
		_wire_button(node)

func _is_back_button(btn: BaseButton) -> bool:
	if not btn or not is_instance_valid(btn):
		return false
	var nm: String = btn.name.to_lower()
	var txt: String = ""
	if "text" in btn:
		txt = str(btn.text).strip_edges().to_lower()
	for kw in BACK_KEYWORDS:
		if kw in nm or txt == kw:
			return true
	return false

func _on_any_button_pressed(btn: BaseButton = null) -> void:
	var now: int = OS.get_ticks_msec()
	if now - _last_press_ms < PRESS_COOLDOWN_MS:
		return
	_last_press_ms = now
	_suppress_hover_until_ms = now + 120
	if _is_back_button(btn):
		play_sfx("ui_back", true, 0.95, 1.05, -2.0)
	else:
		play_sfx("ui_confirm", true, 0.96, 1.04, -1.0)

func _on_any_button_hovered(btn: BaseButton = null) -> void:
	if btn and is_instance_valid(btn) and (btn.disabled or not btn.is_visible_in_tree()):
		return
	var now: int = OS.get_ticks_msec()
	if now < _suppress_hover_until_ms:
		return
	if now - _last_hover_ms < HOVER_COOLDOWN_MS:
		return
	_last_hover_ms = now
	play_sfx("ui_click", true, 0.95, 1.07, -2.0)

func play_music(track_name: String) -> void:
	stop_ambience()
	if track_name == _current_track and _music_player and _music_player.playing:
		return
	if not MUSIC_TRACKS.has(track_name):
		return
	var path: String = MUSIC_TRACKS[track_name]
	if not ResourceLoader.exists(path):
		push_warning("[AudioManager] Pista de música no encontrada: " + path)
		return
	var stream: AudioStream = _music_cache.get(track_name, null)
	if stream == null:
		stream = load(path)
		if stream == null:
			push_warning("[AudioManager] Error al cargar pista de música: " + path)
			return
		_music_cache[track_name] = stream
	if stream is AudioStreamOGGVorbis:
		stream.loop = true
	_current_track = track_name
	_music_player.stop()
	_music_player.stream = stream
	_music_player.play()

func stop_music() -> void:
	_current_track = ""
	if _music_player:
		_music_player.stop()

func play_ambience(amb_name: String, volume_db: float = -7.0) -> void:
	if amb_name == _current_ambience and _ambience_player and _ambience_player.playing:
		_ambience_player.volume_db = volume_db
		return
	if not AMBIENCE_TRACKS.has(amb_name):
		return
	var path: String = AMBIENCE_TRACKS[amb_name]
	if not ResourceLoader.exists(path):
		push_warning("[AudioManager] Ambiente no encontrado: " + path)
		return
	var cache_key: String = "amb_" + amb_name
	var stream: AudioStream = _music_cache.get(cache_key, null)
	if stream == null:
		stream = load(path)
		if stream == null:
			push_warning("[AudioManager] Error al cargar ambiente: " + path)
			return
		_music_cache[cache_key] = stream
	if stream is AudioStreamOGGVorbis:
		stream.loop = true
	_current_ambience = amb_name
	_ambience_player.stop()
	_ambience_player.stream = stream
	_ambience_player.volume_db = volume_db
	_ambience_player.play()

func stop_ambience() -> void:
	_current_ambience = ""
	if _ambience_player:
		_ambience_player.stop()

func _pick_sfx_player() -> AudioStreamPlayer:
	for p in _sfx_pool:
		if not p.playing:
			return p
	var chosen: AudioStreamPlayer = _sfx_pool[_sfx_rr_idx]
	_sfx_rr_idx = (_sfx_rr_idx + 1) % _sfx_pool.size()
	chosen.stop()
	return chosen

func play_sfx(sfx_name: String, random_pitch: bool = false, pitch_min: float = 0.88, pitch_max: float = 1.14, volume_db: float = 0.0) -> void:
	if not SFX_PATHS.has(sfx_name) or _sfx_pool.empty():
		return
	var path: String = SFX_PATHS[sfx_name]
	if not ResourceLoader.exists(path):
		push_warning("[AudioManager] SFX no encontrado: " + path)
		return
	var stream: AudioStream = _sfx_cache.get(sfx_name, null)
	if stream == null:
		stream = load(path)
		if stream == null:
			push_warning("[AudioManager] Error al cargar SFX: " + path)
			return
		# Garantizar SIEMPRE que ningún efecto de sonido quede en bucle
		if stream is AudioStreamOGGVorbis:
			stream.loop = false
		elif stream is AudioStreamSample:
			stream.loop_mode = AudioStreamSample.LOOP_DISABLED
		_sfx_cache[sfx_name] = stream

	var p: AudioStreamPlayer = _pick_sfx_player()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = _rng.randf_range(pitch_min, pitch_max) if random_pitch else 1.0
	p.play()

func play_sfx_var(names: Array, random_pitch: bool = true, pitch_min: float = 0.90, pitch_max: float = 1.12, volume_db: float = 0.0) -> void:
	if names.empty():
		return
	var pick: String = str(names[_rng.randi() % names.size()])
	play_sfx(pick, random_pitch, pitch_min, pitch_max, volume_db)

func play_football_kick(kind: String, is_player: bool = true) -> void:
	var att: float = 0.0 if is_player else -3.5
	match kind:
		"soft":
			play_sfx_var(["ball_pass_soft_1", "ball_pass_soft_2"], true, 0.92, 1.12, 2.0 + att)
		"hard":
			play_sfx_var(["ball_pass_hard_1", "ball_pass_hard_2"], true, 0.90, 1.10, 1.0 + att)
		"lofted":
			play_sfx_var(["ball_lofted_1", "ball_lofted_2"], true, 0.92, 1.12, 1.5 + att)
		"header":
			play_sfx("ball_header_1", true, 0.90, 1.14, 2.0 + att)
		"special":
			play_sfx_var(["ball_kick_1", "ball_kick_2"], true, 0.78, 0.90, 2.5 + att)
		_:
			play_sfx_var(["ball_kick_1", "ball_kick_2"], true, 0.88, 1.10, 1.0 + att)
