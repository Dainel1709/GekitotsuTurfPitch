extends Node2D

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
var shake_decay: float = 18.0
var _combo_hide_timer: float = 0.0
var _rival_outfit_color: Color = Color(0.72, 0.08, 0.08, 1.0)
var is_ring_fight: bool = false
var current_round: int = 1
var max_rounds: int = 1
var player_round_wins: int = 0
var rival_round_wins: int = 0
var round_label: Label = null
var _player_start_pos: Vector2 = Vector2(260.0, 475.0)
var _rival_start_pos: Vector2 = Vector2(764.0, 475.0)

func _ready() -> void:
	# Paso 1: Asegurar que ambos nodos tienen Fighter.gd antes de acceder a sus propiedades
	_setup_fighters()
	_player_start_pos = player.global_position
	_rival_start_pos = rival.global_position
	_configure_rival_variety()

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

	if rival.has_signal("combo_updated"):
		rival.connect("combo_updated", self, "_on_fighter_combo_updated")
	if rival.has_signal("combo_broken"):
		rival.connect("combo_broken", self, "_on_fighter_combo_broken")
	if rival.has_signal("shake_requested"):
		rival.connect("shake_requested", self, "trigger_camera_shake")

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

	# Aplicar materiales rojos/oscuros al modelo 3D del Rival
	_apply_rival_model_materials()

	# Mensaje inicial de inicio de pelea
	if is_pitch_brawl:
		message_label.text = "¡DUELO EN LA CANCHA!"
	elif is_ring_fight:
		message_label.text = "ROUND 1\n¡PELEA!"
	else:
		message_label.text = "¡PELEA!"
	message_label.modulate = Color(1.0, 0.9, 0.2)
	message_label.visible = true

	yield(get_tree().create_timer(1.2, true), "timeout")
	if not fight_over:
		message_label.visible = false

func _process(delta: float) -> void:
	# Sacudida sutil de cámara en impacto (100% compatible con GLES2)
	if camera:
		if shake_intensity > 0.1:
			camera.offset = Vector2(
				rand_range(-shake_intensity, shake_intensity),
				rand_range(-shake_intensity, shake_intensity)
			)
			shake_intensity = lerp(shake_intensity, 0.0, shake_decay * delta)
		elif camera.offset != Vector2.ZERO:
			camera.offset = Vector2.ZERO
			shake_intensity = 0.0

	# Temporizador para ocultar combo_label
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

func _setup_pause_menu() -> void:
	if pause_panel:
		return
	var ui_layer = get_node_or_null("CanvasLayer")
	if not ui_layer:
		ui_layer = CanvasLayer.new()
		ui_layer.name = "PauseCanvasLayer"
		ui_layer.layer = 30
		add_child(ui_layer)

	pause_panel = PanelContainer.new()
	pause_panel.name = "ArenaPausePanel"
	pause_panel.pause_mode = Node.PAUSE_MODE_PROCESS
	pause_panel.theme = preload("res://scenes/fonts/MenuTheme.tres")
	pause_panel.anchor_left = 0.5
	pause_panel.anchor_top = 0.5
	pause_panel.anchor_right = 0.5
	pause_panel.anchor_bottom = 0.5
	pause_panel.margin_left = -390.0
	pause_panel.margin_top = -250.0
	pause_panel.margin_right = 390.0
	pause_panel.margin_bottom = 250.0
	pause_panel.visible = false
	ui_layer.add_child(pause_panel)

	var vbox = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGN_CENTER
	pause_panel.add_child(vbox)

	var title = Label.new()
	title.text = "PAUSA - OPCIONES"
	title.align = Label.ALIGN_CENTER
	title.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	title.add_color_override("font_color_shadow", Color(0, 0, 0, 0.85))
	title.add_constant_override("shadow_offset_x", 1)
	title.add_constant_override("shadow_offset_y", 2)
	vbox.add_child(title)

	pause_resume_btn = Button.new()
	pause_resume_btn.name = "ArenaResumeButton"
	pause_resume_btn.text = "Reanudar"
	pause_resume_btn.rect_min_size = Vector2(260, 36)
	pause_resume_btn.connect("pressed", self, "toggle_arena_pause")
	vbox.add_child(pause_resume_btn)

	pause_controls_btn = Button.new()
	pause_controls_btn.name = "ArenaControlsButton"
	pause_controls_btn.rect_min_size = Vector2(260, 36)
	pause_controls_btn.connect("pressed", self, "_on_arena_controls_pressed")
	vbox.add_child(pause_controls_btn)

	pause_restart_btn = Button.new()
	pause_restart_btn.name = "ArenaRestartButton"
	pause_restart_btn.text = "Reiniciar Combate"
	pause_restart_btn.rect_min_size = Vector2(260, 36)
	pause_restart_btn.connect("pressed", self, "_on_arena_restart_pressed")
	vbox.add_child(pause_restart_btn)

	pause_exit_btn = Button.new()
	pause_exit_btn.name = "ArenaExitButton"
	pause_exit_btn.text = "Salir al Menu Principal"
	pause_exit_btn.rect_min_size = Vector2(260, 36)
	pause_exit_btn.connect("pressed", self, "_on_arena_exit_pressed")
	vbox.add_child(pause_exit_btn)

	var btns = [pause_resume_btn, pause_controls_btn, pause_restart_btn, pause_exit_btn]
	for i in range(btns.size()):
		btns[i].focus_neighbour_top = btns[(i - 1 + btns.size()) % btns.size()].get_path()
		btns[i].focus_neighbour_bottom = btns[(i + 1) % btns.size()].get_path()

	var diagram_builder = load("res://scripts/ControlsDiagramBuilder.gd")
	if diagram_builder:
		var gs = get_node_or_null("/root/GameSettings")
		var is_pes = (gs and gs.has_method("get_control_scheme") and gs.get_control_scheme() == 1)
		pause_diagram_panel = diagram_builder.build_diagram_panel("FIGHT", is_pes)
		vbox.add_child(pause_diagram_panel)

	_update_arena_controls_label()

func _update_arena_controls_label() -> void:
	if not pause_controls_btn:
		return
	var gs = get_node_or_null("/root/GameSettings")
	var is_pes = (gs and gs.has_method("get_control_scheme") and gs.get_control_scheme() == 1)
	pause_controls_btn.text = "Controles: Alternativo (PES)" if is_pes else "Controles: Clasico (FIFA)"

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
	if rival and is_instance_valid(rival):
		rival.set_physics_process(not is_arena_paused)
		rival.set_process(not is_arena_paused)
	if pause_panel:
		pause_panel.visible = is_arena_paused
		if is_arena_paused:
			_update_arena_controls_label()
			if pause_resume_btn:
				pause_resume_btn.grab_focus()

func _on_arena_controls_pressed() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("toggle_control_scheme"):
		gs.toggle_control_scheme()
	_update_arena_controls_label()
	if pause_diagram_panel:
		var diagram_builder = load("res://scripts/ControlsDiagramBuilder.gd")
		if diagram_builder:
			var is_pes = (gs and gs.has_method("get_control_scheme") and gs.get_control_scheme() == 1)
			diagram_builder.update_diagram_panel(pause_diagram_panel, "FIGHT", is_pes)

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
		get_tree().change_scene("res://scenes/MainGame.tscn")

func _on_fighter_combo_updated(_fighter, step: int, text: String) -> void:
	if combo_label and not fight_over:
		combo_label.text = text
		combo_label.visible = true
		_combo_hide_timer = 1.0

		if step == 6:
			combo_label.modulate = Color(1.0, 0.25, 0.1) # Fuego/Naranja brillante para 6-HIT COMBO!
		elif step >= 4:
			combo_label.modulate = Color(1.0, 0.85, 0.15) # Oro arcade
		elif step >= 2:
			combo_label.modulate = Color(0.2, 0.9, 1.0) # Celeste eléctrico
		else:
			combo_label.modulate = Color(0.3, 1.0, 0.4) # Verde

func _on_fighter_combo_broken() -> void:
	_combo_hide_timer = 0.2

func _on_player_fury_changed(new_fury: float, _max_fury: float) -> void:
	if player_fury_bar:
		player_fury_bar.value = new_fury
	_update_fury_ui(new_fury)

func _update_fury_ui(fury_val: float) -> void:
	if player_fury_label:
		if fury_val >= 100.0:
			player_fury_label.text = "¡FURIA LISTA! (A+X / □+○)"
			player_fury_label.modulate = Color(1.0, 0.35, 0.1)
		else:
			player_fury_label.text = "Furia: %d%%" % int(fury_val)
			player_fury_label.modulate = Color(0.9, 0.8, 0.3)

func _configure_rival_variety() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var phase = gs.story_phase if gs else "LEAGUE"
	var matchday = 1
	if get_tree() and get_tree().root and get_tree().root.has_meta("gtp_stats"):
		matchday = int(get_tree().root.get_meta("gtp_stats").get("matchday", 1))
	elif gs and gs.has_method("load_progress"):
		matchday = int(gs.load_progress().get("matchday", 1))

	if is_pitch_brawl:
		rival.fighter_name = "Rival de Cancha"
		rival.max_health = 160.0
		if "ai_aggression" in rival:
			rival.ai_aggression = 1.20
		_rival_outfit_color = Color(0.75, 0.12, 0.12, 1.0)
	elif phase == "AMBUSH_J6_BRAWL":
		rival.fighter_name = "Líder de Pandilla (J6)"
		rival.max_health = 200.0
		if "ai_aggression" in rival:
			rival.ai_aggression = 1.45
		_rival_outfit_color = Color(0.45, 0.12, 0.65, 1.0)
	elif phase == "FINAL_BRAWL":
		rival.fighter_name = "Campeón Clandestino (J8)"
		rival.max_health = 220.0
		if "ai_aggression" in rival:
			rival.ai_aggression = 1.60
		_rival_outfit_color = Color(0.85, 0.62, 0.10, 1.0)
	else:
		var street_names = [
			"Pandillero Novato", "Matón del Barrio", "Boxeador Callejero",
			"Sombra del Asfalto", "Peleador del Ring", "Guardián Nocturno",
			"As del Callejón", "Retador Élite"
		]
		var street_colors = [
			Color(0.72, 0.08, 0.08, 1.0), Color(0.18, 0.45, 0.18, 1.0),
			Color(0.55, 0.25, 0.10, 1.0), Color(0.32, 0.16, 0.52, 1.0),
			Color(0.75, 0.15, 0.35, 1.0), Color(0.14, 0.35, 0.55, 1.0),
			Color(0.65, 0.45, 0.10, 1.0), Color(0.80, 0.12, 0.12, 1.0)
		]
		var idx = int(clamp(matchday - 1, 0, street_names.size() - 1))
		rival.fighter_name = street_names[idx]
		rival.max_health = clamp(175.0 + float(matchday - 1) * 7.0, 175.0, 220.0)
		if "ai_aggression" in rival:
			rival.ai_aggression = 1.25 + float(matchday - 1) * 0.06
		_rival_outfit_color = street_colors[idx]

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
	_update_labels()

func _on_rival_health_changed(new_hp: float, _max_hp: float) -> void:
	rival_hp_bar.value = new_hp
	_update_labels()

func _update_labels() -> void:
	if player_hp_label:
		player_hp_label.text = "%s: %d / %d HP" % [player.fighter_name, int(player.current_health), int(player.max_health)]
	if rival_hp_label:
		rival_hp_label.text = "%s: %d / %d HP" % [rival.fighter_name, int(rival.current_health), int(rival.max_health)]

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
		winner.set_physics_process(false)
		if winner.has_method("_play_anim"):
			winner._play_anim(winner.ANIM_IDLE, true)

	# Si es pelea en el ring con 2 rounds y apenas terminó el Round 1:
	if is_ring_fight and current_round < max_rounds:
		if player_won:
			player_round_wins += 1
			message_label.text = "¡GANASTE EL ROUND %d!" % current_round
			message_label.modulate = Color(0.2, 1.0, 0.3)
		else:
			rival_round_wins += 1
			message_label.text = "ROUND %d PERDIDO" % current_round
			message_label.modulate = Color(1.0, 0.25, 0.25)
		message_label.visible = true
		_update_round_label()

		# Esperar a que se vea completa la animación caidaatras antes del Round 2
		yield(get_tree().create_timer(2.8, true), "timeout")

		current_round += 1
		_update_round_label()
		if player and is_instance_valid(player) and player.has_method("reset_for_new_round"):
			player.reset_for_new_round(_player_start_pos, 1)
			player.set_physics_process(false)
		if rival and is_instance_valid(rival) and rival.has_method("reset_for_new_round"):
			rival.reset_for_new_round(_rival_start_pos, -1)
			rival.set_physics_process(false)
		_update_labels()

		message_label.text = "ROUND %d" % current_round
		message_label.modulate = Color(1.0, 0.9, 0.2)
		message_label.visible = true
		yield(get_tree().create_timer(1.1, true), "timeout")

		message_label.text = "ROUND %d\n¡PELEA!" % current_round
		yield(get_tree().create_timer(0.7, true), "timeout")

		message_label.visible = false
		if player and is_instance_valid(player):
			player.set_physics_process(true)
		if rival and is_instance_valid(rival):
			rival.set_physics_process(true)
		fight_over = false
		print("[FightArena] ¡Inicia Round %d de %d!" % [current_round, max_rounds])
		return

	if is_ring_fight:
		if player_won:
			player_round_wins += 1
		else:
			rival_round_wins += 1
		_update_round_label()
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
			cur_stats["matchday"] = int(cur_stats.get("matchday", 1)) + 1
			if int(cur_stats["matchday"]) >= 9:
				gs.story_phase = "POST_J8_CHOICE"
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
	get_tree().change_scene("res://scenes/MainGame.tscn")

# ---------------------------------------------------------------------------
# Aplica materiales rojo/oscuro al modelo 3D del Rival para distinguirlo de Ryu
# ---------------------------------------------------------------------------
func _apply_rival_model_materials() -> void:
	var rival_vp = rival.get_node_or_null("ModelViewport")
	if not rival_vp:
		return  # Rival sin modelo 3D (modo test)

	# Material de uniforme del Rival según jornada/contexto
	var body_mat = SpatialMaterial.new()
	body_mat.albedo_color = _rival_outfit_color
	body_mat.roughness    = 0.75

	# Material oscuro para pantalón
	var shorts_mat = SpatialMaterial.new()
	shorts_mat.albedo_color = Color(0.12, 0.10, 0.10, 1.0)  # Casi negro
	shorts_mat.roughness    = 0.80

	# Material de piel ligeramente más oscura
	var skin_mat = SpatialMaterial.new()
	skin_mat.albedo_color = Color(0.68, 0.50, 0.38, 1.0)
	skin_mat.roughness    = 0.60

	# Recorrer todos los MeshInstance del modelo del Rival y aplicar materiales
	var model_root = rival_vp.get_node_or_null("ModelRoot")
	if not model_root:
		return

	_apply_mats_recursive(model_root, body_mat, shorts_mat, skin_mat)
	print("[FightArena] Materiales rojo/oscuro aplicados al modelo 3D del Rival.")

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

	# Ocultar AlleyBackground y elementos visuales opacos de fondo/suelo del callejón (manteniendo colisiones)
	var alley_bg = get_node_or_null("AlleyBackground")
	if alley_bg:
		alley_bg.visible = false
	var env = get_node_or_null("Environment")
	if env:
		for child in env.get_children():
			if child is ColorRect or child is TextureRect or child is Sprite:
				child.visible = false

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
			banner.margin_left = -250.0
			banner.margin_top = 8.0
			banner.margin_right = 250.0
			banner.margin_bottom = 36.0
			banner.text = "¡DUELO EN LA CANCHA!"
			banner.align = Label.ALIGN_CENTER
			banner.valign = Label.VALIGN_CENTER
			banner.modulate = Color(1.0, 0.85, 0.1)
			banner.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
			banner.add_color_override("font_color_shadow", Color(0, 0, 0, 0.85))
			banner.add_constant_override("shadow_offset_x", 1)
			banner.add_constant_override("shadow_offset_y", 2)
			canvas.add_child(banner)
		else:
			banner.text = "¡DUELO EN LA CANCHA!"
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
	max_rounds = 2 if use_ring else 1
	current_round = 1
	player_round_wins = 0
	rival_round_wins = 0
	if use_ring:
		_setup_round_hud()
	var bg_path: String = "res://assets/textures/backgrounds/rinbox.jpg" if use_ring else "res://assets/textures/backgrounds/callejon.jpg"
	var bg_tex: Texture = _load_bg_texture(bg_path)

	# 2. Ocultar los rectángulos placeholder del callejón (manteniendo colisiones)
	var env = get_node_or_null("Environment")
	if env:
		for child in env.get_children():
			if child is ColorRect:
				child.visible = false

	# 3. Mostrar imagen de fondo vista desde un poco más lejos, detrás de los luchadores
	if bg_tex:
		var bg_canvas = CanvasLayer.new()
		bg_canvas.name = "StreetBgCanvas"
		bg_canvas.layer = -5
		add_child(bg_canvas)

		# Extensión ambiental oscura para rellenar bordes sin franjas negras bruscas
		var bg_ambient = TextureRect.new()
		bg_ambient.name = "StreetBackgroundAmbient"
		bg_ambient.texture = bg_tex
		bg_ambient.anchor_left = 0.0
		bg_ambient.anchor_top = 0.0
		bg_ambient.anchor_right = 1.0
		bg_ambient.anchor_bottom = 1.0
		bg_ambient.expand = true
		bg_ambient.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_ambient.modulate = Color(0.22, 0.24, 0.30, 1.0)
		bg_canvas.add_child(bg_ambient)

		# Plano principal alejado: se ajusta sobre el piso (y=-12..478) con difuminado suave en los bordes
		var bg_rect = TextureRect.new()
		bg_rect.name = "StreetBackground"
		bg_rect.texture = bg_tex
		bg_rect.anchor_left = 0.0
		bg_rect.anchor_top = 0.0
		bg_rect.anchor_right = 1.0
		bg_rect.anchor_bottom = 1.0
		bg_rect.margin_left = 0.0
		bg_rect.margin_top = -12.0
		bg_rect.margin_right = 0.0
		bg_rect.margin_bottom = -122.0
		bg_rect.expand = true
		bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var feather_shader := Shader.new()
		feather_shader.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec4 col = texture(TEXTURE, UV);\n\tfloat fx = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);\n\tcol.a *= fx;\n\tCOLOR = col;\n}"
		var feather_mat := ShaderMaterial.new()
		feather_mat.shader = feather_shader
		bg_rect.material = feather_mat
		bg_canvas.add_child(bg_rect)

	# 4. Agregar piso visual acorde al escenario alineado con FloorBody (y = 475..640)
	var floor_root = Node2D.new()
	floor_root.name = "StreetFloor"
	floor_root.z_index = -1
	add_child(floor_root)

	var floor_top = ColorRect.new()
	floor_top.rect_position = Vector2(-240.0, 474.0)
	floor_top.rect_size = Vector2(1504.0, 6.0)
	floor_top.color = Color(0.32, 0.74, 1.0, 0.95) if use_ring else Color(0.34, 0.36, 0.40, 0.95)
	floor_root.add_child(floor_top)

	var floor_body_vis = ColorRect.new()
	floor_body_vis.rect_position = Vector2(-240.0, 480.0)
	floor_body_vis.rect_size = Vector2(1504.0, 180.0)
	floor_body_vis.color = Color(0.08, 0.13, 0.27, 0.88) if use_ring else Color(0.11, 0.12, 0.15, 0.86)
	floor_root.add_child(floor_body_vis)

	var floor_shade = ColorRect.new()
	floor_shade.rect_position = Vector2(-240.0, 520.0)
	floor_shade.rect_size = Vector2(1504.0, 140.0)
	floor_shade.color = Color(0.28, 0.08, 0.22, 0.55) if use_ring else Color(0.05, 0.05, 0.07, 0.45)
	floor_root.add_child(floor_shade)

	# 5. Ajustar cámara 2D a la ventana y agrandar un poco los luchadores (como en duelo en cancha)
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
				sp.scale = Vector2(1.16, 1.16)
				sp.position = Vector2(0.0, -72.0)

	print("[FightArena] Escenario pelea callejera #%d: %s (Rounds: %d)" % [fight_idx + 1, ("Ring (rinbox)" if use_ring else "Callejon (callejon)"), max_rounds])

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
	lbl.margin_left = -120.0
	lbl.margin_top = 116.0
	lbl.margin_right = 120.0
	lbl.margin_bottom = 142.0
	lbl.align = Label.ALIGN_CENTER
	lbl.valign = Label.VALIGN_CENTER
	lbl.modulate = Color(1.0, 0.92, 0.28, 1.0)
	hud_layer.add_child(lbl)
	round_label = lbl
	_update_round_label()

func _update_round_label() -> void:
	if round_label and is_instance_valid(round_label):
		round_label.text = "ROUND %d / %d  (%d - %d)" % [current_round, max_rounds, player_round_wins, rival_round_wins]

