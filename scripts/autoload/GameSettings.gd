extends Node

signal input_device_changed(device_name)
signal graphics_quality_changed(mode)

enum ControlScheme {
	FIFA_CLASSIC = 0,
	PES_ALTERNATIVE = 1
}

enum ControllerType {
	STANDARD_XBOX = 0,
	PLAYSTATION_4 = 1,
	PLAYSTATION_5 = 2
}

var current_control_scheme: int = ControlScheme.FIFA_CLASSIC
var _simulated_joy_name: String = ""
var last_input_device: String = "KEYBOARD"

# --- Configuración de Audio y Pantalla ---
var music_volume: float = 0.8
var sfx_volume: float = 0.9
var fullscreen_enabled: bool = false
var graphics_quality: String = "AUTO" # "AUTO", "HIGH", "LOW"
var _detected_low_end_gpu: bool = false
var _gpu_detected: bool = false

# Base de datos de mapeos SDL para mandos Sony DualShock 4 y DualSense en Windows
const SDL_PLAYSTATION_MAPPINGS = [
	# DualShock 4 USB v1 (054c:05c4)
	"030000004c050000c405000000000000,PS4 Controller,a:b1,b:b2,x:b0,y:b3,back:b8,start:b9,leftstick:b10,rightstick:b11,leftshoulder:b4,rightshoulder:b5,dpup:h0.1,dpright:h0.2,dpdown:h0.4,dpleft:h0.8,leftx:a0,lefty:a1,rightx:a2,righty:a5,lefttrigger:a3,righttrigger:a4,platform:Windows,",
	# DualShock 4 USB v2 (054c:09cc)
	"030000004c050000cc09000000000000,PS4 Controller,a:b1,b:b2,x:b0,y:b3,back:b8,start:b9,leftstick:b10,rightstick:b11,leftshoulder:b4,rightshoulder:b5,dpup:h0.1,dpright:h0.2,dpdown:h0.4,dpleft:h0.8,leftx:a0,lefty:a1,rightx:a2,righty:a5,lefttrigger:a3,righttrigger:a4,platform:Windows,",
	# DualShock 4 Bluetooth Windows ("Wireless Controller")
	"030000004c050000c405000011010000,PS4 Wireless Controller,a:b1,b:b2,x:b0,y:b3,back:b8,start:b9,leftstick:b10,rightstick:b11,leftshoulder:b4,rightshoulder:b5,dpup:h0.1,dpright:h0.2,dpdown:h0.4,dpleft:h0.8,leftx:a0,lefty:a1,rightx:a2,righty:a5,lefttrigger:a3,righttrigger:a4,platform:Windows,",
	# DualSense PS5 USB (054c:0ce6)
	"030000004c050000e60c000000000000,PS5 Controller,a:b1,b:b2,x:b0,y:b3,back:b8,start:b9,leftstick:b10,rightstick:b11,leftshoulder:b4,rightshoulder:b5,dpup:h0.1,dpright:h0.2,dpdown:h0.4,dpleft:h0.8,leftx:a0,lefty:a1,rightx:a2,righty:a5,lefttrigger:a3,righttrigger:a4,platform:Windows,",
	# DualSense Edge PS5 (054c:0df2)
	"030000004c050000f20d000000000000,PS5 DualSense Edge,a:b1,b:b2,x:b0,y:b3,back:b8,start:b9,leftstick:b10,rightstick:b11,leftshoulder:b4,rightshoulder:b5,dpup:h0.1,dpright:h0.2,dpdown:h0.4,dpleft:h0.8,leftx:a0,lefty:a1,rightx:a2,righty:a5,lefttrigger:a3,righttrigger:a4,platform:Windows,"
]

const SAVE_PATH: String = "user://savegame.json"

# --- Estado Narrativo del Árbol de Decisiones ---
# Fases posibles: "CREATE_PLAYER", "PROLOGUE_HIT", "SELECT_ACADEMY", "LEAGUE",
#   "MID_J4_OFFER", "AMBUSH_J6_BRAWL", "POST_J8_CHOICE", "FINAL_BRAWL", "ENDING"
var story_phase: String = "LEAGUE"
var ending_id: String = ""
var pitch_mode: String = "MATCH" # "MATCH" (11v11 oficial) o "TRAINING" (entrenamiento)
var red_cards_total: int = 0
var suspended_next_match: bool = false
var player_name: String = "Ryu"
var academy_name: String = "Estudiantes de Mérida"

func get_display_player_name() -> String:
	var raw: String = str(player_name).strip_edges()
	if raw == "":
		raw = "Ryu"
	return sanitize_font_text(raw)
var goals_scored: int = 0
var assists: int = 0
var street_fight_count: int = 0

# Estado del motor de balanceo narrativo dinámico (DeSiGNAR)
var football_score: int = 0
var street_score: int = 0
var balance_delta: int = 0
var active_branch_id: String = "DUAL_LIFE"
var active_branch_name: String = "Rama Doble Vida"
var dynamic_event_title: String = ""
var dynamic_event_prompt: String = ""

# Ending IDs válidos
const VALID_ENDINGS = [
	"EXPELLED_EARLY",
	"PRO_FIGHTER_EARLY",
	"HOSPITAL_DREAM_BAD",
	"PRO_FIGHTER_J8",
	"GOLDEN_BOY_CHAMPION",
	"LEAGUE_CHAMPION",
	"PRO_RUNNER_UP",
	"RELEASED_BAD"
]

const VALID_PHASES = [
	"CREATE_PLAYER",
	"PROLOGUE_HIT",
	"SELECT_ACADEMY",
	"LEAGUE",
	"MID_J4_OFFER",
	"AMBUSH_J6_BRAWL",
	"POST_J8_CHOICE",
	"FINAL_BRAWL",
	"ENDING"
]

func _ready() -> void:
	pause_mode = Node.PAUSE_MODE_PROCESS
	_register_sdl_mappings()
	Input.connect("joy_connection_changed", self, "_on_joy_connection_changed")
	_ensure_standard_ui_input_map()
	if Input.get_connected_joypads().size() > 0:
		last_input_device = "GAMEPAD"
	update_controller_support(0)
	load_progress()
	apply_audio_and_display_settings()

func _input(event: InputEvent) -> void:
	var prev_dev := last_input_device
	if event is InputEventJoypadButton and event.pressed:
		last_input_device = "GAMEPAD"
	elif event is InputEventJoypadMotion and abs(event.axis_value) > 0.35:
		last_input_device = "GAMEPAD"
	elif event is InputEventKey and event.pressed and not event.echo:
		last_input_device = "KEYBOARD"
	if last_input_device != prev_dev:
		emit_signal("input_device_changed", last_input_device)

func is_using_gamepad() -> bool:
	return last_input_device == "GAMEPAD"

# --- Persistencia y Guardado de Ciclo de Liga (user://savegame.json) ---

func has_save() -> bool:
	var f = File.new()
	return f.file_exists(SAVE_PATH)

func get_default_save_data() -> Dictionary:
	return {
		"matchday": 1,
		"day_action_used_md": 0,
		"league_wins": 0,
		"league_losses": 0,
		"discipline": 0,
		"combat": 0,
		"money": 0,
		"reputation": 0,
		"control_scheme": current_control_scheme,
		"music_volume": 0.8,
		"sfx_volume": 0.9,
		"fullscreen_enabled": fullscreen_enabled,
		"graphics_quality": graphics_quality,
		"story_phase": "LEAGUE",
		"ending_id": "",
		"red_cards_total": 0,
		"suspended_next_match": false,
		"player_name": "Ryu",
		"academy_name": "Estudiantes de Mérida",
		"goals_scored": 0,
		"assists": 0,
		"street_fight_count": 0
	}

func _read_save_dict() -> Dictionary:
	var data: Dictionary = get_default_save_data()
	var f = File.new()
	if not f.file_exists(SAVE_PATH):
		return data
	var err = f.open(SAVE_PATH, File.READ)
	if err != OK:
		return data
	var json_str = f.get_as_text()
	f.close()
	var parse_res = JSON.parse(json_str)
	if parse_res.error == OK and typeof(parse_res.result) == TYPE_DICTIONARY:
		for k in parse_res.result.keys():
			data[k] = parse_res.result[k]
	return data

func load_progress() -> Dictionary:
	if not has_save():
		var fallback: Dictionary = get_default_save_data()
		fallback["control_scheme"] = current_control_scheme
		fallback["music_volume"] = music_volume
		fallback["sfx_volume"] = sfx_volume
		fallback["fullscreen_enabled"] = fullscreen_enabled
		fallback["graphics_quality"] = graphics_quality
		fallback["story_phase"] = story_phase
		fallback["ending_id"] = ending_id
		fallback["red_cards_total"] = red_cards_total
		fallback["suspended_next_match"] = suspended_next_match
		fallback["player_name"] = player_name
		fallback["academy_name"] = academy_name
		fallback["goals_scored"] = goals_scored
		fallback["assists"] = assists
		fallback["street_fight_count"] = street_fight_count
		return fallback
	var data: Dictionary = _read_save_dict()
	if data.has("control_scheme"):
		current_control_scheme = int(data["control_scheme"])
	if data.has("music_volume"):
		music_volume = clamp(float(data["music_volume"]), 0.0, 1.0)
	if data.has("sfx_volume"):
		sfx_volume = clamp(float(data["sfx_volume"]), 0.0, 1.0)
	if data.has("fullscreen_enabled"):
		fullscreen_enabled = bool(data["fullscreen_enabled"])
	if data.has("graphics_quality"):
		var gq: String = str(data["graphics_quality"]).to_upper()
		if gq in ["AUTO", "HIGH", "LOW"]:
			graphics_quality = gq
	# Sincronizar variables narrativas desde el guardado
	if data.has("story_phase"):
		story_phase = str(data["story_phase"])
	if data.has("ending_id"):
		ending_id = str(data["ending_id"])
	if data.has("red_cards_total"):
		red_cards_total = int(data["red_cards_total"])
	if data.has("suspended_next_match"):
		suspended_next_match = bool(data["suspended_next_match"])
	if data.has("player_name"):
		player_name = str(data["player_name"])
	if data.has("academy_name"):
		academy_name = str(data["academy_name"])
	if data.has("goals_scored"):
		goals_scored = int(data["goals_scored"])
	if data.has("assists"):
		assists = int(data["assists"])
	if data.has("street_fight_count"):
		street_fight_count = int(data["street_fight_count"])
	return data

func save_progress(new_fields: Dictionary = {}) -> bool:
	var data: Dictionary = _read_save_dict()
	for k in new_fields.keys():
		data[k] = new_fields[k]
	if new_fields.has("control_scheme"):
		current_control_scheme = int(new_fields["control_scheme"])
	data["control_scheme"] = current_control_scheme
	data["music_volume"] = music_volume
	data["sfx_volume"] = sfx_volume
	data["fullscreen_enabled"] = fullscreen_enabled
	data["graphics_quality"] = graphics_quality
	# Siempre persistir el estado narrativo actual
	data["story_phase"] = story_phase
	data["ending_id"] = ending_id
	data["red_cards_total"] = red_cards_total
	data["suspended_next_match"] = suspended_next_match
	data["player_name"] = player_name
	data["academy_name"] = academy_name
	data["goals_scored"] = goals_scored
	data["assists"] = assists
	data["street_fight_count"] = street_fight_count
	
	var f = File.new()
	var err = f.open(SAVE_PATH, File.WRITE)
	if err != OK:
		push_error("[GameSettings] Error al abrir %s para escritura: %d" % [SAVE_PATH, err])
		return false
	f.store_string(JSON.print(data, "\t"))
	f.close()
	print("[GameSettings] Progreso de liga guardado exitosamente: Jornada %d | %d V / %d D" % [
		data.get("matchday", 1), data.get("league_wins", 0), data.get("league_losses", 0)
	])
	return true

func reset_save() -> void:
	var dir = Directory.new()
	if dir.file_exists(SAVE_PATH):
		dir.remove(SAVE_PATH)
	story_phase = "LEAGUE"
	ending_id = ""
	pitch_mode = "MATCH"
	red_cards_total = 0
	suspended_next_match = false
	player_name = "Ryu"
	academy_name = "Estudiantes de Mérida"
	goals_scored = 0
	assists = 0
	street_fight_count = 0
	print("[GameSettings] Archivo de guardado reiniciado.")

# --- Utilidades Narrativas ---

func set_story_ending(phase: String, end_id: String) -> void:
	story_phase = phase
	ending_id = end_id
	save_progress({})
	print("[GameSettings] Fase narrativa: %s | Final: %s" % [phase, end_id])

func get_ending_title(end_id: String) -> String:
	match end_id:
		"EXPELLED_EARLY":
			return "Final Malo Temprano: Expulsado por Indisciplina"
		"PRO_FIGHTER_EARLY":
			return "Final Alternativo Temprano: Peleador Profesional (J4)"
		"HOSPITAL_DREAM_BAD":
			return "Final Trágico: Hospital — Todo Fue un Sueño"
		"PRO_FIGHTER_J8":
			return "Final Alternativo: Peleador Profesional (J8)"
		"GOLDEN_BOY_CHAMPION":
			return "Final Supremo: Golden Boy Campeón"
		"LEAGUE_CHAMPION":
			return "Final Bueno: Campeón de Liga"
		"PRO_RUNNER_UP":
			return "Final Bueno: Subcampeón y Ascenso"
		"RELEASED_BAD":
			return "Final Malo: Liberado del Club"
		_:
			return "Final Desconocido"

func get_ending_description(end_id: String) -> String:
	match end_id:
		"EXPELLED_EARLY":
			return "%s ha sido expulsado de la cantera de %s por indisciplina reiterada. Las tarjetas rojas y la falta de disciplina deportiva han truncado su carrera antes de completar la temporada. El sueño del fútbol profesional se desvanece en el asfalto." % [player_name, academy_name]
		"PRO_FIGHTER_EARLY":
			return "Tras el 4.º partido, un promotor de peleas clandestinas ofreció a %s un contrato como peleador profesional. Con una técnica de combate excepcional, %s decide abandonar el fútbol y dedicarse al mundo de las peleas. La cantera pierde un talento, pero el ring gana una estrella." % [player_name, player_name]
		"HOSPITAL_DREAM_BAD":
			return "%s recibe un golpe brutal en la cabeza durante una emboscada nocturna. Despierta en una cama de hospital, desorientado y sin poder sentir sus piernas. Los médicos le explican que todo lo que vivió — la cantera, los partidos, las peleas — podría haber sido un sueño febril. El final más oscuro." % [player_name]
		"PRO_FIGHTER_J8":
			return "Tras completar las 8 jornadas, %s elige enfrentar la pelea final. Con un combate de élite (≥25) o dominio callejero (C > F), gana el combate y dedica su vida al ring profesional. Un camino distinto, pero igualmente glorioso." % [player_name]
		"GOLDEN_BOY_CHAMPION":
			return "¡%s lo ha logrado todo! Campeón de liga, máximo goleador, líder en asistencias y ascenso directo al primer equipo de %s. La prensa lo llama el Golden Boy. Una leyenda nace en la cantera." % [player_name, academy_name]
		"LEAGUE_CHAMPION":
			return "¡%s levanta la Copa de la Liga con %s! Primer puesto en la temporada y ascenso profesional al primer equipo. Un canterano que cumplió su sueño." % [player_name, academy_name]
		"PRO_RUNNER_UP":
			return "%s termina la temporada como subcampeón con %s. Un excelente rendimiento que le vale el ascenso profesional al primer equipo. El camino continúa." % [player_name, academy_name]
		"RELEASED_BAD":
			return "%s completa las 8 jornadas pero queda en 3.º lugar o inferior. %s decide no renovar su contrato. El sueño de la cantera se apaga, pero la calle siempre espera." % [player_name, academy_name]
		_:
			return "Desenlace no reconocido."

func evaluate_j8_ending() -> String:
	var gs_data = load_progress()
	var wins = int(gs_data.get("league_wins", 0))
	var losses = int(gs_data.get("league_losses", 0))
	var draws = max(0, 8 - wins - losses)
	var points = wins * 3 + draws
	var rival_top_ga = 11
	var total_ga = goals_scored + assists

	# GOLDEN_BOY_CHAMPION: >= 19 pts (1.º) + (G+A) > rival_top_ga (11)
	if points >= 19 and total_ga > rival_top_ga:
		return "GOLDEN_BOY_CHAMPION"
	# LEAGUE_CHAMPION: >= 19 pts (1.º)
	elif points >= 19:
		return "LEAGUE_CHAMPION"
	# PRO_RUNNER_UP: 15..18 pts (2.º)
	elif points >= 15:
		return "PRO_RUNNER_UP"
	# RELEASED_BAD: < 15 pts (3.º+)
	else:
		return "RELEASED_BAD"

func rebalance_story_tree(combate: int, disciplina: int, reputacion: int, goals: int, assists_val: int, red_cards: int, matchday: int) -> String:
	football_score = disciplina + reputacion + (goals + assists_val) * 2
	street_score = int(combate * 1.8) + (red_cards * 10)
	balance_delta = football_score - street_score

	if balance_delta >= 10:
		active_branch_id = "ELITE_FOOTBALL"
		active_branch_name = "Rama Élite Deportiva"
		dynamic_event_title = "Ojeadores en la Grada (J%d)" % matchday
		dynamic_event_prompt = "Los visores del primer equipo siguen cada pase tuyo. Tu perfil futbolístico domina el camino: el Golden Boy está al alcance si mantienes la disciplina y sumas G+A."
	elif balance_delta <= -10:
		active_branch_id = "STREET_BRAWLER"
		active_branch_name = "Rama Submundo Callejero"
		dynamic_event_title = "Presión del Submundo (J%d)" % matchday
		dynamic_event_prompt = "Tu fama en el callejón supera al césped. Promotores clandestinos y pandillas rivales te buscan tras cada partido; las emboscadas y ofertas de pelea acechan."
	else:
		active_branch_id = "DUAL_LIFE"
		active_branch_name = "Rama Doble Vida"
		dynamic_event_title = "Dilema de Doble Vida (J%d)" % matchday
		dynamic_event_prompt = "Caminas sobre la cuerda floja entre la cantera y el asfalto. Un paso hacia el club o hacia el callejón inclinará tu destino definitivo."

	return active_branch_id

func get_active_branch_name() -> String:
	return active_branch_name

func get_balance_delta() -> int:
	return balance_delta

func get_projected_ending(data_override: Dictionary = {}) -> String:
	var data = data_override if not data_override.empty() else _read_save_dict()
	var disc = int(data.get("discipline", 0))
	var comb = int(data.get("combat", 0))
	var md = int(data.get("matchday", 1))
	if md > 1 and (disc <= 0 or red_cards_total >= 2):
		return "EXPELLED_EARLY"
	if active_branch_id == "STREET_BRAWLER":
		if comb >= 25 or street_score > football_score:
			return "PRO_FIGHTER_J8"
		if comb >= 22:
			return "PRO_FIGHTER_EARLY"
		if disc < 10:
			return "HOSPITAL_DREAM_BAD"
	return evaluate_j8_ending()

func _register_sdl_mappings() -> void:
	for mapping in SDL_PLAYSTATION_MAPPINGS:
		Input.add_joy_mapping(mapping, true)

func _on_joy_connection_changed(device_id: int, connected: bool) -> void:
	if connected:
		print("[GameSettings] Mando conectado en puerto %d: '%s'" % [device_id, Input.get_joy_name(device_id)])
	else:
		print("[GameSettings] Mando desconectado del puerto %d" % device_id)
	update_controller_support(device_id)

func set_control_scheme(scheme: int) -> void:
	current_control_scheme = scheme
	print("[GameSettings] Esquema de controles cambiado a: ", get_scheme_name())

func get_control_scheme() -> int:
	return current_control_scheme

func toggle_control_scheme() -> int:
	if current_control_scheme == ControlScheme.FIFA_CLASSIC:
		current_control_scheme = ControlScheme.PES_ALTERNATIVE
	else:
		current_control_scheme = ControlScheme.FIFA_CLASSIC
	print("[GameSettings] Esquema de controles alternado a: ", get_scheme_name())
	return current_control_scheme

func get_scheme_name() -> String:
	if current_control_scheme == ControlScheme.PES_ALTERNATIVE:
		return "Alternativo (PES / PPSSPP)"
	return "Clásico (FIFA)"

func get_scheme_short_name() -> String:
	if current_control_scheme == ControlScheme.PES_ALTERNATIVE:
		return "Alternativo (PES)"
	return "Clásico (FIFA)"

func is_low_end_gpu() -> bool:
	if not _gpu_detected:
		_gpu_detected = true
		_detected_low_end_gpu = _detect_low_end_gpu()
	return _detected_low_end_gpu

func _detect_low_end_gpu() -> bool:
	var adapter: String = VisualServer.get_video_adapter_name().to_lower()
	var vendor: String = VisualServer.get_video_adapter_vendor().to_lower()
	if adapter == "" and vendor == "":
		return false
	for sw in ["llvmpipe", "swiftshader", "microsoft basic", "gdi generic", "software", "virgl", "vmware"]:
		if sw in adapter:
			return true
	if ("intel" in adapter or "intel" in vendor) and not ("arc" in adapter):
		return true
	for igpu in ["radeon(tm) graphics", "vega 3", "vega 6", "vega 8", "radeon r2", "radeon r3", "radeon r4", "radeon r5", "radeon hd 2", "radeon hd 3", "radeon hd 4", "radeon hd 5", "radeon hd 6", "geforce 210", "gt 610", "gt 710", "mali", "adreno"]:
		if igpu in adapter:
			return true
	return false

func is_performance_mode() -> bool:
	if graphics_quality == "LOW":
		return true
	if graphics_quality == "HIGH":
		return false
	return is_low_end_gpu()

func cycle_graphics_quality() -> String:
	if graphics_quality == "AUTO":
		graphics_quality = "LOW"
	elif graphics_quality == "LOW":
		graphics_quality = "HIGH"
	else:
		graphics_quality = "AUTO"
	apply_audio_and_display_settings()
	emit_signal("graphics_quality_changed", graphics_quality)
	return graphics_quality

func get_graphics_quality_label() -> String:
	if graphics_quality == "LOW":
		return "Rendimiento (PC sin grafica / integrada)"
	if graphics_quality == "HIGH":
		return "Alta (MSAA 4x / Resolucion nativa)"
	return "Auto (%s)" % ("Rendimiento" if is_low_end_gpu() else "Alta")

func apply_audio_and_display_settings() -> void:
	_apply_bus_volume("Music", music_volume)
	_apply_bus_volume("SFX", sfx_volume)
	if not ("--no-window" in OS.get_cmdline_args()) and OS.window_fullscreen != fullscreen_enabled:
		OS.window_fullscreen = fullscreen_enabled
	var vp = get_viewport()
	if vp:
		vp.msaa = Viewport.MSAA_DISABLED if is_performance_mode() else Viewport.MSAA_4X

const BUS_INTERNAL_GAIN: float = 0.55 # ~40% menos volumen interno sin alterar el % mostrado en las barras

func _apply_bus_volume(bus_name: String, vol: float) -> void:
	var idx = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		idx = AudioServer.get_bus_index("Master")
	if idx != -1:
		var clamped = clamp(vol, 0.0, 1.0)
		AudioServer.set_bus_mute(idx, clamped <= 0.01)
		AudioServer.set_bus_volume_db(idx, linear2db(max(clamped * BUS_INTERNAL_GAIN, 0.0001)))

# --- Soporte y Detección de Mandos PlayStation (PS4 / PS5) en Windows ---

func set_simulated_joy_name(name_str: String) -> void:
	_simulated_joy_name = name_str
	update_controller_support(0)

func get_detected_joy_name(device_id: int = 0) -> String:
	if _simulated_joy_name != "":
		return _simulated_joy_name
	return Input.get_joy_name(device_id)

func is_playstation_controller(device_id: int = 0) -> bool:
	var joy_name = get_detected_joy_name(device_id).to_lower()
	if joy_name == "":
		return false
	# Descartar controladores explícitamente Xbox o XInput
	if "xbox" in joy_name or "xinput" in joy_name:
		return false
	# Patrones de identificación para DualShock 4 y DualSense (USB y Bluetooth en Windows)
	if "ps4" in joy_name or "ps5" in joy_name:
		return true
	if "dualshock" in joy_name or "dualsense" in joy_name:
		return true
	if "playstation" in joy_name or "sony" in joy_name:
		return true
	if "wireless controller" in joy_name:
		return true
	return false

func is_ps5_controller(device_id: int = 0) -> bool:
	var joy_name = get_detected_joy_name(device_id).to_lower()
	if not is_playstation_controller(device_id):
		return false
	return "ps5" in joy_name or "dualsense" in joy_name

func is_ps4_controller(device_id: int = 0) -> bool:
	if not is_playstation_controller(device_id):
		return false
	if is_ps5_controller(device_id):
		return false
	return true

func get_controller_type(device_id: int = 0) -> int:
	if is_ps5_controller(device_id):
		return ControllerType.PLAYSTATION_5
	elif is_ps4_controller(device_id):
		return ControllerType.PLAYSTATION_4
	elif is_playstation_controller(device_id):
		return ControllerType.PLAYSTATION_4
	return ControllerType.STANDARD_XBOX

# En Windows con DirectInput nativo para mandos PlayStation:
# Cuadrado (□) = Botón 0 (Izquierda física)
# Cruz (X)     = Botón 1 (Inferior físico)
# Círculo (O)  = Botón 2 (Derecha física)
# Triángulo (Δ)= Botón 3 (Superior físico)
#
# En controladores estándar / XInput:
# A (Inferior) = Botón 0
# B (Derecha)  = Botón 1
# X (Izquierda)= Botón 2
# Y (Superior) = Botón 3

func _uses_raw_directinput_ps(device_id: int = 0) -> bool:
	if not is_playstation_controller(device_id):
		return false
	# En pruebas unitarias (set_simulated_joy_name) conservamos la detección DirectInput simulada.
	if _simulated_joy_name != "":
		return true
	# En hardware real, si Godot ya mapeó el mando vía SDL (is_joy_known == true),
	# la posición inferior (Cruz/A) ya llega como JOY_BUTTON_0 y derecha (O/B) como JOY_BUTTON_1.
	return not Input.is_joy_known(device_id)

func get_button_cross(device_id: int = 0) -> int:
	if _uses_raw_directinput_ps(device_id):
		return JOY_BUTTON_1 # Posición física inferior (Cruz / X en DirectInput sin SDL)
	return JOY_BUTTON_0 # Posición física inferior (A / Cruz estándar o mapeada SDL)

func get_button_circle(device_id: int = 0) -> int:
	if _uses_raw_directinput_ps(device_id):
		return JOY_BUTTON_2 # Posición física derecha (Círculo / O en DirectInput sin SDL)
	return JOY_BUTTON_1 # Posición física derecha (B / Círculo estándar o mapeada SDL)

func get_button_square(device_id: int = 0) -> int:
	if _uses_raw_directinput_ps(device_id):
		return JOY_BUTTON_0 # Posición física izquierda (Cuadrado / □ en DirectInput sin SDL)
	return JOY_BUTTON_2 # Posición física izquierda (X / Cuadrado estándar o mapeada SDL)

func get_button_triangle(device_id: int = 0) -> int:
	return JOY_BUTTON_3 # Posición física superior (Triángulo / Δ)

func get_button_start(device_id: int = 0) -> int:
	if _uses_raw_directinput_ps(device_id):
		return JOY_BUTTON_9 # Options en DirectInput DualShock 4 / DualSense sin SDL
	return JOY_BUTTON_11 # Start estándar / SDL mapeado

func _ensure_standard_ui_input_map() -> void:
	_ensure_key_event("ui_accept", KEY_Z)
	_ensure_key_event("ui_accept", KEY_ENTER)
	_ensure_joy_button_event("ui_accept", JOY_BUTTON_0, 0)
	_ensure_key_event("ui_cancel", KEY_X)
	_ensure_key_event("ui_cancel", KEY_ESCAPE)
	_ensure_joy_button_event("ui_cancel", JOY_BUTTON_1, 0)
	_ensure_key_event("psp_start", KEY_ENTER)
	_ensure_joy_button_event("psp_start", JOY_BUTTON_11, 0)
	_ensure_joy_button_event("psp_start", JOY_BUTTON_9, 0)

	var nav_defs = [
		{"act": "ui_up", "key": KEY_UP, "dpad": JOY_DPAD_UP, "axis": 1, "val": -1.0},
		{"act": "ui_down", "key": KEY_DOWN, "dpad": JOY_DPAD_DOWN, "axis": 1, "val": 1.0},
		{"act": "ui_left", "key": KEY_LEFT, "dpad": JOY_DPAD_LEFT, "axis": 0, "val": -1.0},
		{"act": "ui_right", "key": KEY_RIGHT, "dpad": JOY_DPAD_RIGHT, "axis": 0, "val": 1.0}
	]
	for d in nav_defs:
		var act: String = d["act"]
		if not InputMap.has_action(act):
			InputMap.add_action(act, 0.55)
		else:
			InputMap.action_set_deadzone(act, 0.55)
		_ensure_key_event(act, d["key"])
		_ensure_joy_button_event(act, d["dpad"], 0)
		_ensure_joy_axis_event(act, d["axis"], d["val"], 0)

func _ensure_key_event(action_name: String, scancode: int) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for ev in InputMap.get_action_list(action_name):
		if ev is InputEventKey and ev.scancode == scancode:
			return
	var k = InputEventKey.new()
	k.scancode = scancode
	InputMap.action_add_event(action_name, k)

func _ensure_joy_button_event(action_name: String, button_index: int, device_id: int = 0) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for ev in InputMap.get_action_list(action_name):
		if ev is InputEventJoypadButton and ev.device == device_id and ev.button_index == button_index:
			return
	var jb = InputEventJoypadButton.new()
	jb.device = device_id
	jb.button_index = button_index
	InputMap.action_add_event(action_name, jb)

func _ensure_joy_axis_event(action_name: String, axis: int, axis_value: float, device_id: int = 0) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for ev in InputMap.get_action_list(action_name):
		if ev is InputEventJoypadMotion and ev.device == device_id and ev.axis == axis and sign(ev.axis_value) == sign(axis_value):
			return
	var jm = InputEventJoypadMotion.new()
	jm.device = device_id
	jm.axis = axis
	jm.axis_value = axis_value
	InputMap.action_add_event(action_name, jm)

func update_controller_support(device_id: int = 0) -> void:
	var joy_name = get_detected_joy_name(device_id)
	var is_ps = is_playstation_controller(device_id)
	
	if is_ps:
		var ps_type_str = "DualSense (PS5)" if is_ps5_controller(device_id) else "DualShock 4 (PS4)"
		print("[GameSettings] Mando PlayStation detectado (%s: '%s'). Asignando posiciones físicas:" % [ps_type_str, joy_name])
		print("  -> Cruz=1 (Inf), Círculo=2 (Der), Cuadrado=0 (Izq), Triángulo=3 (Sup)")
	else:
		if joy_name != "":
			print("[GameSettings] Mando estándar detectado: '%s'." % joy_name)
	
	_remap_action_button("psp_cross", get_button_cross(device_id), device_id)
	_remap_action_button("psp_circle", get_button_circle(device_id), device_id)
	_remap_action_button("psp_square", get_button_square(device_id), device_id)
	_remap_action_button("psp_triangle", get_button_triangle(device_id), device_id)
	
	# Remapeo de UI para navegar menús con el mando: Cruz para Aceptar, Círculo para Cancelar
	_remap_action_button("ui_accept", get_button_cross(device_id), device_id)
	_remap_action_button("ui_cancel", get_button_circle(device_id), device_id)
	_ensure_joy_button_event("psp_start", get_button_start(device_id), device_id)

func _remap_action_button(action_name: String, button_index: int, device_id: int = 0) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	
	# Remover únicamente los eventos de botón de joystick para este dispositivo
	var events = InputMap.get_action_list(action_name)
	for ev in events:
		if ev is InputEventJoypadButton and ev.device == device_id:
			InputMap.action_erase_event(action_name, ev)
	
	# Agregar el nuevo botón correspondiente a la posición física
	var new_event = InputEventJoypadButton.new()
	new_event.device = device_id
	new_event.button_index = button_index
	InputMap.action_add_event(action_name, new_event)

# --- Utilidad de Tipografía sin Tildes para Games.ttf y Russo_One.ttf ---
static func sanitize_font_text(raw_text: String) -> String:
	var out: String = raw_text
	var replacements = {
		"á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u",
		"Á": "A", "É": "E", "Í": "I", "Ó": "O", "Ú": "U", "Ü": "U"
	}
	for k in replacements.keys():
		if out.find(k) != -1:
			out = out.replace(k, replacements[k])
	return out

func get_stats_snapshot() -> Dictionary:
	var stats: Dictionary = {}
	if get_tree() and get_tree().root and get_tree().root.has_meta("gtp_stats"):
		stats = get_tree().root.get_meta("gtp_stats")
	else:
		stats = _read_save_dict()
	return {
		"player_name": sanitize_font_text(player_name if player_name != "" else "Ryu"),
		"academy_name": sanitize_font_text("Sin club" if story_phase in ["CREATE_PLAYER", "PROLOGUE_HIT", "SELECT_ACADEMY"] else academy_name),
		"matchday": int(stats.get("matchday", 1)),
		"discipline": int(stats.get("discipline", 0)),
		"combat": int(stats.get("combat", 0)),
		"reputation": int(stats.get("reputation", 0)),
		"money": int(stats.get("money", 0)),
		"balance_delta": int(balance_delta),
		"football_score": int(football_score),
		"street_score": int(street_score),
		"story_phase": story_phase
	}

# --- Transición cinematográfica global entre escenas (fade oscuro + barra de acento neón) ---
var _scene_tr_layer: CanvasLayer = null
var _scene_tr_bg: ColorRect = null
var _scene_tr_line: ColorRect = null
var _is_scene_transitioning: bool = false

func _ensure_scene_transition_overlay() -> void:
	if _scene_tr_layer and is_instance_valid(_scene_tr_layer):
		return
	_scene_tr_layer = CanvasLayer.new()
	_scene_tr_layer.name = "GlobalSceneTransition"
	_scene_tr_layer.layer = 100
	_scene_tr_layer.pause_mode = Node.PAUSE_MODE_PROCESS
	add_child(_scene_tr_layer)

	_scene_tr_bg = ColorRect.new()
	_scene_tr_bg.name = "FadeRect"
	_scene_tr_bg.anchor_right = 1.0
	_scene_tr_bg.anchor_bottom = 1.0
	_scene_tr_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_tr_bg.color = Color(0.02, 0.03, 0.07, 0.0)
	_scene_tr_bg.visible = false
	_scene_tr_layer.add_child(_scene_tr_bg)

	_scene_tr_line = ColorRect.new()
	_scene_tr_line.name = "AccentLine"
	_scene_tr_line.anchor_left = 0.5
	_scene_tr_line.anchor_right = 0.5
	_scene_tr_line.anchor_top = 0.5
	_scene_tr_line.anchor_bottom = 0.5
	_scene_tr_line.margin_top = -2.0
	_scene_tr_line.margin_bottom = 2.0
	_scene_tr_line.margin_left = 0.0
	_scene_tr_line.margin_right = 0.0
	_scene_tr_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_tr_line.color = Color(0.0, 0.83, 1.0, 0.0)
	_scene_tr_line.visible = false
	_scene_tr_layer.add_child(_scene_tr_line)

func transition_to_scene(scene_path: String, accent_color: Color = Color(0.0, 0.83, 1.0, 1.0)) -> void:
	if _is_scene_transitioning or not is_inside_tree():
		return
	_is_scene_transitioning = true
	_ensure_scene_transition_overlay()

	_scene_tr_bg.visible = true
	_scene_tr_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_scene_tr_bg.color = Color(0.02, 0.03, 0.07, 0.0)
	_scene_tr_line.visible = true
	_scene_tr_line.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.92)
	_scene_tr_line.margin_left = 0.0
	_scene_tr_line.margin_right = 0.0

	var half_w: float = 540.0
	if get_viewport():
		half_w = max(540.0, get_viewport().get_visible_rect().size.x * 0.52)

	var tw_in = get_tree().create_tween()
	tw_in.set_pause_mode(SceneTreeTween.TWEEN_PAUSE_PROCESS)
	tw_in.set_parallel(true)
	tw_in.tween_property(_scene_tr_bg, "color:a", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw_in.tween_property(_scene_tr_line, "margin_left", -half_w, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(_scene_tr_line, "margin_right", half_w, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	yield(tw_in, "finished")

	if is_inside_tree():
		get_tree().paused = false
		get_tree().change_scene(scene_path)
		yield(get_tree(), "idle_frame")

	if is_inside_tree() and _scene_tr_bg and is_instance_valid(_scene_tr_bg):
		var tw_out = get_tree().create_tween()
		tw_out.set_pause_mode(SceneTreeTween.TWEEN_PAUSE_PROCESS)
		tw_out.set_parallel(true)
		tw_out.tween_property(_scene_tr_bg, "color:a", 0.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw_out.tween_property(_scene_tr_line, "color:a", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		yield(tw_out, "finished")
		_scene_tr_bg.visible = false
		_scene_tr_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_scene_tr_line.visible = false

	_is_scene_transitioning = false
