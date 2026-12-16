extends Node2D

const KitPalette = preload("res://scripts/KitPaletteManager.gd")

signal brawl_finished(player_won)

var is_pitch_brawl: bool = false

# Sin anotación de tipo para evitar errores de cast de Godot 3.6 antes del set_script()
onready var player = $Player
onready var rival = $Rival

onready var player_hp_bar: ProgressBar = $CanvasLayer/TopPanel/HBox/PlayerBox/PlayerHPBar
onready var rival_hp_bar: ProgressBar = $CanvasLayer/TopPanel/HBox/RivalBox/RivalHPBar
onready var player_hp_label: Label = $CanvasLayer/TopPanel/HBox/PlayerBox/PlayerHPLabel
onready var rival_hp_label: Label = $CanvasLayer/TopPanel/HBox/RivalBox/RivalHPLabel
onready var player_fury_bar: ProgressBar = $CanvasLayer/TopPanel/HBox/PlayerBox/PlayerFuryBar if has_node("CanvasLayer/TopPanel/HBox/PlayerBox/PlayerFuryBar") else null
onready var player_fury_label: Label = $CanvasLayer/TopPanel/HBox/PlayerBox/PlayerFuryLabel if has_node("CanvasLayer/TopPanel/HBox/PlayerBox/PlayerFuryLabel") else null
onready var message_label: Label = $CanvasLayer/MessageLabel
onready var combo_label: Label = $CanvasLayer/ComboLabel if has_node("CanvasLayer/ComboLabel") else null
onready var camera = $Camera2D if has_node("Camera2D") else null

var fight_over: bool = false
var is_arena_paused: bool = false
var pause_panel = null
var pause_resume_btn = null
var pause_controls_btn = null
var pause_restart_btn = null
var pause_exit_btn = null
var pause_diagram_panel = null
var shake_intensity: float = 0.0
var shake_decay: float = 22.0
var _combo_hide_timer: float = 0.0
var _combo_base_scale: Vector2 = Vector2(1.4, 1.4)
var _rival_outfit_color: Color = Color(0.72, 0.08, 0.08, 1.0)
var _rival_kit: Dictionary = {}
var is_ring_fight: bool = false
var current_round: int = 1
var max_rounds: int = 1
var rounds_to_win: int = 1
var player_round_wins: int = 0
var rival_round_wins: int = 0
var round_label: Label = null
var _player_start_pos: Vector2 = Vector2(170.0, 475.0)
var _rival_start_pos: Vector2 = Vector2(854.0, 475.0)

# --- Sistema visual 2.5D en escenario 3D compartido ---
const STAGE_25D_SCALE_X: float = 0.0124
const STAGE_25D_SCALE_Y: float = 0.0145
const STAGE_25D_FIGHTER_SCALE: float = 1.08
var _stage_25d_active: bool = false
var _arena_3d_root: Spatial = null
var _arena_3d_cam: Camera = null
var _fighter_3d_nodes: Dictionary = {}
var _cam_25d_pos: Vector3 = Vector3(0.0, 1.50, 6.2)
var _cam_25d_look: Vector3 = Vector3(0.0, 1.05, 0.0)
var _cam_zoom_punch: float = 0.0
var _impact_flash_light: OmniLight = null
var _impact_flash_timer: float = 0.0
var _fury_pulse_t: float = 0.0
var _hp_bar_player_fill: StyleBoxFlat = null
var _hp_bar_rival_fill: StyleBoxFlat = null
var _fury_bar_fill: StyleBoxFlat = null

func _ready() -> void:
	# Paso 1: Asegurar que ambos nodos tienen Fighter.gd antes de acceder a sus propiedades
	_setup_fighters()
	_player_start_pos = player.global_position
	_rival_start_pos = rival.global_position
	_configure_rival_variety()
	var gs_ar = get_node_or_null("/root/GameSettings")
	if gs_ar and gs_ar.has_signal("input_device_changed") and not gs_ar.is_connected("input_device_changed", self, "_on_input_device_changed"):
		gs_ar.connect("input_device_changed", self, "_on_input_device_changed")

	# Vincular referencias cruzadas entre luchadores
	player.opponent = rival
	rival.opponent = player

	# Conectar señales de salud y fin de combate
	player.connect("health_changed", self, "_on_player_health_changed")
	player.connect("died", self, "_on_player_died")
	if player.has_signal("defeated"):
		player.connect("defeated", self, "_on_player_died")

	rival.connect("health_changed", self, "_on_rival_health_changed")
	rival.connect("died", self, "_on_rival_died")
	if rival.has_signal("defeated"):
		rival.connect("defeated", self, "_on_rival_died")

	# Conectar señales de combo arcade y sacudida de impacto
	if player.has_signal("combo_updated"):
		player.connect("combo_updated", self, "_on_fighter_combo_updated")
	if player.has_signal("combo_broken"):
		player.connect("combo_broken", self, "_on_fighter_combo_broken")
	if player.has_signal("shake_requested"):
		player.connect("shake_requested", self, "trigger_camera_shake")
	if player.has_signal("cancel_executed"):
		player.connect("cancel_executed", self, "_on_fighter_cancel_executed")
	if player.has_signal("impact_effect"):
		player.connect("impact_effect", self, "_on_fighter_impact_effect")
	if player.has_signal("special_attack_executed"):
		player.connect("special_attack_executed", self, "_on_special_attack_executed")

	if rival.has_signal("combo_updated"):
		rival.connect("combo_updated", self, "_on_fighter_combo_updated")
	if rival.has_signal("combo_broken"):
		rival.connect("combo_broken", self, "_on_fighter_combo_broken")
	if rival.has_signal("shake_requested"):
		rival.connect("shake_requested", self, "trigger_camera_shake")
	if rival.has_signal("cancel_executed"):
		rival.connect("cancel_executed", self, "_on_fighter_cancel_executed")
	if rival.has_signal("impact_effect"):
		rival.connect("impact_effect", self, "_on_fighter_impact_effect")
	if rival.has_signal("special_attack_executed"):
		rival.connect("special_attack_executed", self, "_on_special_attack_executed")

	# Inicializar barras de vida
	player_hp_bar.max_value = player.max_health
	player_hp_bar.value     = player.current_health
	rival_hp_bar.max_value  = rival.max_health
	rival_hp_bar.value       = rival.current_health

	# Leer RPG Stats (Combate y Disciplina) desde backend C++ o metadatos
	var combat: int = 0
	var discipline: int = 0
	if ClassDB.class_exists("GekitotsuStoryManager"):
		var sm = null
		if ClassDB.has_method("can_instantiate") and ClassDB.can_instantiate("GekitotsuStoryManager"):
			sm = ClassDB.instantiate("GekitotsuStoryManager")
		elif ClassDB.has_method("can_instance") and ClassDB.can_instance("GekitotsuStoryManager"):
			sm = ClassDB.instance("GekitotsuStoryManager")
		if sm:
			if sm.has_method("get_combat_technique"):
				combat = sm.get_combat_technique()
			if sm.has_method("get_discipline_points"):
				discipline = sm.get_discipline_points()
	elif get_tree() and get_tree().root and get_tree().root.has_meta("gtp_stats"):
		var stats = get_tree().root.get_meta("gtp_stats")
		combat = stats.get("combat", 0)
		discipline = stats.get("discipline", 0)

	if player and player.has_method("apply_rpg_stats"):
		player.apply_rpg_stats(combat, discipline)

	if player.has_signal("fury_changed"):
		player.connect("fury_changed", self, "_on_player_fury_changed")

	if player_fury_bar:
		player_fury_bar.max_value = player.max_fury
		player_fury_bar.value     = player.fury
	_update_fury_ui(player.fury if "fury" in player else 0.0)

	_update_labels()

	# Configurar modo duelo en cancha o escenario de pelea callejera (callejon / ring)
	if is_pitch_brawl:
		_setup_pitch_brawl_mode()
	else:
		_setup_street_fight_stage()

	_setup_pause_menu()

	# Ocultar combo inicialmente
	if combo_label:
		combo_label.visible = false

	# En peleas callejeras (no pitch brawl), usar ropa de calle para Ryu y para el enemigo
	if not is_pitch_brawl:
		_swap_to_street_model(player)
		_swap_to_street_model(rival)

	# Aplicar shader Toon + paletas a ambos luchadores (básica de Ryu y callejera aleatoria para el Rival)
	_apply_player_model_materials()
	_apply_rival_model_materials()

	# Montar ambos luchadores 3D directamente en el escenario compartido 2.5D (con sombras, cámara dinámica y chispas)
	_mount_25d_fighters()
	_style_combat_hud()
	if is_pitch_brawl:
		_ensure_pause_process(self)

	# Cada luchador arranca quieto en guardia en su esquina sin lanzarse al frente al entrar (campo y callejera)
	if player and is_instance_valid(player):
		player.global_position = _player_start_pos
		player.velocity = Vector2.ZERO
		if player.has_method("clear_input_buffer"):
			player.clear_input_buffer()
		if "intro_lock_timer" in player:
			player.intro_lock_timer = 0.95
	if rival and is_instance_valid(rival):
		rival.global_position = _rival_start_pos
		rival.velocity = Vector2.ZERO
		if "ai_intro_wait" in rival:
			rival.ai_intro_wait = 0.95
		if "intro_lock_timer" in rival:
			rival.intro_lock_timer = 0.95
	if _stage_25d_active:
		_update_25d_stage(0.0, true)

	# Mensaje inicial de inicio de pelea
	if is_pitch_brawl:
		message_label.text = "¡PELEA!"
	elif max_rounds > 1:
		message_label.text = "ROUND 1\n¡PELEA!"
	else:
		message_label.text = "¡PELEA!"
	message_label.modulate = Color(1.0, 0.9, 0.2)
	message_label.visible = true

	yield(get_tree().create_timer(1.2, true), "timeout")
	if not fight_over:
		message_label.visible = false

func _process(delta: float) -> void:
	# Sacudida de cámara (en 2.5D se aplica en espacio 3D; en fallback 2D al Camera2D)
	if camera:
		if not _stage_25d_active:
			if shake_intensity > 0.1:
				camera.offset = Vector2(
					rand_range(-shake_intensity, shake_intensity),
					rand_range(-shake_intensity, shake_intensity)
				)
				shake_intensity = lerp(shake_intensity, 0.0, shake_decay * delta)
			elif camera.offset != Vector2.ZERO:
				camera.offset = Vector2.ZERO
				shake_intensity = 0.0
		else:
			if camera.offset != Vector2.ZERO:
				camera.offset = Vector2.ZERO
			if shake_intensity > 0.05:
				shake_intensity = lerp(shake_intensity, 0.0, shake_decay * delta)
			else:
				shake_intensity = 0.0

	# Sincronización 2.5D en vivo (luchadores, sombras, cámara dinámica, furia y destellos)
	if _stage_25d_active:
		_update_25d_stage(delta)
	elif not is_pitch_brawl and player and rival and is_instance_valid(player) and is_instance_valid(rival):
		var arena_cam = get_node_or_null("Arena3DViewportContainer/Arena3DViewport/StreetArena3D/ArenaCamera")
		if arena_cam:
			var mid_x: float = (player.position.x + rival.position.x) * 0.5
			var target_cam_x: float = clamp((mid_x - 512.0) * 0.0055, -1.6, 1.6)
			arena_cam.translation.x = lerp(arena_cam.translation.x, target_cam_x, clamp(4.5 * delta, 0.0, 1.0))

	# Temporizador para ocultar combo_label y retorno suave de escala (pop arcade GLES2)
	if combo_label and combo_label.visible:
		combo_label.rect_scale = combo_label.rect_scale.linear_interpolate(_combo_base_scale, clamp(14.0 * delta, 0.0, 1.0))
	if _combo_hide_timer > 0.0:
		_combo_hide_timer -= delta
		if _combo_hide_timer <= 0.0 and combo_label and not fight_over:
			combo_label.visible = false

func trigger_camera_shake(intensity: float = 5.0) -> void:
	shake_intensity = max(shake_intensity, intensity)

func _input(event) -> void:
	if fight_over:
		return
	var so = get_node_or_null("/root/SettingsOverlay")
	if so and so.has_method("is_open") and so.is_open():
		return

	var is_start = event.is_action_pressed("psp_start") or (event is InputEventKey and event.pressed and not event.echo and (event.scancode == KEY_ENTER or event.scancode == KEY_ESCAPE)) or (event is InputEventJoypadButton and event.pressed and (event.button_index == JOY_BUTTON_11 or event.button_index == JOY_BUTTON_9))
	if is_start:
		get_tree().set_input_as_handled()
		toggle_arena_pause()
	elif is_arena_paused and event.is_action_pressed("ui_cancel"):
		get_tree().set_input_as_handled()
		toggle_arena_pause()

var _unified_pause = null

func _setup_pause_menu() -> void:
	if _unified_pause:
		return
	var pause_builder = load("res://scripts/PauseMenuBuilder.gd")
	_unified_pause = pause_builder.new()
	_unified_pause.build(
		self,
		"FIGHT",
		"Reiniciar Combate",
		"toggle_arena_pause",
		"_on_arena_controls_pressed",
		"_on_arena_restart_pressed",
		"_on_arena_exit_pressed"
	)
	pause_panel = _unified_pause.panel
	pause_resume_btn = _unified_pause.resume_btn
	pause_controls_btn = _unified_pause.scheme_btn
	pause_restart_btn = _unified_pause.restart_btn
	pause_exit_btn = _unified_pause.exit_btn
	pause_diagram_panel = _unified_pause.diagram_panel

func _update_arena_controls_label() -> void:
	if _unified_pause:
		_unified_pause.refresh_controls_view()

func toggle_arena_pause() -> void:
	if fight_over:
		return
	_setup_pause_menu()
	is_arena_paused = not is_arena_paused
	if not is_pitch_brawl and get_tree():
		get_tree().paused = is_arena_paused
	if player and is_instance_valid(player):
		player.set_physics_process(not is_arena_paused)
		player.set_process(not is_arena_paused)
		if player.has_method("clear_input_buffer"):
			player.clear_input_buffer()
	if rival and is_instance_valid(rival):
		rival.set_physics_process(not is_arena_paused)
		rival.set_process(not is_arena_paused)
		if rival.has_method("clear_input_buffer"):
			rival.clear_input_buffer()
	if _unified_pause:
		_unified_pause.set_open(is_arena_paused)

func _on_input_device_changed(_dev: String) -> void:
	_update_arena_controls_label()

func _on_arena_controls_pressed() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("toggle_control_scheme"):
		gs.toggle_control_scheme()
	_update_arena_controls_label()

func _on_arena_restart_pressed() -> void:
	is_arena_paused = false
	if get_tree():
		get_tree().paused = false
		if is_pitch_brawl:
			emit_signal("brawl_finished", false)
		else:
			if get_tree().root:
				get_tree().root.set_meta("gtp_replay_same_street_stage", true)
			get_tree().reload_current_scene()

func _on_arena_exit_pressed() -> void:
	is_arena_paused = false
	if get_tree():
		get_tree().paused = false
		var gs = get_node_or_null("/root/GameSettings")
		if gs and gs.has_method("transition_to_scene"):
			gs.transition_to_scene("res://scenes/MainGame.tscn", Color(0.0, 0.83, 1.0, 1.0))
		else:
			get_tree().change_scene("res://scenes/MainGame.tscn")

func _on_fighter_combo_updated(_fighter, step: int, text: String) -> void:
	if combo_label and not fight_over:
		combo_label.text = text
		combo_label.visible = true
		combo_label.rect_scale = _combo_base_scale * (1.28 if step >= 6 else 1.16)
		_combo_hide_timer = 1.1

		if step == 6:
			combo_label.modulate = Color(1.0, 0.25, 0.1) # Fuego/Naranja brillante para 6-HIT COMBO!
		elif step >= 4:
			combo_label.modulate = Color(1.0, 0.85, 0.15) # Oro arcade
		elif step >= 2:
			combo_label.modulate = Color(0.2, 0.9, 1.0) # Celeste eléctrico
		else:
			combo_label.modulate = Color(0.3, 1.0, 0.4) # Verde

func _on_fighter_cancel_executed(_from_attack: String, to_action: String) -> void:
	if to_action == "special":
		trigger_camera_shake(4.0)
	elif combo_label and combo_label.visible and not fight_over:
		combo_label.rect_scale = _combo_base_scale * 1.22

func _on_fighter_combo_broken() -> void:
	_combo_hide_timer = 0.2

func _on_player_fury_changed(new_fury: float, _max_fury: float) -> void:
	if player_fury_bar:
		player_fury_bar.value = new_fury
	_update_fury_ui(new_fury)

func _update_fury_ui(fury_val: float) -> void:
	if player_fury_label:
		if fury_val >= 100.0:
			player_fury_label.text = "FURIA MAXIMA  //  A+X"
			player_fury_label.modulate = Color(1.0, 0.48, 0.14)
		else:
			player_fury_label.text = "FURIA  %d%%" % int(fury_val)
			player_fury_label.modulate = Color(1.0, 0.84, 0.34)
	if _fury_bar_fill:
		_fury_bar_fill.bg_color = Color("ff4d1a") if fury_val >= 100.0 else Color("f5b700")

func _configure_rival_variety() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var phase = gs.story_phase if gs else "LEAGUE"
	var matchday = 1
	if get_tree() and get_tree().root and get_tree().root.has_meta("gtp_stats"):
		matchday = int(get_tree().root.get_meta("gtp_stats").get("matchday", 1))
	elif gs and gs.has_method("load_progress"):
		matchday = int(gs.load_progress().get("matchday", 1))

	_rival_kit = KitPalette.get_random_street_kit(phase, is_pitch_brawl)
	_rival_outfit_color = _rival_kit.get("primary", Color(0.75, 0.12, 0.12, 1.0))

	if is_pitch_brawl:
		# Duelos en cancha: rápidos y explosivos (100 vs 160 HP, daño 100%)
		player.max_health = 100.0
		rival.fighter_name = "Rival de Cancha"
		rival.max_health = 160.0
		if "combat_damage_scale" in player:
			player.combat_damage_scale = 1.0
		if "combat_damage_scale" in rival:
			rival.combat_damage_scale = 1.0
		if "ai_aggression" in rival:
			rival.ai_aggression = 1.20
	elif phase == "AMBUSH_J6_BRAWL":
		# Peleas callejeras (Al mejor de 3 rounds): tácticas e intensas
		player.max_health = 140.0
		rival.fighter_name = "Líder de Pandilla (J6)"
		rival.max_health = 240.0
		if "combat_damage_scale" in player:
			player.combat_damage_scale = 0.65
		if "combat_damage_scale" in rival:
			rival.combat_damage_scale = 0.65
		if "ai_aggression" in rival:
			rival.ai_aggression = 1.45
	elif phase == "FINAL_BRAWL":
		player.max_health = 140.0
		rival.fighter_name = "Campeón Clandestino (J8)"
		rival.max_health = 220.0
		if "combat_damage_scale" in player:
			player.combat_damage_scale = 0.58
		if "combat_damage_scale" in rival:
			rival.combat_damage_scale = 0.58
		if "ai_aggression" in rival:
			rival.ai_aggression = 1.60
	else:
		var street_names = [
			"Pandillero Novato", "Matón del Barrio", "Boxeador Callejero",
			"Sombra del Asfalto", "Peleador del Ring", "Guardián Nocturno",
			"As del Callejón", "Retador Élite"
		]
		var idx = int(clamp(matchday - 1, 0, street_names.size() - 1))
		player.max_health = 140.0
		rival.fighter_name = street_names[idx]
		rival.max_health = clamp(190.0 + float(matchday - 1) * 8.0, 190.0, 246.0)
		if "combat_damage_scale" in player:
			player.combat_damage_scale = 0.68
		if "combat_damage_scale" in rival:
			rival.combat_damage_scale = 0.68
		if "ai_aggression" in rival:
			rival.ai_aggression = 1.25 + float(matchday - 1) * 0.06

	player.current_health = player.max_health
	player.health = player.max_health
	rival.current_health = rival.max_health
	rival.health = rival.max_health

func _setup_fighters() -> void:
	# Carga defensiva: si un nodo llega sin el script de Fighter.gd, lo asigna ahora
	var fighter_script = load("res://scripts/Fighter.gd")
	if fighter_script == null:
		push_error("[FightArena] ERROR CRÍTICO: No se pudo cargar res://scripts/Fighter.gd")
		return

	if not player.get_script() or player.get_script() != fighter_script:
		player.set_script(fighter_script)
		print("[FightArena] Fighter.gd asignado a Player por set_script()")

	if not rival.get_script() or rival.get_script() != fighter_script:
		rival.set_script(fighter_script)
		print("[FightArena] Fighter.gd asignado a Rival por set_script()")

	# Verificación de sanidad: el método take_damage debe existir
	if not player.has_method("take_damage"):
		push_error("[FightArena] Player no tiene take_damage tras set_script(); Fighter.gd tiene errores.")
		return
	if not rival.has_method("take_damage"):
		push_error("[FightArena] Rival no tiene take_damage tras set_script(); Fighter.gd tiene errores.")
		return

	# Configurar roles: jugador vs IA
	player.is_player = true
	player.is_ai    = false
	rival.is_player = false
	rival.is_ai     = true
	print("[FightArena] Fighters configurados correctamente: Player(is_player=%s) Rival(is_ai=%s)" % [player.is_player, rival.is_ai])

func _on_player_health_changed(new_hp: float, _max_hp: float) -> void:
	player_hp_bar.value = new_hp
	if _hp_bar_player_fill and _max_hp > 0.0:
		var ratio: float = new_hp / _max_hp
		if ratio <= 0.25:
			_hp_bar_player_fill.bg_color = Color("ff3b30")
		elif ratio <= 0.50:
			_hp_bar_player_fill.bg_color = Color("ffb703")
		else:
			_hp_bar_player_fill.bg_color = Color("00d4ff")
	_update_labels()

func _on_rival_health_changed(new_hp: float, _max_hp: float) -> void:
	rival_hp_bar.value = new_hp
	_update_labels()

func _update_labels() -> void:
	if player_hp_label:
		player_hp_label.text = "%d / %d HP" % [int(player.current_health), int(player.max_health)]
	if rival_hp_label:
		rival_hp_label.text = "%d / %d HP" % [int(rival.current_health), int(rival.max_health)]

func _on_player_died() -> void:
	_finish_fight(false)

func _on_rival_died() -> void:
	_finish_fight(true)

func _finish_fight(player_won: bool) -> void:
	if fight_over:
		return
	fight_over = true

	var winner = player if player_won else rival
	if winner and is_instance_valid(winner):
		winner.velocity = Vector2.ZERO
		winner.is_blocking = false
		if winner.has_method("clear_input_buffer"):
			winner.clear_input_buffer()
		winner.set_physics_process(false)
		if winner.has_method("_play_anim"):
			winner._play_anim(winner.ANIM_IDLE, true)

	# Sistema Al Mejor de 3 Rounds (Best of 3) en todas las peleas callejeras
	if max_rounds > 1:
		if player_won:
			player_round_wins += 1
		else:
			rival_round_wins += 1
		_update_round_label()

		var match_decided: bool = (player_round_wins >= rounds_to_win) or (rival_round_wins >= rounds_to_win) or (current_round >= max_rounds)
		if not match_decided:
			if player_won:
				message_label.text = "¡GANASTE EL ROUND %d!" % current_round
				message_label.modulate = Color(0.2, 1.0, 0.3)
			else:
				message_label.text = "ROUND %d PERDIDO" % current_round
				message_label.modulate = Color(1.0, 0.25, 0.25)
			message_label.visible = true
			var round_winner = player if player_won else rival
			if round_winner and is_instance_valid(round_winner) and round_winner.has_method("play_victory_anim"):
				round_winner.play_victory_anim()

			# Esperar a que se vea completa la animación caidaatras antes del siguiente round
			yield(get_tree().create_timer(2.6, true), "timeout")

			current_round += 1
			_update_round_label()
			if player and is_instance_valid(player) and player.has_method("reset_for_new_round"):
				player.reset_for_new_round(_player_start_pos, 1)
				player.set_physics_process(false)
			if rival and is_instance_valid(rival) and rival.has_method("reset_for_new_round"):
				rival.reset_for_new_round(_rival_start_pos, -1)
				rival.set_physics_process(false)
			if _stage_25d_active:
				_update_25d_stage(0.0, true)
			_update_labels()

			message_label.text = "FINAL ROUND" if current_round == max_rounds else ("ROUND %d" % current_round)
			message_label.modulate = Color(1.0, 0.85, 0.2)
			message_label.visible = true
			yield(get_tree().create_timer(1.0, true), "timeout")

			message_label.text = ("FINAL ROUND\n¡PELEA!" if current_round == max_rounds else ("ROUND %d\n¡PELEA!" % current_round))
			yield(get_tree().create_timer(0.65, true), "timeout")

			message_label.visible = false
			if player and is_instance_valid(player):
				if "intro_lock_timer" in player:
					player.intro_lock_timer = 0.0
				player.set_physics_process(true)
			if rival and is_instance_valid(rival):
				if "intro_lock_timer" in rival:
					rival.intro_lock_timer = 0.0
				if "ai_intro_wait" in rival:
					rival.ai_intro_wait = 0.35
				rival.set_physics_process(true)
			fight_over = false
			print("[FightArena] ¡Inicia Round %d de %d (%d - %d)!" % [current_round, max_rounds, player_round_wins, rival_round_wins])
			return

		if player_round_wins != rival_round_wins:
			player_won = (player_round_wins > rival_round_wins)

	# Mostrar resultado en pantalla
	if player_won:
		message_label.text = "¡GANASTE!"
		message_label.modulate = Color(0.2, 1.0, 0.3)
		print("[FightArena] ¡El jugador ha ganado el duelo!")
	else:
		message_label.text = "PERDISTE"
		message_label.modulate = Color(1.0, 0.25, 0.25)
		print("[FightArena] ¡El jugador ha sido derrotado en el duelo!")

	message_label.visible = true

	var final_winner = player if player_won else rival
	if final_winner and is_instance_valid(final_winner) and final_winner.has_method("play_victory_anim"):
		final_winner.play_victory_anim()

	if is_pitch_brawl:
		# Esperar 3.0s (compatible con pausa) para ver completa la animacion caidaatras
		yield(get_tree().create_timer(3.0, true), "timeout")

		# Actualizar estadísticas en C++ (+combate y -disciplina si Ryu gana; -disciplina si pierde)
		if ClassDB.class_exists("GekitotsuStoryManager"):
			var sm = null
			if ClassDB.has_method("can_instantiate") and ClassDB.can_instantiate("GekitotsuStoryManager"):
				sm = ClassDB.instantiate("GekitotsuStoryManager")
			elif ClassDB.has_method("can_instance") and ClassDB.can_instance("GekitotsuStoryManager"):
				sm = ClassDB.instance("GekitotsuStoryManager")
			if sm:
				if sm.has_method("apply_fight_result"):
					sm.apply_fight_result(player_won)
				if player_won:
					if sm.has_method("add_combat_technique"):
						sm.add_combat_technique(10)
					if sm.has_method("add_sports_discipline"):
						sm.add_sports_discipline(-8)
				else:
					if sm.has_method("add_sports_discipline"):
						sm.add_sports_discipline(-12)

		# Respaldo persistente en meta
		if get_tree() and get_tree().root:
			var cur_stats = get_tree().root.get_meta("gtp_stats") if get_tree().root.has_meta("gtp_stats") else {
				"discipline": 0, "combat": 0, "money": 0, "reputation": 0, "day": 1
			}
			if player_won:
				cur_stats["combat"] = cur_stats.get("combat", 0) + 12
				cur_stats["discipline"] = max(0, cur_stats.get("discipline", 0) - 8)
			else:
				cur_stats["discipline"] = max(0, cur_stats.get("discipline", 0) - 12)
			get_tree().root.set_meta("gtp_stats", cur_stats)

		# Transición limpia de salida del duelo en cancha antes de volver al partido
		var exit_layer = get_node_or_null("CanvasLayer")
		if exit_layer and is_inside_tree():
			var flash = ColorRect.new()
			flash.anchor_left = 0.0
			flash.anchor_top = 0.0
			flash.anchor_right = 1.0
			flash.anchor_bottom = 1.0
			flash.color = Color(0.05, 0.12, 0.28, 0.0)
			flash.pause_mode = Node.PAUSE_MODE_PROCESS
			flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
			exit_layer.add_child(flash)
			var tw = get_tree().create_tween()
			tw.set_pause_mode(SceneTreeTween.TWEEN_PAUSE_PROCESS)
			tw.tween_property(flash, "color:a", 0.85, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			yield(tw, "finished")

		emit_signal("brawl_finished", player_won)
		# Retorno exacto al partido: ¡NO cambiar de escena a MainGame.tscn!
		return

	# Si NO es duelo en cancha (pelea callejera independiente):
	if ClassDB.class_exists("GekitotsuStoryManager"):
		var sm = null
		if ClassDB.has_method("can_instantiate") and ClassDB.can_instantiate("GekitotsuStoryManager"):
			sm = ClassDB.instantiate("GekitotsuStoryManager")
		elif ClassDB.has_method("can_instance") and ClassDB.can_instance("GekitotsuStoryManager"):
			sm = ClassDB.instance("GekitotsuStoryManager")
		if sm and sm.has_method("apply_fight_result"):
			sm.apply_fight_result(player_won)

	var cur_stats = get_tree().root.get_meta("gtp_stats") if get_tree().root.has_meta("gtp_stats") else {
		"discipline": 0, "combat": 0, "money": 0, "reputation": 0, "day": 1
	}
	if player_won:
		cur_stats["combat"] += 15
		cur_stats["reputation"] += 20
		cur_stats["money"] += 150
	else:
		cur_stats["discipline"] = max(0, cur_stats.get("discipline", 0) - 10)
		cur_stats["reputation"] += 5
	cur_stats["day"] += 1
	get_tree().root.set_meta("gtp_stats", cur_stats)

	# --- Evaluar consecuencias narrativas y guardar progreso ---
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		if gs.story_phase == "LEAGUE":
			# Solo los partidos de liga (o suspensiones) avanzan la jornada; la pelea callejera consume la accion del dia
			cur_stats["day_action_used_md"] = int(cur_stats.get("matchday", 1))
			if get_tree() and get_tree().root:
				get_tree().root.set_meta("gtp_stats", cur_stats)
				get_tree().root.set_meta("gtp_skip_league_beats", true)
		if gs.has_method("save_progress"):
			gs.save_progress(cur_stats)
		# Emboscada J6: si pierde y es fase AMBUSH_J6_BRAWL -> HOSPITAL_DREAM_BAD
		if gs.story_phase == "AMBUSH_J6_BRAWL" and not player_won:
			gs.set_story_ending("ENDING", "HOSPITAL_DREAM_BAD")
			print("[FightArena] *** FINAL TRÁGICO: HOSPITAL_DREAM_BAD (perdió emboscada J6) ***")
		elif gs.story_phase == "AMBUSH_J6_BRAWL" and player_won:
			# Sobrevivió la emboscada J6, continúa la liga
			gs.story_phase = "LEAGUE"
			gs.save_progress({})
			print("[FightArena] Emboscada J6 superada. Continúa la liga.")

		# Pelea Final J8: si pierde -> HOSPITAL_DREAM_BAD; si gana y (combate >= 25 o street_score > football_score) -> PRO_FIGHTER_J8
		elif gs.story_phase == "FINAL_BRAWL":
			gs.rebalance_story_tree(
				int(cur_stats.get("combat", 0)),
				int(cur_stats.get("discipline", 0)),
				int(cur_stats.get("reputation", 0)),
				gs.goals_scored,
				gs.assists,
				gs.red_cards_total,
				int(cur_stats.get("matchday", 9))
			)
			if not player_won:
				gs.set_story_ending("ENDING", "HOSPITAL_DREAM_BAD")
				print("[FightArena] *** FINAL TRÁGICO: HOSPITAL_DREAM_BAD (perdió pelea final J8) ***")
			elif player_won and (int(cur_stats.get("combat", 0)) >= 25 or gs.street_score > gs.football_score):
				gs.set_story_ending("ENDING", "PRO_FIGHTER_J8")
				print("[FightArena] *** FINAL ALTERNATIVO: PRO_FIGHTER_J8 (combate=%d, C=%d, F=%d) ***" % [int(cur_stats.get("combat", 0)), gs.street_score, gs.football_score])
			else:
				# Ganó la pelea final pero no cumple perfil callejero -> Evaluar final de liga
				var league_ending = gs.evaluate_j8_ending()
				gs.set_story_ending("ENDING", league_ending)
				print("[FightArena] *** FINAL DE LIGA: %s ***" % league_ending)

	# Regresar automáticamente a MainGame.tscn tras esperar la animacion de derrota (caidaatras)
	yield(get_tree().create_timer(3.0, true), "timeout")
	var gs_end = get_node_or_null("/root/GameSettings")
	if gs_end and gs_end.has_method("transition_to_scene"):
		gs_end.transition_to_scene("res://scenes/MainGame.tscn", Color(0.0, 0.83, 1.0, 1.0))
	elif get_tree():
		get_tree().change_scene("res://scenes/MainGame.tscn")

func _swap_to_street_model(fighter_node: Node) -> void:
	if not fighter_node:
		return
	var vp = fighter_node.get_node_or_null("ModelViewport")
	if not vp:
		return
	var model_root = vp.get_node_or_null("ModelRoot")
	if not model_root:
		return
	var old_model = model_root.get_node_or_null("playerfutblue")
	if not old_model:
		return
	var saved_tf = old_model.transform
	old_model.name = "playerfutblue_old"
	old_model.queue_free()
	var street_inst = KitPalette.STREET_MODEL_SCENE.instance()
	street_inst.name = "playerfutblue"
	street_inst.transform = saved_tf
	model_root.add_child(street_inst)
	if "_model_node_3d" in fighter_node:
		fighter_node._model_node_3d = street_inst
	if fighter_node.has_method("_find_model_anim_player"):
		var ap = fighter_node._find_model_anim_player()
		if ap and "_model_anim" in fighter_node:
			fighter_node._model_anim = ap
			fighter_node._disable_builtin_model_anim()
	if "_ext_anim_player" in fighter_node and fighter_node._ext_anim_player and is_instance_valid(fighter_node._ext_anim_player):
		fighter_node._ext_anim_player.clear_caches()
		fighter_node._play_anim(fighter_node.ANIM_IDLE, true)

func _apply_player_model_materials() -> void:
	var p_vp = player.get_node_or_null("ModelViewport") if player else null
	if not p_vp:
		return
	var model_root = p_vp.get_node_or_null("ModelRoot")
	if not model_root:
		return
	# El player mantiene siempre sus colores básicos característicos (sin aleatoriedad)
	var kit = KitPalette.get_ryu_default_kit()
	KitPalette.apply_toon_kit(model_root, kit, true, not is_pitch_brawl)

# ---------------------------------------------------------------------------
# Aplica shader Toon y paleta callejera aleatoria al modelo 3D del Rival
# ---------------------------------------------------------------------------
func _apply_rival_model_materials() -> void:
	var rival_vp = rival.get_node_or_null("ModelViewport")
	if not rival_vp:
		return  # Rival sin modelo 3D (modo test)

	var model_root = rival_vp.get_node_or_null("ModelRoot")
	if not model_root:
		return

	if _rival_kit.empty():
		_rival_kit = KitPalette.get_random_street_kit("LEAGUE", is_pitch_brawl)
	KitPalette.apply_toon_kit(model_root, _rival_kit, true, not is_pitch_brawl)
	print("[FightArena] Shader Toon y paleta callejera aplicados al modelo 3D del Rival.")

func _apply_mats_recursive(node: Node, body_mat: SpatialMaterial, shorts_mat: SpatialMaterial, _skin_mat: SpatialMaterial) -> void:
	if node is MeshInstance:
		var mesh_inst: MeshInstance = node
		var node_name_lower = node.name.to_lower()
		for s in range(mesh_inst.get_surface_material_count()):
			var surf_mat = mesh_inst.get_active_material(s)
			var mat_name_lower = surf_mat.resource_name.to_lower() if (surf_mat and surf_mat.resource_name) else ""
			var mesh_surf_name = mesh_inst.mesh.surface_get_name(s).to_lower() if (mesh_inst.mesh and mesh_inst.mesh.has_method("surface_get_name")) else ""
			var key = node_name_lower + " " + mat_name_lower + " " + mesh_surf_name

			# Dejar piel (Bodymat) y cabello (Hairmat) naturales sin teñir
			if "bodymat" in key or "hairmat" in key or "skin" in key or "hair" in key or "head" in key or "face" in key or "hand" in key or "eye" in key:
				continue
			# Teñir únicamente camiseta (Topmat / Tops) y pantalón/medias (Bottommat / Shoes)
			elif "topmat" in key or "tops" in key or "top" in key or "jersey" in key or "shirt" in key:
				mesh_inst.set_surface_material(s, body_mat)
			elif "bottommat" in key or "bottom" in key or "shoes" in key or "pant" in key or "short" in key or "sock" in key:
				mesh_inst.set_surface_material(s, shorts_mat)
	for child in node.get_children():
		_apply_mats_recursive(child, body_mat, shorts_mat, _skin_mat)

func _setup_pitch_brawl_mode() -> void:
	pause_mode = Node.PAUSE_MODE_PROCESS

	# ------------------------------------------------------------------
	# FONDO: Cámara frontal de la cancha congelada renderizada en un
	# Viewport y mostrada como TextureRect detrás de los luchadores.
	# ------------------------------------------------------------------
	_add_pitch_background()

	# En modo duelo de cancha, mantener Arena3DViewportContainer visible con fondo transparente
	# para renderizar los luchadores 3D con cámara 2.5D compartida y sombras sobre el fondo del estadio.
	var arena_3d = get_node_or_null("Arena3DViewportContainer")
	if arena_3d:
		arena_3d.visible = true
		var arena_vp = arena_3d.get_node_or_null("Arena3DViewport")
		if arena_vp and arena_vp is Viewport:
			arena_vp.transparent_bg = true
		var st3d = arena_3d.get_node_or_null("Arena3DViewport/StreetArena3D")
		if st3d:
			var we = st3d.get_node_or_null("WorldEnvironment")
			if we and we is WorldEnvironment and we.environment:
				var p_env: Environment = we.environment.duplicate()
				p_env.background_mode = Environment.BG_CLEAR_COLOR
				p_env.fog_enabled = false
				p_env.ambient_light_color = Color(0.82, 0.88, 1.0)
				p_env.ambient_light_energy = 0.62
				we.environment = p_env
			for child in st3d.get_children():
				if child is MeshInstance or child.name in ["LampLightL", "LampLightR"]:
					child.visible = false
	var alley_bg = get_node_or_null("AlleyBackground")
	if alley_bg:
		alley_bg.visible = false
	var env = get_node_or_null("Environment")
	if env:
		for child in env.get_children():
			if child is ColorRect or child is TextureRect or child is Sprite:
				child.visible = false

	# Ajustar cámara 2D al viewport para que el Arena3DViewportContainer cubra 100% de la pantalla
	if camera and get_viewport():
		var vp_sz: Vector2 = get_viewport().get_visible_rect().size
		if vp_sz.x > 0.0 and vp_sz.y > 0.0:
			var z: float = min(1024.0 / vp_sz.x, 600.0 / vp_sz.y)
			if z > 0.0:
				camera.zoom = Vector2(z, z)
				camera.position = Vector2(512.0, 300.0)

	# Capa 25 para el HUD interno; compactar ControlsHint para que no tape a los luchadores
	var canvas = get_node_or_null("CanvasLayer")
	if canvas:
		canvas.layer = 25
		var controls_hint = canvas.get_node_or_null("ControlsHint")
		if controls_hint:
			controls_hint.margin_top = -24.0
			controls_hint.margin_bottom = -2.0
			controls_hint.modulate = Color(1.0, 1.0, 1.0, 0.85)
		var banner = canvas.get_node_or_null("BrawlBanner")
		if not banner:
			banner = Label.new()
			banner.name = "BrawlBanner"
			banner.anchor_left = 0.5
			banner.anchor_right = 0.5
			banner.margin_left = -220.0
			banner.margin_top = 148.0
			banner.margin_right = 220.0
			banner.margin_bottom = 170.0
			banner.text = "¡DUELO EN LA CANCHA!"
			banner.align = Label.ALIGN_CENTER
			banner.valign = Label.VALIGN_CENTER
			banner.modulate = Color(1.0, 0.85, 0.25, 0.92)
			banner.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
			banner.add_color_override("font_color_shadow", Color(0, 0, 0, 0.85))
			banner.add_constant_override("shadow_offset_x", 1)
			banner.add_constant_override("shadow_offset_y", 2)
			canvas.add_child(banner)
		else:
			banner.text = "¡DUELO EN LA CANCHA!"
			banner.margin_top = 148.0
			banner.margin_bottom = 170.0
			banner.visible = true

	# Asegurar que todos los descendientes procesen con el árbol en pausa
	_ensure_pause_process(self)

func _ensure_pause_process(node: Node) -> void:
	node.pause_mode = Node.PAUSE_MODE_PROCESS
	for child in node.get_children():
		_ensure_pause_process(child)

# ---------------------------------------------------------------------------
# Fondo de cancha congelado para el modo duelo (is_pitch_brawl == true)
# ---------------------------------------------------------------------------
func _add_pitch_background() -> void:
	var pitch_scene = load("res://scenes/FootballPitch.tscn")
	if pitch_scene == null:
		push_warning("[FightArena] FootballPitch.tscn no encontrado; usando fondo de callejón.")
		return

	# Crear Viewport dedicado para renderizar la cancha (con v_flip para que no quede invertido)
	var bg_vp = Viewport.new()
	bg_vp.name = "PitchBgViewport"
	bg_vp.size = Vector2(1024, 600)
	bg_vp.own_world = true
	bg_vp.hdr = false
	bg_vp.usage = Viewport.USAGE_3D
	bg_vp.render_target_v_flip = true
	bg_vp.render_target_update_mode = Viewport.UPDATE_ONCE  # Congelado tras el primer frame
	bg_vp.pause_mode = Node.PAUSE_MODE_PROCESS
	add_child(bg_vp)
	move_child(bg_vp, 0)  # Fondo: colocar antes de los demás nodos

	# Instanciar la cancha dentro del Viewport
	var pitch_inst = pitch_scene.instance()
	bg_vp.add_child(pitch_inst)

	# Desactivar lógica de juego, ocultar HUD y ocultar jugadores placeholder en el fondo
	pitch_inst.set_process(false)
	pitch_inst.set_physics_process(false)
	pitch_inst.set_process_input(false)
	for child in pitch_inst.get_children():
		if child is CanvasLayer:
			for c2 in child.get_children():
				if c2 is CanvasItem:
					c2.visible = false
	for hide_name in ["AIActors", "Player", "Referee", "FootballBall"]:
		var n = pitch_inst.get_node_or_null(hide_name)
		if n:
			n.visible = false

	# Cielo de estadio y luz de relleno para que las gradas se vean claras en el fondo 2D
	var bg_env = Environment.new()
	bg_env.background_mode = Environment.BG_SKY
	var bg_sky = ProceduralSky.new()
	bg_sky.sky_top_color = Color(0.14, 0.34, 0.65)
	bg_sky.sky_horizon_color = Color(0.58, 0.74, 0.90)
	bg_sky.ground_bottom_color = Color(0.12, 0.25, 0.12)
	bg_sky.ground_horizon_color = Color(0.35, 0.50, 0.35)
	bg_env.background_sky = bg_sky
	bg_env.ambient_light_color = Color(0.85, 0.90, 1.0)
	bg_env.ambient_light_energy = 0.55
	var we = WorldEnvironment.new()
	we.environment = bg_env
	pitch_inst.add_child(we)

	# Buscar la cámara de la cancha y ubicarla en vista lateral 2D mirando a la tribuna principal
	var pitch_cam: Camera = null
	for child in pitch_inst.get_children():
		if child is Camera:
			pitch_cam = child
			break
	if pitch_cam == null:
		pitch_cam = pitch_inst.get_node_or_null("OverheadCamera")

	if pitch_cam:
		pitch_cam.set_script(null)  # Desactivar PitchCamera.gd
		pitch_cam.look_at_from_position(Vector3(3.0, 2.0, 0.0), Vector3(28.0, 2.6, 0.0), Vector3.UP)
		pitch_cam.fov = 54.0
		pitch_cam.current = true

	# Mostrar el Viewport como TextureRect cubriendo exactamente el viewport 2D
	var bg_rect = TextureRect.new()
	bg_rect.name = "PitchBackground"
	bg_rect.texture = bg_vp.get_texture()
	bg_rect.anchor_left = 0.0
	bg_rect.anchor_top = 0.0
	bg_rect.anchor_right = 1.0
	bg_rect.anchor_bottom = 1.0
	bg_rect.margin_left = 0.0
	bg_rect.margin_top = 0.0
	bg_rect.margin_right = 0.0
	bg_rect.margin_bottom = 0.0
	bg_rect.expand = true
	bg_rect.stretch_mode = TextureRect.STRETCH_SCALE_ON_EXPAND
	bg_rect.pause_mode = Node.PAUSE_MODE_PROCESS

	# Colocar en un CanvasLayer de fondo (layer -5 para que quede detrás de todo)
	var bg_canvas = CanvasLayer.new()
	bg_canvas.name = "PitchBgCanvas"
	bg_canvas.layer = -5
	bg_canvas.pause_mode = Node.PAUSE_MODE_PROCESS
	add_child(bg_canvas)
	bg_canvas.add_child(bg_rect)

	print("[FightArena] Fondo de cancha congelado cargado (pitch_brawl mode).")

# ---------------------------------------------------------------------------
# Escenarios de Pelea Callejera (alterna callejon.jpg -> rinbox.jpg por carrera)
# ---------------------------------------------------------------------------
func _load_bg_texture(res_path: String) -> Texture:
	if ResourceLoader.exists(res_path):
		var tex = load(res_path)
		if tex is Texture:
			return tex
	var img := Image.new()
	if img.load(res_path) == OK:
		var itex := ImageTexture.new()
		itex.create_from_image(img)
		return itex
	return null

func _setup_street_fight_stage() -> void:
	# 1. Determinar escenario (1.ª pelea: callejon, 2.ª: rinbox, luego alterna)
	var gs = get_node_or_null("/root/GameSettings")
	var tree = get_tree()
	var replay_same: bool = false
	if tree and tree.root and tree.root.has_meta("gtp_replay_same_street_stage"):
		replay_same = bool(tree.root.get_meta("gtp_replay_same_street_stage"))
		tree.root.remove_meta("gtp_replay_same_street_stage")

	var fight_idx: int = 0
	if gs and "street_fight_count" in gs:
		if replay_same and gs.street_fight_count > 0:
			fight_idx = gs.street_fight_count - 1
		else:
			fight_idx = gs.street_fight_count
			gs.street_fight_count = fight_idx + 1
			if gs.has_method("has_save") and gs.has_save() and gs.has_method("save_progress"):
				gs.save_progress({})

	var use_ring: bool = (fight_idx % 2) == 1
	is_ring_fight = use_ring
	# Todas las peleas callejeras son al mejor de 3 rounds (gana el primero en llegar a 2)
	max_rounds = 3
	rounds_to_win = 2
	current_round = 1
	player_round_wins = 0
	rival_round_wins = 0
	_setup_round_hud()
	var use_3d_stage: bool = has_node("Arena3DViewportContainer")
	if use_3d_stage:
		var arena_3d = get_node("Arena3DViewportContainer")
		arena_3d.visible = true
	else:
		var bg_path: String = "res://assets/textures/backgrounds/rinbox.jpg" if use_ring else "res://assets/textures/backgrounds/callejon.jpg"
		var bg_tex: Texture = _load_bg_texture(bg_path)
		if bg_tex:
			var bg_canvas = CanvasLayer.new()
			bg_canvas.name = "StreetBgCanvas"
			bg_canvas.layer = -5
			add_child(bg_canvas)
			var bg_rect = TextureRect.new()
			bg_rect.name = "StreetBackground"
			bg_rect.texture = bg_tex
			bg_rect.anchor_right = 1.0
			bg_rect.anchor_bottom = 1.0
			bg_rect.expand = true
			bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			bg_canvas.add_child(bg_rect)

	# 2. Ocultar los rectángulos placeholder del callejón (manteniendo colisiones)
	var env = get_node_or_null("Environment")
	if env:
		for child in env.get_children():
			if child is ColorRect:
				child.visible = false

	# 5. Ajustar cámara 2D a la ventana y escalar sprites 448x280 manteniendo el tamaño en pantalla
	if camera and get_viewport():
		var vp_sz: Vector2 = get_viewport().get_visible_rect().size
		if vp_sz.x > 0.0 and vp_sz.y > 0.0:
			var z: float = min(1024.0 / vp_sz.x, 600.0 / vp_sz.y)
			if z > 0.0:
				camera.zoom = Vector2(z, z)
				camera.position = Vector2(512.0, 300.0)

	for fighter_node in [player, rival]:
		if fighter_node and is_instance_valid(fighter_node):
			var sp = fighter_node.get_node_or_null("FighterSprite3D")
			if sp:
				sp.scale = Vector2(0.83, 0.83)
				sp.position = Vector2(0.0, -72.0)

	print("[FightArena] Escenario 3D pelea callejera #%d (Rounds: %d)" % [fight_idx + 1, max_rounds])

func _setup_round_hud() -> void:
	var hud_layer = get_node_or_null("CanvasLayer")
	if not hud_layer:
		return
	var lbl = Label.new()
	lbl.name = "RoundLabel"
	lbl.anchor_left = 0.5
	lbl.anchor_top = 0.0
	lbl.anchor_right = 0.5
	lbl.anchor_bottom = 0.0
	lbl.margin_left = -160.0
	lbl.margin_top = 132.0
	lbl.margin_right = 160.0
	lbl.margin_bottom = 156.0
	lbl.align = Label.ALIGN_CENTER
	lbl.valign = Label.VALIGN_CENTER
	lbl.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	lbl.add_color_override("font_color", Color("ffd048"))
	lbl.add_color_override("font_color_shadow", Color(0, 0, 0, 0.95))
	lbl.add_constant_override("shadow_offset_x", 1)
	lbl.add_constant_override("shadow_offset_y", 2)
	hud_layer.add_child(lbl)
	round_label = lbl
	_update_round_label()

func _update_round_label() -> void:
	if round_label and is_instance_valid(round_label):
		var r_txt: String = "FINAL ROUND" if (max_rounds == 3 and current_round == 3) else ("ROUND %d / %d" % [current_round, max_rounds])
		round_label.text = "%s   |   %d - %d" % [r_txt, player_round_wins, rival_round_wins]

# ---------------------------------------------------------------------------
# SISTEMA VISUAL 2.5D COMPARTIDO (Luchadores 3D en escenario, sombras, cámara dinámica, chispas y HUD)
# ---------------------------------------------------------------------------
func _mount_25d_fighters() -> void:
	var arena_container = get_node_or_null("Arena3DViewportContainer")
	if not arena_container:
		return
	var arena_vp = arena_container.get_node_or_null("Arena3DViewport")
	if not arena_vp or not (arena_vp is Viewport):
		return
	var st3d = arena_vp.get_node_or_null("StreetArena3D")
	if not st3d or not (st3d is Spatial):
		return
	var cam3d = st3d.get_node_or_null("ArenaCamera") as Camera
	if not cam3d:
		return

	_arena_3d_root = st3d
	_arena_3d_cam = cam3d
	_fighter_3d_nodes.clear()

	# Luz puntual dinámica para destellos de impacto en 3D
	_impact_flash_light = OmniLight.new()
	_impact_flash_light.name = "ImpactFlashLight"
	_impact_flash_light.light_color = Color(1.0, 0.85, 0.45)
	_impact_flash_light.light_energy = 0.0
	_impact_flash_light.omni_range = 4.2
	_impact_flash_light.omni_attenuation = 1.6
	_impact_flash_light.visible = false
	_arena_3d_root.add_child(_impact_flash_light)

	var mounted_count: int = 0
	for pair in [["player", player], ["rival", rival]]:
		var key: String = pair[0]
		var f = pair[1]
		if not f or not is_instance_valid(f):
			continue
		var model: Spatial = f._model_node_3d if ("_model_node_3d" in f) else null
		if not model or not is_instance_valid(model):
			continue

		var stage_root := Spatial.new()
		stage_root.name = "Fighter3DRoot_" + key.capitalize()
		_arena_3d_root.add_child(stage_root)

		var holder := Spatial.new()
		holder.name = "ModelHolder"
		holder.scale = Vector3(STAGE_25D_FIGHTER_SCALE, STAGE_25D_FIGHTER_SCALE, STAGE_25D_FIGHTER_SCALE)
		stage_root.add_child(holder)

		# Reparentar el modelo 3D real desde el Viewport 2D aislado hacia el mundo 3D compartido
		var old_parent = model.get_parent()
		if old_parent:
			old_parent.remove_child(model)
		model.name = "playerfutblue"
		model.translation = Vector3.ZERO
		model.scale = Vector3.ONE
		var init_dir: int = f.facing_direction if ("facing_direction" in f) else (1 if key == "player" else -1)
		model.rotation_degrees = Vector3(0.0, 76.0 * float(init_dir), 0.0)
		holder.add_child(model)

		# Reparentar ExtAnimPlayer junto al modelo y limpiar caché de pistas
		var ext_ap: AnimationPlayer = f._ext_anim_player if ("_ext_anim_player" in f) else null
		if ext_ap and is_instance_valid(ext_ap):
			var ap_parent = ext_ap.get_parent()
			if ap_parent:
				ap_parent.remove_child(ext_ap)
			ext_ap.root_node = NodePath("../playerfutblue")
			holder.add_child(ext_ap)
			ext_ap.clear_caches()
			var cur_a: String = f._current_anim if ("_current_anim" in f and f._current_anim != "") else f.ANIM_IDLE
			f._play_anim(cur_a, true)

		# Sombra circular de contacto pegada al suelo (se encoge al saltar)
		var shadow := MeshInstance.new()
		shadow.name = "BlobShadow"
		var spm := PlaneMesh.new()
		spm.size = Vector2(1.38, 1.38)
		shadow.mesh = spm
		shadow.translation = Vector3(0.0, 0.02, 0.0)
		shadow.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		var smat := ShaderMaterial.new()
		smat.shader = KitPalette.SHADER_BLOB_SHADOW
		shadow.material_override = smat
		stage_root.add_child(shadow)

		# Aro 3D de aura de Furia 100% en los pies del luchador
		var fury_ring := MeshInstance.new()
		fury_ring.name = "FuryAuraRing"
		var torus := TorusMesh.new()
		torus.inner_radius = 0.56
		torus.outer_radius = 0.70
		torus.rings = 28
		torus.ring_segments = 8
		fury_ring.mesh = torus
		fury_ring.translation = Vector3(0.0, 0.04, 0.0)
		fury_ring.scale = Vector3(1.0, 0.25, 1.0)
		fury_ring.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		var fmat := SpatialMaterial.new()
		fmat.flags_transparent = true
		fmat.flags_unshaded = true
		fmat.albedo_color = Color(1.0, 0.55, 0.12, 0.85)
		fury_ring.material_override = fmat
		fury_ring.visible = false
		stage_root.add_child(fury_ring)

		# Ocultar recorte 2D viejo y apagar ModelViewport redundante (ahorro masivo de GPU)
		var sp2d = f.get_node_or_null("FighterSprite3D")
		if sp2d:
			sp2d.visible = false
		var old_vp = f.get_node_or_null("ModelViewport")
		if old_vp and old_vp is Viewport:
			old_vp.render_target_update_mode = Viewport.UPDATE_DISABLED

		if "_mounted_in_25d" in f:
			f._mounted_in_25d = true

		_fighter_3d_nodes[key] = {
			"fighter": f,
			"root": stage_root,
			"holder": holder,
			"model": model,
			"shadow": shadow,
			"fury_ring": fury_ring,
			"recoil_x": 0.0
		}
		mounted_count += 1

	if mounted_count >= 2:
		_stage_25d_active = true
		_update_25d_stage(0.0, true)
		print("[FightArena] Modo 2.5D compartido activado (%d luchadores montados en StreetArena3D)." % mounted_count)

func _to_stage_3d_pos(pos_2d: Vector2, ground_y_2d: float) -> Vector3:
	var x3: float = (pos_2d.x - 512.0) * STAGE_25D_SCALE_X
	var y3: float = max(0.0, (ground_y_2d - pos_2d.y) * STAGE_25D_SCALE_Y)
	return Vector3(x3, y3, 0.0)

func _update_25d_stage(delta: float, snap: bool = false) -> void:
	if not _stage_25d_active or not _arena_3d_cam or not is_instance_valid(_arena_3d_cam):
		return
	if not _fighter_3d_nodes.has("player") or not _fighter_3d_nodes.has("rival"):
		return

	_fury_pulse_t += delta
	var p_data: Dictionary = _fighter_3d_nodes["player"]
	var r_data: Dictionary = _fighter_3d_nodes["rival"]
	var pf = p_data["fighter"]
	var rf = r_data["fighter"]
	if not is_instance_valid(pf) or not is_instance_valid(rf):
		return

	var p3: Vector3 = _to_stage_3d_pos(pf.global_position, pf.ground_y)
	var r3: Vector3 = _to_stage_3d_pos(rf.global_position, rf.ground_y)

	# Ligera separación visual mínima en suelo para evitar solapamiento de caras al estar pegados
	var dx: float = r3.x - p3.x
	var min_vis_sep: float = 0.62
	if abs(dx) < min_vis_sep and p3.y < 0.25 and r3.y < 0.25:
		var push_half: float = (min_vis_sep - abs(dx)) * 0.5
		var sgn: float = 1.0 if dx >= 0.0 else -1.0
		p3.x -= sgn * push_half
		r3.x += sgn * push_half

	var pairs_3d = [[p_data, p3, 0.03], [r_data, r3, -0.03]]
	for entry in pairs_3d:
		var d: Dictionary = entry[0]
		var pos3: Vector3 = entry[1]
		var z_layer: float = entry[2]
		var f = d["fighter"]
		var root3: Spatial = d["root"]
		var holder3: Spatial = d["holder"]
		var model3: Spatial = d["model"]
		var shad3: MeshInstance = d["shadow"]
		var ring3: MeshInstance = d["fury_ring"]

		# Decaimiento de retroceso visual 3D en impacto
		var rec: float = float(d.get("recoil_x", 0.0))
		if abs(rec) > 0.002 and not snap:
			rec = lerp(rec, 0.0, clamp(16.0 * delta, 0.0, 1.0))
			d["recoil_x"] = rec
		else:
			rec = 0.0
			d["recoil_x"] = 0.0

		root3.translation = Vector3(pos3.x + rec, 0.0, z_layer)
		holder3.translation = Vector3(0.0, pos3.y, 0.0)

		# Giro suave en 3D hacia el rival (ángulo 3/4 de 76° estilo Street Fighter / Tekken)
		var f_dir: int = f.facing_direction if ("facing_direction" in f) else 1
		var target_yaw: float = 76.0 * float(f_dir)
		if snap:
			model3.rotation_degrees.y = target_yaw
		else:
			model3.rotation_degrees.y = lerp(model3.rotation_degrees.y, target_yaw, clamp(16.0 * delta, 0.0, 1.0))

		# Sombra en el suelo: se reduce suavemente con la altura del salto
		var air_factor: float = clamp(pos3.y / 2.1, 0.0, 1.0)
		var s_scale: float = lerp(1.0, 0.46, air_factor)
		shad3.scale = Vector3(s_scale, 1.0, s_scale)

		# Aura de Furia 100% pulsante en el suelo
		var fury_full: bool = ("fury" in f and f.fury >= 100.0 and not f.is_dead)
		ring3.visible = fury_full
		if fury_full:
			var pulse: float = 1.0 + sin(_fury_pulse_t * 9.0) * 0.12
			ring3.scale = Vector3(pulse, 0.25, pulse)
			ring3.rotation_degrees.y += 110.0 * delta

	# Destello puntual de impacto 3D
	if _impact_flash_light and is_instance_valid(_impact_flash_light):
		if _impact_flash_timer > 0.0:
			_impact_flash_timer = max(0.0, _impact_flash_timer - delta)
			_impact_flash_light.light_energy = lerp(0.0, 5.5, _impact_flash_timer / 0.12)
			if _impact_flash_timer <= 0.0:
				_impact_flash_light.visible = false

	# Decaimiento del zoom dramático en golpe especial
	if _cam_zoom_punch > 0.005 and not snap:
		_cam_zoom_punch = lerp(_cam_zoom_punch, 0.0, clamp(4.2 * delta, 0.0, 1.0))
	elif snap:
		_cam_zoom_punch = 0.0

	# Cámara 2.5D dinámica: punto medio, zoom según separación, seguimiento vertical y perspectiva callejera
	var mid_x: float = (p3.x + r3.x) * 0.5
	var sep_x: float = abs(p3.x - r3.x)
	var max_y: float = max(p3.y, r3.y)
	var ko_zoom: float = 0.85 if fight_over else 0.0

	var target_z: float = clamp(4.85 + sep_x * 0.56 + max_y * 0.55 - _cam_zoom_punch - ko_zoom, 4.75, 8.75)
	var target_cam_x: float = clamp(mid_x * 0.86, -3.5, 3.5)
	var target_cam_y: float = clamp(1.88 + max_y * 0.42 - (0.18 if fight_over else 0.0), 1.62, 2.75)

	var target_cam := Vector3(target_cam_x, target_cam_y, target_z)
	var target_look := Vector3(clamp(mid_x, -3.8, 3.8), 1.18 + max_y * 0.36, -0.25)

	if snap:
		_cam_25d_pos = target_cam
		_cam_25d_look = target_look
	else:
		var smooth: float = clamp(6.5 * delta, 0.0, 1.0)
		_cam_25d_pos = _cam_25d_pos.linear_interpolate(target_cam, smooth)
		_cam_25d_look = _cam_25d_look.linear_interpolate(target_look, smooth)

	var shake_3d := Vector3.ZERO
	if shake_intensity > 0.08:
		var amp: float = shake_intensity * 0.015
		shake_3d = Vector3(rand_range(-amp, amp), rand_range(-amp, amp), 0.0)

	_arena_3d_cam.look_at_from_position(_cam_25d_pos + shake_3d, _cam_25d_look + shake_3d * 0.4, Vector3.UP)

func _on_special_attack_executed() -> void:
	_cam_zoom_punch = max(_cam_zoom_punch, 0.95)
	trigger_camera_shake(7.0)

func _on_fighter_impact_effect(victim, is_blocked: bool, is_heavy: bool) -> void:
	if not _stage_25d_active or not _arena_3d_root or not is_instance_valid(victim):
		return
	var v_key: String = "player" if victim == player else "rival"
	var v_pos: Vector3 = _to_stage_3d_pos(victim.global_position, victim.ground_y)
	var hit_dir: float = -float(victim.facing_direction) if ("facing_direction" in victim) else 1.0
	var impact_pos := Vector3(v_pos.x - hit_dir * 0.15, v_pos.y + 1.18, 0.14)

	# Pequeño retroceso 3D instantáneo del golpeado
	if _fighter_3d_nodes.has(v_key):
		_fighter_3d_nodes[v_key]["recoil_x"] = -hit_dir * (0.16 if is_heavy else (0.06 if is_blocked else 0.10))

	if is_heavy and not is_blocked:
		_cam_zoom_punch = max(_cam_zoom_punch, 0.55)

	# Destello de luz 3D en el punto exacto de impacto
	if _impact_flash_light and is_instance_valid(_impact_flash_light):
		_impact_flash_light.translation = impact_pos + Vector3(0.0, 0.0, 0.45)
		_impact_flash_light.light_color = Color(0.2, 0.85, 1.0) if is_blocked else (Color(1.0, 0.45, 0.12) if is_heavy else Color(1.0, 0.86, 0.35))
		_impact_flash_light.light_energy = 5.5 if is_heavy else 3.4
		_impact_flash_light.visible = true
		_impact_flash_timer = 0.12

	# Chispas 3D arcade (azul bloqueo, dorado golpe, naranja fuego en golpe fuerte)
	_spawn_3d_hit_sparks(impact_pos, is_blocked, is_heavy)

func _spawn_3d_hit_sparks(pos: Vector3, is_blocked: bool, is_heavy: bool) -> void:
	if not _arena_3d_root or not is_inside_tree():
		return
	var spark_col: Color = Color(0.25, 0.92, 1.0, 0.96) if is_blocked else (Color(1.0, 0.42, 0.08, 0.98) if is_heavy else Color(1.0, 0.88, 0.28, 0.96))

	# 1. Onda expansiva 3D estilo Tekken / Street Fighter en el punto exacto de impacto
	var ring := MeshInstance.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 6
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	ring.translation = pos
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var rmat := SpatialMaterial.new()
	rmat.flags_unshaded = true
	rmat.flags_transparent = true
	rmat.albedo_color = spark_col
	ring.material_override = rmat
	var start_s: float = 0.14 if is_heavy else 0.10
	var end_s: float = 0.78 if is_heavy else 0.46
	ring.scale = Vector3(start_s, 0.12, start_s)
	if is_pitch_brawl:
		ring.pause_mode = Node.PAUSE_MODE_PROCESS
	_arena_3d_root.add_child(ring)
	var rtw := Tween.new()
	if is_pitch_brawl:
		rtw.pause_mode = Node.PAUSE_MODE_PROCESS
	ring.add_child(rtw)
	var ring_dur: float = 0.18 if is_heavy else 0.13
	rtw.interpolate_property(ring, "scale", Vector3(start_s, 0.12, start_s), Vector3(end_s, 0.04, end_s), ring_dur, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	rtw.interpolate_property(rmat, "albedo_color", spark_col, Color(spark_col.r, spark_col.g, spark_col.b, 0.0), ring_dur, Tween.TRANS_QUAD, Tween.EASE_OUT)
	rtw.connect("tween_all_completed", ring, "queue_free")
	rtw.start()

	# 2. Estelas finas de chispas 3D (afiladas, nunca esferas grandes)
	var p := CPUParticles.new()
	var shard := CubeMesh.new()
	shard.size = Vector3(0.022, 0.15 if is_heavy else 0.10, 0.022)
	var mat := SpatialMaterial.new()
	mat.flags_unshaded = true
	mat.flags_transparent = true
	mat.albedo_color = spark_col
	shard.material = mat
	p.mesh = shard
	p.translation = pos
	p.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	p.flag_align_y = true
	p.amount = 16 if is_heavy else 9
	p.lifetime = 0.22 if is_heavy else 0.15
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3(0.0, 0.3, 0.4)
	p.spread = 170.0
	p.gravity = Vector3(0.0, -5.0, 0.0)
	p.initial_velocity = 6.2 if is_heavy else 4.2
	p.initial_velocity_random = 0.45
	p.scale_amount = 1.0
	p.scale_amount_random = 0.45
	p.color = spark_col
	p.emitting = true
	if is_pitch_brawl:
		p.pause_mode = Node.PAUSE_MODE_PROCESS
	_arena_3d_root.add_child(p)

	var t := Timer.new()
	t.wait_time = p.lifetime + 0.25
	t.one_shot = true
	t.autostart = true
	if is_pitch_brawl:
		t.pause_mode = Node.PAUSE_MODE_PROCESS
	t.connect("timeout", p, "queue_free")
	p.add_child(t)

# ---------------------------------------------------------------------------
# Estilo visual HUD Tekken 8 / FIFA Street (conservando todos los nodos originales)
# ---------------------------------------------------------------------------
func _style_combat_hud() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var top_panel = get_node_or_null("CanvasLayer/TopPanel") as PanelContainer
	if top_panel:
		top_panel.margin_left = -450.0
		top_panel.margin_right = 450.0
		top_panel.margin_top = 42.0
		top_panel.margin_bottom = 136.0
		var empty_sb := StyleBoxEmpty.new()
		top_panel.add_stylebox_override("panel", empty_sb)
		var hbox = top_panel.get_node_or_null("HBox") as HBoxContainer
		if hbox:
			hbox.add_constant_override("separation", 16)
		var p_box = top_panel.get_node_or_null("HBox/PlayerBox") as VBoxContainer
		if p_box:
			p_box.add_constant_override("separation", 3)
		var r_box = top_panel.get_node_or_null("HBox/RivalBox") as VBoxContainer
		if r_box:
			r_box.add_constant_override("separation", 3)

	var p_bar_bg := StyleBoxFlat.new()
	p_bar_bg.bg_color = Color(0.04, 0.07, 0.13, 0.90)
	p_bar_bg.border_color = Color(0.0, 0.83, 1.0, 0.85)
	p_bar_bg.border_width_left = 4
	p_bar_bg.border_width_right = 2
	p_bar_bg.border_width_top = 2
	p_bar_bg.border_width_bottom = 2
	p_bar_bg.corner_radius_top_left = 6
	p_bar_bg.corner_radius_bottom_right = 6
	p_bar_bg.corner_radius_top_right = 2
	p_bar_bg.corner_radius_bottom_left = 2

	var r_bar_bg := p_bar_bg.duplicate()
	r_bar_bg.border_color = Color(1.0, 0.22, 0.32, 0.85)
	r_bar_bg.border_width_left = 2
	r_bar_bg.border_width_right = 4
	r_bar_bg.corner_radius_top_left = 2
	r_bar_bg.corner_radius_bottom_right = 2
	r_bar_bg.corner_radius_top_right = 6
	r_bar_bg.corner_radius_bottom_left = 6

	if player_hp_bar:
		_hp_bar_player_fill = StyleBoxFlat.new()
		_hp_bar_player_fill.bg_color = Color("00d4ff")
		_hp_bar_player_fill.corner_radius_top_left = 3
		_hp_bar_player_fill.corner_radius_bottom_right = 3
		player_hp_bar.add_stylebox_override("bg", p_bar_bg)
		player_hp_bar.add_stylebox_override("fg", _hp_bar_player_fill)
		player_hp_bar.rect_min_size = Vector2(0, 22)
		player_hp_bar.percent_visible = false

	if rival_hp_bar:
		_hp_bar_rival_fill = StyleBoxFlat.new()
		_hp_bar_rival_fill.bg_color = Color("ff2a4b")
		_hp_bar_rival_fill.corner_radius_top_right = 3
		_hp_bar_rival_fill.corner_radius_bottom_left = 3
		rival_hp_bar.add_stylebox_override("bg", r_bar_bg)
		rival_hp_bar.add_stylebox_override("fg", _hp_bar_rival_fill)
		rival_hp_bar.rect_min_size = Vector2(0, 22)
		rival_hp_bar.percent_visible = false

	var f_bar_bg := StyleBoxFlat.new()
	f_bar_bg.bg_color = Color(0.05, 0.08, 0.14, 0.88)
	f_bar_bg.border_color = Color(0.95, 0.72, 0.18, 0.55)
	f_bar_bg.border_width_left = 2
	f_bar_bg.border_width_right = 1
	f_bar_bg.border_width_top = 1
	f_bar_bg.border_width_bottom = 1
	f_bar_bg.corner_radius_top_left = 3
	f_bar_bg.corner_radius_bottom_right = 3

	if player_fury_bar:
		_fury_bar_fill = StyleBoxFlat.new()
		_fury_bar_fill.bg_color = Color("f5b700")
		_fury_bar_fill.corner_radius_top_left = 2
		_fury_bar_fill.corner_radius_bottom_right = 2
		player_fury_bar.add_stylebox_override("bg", f_bar_bg)
		player_fury_bar.add_stylebox_override("fg", _fury_bar_fill)
		player_fury_bar.rect_min_size = Vector2(0, 9)

	var p_name = get_node_or_null("CanvasLayer/TopPanel/HBox/PlayerBox/PlayerName") as Label
	if p_name:
		var raw_p: String = player.fighter_name if (player and "fighter_name" in player) else "RYU HAYAMA"
		if gs and "player_name" in gs and gs.player_name != "" and raw_p == "Ryu Hayama":
			raw_p = gs.player_name if " " in gs.player_name else (gs.player_name + " Hayama" if gs.player_name.to_lower() == "ryu" else gs.player_name)
		var clean_p: String = gs.sanitize_font_text(raw_p).to_upper() if (gs and gs.has_method("sanitize_font_text")) else raw_p.to_upper()
		p_name.text = clean_p
		p_name.add_color_override("font_color", Color("80ecff"))
		p_name.add_color_override("font_color_shadow", Color(0, 0, 0, 0.95))
		p_name.add_constant_override("shadow_offset_x", 2)
		p_name.add_constant_override("shadow_offset_y", 2)

	var r_name = get_node_or_null("CanvasLayer/TopPanel/HBox/RivalBox/RivalName") as Label
	if r_name:
		var raw_r: String = rival.fighter_name if (rival and "fighter_name" in rival) else "RIVAL"
		var clean_r: String = gs.sanitize_font_text(raw_r).to_upper() if (gs and gs.has_method("sanitize_font_text")) else raw_r.to_upper()
		r_name.text = clean_r
		r_name.add_color_override("font_color", Color("ff8090"))
		r_name.add_color_override("font_color_shadow", Color(0, 0, 0, 0.95))
		r_name.add_constant_override("shadow_offset_x", 2)
		r_name.add_constant_override("shadow_offset_y", 2)

	if player_hp_label:
		player_hp_label.add_color_override("font_color", Color(0.86, 0.92, 1.0, 0.92))
		player_hp_label.align = Label.ALIGN_LEFT
	if rival_hp_label:
		rival_hp_label.add_color_override("font_color", Color(0.96, 0.86, 0.88, 0.92))
		rival_hp_label.align = Label.ALIGN_RIGHT

	var vs_lbl = get_node_or_null("CanvasLayer/TopPanel/HBox/VSLabel") as Label
	if vs_lbl:
		vs_lbl.rect_min_size = Vector2(52, 42)
		vs_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var vs_sb := StyleBoxFlat.new()
		vs_sb.bg_color = Color(0.05, 0.08, 0.16, 0.94)
		vs_sb.border_color = Color(1.0, 0.78, 0.24, 0.95)
		vs_sb.border_width_left = 2
		vs_sb.border_width_right = 2
		vs_sb.border_width_top = 2
		vs_sb.border_width_bottom = 2
		vs_sb.corner_radius_top_left = 8
		vs_sb.corner_radius_bottom_right = 8
		vs_sb.corner_radius_top_right = 2
		vs_sb.corner_radius_bottom_left = 2
		vs_lbl.add_stylebox_override("normal", vs_sb)
		vs_lbl.add_color_override("font_color", Color("ffd048"))
		vs_lbl.add_color_override("font_color_shadow", Color(0, 0, 0, 0.95))
		vs_lbl.add_constant_override("shadow_offset_x", 1)
		vs_lbl.add_constant_override("shadow_offset_y", 2)

	var controls_hint = get_node_or_null("CanvasLayer/ControlsHint") as Label
	if controls_hint:
		controls_hint.text = ""
		controls_hint.visible = false

	_update_labels()


