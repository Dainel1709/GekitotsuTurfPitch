extends Node2D

const KitPalette = preload("res://scripts/KitPaletteManager.gd")

signal brawl_finished(player_won)

var is_pitch_brawl: bool = false
var pitch_player_kit: Dictionary = {}
var pitch_rival_kit: Dictionary = {}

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
var current_stage_id: String = "callejon"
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
var _impact_flash_dur: float = 0.12
var _impact_flash_peak: float = 5.5
var _impact_flash_color: Color = Color(1.0, 0.85, 0.45)
var _impact_flash_pos: Vector3 = Vector3.ZERO
var _baked_materials: Array = []
var _stage_model_node: Node = null
var _spark_torus_mesh: TorusMesh = null
var _spark_shard_light: CubeMesh = null
var _spark_shard_heavy: CubeMesh = null
var _fury_pulse_t: float = 0.0
var _hp_bar_player_fill: StyleBoxFlat = null
var _hp_bar_rival_fill: StyleBoxFlat = null
var _fury_bar_fill: StyleBoxFlat = null
var show_hitbox_debug: bool = false
const FURY_CINE_LATCH_DUR: float = 0.36
const FURY_CINE_HITS = [
	{"t": 0.33, "frac": 0.25, "shake": 9.0,  "hx": 0.25, "hy": 1.48}, # f=44 golpe cabeza/nuca
	{"t": 1.53, "frac": 0.25, "shake": 10.5, "hx": 0.35, "hy": 0.95}, # f=80 golpe agachado
	{"t": 2.47, "frac": 0.25, "shake": 12.5, "hx": 0.30, "hy": 1.38}, # f=108 gancho izquierdo al rostro
]
var _fury_cine_active: bool = false
var _fury_cine_t: float = 0.0
var _fury_cine_latch_t: float = 0.0
var _fury_cine_atk = null
var _fury_cine_vic = null
var _fury_cine_dir: int = 1
var _fury_cine_anchor_x3: float = 0.0
var _fury_cine_atk_start_x3: float = 0.0
var _fury_cine_vic_start_x3: float = 0.0
var _fury_cine_atk_hip_start: Vector3 = Vector3.ZERO
var _fury_cine_vic_hip_start: Vector3 = Vector3.ZERO
var _fury_cine_atk_hip_end: Vector3 = Vector3.ZERO
var _fury_cine_vic_hip_end: Vector3 = Vector3.ZERO
var _fury_cine_atk_start_yaw: float = 90.0
var _fury_cine_vic_start_yaw: float = -90.0
var _fury_cine_payload: Dictionary = {}
var _fury_cine_dmg_dealt: float = 0.0
var _fury_cine_slam_applied: bool = false
var _fury_cine_beat_stage: int = 0
var _cine_layer: CanvasLayer = null
var _cine_bar_top: ColorRect = null
var _cine_bar_bot: ColorRect = null
var _cine_flash: ColorRect = null
var _cine_saved_hud: Dictionary = {}
var _hitbox_debug_ctrl: Control = null

func _ready() -> void:
	# Paso 1: Asegurar que ambos nodos tienen Fighter.gd antes de acceder a sus propiedades
	_setup_fighters()
	_player_start_pos = player.global_position
	_rival_start_pos = rival.global_position
	_configure_rival_variety()
	var gs_ar = get_node_or_null("/root/GameSettings")
	if gs_ar and gs_ar.has_signal("input_device_changed") and not gs_ar.is_connected("input_device_changed", self, "_on_input_device_changed"):
		gs_ar.connect("input_device_changed", self, "_on_input_device_changed")
	if gs_ar and gs_ar.has_signal("graphics_quality_changed") and not gs_ar.is_connected("graphics_quality_changed", self, "_on_graphics_quality_changed"):
		gs_ar.connect("graphics_quality_changed", self, "_on_graphics_quality_changed")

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
	_sync_arena_viewport_resolution()
	if get_viewport() and not get_viewport().is_connected("size_changed", self, "_sync_arena_viewport_resolution"):
		get_viewport().connect("size_changed", self, "_sync_arena_viewport_resolution")
	call_deferred("_sync_arena_viewport_resolution")
	if is_pitch_brawl:
		_sync_fighters_pitch_brawl_lighting()
	else:
		_sync_fighters_stage_lighting(current_stage_id)
	_bake_arena_lighting()
	_style_combat_hud()
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_music"):
		am.play_music("fight")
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

	if _fury_cine_active and not is_arena_paused:
		_update_fury_cinematic(delta)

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

	if _hitbox_debug_ctrl and is_instance_valid(_hitbox_debug_ctrl) and _hitbox_debug_ctrl.visible:
		_hitbox_debug_ctrl.update()

func trigger_camera_shake(intensity: float = 5.0) -> void:
	shake_intensity = max(shake_intensity, intensity)

func _input(event) -> void:
	if fight_over:
		return
	var so = get_node_or_null("/root/SettingsOverlay")
	if so and so.has_method("is_open") and so.is_open():
		return

	if event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_F3:
		set_hitbox_debug(not show_hitbox_debug)
		get_tree().set_input_as_handled()
		return

	var is_start = event.is_action_pressed("psp_start") or (event is InputEventKey and event.pressed and not event.echo and (event.scancode == KEY_ENTER or event.scancode == KEY_ESCAPE)) or (event is InputEventJoypadButton and event.pressed and (event.button_index == JOY_BUTTON_11 or event.button_index == JOY_BUTTON_9))
	if is_start:
		get_tree().set_input_as_handled()
		toggle_arena_pause()
	elif is_arena_paused and event.is_action_pressed("ui_cancel"):
		get_tree().set_input_as_handled()
		toggle_arena_pause()

var _unified_pause = null

class HitboxDebugDraw extends Control:
	var arena_ref = null
	func _draw() -> void:
		if not arena_ref or not arena_ref._arena_3d_cam or not is_instance_valid(arena_ref._arena_3d_cam):
			return
		var cam: Camera = arena_ref._arena_3d_cam
		var sx: float = arena_ref.STAGE_25D_SCALE_X
		var sy: float = arena_ref.STAGE_25D_SCALE_Y * 1.18
		for f in [arena_ref.player, arena_ref.rival]:
			if not f or not is_instance_valid(f):
				continue
			if f.has_method("get_hurtbox_rect"):
				var hr: Rect2 = f.get_hurtbox_rect()
				var sr := _proj_rect(cam, hr, f.ground_y, sx, sy)
				var hcol := Color(0.18, 0.92, 0.45, 0.22) if f == arena_ref.player else Color(0.25, 0.80, 1.0, 0.22)
				var bcol := Color(0.18, 0.98, 0.48, 0.95) if f == arena_ref.player else Color(0.30, 0.86, 1.0, 0.95)
				draw_rect(sr, hcol, true)
				draw_rect(sr, bcol, false, 2.0)
			if f.has_method("get_active_hitbox_rect"):
				var ab: Rect2 = f.get_active_hitbox_rect()
				if ab.size.x > 0.0 and ab.size.y > 0.0:
					var srb := _proj_rect(cam, ab, f.ground_y, sx, sy)
					draw_rect(srb, Color(1.0, 0.16, 0.18, 0.40), true)
					draw_rect(srb, Color(1.0, 0.92, 0.24, 1.0), false, 3.0)
	func _proj_rect(cam: Camera, r: Rect2, ground_y: float, sx: float, sy: float) -> Rect2:
		var x0: float = (r.position.x - 512.0) * sx
		var x1: float = (r.end.x - 512.0) * sx
		var y_bot: float = (ground_y - r.end.y) * sy
		var y_top: float = (ground_y - r.position.y) * sy
		var p_tl: Vector2 = cam.unproject_position(Vector3(x0, y_top, 0.0))
		var p_br: Vector2 = cam.unproject_position(Vector3(x1, y_bot, 0.0))
		var mn := Vector2(min(p_tl.x, p_br.x), min(p_tl.y, p_br.y))
		var mx := Vector2(max(p_tl.x, p_br.x), max(p_tl.y, p_br.y))
		return Rect2(mn, mx - mn)

func set_hitbox_debug(enabled: bool) -> void:
	show_hitbox_debug = enabled
	if enabled and (not _hitbox_debug_ctrl or not is_instance_valid(_hitbox_debug_ctrl)):
		var cl := CanvasLayer.new()
		cl.name = "HitboxDebugLayer"
		cl.layer = 35
		cl.pause_mode = Node.PAUSE_MODE_PROCESS
		add_child(cl)
		var dc := HitboxDebugDraw.new()
		dc.arena_ref = self
		dc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dc.anchor_right = 1.0
		dc.anchor_bottom = 1.0
		dc.pause_mode = Node.PAUSE_MODE_PROCESS
		cl.add_child(dc)
		_hitbox_debug_ctrl = dc
	if _hitbox_debug_ctrl and is_instance_valid(_hitbox_debug_ctrl):
		_hitbox_debug_ctrl.visible = enabled
		if enabled:
			_hitbox_debug_ctrl.update()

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
	if _cine_layer and is_instance_valid(_cine_layer):
		_cine_layer.layer = 45 if is_arena_paused else 100

func _on_input_device_changed(_dev: String) -> void:
	_update_arena_controls_label()

func _on_graphics_quality_changed(_mode: String) -> void:
	_sync_arena_viewport_resolution()
	if player and "fury" in player:
		_update_fury_ui(player.fury)

func _on_arena_controls_pressed() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("toggle_control_scheme"):
		gs.toggle_control_scheme()
	_update_arena_controls_label()

func _on_arena_restart_pressed() -> void:
	if _fury_cine_active:
		_finish_fury_cinematic()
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
			var gs = get_node_or_null("/root/GameSettings")
			var key_hint: String = "Q+W"
			if gs and gs.has_method("is_using_gamepad") and gs.is_using_gamepad():
				key_hint = "L1+R1" if (gs.has_method("is_playstation_controller") and gs.is_playstation_controller(0)) else "LB+RB"
			player_fury_label.text = "FURIA MAXIMA  //  " + key_hint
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

	if is_pitch_brawl:
		if pitch_player_kit.empty():
			var academy = gs.academy_name if (gs and "academy_name" in gs) else ""
			pitch_player_kit = KitPalette.get_academy_kit(academy) if academy != "" else KitPalette.get_ryu_default_kit()
		_rival_kit = pitch_rival_kit.duplicate() if not pitch_rival_kit.empty() else KitPalette.get_rival_kit(matchday, pitch_player_kit)
	else:
		_rival_kit = KitPalette.get_random_street_kit(phase, false)
	_rival_outfit_color = _rival_kit.get("primary", Color(0.75, 0.12, 0.12, 1.0))

	var t_day: float = clamp(float(matchday - 1) / 7.0, 0.0, 1.0)

	if is_pitch_brawl:
		# Duelos en cancha: progresión clara desde J1 (accesible y rápido) hasta J8 (exigente)
		player.max_health = 110.0
		rival.fighter_name = "Rival de Cancha"
		rival.max_health = round(lerp(110.0, 175.0, t_day))
		if "combat_damage_scale" in player:
			player.combat_damage_scale = 1.0
		if "combat_damage_scale" in rival:
			rival.combat_damage_scale = lerp(0.70, 1.05, t_day)
		if "ai_aggression" in rival:
			rival.ai_aggression = lerp(0.88, 1.38, t_day)
		if "ai_difficulty" in rival:
			rival.ai_difficulty = lerp(0.25, 0.92, t_day)
	elif phase == "AMBUSH_J6_BRAWL":
		# Emboscada de historia (J6): reto intermedio-alto al mejor de 3 rounds
		player.max_health = 140.0
		rival.fighter_name = "Líder de Pandilla (J6)"
		rival.max_health = 210.0
		if "combat_damage_scale" in player:
			player.combat_damage_scale = 0.70
		if "combat_damage_scale" in rival:
			rival.combat_damage_scale = 0.72
		if "ai_aggression" in rival:
			rival.ai_aggression = 1.32
		if "ai_difficulty" in rival:
			rival.ai_difficulty = 0.78
	elif phase == "FINAL_BRAWL":
		# Jefazo final (J8)
		player.max_health = 140.0
		rival.fighter_name = "Campeón Clandestino (J8)"
		rival.max_health = 220.0
		if "combat_damage_scale" in player:
			player.combat_damage_scale = 0.62
		if "combat_damage_scale" in rival:
			rival.combat_damage_scale = 0.85
		if "ai_aggression" in rival:
			rival.ai_aggression = 1.60
		if "ai_difficulty" in rival:
			rival.ai_difficulty = 1.0
	else:
		var street_names = [
			"Pandillero Novato", "Matón del Barrio", "Boxeador Callejero",
			"Sombra del Asfalto", "Peleador del Ring", "Guardián Nocturno",
			"As del Callejón", "Retador Élite"
		]
		var idx = int(clamp(matchday - 1, 0, street_names.size() - 1))
		player.max_health = 140.0
		rival.fighter_name = street_names[idx]
		rival.max_health = round(lerp(130.0, 225.0, t_day))
		if "combat_damage_scale" in player:
			player.combat_damage_scale = lerp(0.78, 0.65, t_day)
		if "combat_damage_scale" in rival:
			rival.combat_damage_scale = lerp(0.58, 0.85, t_day)
		if "ai_aggression" in rival:
			rival.ai_aggression = lerp(0.85, 1.48, t_day)
		if "ai_difficulty" in rival:
			rival.ai_difficulty = lerp(0.22, 1.0, t_day)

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
		player_hp_label.text = "%d / %d HP" % [int(ceil(max(0.0, player.current_health))), int(round(player.max_health))]
	if rival_hp_label:
		rival_hp_label.text = "%d / %d HP" % [int(ceil(max(0.0, rival.current_health))), int(round(rival.max_health))]

func _on_player_died() -> void:
	_finish_fight(false)

func _on_rival_died() -> void:
	_finish_fight(true)

func _finish_fight(player_won: bool) -> void:
	if fight_over:
		return
	fight_over = true
	var am = get_node_or_null("/root/AudioManager")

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
				if am and am.has_method("play_sfx"):
					am.play_sfx("round_win", false, 1.0, 1.0, -1.5)
			else:
				message_label.text = "ROUND %d PERDIDO" % current_round
				message_label.modulate = Color(1.0, 0.25, 0.25)
				if am and am.has_method("play_sfx"):
					am.play_sfx("round_lose", false, 1.0, 1.0, -1.5)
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
		if am and am.has_method("play_sfx"):
			am.play_sfx("match_win", false, 1.0, 1.0, -1.0)
		print("[FightArena] ¡El jugador ha ganado el duelo!")
	else:
		message_label.text = "PERDISTE"
		message_label.modulate = Color(1.0, 0.25, 0.25)
		if am and am.has_method("play_sfx"):
			am.play_sfx("match_lose", false, 1.0, 1.0, -1.0)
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
	# En duelos de cancha conserva el kit del equipo/academia; en callejera usa el kit base de Ryu
	var kit: Dictionary = pitch_player_kit if (is_pitch_brawl and not pitch_player_kit.empty()) else KitPalette.get_ryu_default_kit()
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
		_rival_kit = KitPalette.get_rival_kit(1, pitch_player_kit) if is_pitch_brawl else KitPalette.get_random_street_kit("LEAGUE", false)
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

	# Montar el estadio 3D real directamente dentro de StreetArena3D (misma cámara 2.5D,
	# misma iluminación Golden Hour y mismo suelo Y=0 que los luchadores — cero efecto de caminar en Z).
	_mount_pitch_brawl_stage_3d()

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
# Estadio 3D real montado dentro de StreetArena3D para duelos en cancha (is_pitch_brawl == true)
# ---------------------------------------------------------------------------
func _sync_arena_viewport_resolution() -> void:
	var vp = get_viewport()
	if not vp:
		return
	var vp_sz: Vector2 = vp.size
	if vp_sz.x < 64.0 or vp_sz.y < 64.0:
		return
	var z: float = min(1024.0 / vp_sz.x, 600.0 / vp_sz.y)
	if z <= 0.0:
		z = 1.0
	if camera:
		camera.zoom = Vector2(z, z)
		camera.position = Vector2(512.0, 300.0)
	var arena_container = get_node_or_null("Arena3DViewportContainer")
	if arena_container and arena_container is ViewportContainer:
		var gs = get_node_or_null("/root/GameSettings")
		var perf_mode: bool = (gs != null and gs.has_method("is_performance_mode") and gs.is_performance_mode())
		var render_scale: float = min(1.0, 540.0 / vp_sz.y) if perf_mode else 1.0
		var render_sz := Vector2(
			max(64.0, round(vp_sz.x * render_scale)),
			max(64.0, round(vp_sz.y * render_scale))
		)
		var vis_w: float = vp_sz.x * z
		var vis_h: float = vp_sz.y * z
		arena_container.stretch = true
		arena_container.rect_position = Vector2(512.0 - vis_w * 0.5, 300.0 - vis_h * 0.5)
		arena_container.rect_size = render_sz
		arena_container.rect_scale = Vector2(vis_w / render_sz.x, vis_h / render_sz.y)
		var arena_vp = arena_container.get_node_or_null("Arena3DViewport")
		if arena_vp and arena_vp is Viewport:
			arena_vp.msaa = Viewport.MSAA_DISABLED if perf_mode else Viewport.MSAA_4X
			arena_vp.hdr = false
			arena_vp.size = render_sz
			var vp_tex = arena_vp.get_texture()
			if vp_tex:
				vp_tex.flags = vp_tex.flags | Texture.FLAG_FILTER

func _mount_pitch_brawl_stage_3d() -> void:
	var arena_3d = get_node_or_null("Arena3DViewportContainer")
	if not arena_3d:
		return
	arena_3d.visible = true
	var arena_vp = arena_3d.get_node_or_null("Arena3DViewport")
	if arena_vp and arena_vp is Viewport:
		arena_vp.transparent_bg = false
	var st3d = arena_3d.get_node_or_null("Arena3DViewport/StreetArena3D")
	if not st3d or not (st3d is Spatial):
		return

	# Ocultar geometría y lámparas callejeras de StreetArena3D
	for child in st3d.get_children():
		if child is MeshInstance or child.name in ["LampLightL", "LampLightR", "SifuAccentLight", "SifuSideGlowLight"]:
			child.visible = false
	var old_stage = st3d.get_node_or_null("StageModel3D")
	if old_stage:
		st3d.remove_child(old_stage)
		old_stage.queue_free()
	_stage_model_node = null

	var pitch_scene = load("res://scenes/FootballPitch.tscn")
	if pitch_scene:
		var pitch_inst = pitch_scene.instance()
		pitch_inst.set_script(null)  # Solo geometría visual estática, sin lógica ni IA
		pitch_inst.name = "StageModel3D"
		# Eliminar cámaras, luces, físicas, jugadores y HUD del prefab del estadio
		for drop_name in ["OverheadCamera", "DirectionalLight", "Boundaries", "RivalGoalArea", "PlayerGoalArea", "FootballBall", "Player", "AIActors", "Referee"]:
			var dn = pitch_inst.get_node_or_null(drop_name)
			if dn:
				pitch_inst.remove_child(dn)
				dn.free()
		for c in pitch_inst.get_children():
			if c is CanvasLayer or c is Camera or c is Light:
				pitch_inst.remove_child(c)
				c.free()

		# Aplicar exactamente los mismos shaders de césped y entorno que en partido 11v11
		var pg = pitch_inst.get_node_or_null("PitchGround")
		if pg and pg is MeshInstance:
			var turf_sh = load("res://shaders/turf_stylized.shader")
			if turf_sh:
				var sm = ShaderMaterial.new()
				sm.shader = turf_sh
				pg.material_override = sm
			var gsb = pg.get_node_or_null("GroundStaticBody")
			if gsb:
				pg.remove_child(gsb)
				gsb.free()
		var sg = pitch_inst.get_node_or_null("StadiumGround")
		if sg and sg is MeshInstance:
			var sur_sh = load("res://shaders/stadium_surround.shader")
			if sur_sh:
				var sm2 = ShaderMaterial.new()
				sm2.shader = sur_sh
				sg.material_override = sm2

		_disable_stage_shadow_casting(pitch_inst)
		# Aplicar shader Toon pictórico a las gradas y porterías del estadio (coherente con jugadores y césped)
		for stad_node_name in ["StadiumModel", "GoalsVisual"]:
			var sn = pitch_inst.get_node_or_null(stad_node_name)
			if sn:
				KitPalette.apply_environment_toon_shader(sn, Color(0.30, 0.40, 0.62), Color(1.0, 0.94, 0.80), 1.0, 0.032, 0.12)
		# Rotar +90° en Y para que la tribuna principal (+X del estadio) quede justo detrás en -Z
		# y la línea central quede vertical entre ambos luchadores sobre Y = 0.0
		pitch_inst.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		pitch_inst.translation = Vector3(0.0, 0.0, 3.0)
		st3d.add_child(pitch_inst)
		_stage_model_node = pitch_inst

	# Cielo Golden Hour, niebla lejana y luces idénticas a FootballPitch.gd compartidas por estadio y luchadores
	var we = st3d.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we:
		var bg_env = Environment.new()
		bg_env.background_mode = Environment.BG_SKY
		var bg_sky = ProceduralSky.new()
		bg_sky.sky_top_color = Color(0.14, 0.34, 0.66)
		bg_sky.sky_horizon_color = Color(0.94, 0.72, 0.46)
		bg_sky.sky_curve = 0.22
		bg_sky.ground_bottom_color = Color(0.12, 0.17, 0.22)
		bg_sky.ground_horizon_color = Color(0.54, 0.48, 0.42)
		bg_sky.sun_color = Color(1.0, 0.88, 0.62)
		bg_sky.sun_energy = 1.35
		bg_env.background_sky = bg_sky
		bg_env.ambient_light_color = Color(0.42, 0.56, 0.78)
		bg_env.ambient_light_energy = 0.40
		bg_env.ambient_light_sky_contribution = 0.32
		bg_env.fog_enabled = true
		bg_env.fog_color = Color(0.74, 0.68, 0.64)
		bg_env.fog_depth_begin = 52.0
		bg_env.fog_depth_end = 165.0
		bg_env.fog_depth_curve = 1.2
		we.environment = bg_env

	var p_key = st3d.get_node_or_null("KeyLight") as DirectionalLight
	if p_key:
		p_key.visible = true
		p_key.rotation_degrees = Vector3(-34.0, -30.0, 0.0)
		p_key.light_color = Color(1.0, 0.90, 0.74)
		p_key.light_energy = 0.92
		p_key.shadow_enabled = false
	var p_rim = st3d.get_node_or_null("RimLight") as DirectionalLight
	if p_rim:
		p_rim.visible = true
		p_rim.rotation_degrees = Vector3(-24.0, 150.0, 0.0)
		p_rim.light_color = Color(0.52, 0.74, 1.0)
		p_rim.light_energy = 0.36
		p_rim.shadow_enabled = false

	var cam = st3d.get_node_or_null("ArenaCamera") as Camera
	if cam:
		cam.far = 260.0

	print("[FightArena] Estadio 3D real montado en StreetArena3D (pitch_brawl mode unificado).")

# ---------------------------------------------------------------------------
# Escenarios 3D de Pelea Callejera (3 callejeros + 2 rings en rotación)
# ---------------------------------------------------------------------------
func _setup_street_fight_stage() -> void:
	# 1. Determinar escenario (alterna callejero / ring por carrera)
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
	var street_pool: Array = ["callejon", "tunel", "azotea"]
	var ring_pool: Array = ["ring_almacen", "ring_jaula"]
	var chosen_stage: String = ring_pool[int(fight_idx / 2) % ring_pool.size()] if use_ring else street_pool[int(fight_idx / 2) % street_pool.size()]
	if gs and "story_phase" in gs:
		if gs.story_phase == "FINAL_BRAWL":
			use_ring = true
			chosen_stage = "ring_jaula"
		elif gs.story_phase == "AMBUSH_J6_BRAWL":
			use_ring = false
			chosen_stage = "callejon"
	is_ring_fight = use_ring
	current_stage_id = chosen_stage
	# Todas las peleas callejeras son al mejor de 3 rounds (gana el primero en llegar a 2)
	max_rounds = 3
	rounds_to_win = 2
	current_round = 1
	player_round_wins = 0
	rival_round_wins = 0
	_setup_round_hud()
	var arena_3d = get_node_or_null("Arena3DViewportContainer")
	if arena_3d:
		arena_3d.visible = true
		_mount_sifu_stage_model(chosen_stage)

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

func _mount_sifu_stage_model(stage_id: String) -> void:
	var st3d = get_node_or_null("Arena3DViewportContainer/Arena3DViewport/StreetArena3D")
	if not st3d or not (st3d is Spatial):
		return
	var stage_paths = {
		"callejon": "res://assets/models/arena_callejon.glb",
		"tunel": "res://assets/models/arena_tunel_estadio.glb",
		"azotea": "res://assets/models/arena_azotea.glb",
		"ring_almacen": "res://assets/models/arena_ring.glb",
		"ring_jaula": "res://assets/models/arena_ring_jaula.glb"
	}
	var stage_path: String = str(stage_paths.get(stage_id, "res://assets/models/arena_callejon.glb"))
	if not ResourceLoader.exists(stage_path):
		return
	var stage_scene = load(stage_path)
	if not stage_scene:
		return

	# Ocultar geometría placeholder antigua de StreetArena3D (manteniendo luces, cámara y entorno)
	for child in st3d.get_children():
		if child is MeshInstance:
			child.visible = false
	var old_stage = st3d.get_node_or_null("StageModel3D")
	if old_stage:
		st3d.remove_child(old_stage)
		old_stage.queue_free()
	_stage_model_node = null

	var inst = stage_scene.instance()
	inst.name = "StageModel3D"
	_disable_stage_shadow_casting(inst)
	var env_sh_tint := Color(0.26, 0.34, 0.52)
	var env_hi_tint := Color(1.0, 0.92, 0.80)
	var env_grain := 0.048
	var env_rim := 0.16
	if stage_id == "ring_almacen":
		env_sh_tint = Color(0.38, 0.24, 0.24)
		env_hi_tint = Color(1.0, 0.90, 0.74)
	elif stage_id == "ring_jaula":
		env_sh_tint = Color(0.42, 0.20, 0.22)
		env_hi_tint = Color(1.0, 0.88, 0.74)
		env_rim = 0.20
	elif stage_id == "tunel":
		env_sh_tint = Color(0.24, 0.36, 0.38)
		env_hi_tint = Color(0.88, 0.98, 0.94)
		env_grain = 0.042
	elif stage_id == "azotea":
		env_sh_tint = Color(0.26, 0.32, 0.54)
		env_hi_tint = Color(1.0, 0.90, 0.74)
	KitPalette.apply_environment_toon_shader(inst, env_sh_tint, env_hi_tint, 1.02, env_grain, env_rim)
	st3d.add_child(inst)
	_stage_model_node = inst

	# Configurar iluminación chiaroscuro estilo Sifu específica para cada uno de los 5 recintos
	var we = st3d.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var key_l = st3d.get_node_or_null("KeyLight") as DirectionalLight
	var rim_l = st3d.get_node_or_null("RimLight") as DirectionalLight
	var lamp_l = st3d.get_node_or_null("LampLightL") as OmniLight
	var lamp_r = st3d.get_node_or_null("LampLightR") as OmniLight
	if key_l:
		key_l.rotation_degrees = Vector3(-32.0, -24.0, 0.0)
	if rim_l:
		rim_l.rotation_degrees = Vector3(-22.0, 156.0, 0.0)

	var extra_l = st3d.get_node_or_null("SifuAccentLight") as OmniLight
	if not extra_l:
		extra_l = OmniLight.new()
		extra_l.name = "SifuAccentLight"
		st3d.add_child(extra_l)
	var extra_l2 = st3d.get_node_or_null("SifuSideGlowLight") as OmniLight
	if not extra_l2:
		extra_l2 = OmniLight.new()
		extra_l2.name = "SifuSideGlowLight"
		st3d.add_child(extra_l2)
	# Reactivar temporalmente las luces por si se remonta otro recinto tras un horneado previo
	for lnode in [key_l, rim_l, lamp_l, lamp_r, extra_l, extra_l2]:
		if lnode:
			lnode.visible = true

	if stage_id == "ring_almacen":
		# Ring #1: Almacén Clandestino (tungsteno cálido sobre lona + faroles rojo ladrillo)
		if we and we.environment:
			var env_r: Environment = we.environment.duplicate()
			env_r.background_mode = Environment.BG_COLOR
			env_r.background_color = Color(0.032, 0.028, 0.036)
			env_r.ambient_light_color = Color(0.28, 0.22, 0.20)
			env_r.ambient_light_energy = 0.24
			env_r.fog_enabled = true
			env_r.fog_color = Color(0.055, 0.042, 0.048)
			env_r.fog_depth_begin = 9.5
			env_r.fog_depth_end = 26.0
			we.environment = env_r
		if key_l:
			key_l.light_color = Color(1.0, 0.84, 0.62)
			key_l.light_energy = 0.56
			key_l.shadow_enabled = false
		if rim_l:
			rim_l.light_color = Color(0.95, 0.36, 0.22)
			rim_l.light_energy = 0.34
		if lamp_l:
			lamp_l.translation = Vector3(-3.4, 3.7, -0.45)
			lamp_l.light_color = Color(1.0, 0.78, 0.48)
			lamp_l.light_energy = 0.72
			lamp_l.omni_range = 8.5
			lamp_l.omni_attenuation = 1.75
		if lamp_r:
			lamp_r.translation = Vector3(3.4, 3.7, -0.45)
			lamp_r.light_color = Color(1.0, 0.78, 0.48)
			lamp_r.light_energy = 0.72
			lamp_r.omni_range = 8.5
			lamp_r.omni_attenuation = 1.75
		extra_l.translation = Vector3(0.0, 3.75, -0.45)
		extra_l.light_color = Color(1.0, 0.82, 0.52)
		extra_l.light_energy = 0.78
		extra_l.omni_range = 8.5
		extra_l.omni_attenuation = 1.7
		extra_l2.translation = Vector3(0.0, 3.3, -8.2)
		extra_l2.light_color = Color(0.92, 0.26, 0.16)
		extra_l2.light_energy = 0.58
		extra_l2.omni_range = 9.5
		extra_l2.omni_attenuation = 1.8
	elif stage_id == "ring_jaula":
		# Ring #2: Ring Jaula Subterráneo / El Foso (reflectores industriales cálidos + túnel rojo sangre al fondo)
		if we and we.environment:
			var env_c: Environment = we.environment.duplicate()
			env_c.background_mode = Environment.BG_COLOR
			env_c.background_color = Color(0.025, 0.024, 0.032)
			env_c.ambient_light_color = Color(0.24, 0.20, 0.24)
			env_c.ambient_light_energy = 0.22
			env_c.fog_enabled = true
			env_c.fog_color = Color(0.048, 0.036, 0.042)
			env_c.fog_depth_begin = 9.0
			env_c.fog_depth_end = 25.0
			we.environment = env_c
		if key_l:
			key_l.light_color = Color(1.0, 0.86, 0.66)
			key_l.light_energy = 0.52
			key_l.shadow_enabled = false
		if rim_l:
			rim_l.light_color = Color(0.98, 0.22, 0.18)
			rim_l.light_energy = 0.42
		if lamp_l:
			lamp_l.translation = Vector3(-4.2, 4.3, -1.2)
			lamp_l.light_color = Color(1.0, 0.82, 0.52)
			lamp_l.light_energy = 0.78
			lamp_l.omni_range = 9.0
			lamp_l.omni_attenuation = 1.7
		if lamp_r:
			lamp_r.translation = Vector3(4.2, 4.3, -1.2)
			lamp_r.light_color = Color(1.0, 0.82, 0.52)
			lamp_r.light_energy = 0.78
			lamp_r.omni_range = 9.0
			lamp_r.omni_attenuation = 1.7
		extra_l.translation = Vector3(0.0, 1.8, -8.5)
		extra_l.light_color = Color(1.0, 0.18, 0.14)
		extra_l.light_energy = 1.15
		extra_l.omni_range = 10.5
		extra_l.omni_attenuation = 1.6
		extra_l2.translation = Vector3(0.0, 4.5, -1.0)
		extra_l2.light_color = Color(1.0, 0.88, 0.68)
		extra_l2.light_energy = 0.60
		extra_l2.omni_range = 8.0
		extra_l2.omni_attenuation = 1.8
	elif stage_id == "tunel":
		# Callejero #2: Estacionamiento / Túnel bajo el Estadio (fluorescente frío de garaje Sifu + señal roja EXIT)
		if we and we.environment:
			var env_t: Environment = we.environment.duplicate()
			env_t.background_mode = Environment.BG_COLOR
			env_t.background_color = Color(0.032, 0.042, 0.052)
			env_t.ambient_light_color = Color(0.24, 0.34, 0.36)
			env_t.ambient_light_energy = 0.24
			env_t.fog_enabled = true
			env_t.fog_color = Color(0.048, 0.064, 0.074)
			env_t.fog_depth_begin = 8.5
			env_t.fog_depth_end = 24.0
			we.environment = env_t
		if key_l:
			key_l.light_color = Color(0.84, 0.96, 0.90)
			key_l.light_energy = 0.48
			key_l.shadow_enabled = false
		if rim_l:
			rim_l.light_color = Color(0.95, 0.74, 0.30)
			rim_l.light_energy = 0.30
		if lamp_l:
			lamp_l.translation = Vector3(-4.2, 3.8, -0.6)
			lamp_l.light_color = Color(0.82, 0.96, 0.90)
			lamp_l.light_energy = 0.78
			lamp_l.omni_range = 8.5
			lamp_l.omni_attenuation = 1.75
		if lamp_r:
			lamp_r.translation = Vector3(4.2, 3.8, -0.6)
			lamp_r.light_color = Color(0.82, 0.96, 0.90)
			lamp_r.light_energy = 0.78
			lamp_r.omni_range = 8.5
			lamp_r.omni_attenuation = 1.75
		extra_l.translation = Vector3(0.0, 3.2, -8.8)
		extra_l.light_color = Color(1.0, 0.20, 0.16)
		extra_l.light_energy = 0.95
		extra_l.omni_range = 8.0
		extra_l.omni_attenuation = 1.6
		extra_l2.translation = Vector3(0.0, 3.8, -4.5)
		extra_l2.light_color = Color(0.80, 0.94, 0.88)
		extra_l2.light_energy = 0.65
		extra_l2.omni_range = 8.5
		extra_l2.omni_attenuation = 1.8
	elif stage_id == "azotea":
		# Callejero #3: Azotea Urbana al Anochecer (cielo crepuscular azul-naranja + focos de obra ámbar)
		if we and we.environment:
			var env_z: Environment = we.environment.duplicate()
			env_z.background_mode = Environment.BG_SKY
			var sky_z := ProceduralSky.new()
			sky_z.sky_top_color = Color(0.035, 0.062, 0.135)
			sky_z.sky_horizon_color = Color(0.28, 0.22, 0.32)
			sky_z.sky_curve = 0.24
			sky_z.ground_bottom_color = Color(0.03, 0.04, 0.07)
			sky_z.ground_horizon_color = Color(0.10, 0.12, 0.18)
			sky_z.sun_color = Color(1.0, 0.56, 0.28)
			sky_z.sun_latitude = 8.0
			sky_z.sun_energy = 0.9
			env_z.background_sky = sky_z
			env_z.ambient_light_color = Color(0.22, 0.30, 0.48)
			env_z.ambient_light_energy = 0.26
			env_z.fog_enabled = true
			env_z.fog_color = Color(0.07, 0.085, 0.145)
			env_z.fog_depth_begin = 11.0
			env_z.fog_depth_end = 30.0
			we.environment = env_z
		if key_l:
			key_l.light_color = Color(1.0, 0.82, 0.56)
			key_l.light_energy = 0.46
			key_l.shadow_enabled = false
		if rim_l:
			rim_l.light_color = Color(0.36, 0.66, 1.0)
			rim_l.light_energy = 0.42
		if lamp_l:
			lamp_l.translation = Vector3(-4.5, 2.3, -2.1)
			lamp_l.light_color = Color(1.0, 0.78, 0.40)
			lamp_l.light_energy = 0.85
			lamp_l.omni_range = 8.5
			lamp_l.omni_attenuation = 1.7
		if lamp_r:
			lamp_r.translation = Vector3(4.5, 2.3, -2.1)
			lamp_r.light_color = Color(1.0, 0.78, 0.40)
			lamp_r.light_energy = 0.85
			lamp_r.omni_range = 8.5
			lamp_r.omni_attenuation = 1.7
		extra_l.translation = Vector3(0.0, 3.6, -6.5)
		extra_l.light_color = Color(0.32, 0.56, 0.95)
		extra_l.light_energy = 0.55
		extra_l.omni_range = 10.0
		extra_l.omni_attenuation = 1.7
		extra_l2.translation = Vector3(-8.0, 5.5, -3.2)
		extra_l2.light_color = Color(1.0, 0.20, 0.18)
		extra_l2.light_energy = 0.40
		extra_l2.omni_range = 6.0
		extra_l2.omni_attenuation = 1.8
	else:
		# Callejero #1: Callejón Nocturno (farolas ámbar + neón rojo + pasillo cian)
		if we and we.environment:
			var env_a: Environment = we.environment.duplicate()
			env_a.background_mode = Environment.BG_SKY
			env_a.ambient_light_color = Color(0.20, 0.30, 0.48)
			env_a.ambient_light_energy = 0.22
			env_a.fog_enabled = true
			env_a.fog_color = Color(0.04, 0.065, 0.12)
			env_a.fog_depth_begin = 9.0
			env_a.fog_depth_end = 26.0
			we.environment = env_a
		if key_l:
			key_l.light_color = Color(1.0, 0.86, 0.68)
			key_l.light_energy = 0.56
			key_l.shadow_enabled = false
		if rim_l:
			rim_l.light_color = Color(0.24, 0.78, 1.0)
			rim_l.light_energy = 0.34
		if lamp_l:
			lamp_l.translation = Vector3(-3.6, 3.4, -2.6)
			lamp_l.light_color = Color(1.0, 0.70, 0.28)
			lamp_l.light_energy = 0.75
			lamp_l.omni_range = 8.0
			lamp_l.omni_attenuation = 1.8
		if lamp_r:
			lamp_r.translation = Vector3(3.6, 3.4, -2.6)
			lamp_r.light_color = Color(1.0, 0.70, 0.28)
			lamp_r.light_energy = 0.75
			lamp_r.omni_range = 8.0
			lamp_r.omni_attenuation = 1.8
		extra_l.translation = Vector3(0.0, 2.8, -7.2)
		extra_l.light_color = Color(0.10, 0.78, 1.0)
		extra_l.light_energy = 0.82
		extra_l.omni_range = 8.5
		extra_l.omni_attenuation = 1.65
		extra_l2.translation = Vector3(-3.1, 3.0, -2.5)
		extra_l2.light_color = Color(1.0, 0.16, 0.26)
		extra_l2.light_energy = 0.55
		extra_l2.omni_range = 5.5
		extra_l2.omni_attenuation = 1.8

	if _stage_25d_active:
		_bake_arena_lighting()
	print("[FightArena] Recinto 3D estilo Sifu montado: %s" % stage_id)

func _sync_fighters_pitch_brawl_lighting() -> void:
	# Toon estilizado armonizado con la luz Golden Hour del estadio (rostro y kit luminosos, sombra celeste suave)
	for key in _fighter_3d_nodes.keys():
		var m_root = _fighter_3d_nodes[key].get("model", null)
		if m_root and is_instance_valid(m_root):
			_apply_stage_toon_params(m_root, Color(1.0, 0.96, 0.89), Color(0.56, 0.64, 0.80), Color(1.0, 0.90, 0.62), 0.22, 0.94, 0.24)

func _sync_fighters_stage_lighting(stage_id: String) -> void:
	# Toon estilizado con outline + sombra luminosa teñida con la temperatura de luz de cada recinto Sifu
	var s_tint := Color(0.98, 0.94, 0.90)
	var sh_tint := Color(0.44, 0.56, 0.76)
	var r_col := Color(0.45, 0.84, 1.0)
	var r_str := 0.28
	var exp_val := 0.94
	var sh_floor := 0.30

	if stage_id == "ring_almacen":
		s_tint = Color(1.0, 0.94, 0.85)
		sh_tint = Color(0.58, 0.46, 0.44)
		r_col = Color(1.0, 0.78, 0.46)
		r_str = 0.26
		exp_val = 0.94
		sh_floor = 0.30
	elif stage_id == "ring_jaula":
		s_tint = Color(1.0, 0.93, 0.86)
		sh_tint = Color(0.58, 0.40, 0.42)
		r_col = Color(1.0, 0.48, 0.36)
		r_str = 0.28
		exp_val = 0.95
		sh_floor = 0.32
	elif stage_id == "tunel":
		s_tint = Color(0.93, 1.0, 0.96)
		sh_tint = Color(0.46, 0.60, 0.62)
		r_col = Color(0.78, 0.98, 0.90)
		r_str = 0.24
		exp_val = 0.94
		sh_floor = 0.30
	elif stage_id == "azotea":
		s_tint = Color(1.0, 0.94, 0.86)
		sh_tint = Color(0.46, 0.54, 0.78)
		r_col = Color(1.0, 0.78, 0.46)
		r_str = 0.26
		exp_val = 0.94
		sh_floor = 0.30

	for key in _fighter_3d_nodes.keys():
		var m_root = _fighter_3d_nodes[key].get("model", null)
		if m_root and is_instance_valid(m_root):
			_apply_stage_toon_params(m_root, s_tint, sh_tint, r_col, r_str, exp_val, sh_floor)

func _apply_stage_toon_params(node: Node, s_tint: Color, sh_tint: Color, r_col: Color, r_str: float, exp_val: float, sh_floor: float = 0.40) -> void:
	if node is MeshInstance:
		for s in range(node.get_surface_material_count()):
			var sm = node.get_active_material(s)
			if sm is ShaderMaterial:
				sm.set_shader_param("stage_tint", s_tint)
				sm.set_shader_param("shadow_tint", sh_tint)
				sm.set_shader_param("shadow_floor", sh_floor)
				sm.set_shader_param("rim_color", r_col)
				sm.set_shader_param("rim_strength", r_str)
				sm.set_shader_param("stage_exposure", exp_val)
	for c in node.get_children():
		_apply_stage_toon_params(c, s_tint, sh_tint, r_col, r_str, exp_val, sh_floor)

func _disable_stage_shadow_casting(node: Node) -> void:
	if node is MeshInstance:
		node.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		for s in range(node.get_surface_material_count()):
			var sm = node.get_active_material(s)
			if sm is SpatialMaterial and not ("Puddle" in node.name or "Manhole" in node.name):
				sm.metallic_specular = min(sm.metallic_specular, 0.24)
	for c in node.get_children():
		_disable_stage_shadow_casting(c)

# ---------------------------------------------------------------------------
# RENDIMIENTO GLES2: iluminación estática horneada en 1 solo pase (escenario + luchadores)
# En Godot 3 GLES2, cada luz en tiempo real duplica el elemento en la lista de render (1 draw call
# y 1 pase completo de vertex/skinning/fragment por cada luz; light_cull_mask NO evita esos pases).
# Con 2 direccionales + 4 omni, cada pared y luchador se dibujaba 6-7 veces por frame.
# Al cambiar sus shaders a variantes `unshaded` equivalentes (toon_environment_baked /
# toon_street_baked), GLES2 dibuja cada malla UNA sola vez con la misma fórmula Toon, niebla y
# destello de impacto dinámico, reduciendo ~5x los draw calls, ~4x los vértices y ~6x el fillrate.
# ---------------------------------------------------------------------------
func _bake_arena_lighting() -> void:
	var st3d: Node = _arena_3d_root if (_arena_3d_root and is_instance_valid(_arena_3d_root)) else get_node_or_null("Arena3DViewportContainer/Arena3DViewport/StreetArena3D")
	if not st3d or not KitPalette.SHADER_ENV_TOON_BAKED or not KitPalette.SHADER_TOON_BAKED:
		return

	var dirs: Array = []
	var omnis: Array = []
	for c in st3d.get_children():
		if not (c is Light) or not c.visible or c == _impact_flash_light or c.name == "ImpactFlashLight":
			continue
		if c.shadow_enabled or c.light_negative:
			continue
		if c is DirectionalLight and dirs.size() < 2:
			dirs.append(c)
		elif c is OmniLight and omnis.size() < 4:
			omnis.append(c)

	var we = st3d.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var env: Environment = we.environment if we else null
	var amb_col := Color(0.24, 0.30, 0.42, 0.25)
	var sky_col := Color(0.0, 0.0, 0.0, 0.0)
	var gnd_col := Color(0.0, 0.0, 0.0, 1.0)
	var fog_col := Color(0.05, 0.07, 0.12, 1.0)
	var fog_par := Color(9.0, 26.0, 1.25, 0.0)

	if env:
		amb_col = Color(env.ambient_light_color.r, env.ambient_light_color.g, env.ambient_light_color.b, env.ambient_light_energy)
		if env.background_mode == Environment.BG_SKY and env.background_sky is ProceduralSky:
			var sky: ProceduralSky = env.background_sky
			var sky_rgb: Color = sky.sky_horizon_color.linear_interpolate(sky.sky_top_color, 0.42)
			var gnd_rgb: Color = sky.ground_horizon_color.linear_interpolate(sky.ground_bottom_color, 0.45)
			var be: float = env.background_energy * 0.95
			sky_col = Color(sky_rgb.r * be, sky_rgb.g * be, sky_rgb.b * be, env.ambient_light_sky_contribution)
			gnd_col = Color(gnd_rgb.r * be, gnd_rgb.g * be, gnd_rgb.b * be, 1.0)
		fog_col = env.fog_color
		var f_end: float = env.fog_depth_end if env.fog_depth_end > 0.0 else 65.0
		fog_par = Color(env.fog_depth_begin, f_end, env.fog_depth_curve, 1.0 if env.fog_enabled else 0.0)

	var params: Dictionary = {
		"bk_ambient_col": amb_col,
		"bk_sky_col": sky_col,
		"bk_ground_col": gnd_col,
		"bk_fog_color": fog_col,
		"bk_fog_params": fog_par,
		"bk_dyn_pos": Vector3.ZERO,
		"bk_dyn_col": Color(0.0, 0.0, 0.0, 0.0),
		"bk_dyn_par": Vector2(4.2, 1.6)
	}
	for i in range(2):
		var l_vec := Vector3.UP
		var l_col := Color(0.0, 0.0, 0.0, 0.0)
		if i < dirs.size():
			var dl: DirectionalLight = dirs[i]
			var xf: Transform = dl.global_transform if dl.is_inside_tree() else dl.transform
			l_vec = xf.basis.z.normalized()  # GLES2: L = -(dirección -Z de la luz)
			l_col = _baked_light_color(dl)
		params["bk_dir%d_l" % i] = l_vec
		params["bk_dir%d_col" % i] = l_col
	for i in range(4):
		var o_pos := Vector3.ZERO
		var o_col := Color(0.0, 0.0, 0.0, 0.0)
		var o_par := Vector2(1.0, 1.0)
		if i < omnis.size():
			var ol: OmniLight = omnis[i]
			o_pos = ol.global_transform.origin if ol.is_inside_tree() else ol.transform.origin
			o_col = _baked_light_color(ol)
			o_par = Vector2(max(ol.omni_range, 0.001), ol.omni_attenuation)
		params["bk_omni%d_pos" % i] = o_pos
		params["bk_omni%d_col" % i] = o_col
		params["bk_omni%d_par" % i] = o_par

	var baked_set: Dictionary = {}
	var stage_inst: Node = _stage_model_node if (_stage_model_node and is_instance_valid(_stage_model_node)) else st3d.get_node_or_null("StageModel3D")
	if stage_inst and not stage_inst.is_queued_for_deletion():
		_convert_to_baked_shaders(stage_inst, baked_set, false)
	for key in _fighter_3d_nodes.keys():
		var m_root = _fighter_3d_nodes[key].get("model", null)
		if m_root and is_instance_valid(m_root):
			_convert_to_baked_shaders(m_root, baked_set, not is_pitch_brawl)

	_baked_materials = baked_set.values()
	for m in _baked_materials:
		for k in params.keys():
			m.set_shader_param(k, params[k])

	# En peleas callejeras (not is_pitch_brawl) el 100% de las mallas visibles ya es unshaded:
	# apagamos las 6 luces en tiempo real para que GLES2 haga exactamente 0 pases de luz extra.
	# En pitch_brawl dejamos KeyLight + RimLight solo para PitchGround/StadiumGround/PitchLines;
	# estadio y luchadores son unshaded así que GLES2 igualmente los dibuja en 1 solo pase.
	if not is_pitch_brawl:
		for dl in dirs:
			dl.visible = false
		for ol in omnis:
			ol.visible = false
	if _impact_flash_light and is_instance_valid(_impact_flash_light):
		_impact_flash_light.visible = false

	print("[FightArena] Iluminación horneada 1-pase: %d dir + %d omni en %d materiales (luces RT activas: %s)." % [
		dirs.size(), omnis.size(), _baked_materials.size(), "2 (césped)" if is_pitch_brawl else "0"
	])

func _baked_light_color(l: Light) -> Color:
	# Igual que LIGHT_COLOR en GLES2: color * energía * PI (a = 1 indica luz activa)
	var k: float = l.light_energy * PI
	return Color(l.light_color.r * k, l.light_color.g * k, l.light_color.b * k, 1.0)

func _convert_to_baked_shaders(node: Node, baked_set: Dictionary, unshade_eyes: bool) -> void:
	if node is MeshInstance and node.mesh:
		var n_surf: int = node.get_surface_material_count()
		if n_surf == 0:
			n_surf = node.mesh.get_surface_count()
		for s in range(n_surf):
			var m = node.get_active_material(s)
			if m is ShaderMaterial:
				if m.shader == KitPalette.SHADER_ENV_TOON:
					m.shader = KitPalette.SHADER_ENV_TOON_BAKED
					baked_set[m.get_instance_id()] = m
				elif m.shader == KitPalette.SHADER_ENV_TOON_BAKED:
					baked_set[m.get_instance_id()] = m
				elif m.shader == KitPalette.SHADER_TOON:
					m.shader = KitPalette.SHADER_TOON_BAKED
					baked_set[m.get_instance_id()] = m
				elif m.shader == KitPalette.SHADER_TOON_BAKED:
					baked_set[m.get_instance_id()] = m
			elif unshade_eyes and m is SpatialMaterial and not m.flags_unshaded and ("eye" in node.name.to_lower()):
				m.flags_unshaded = true
				m.albedo_color = Color(
					min(1.0, m.albedo_color.r * 0.78),
					min(1.0, m.albedo_color.g * 0.78),
					min(1.0, m.albedo_color.b * 0.78),
					m.albedo_color.a
				)
	for c in node.get_children():
		_convert_to_baked_shaders(c, baked_set, unshade_eyes)

func _trigger_impact_flash(pos: Vector3, col: Color, energy: float, duration: float) -> void:
	_impact_flash_pos = pos
	_impact_flash_color = col
	_impact_flash_peak = energy
	_impact_flash_dur = max(duration, 0.01)
	_impact_flash_timer = _impact_flash_dur
	_apply_impact_flash_uniforms(energy)

func _update_impact_flash(delta: float) -> void:
	if _impact_flash_timer <= 0.0:
		return
	_impact_flash_timer = max(0.0, _impact_flash_timer - delta)
	var cur_e: float = lerp(0.0, _impact_flash_peak, _impact_flash_timer / _impact_flash_dur)
	_apply_impact_flash_uniforms(cur_e)

func _apply_impact_flash_uniforms(energy: float) -> void:
	var dyn_col := Color(0.0, 0.0, 0.0, 0.0)
	if energy > 0.02:
		var k: float = energy * PI
		dyn_col = Color(_impact_flash_color.r * k, _impact_flash_color.g * k, _impact_flash_color.b * k, 1.0)
	for m in _baked_materials:
		if is_instance_valid(m):
			m.set_shader_param("bk_dyn_pos", _impact_flash_pos)
			m.set_shader_param("bk_dyn_col", dyn_col)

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
		shadow.translation = Vector3(0.0, 0.026, 0.0)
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

		# Ocultar recorte 2D viejo y liberar ModelViewport redundante (ahorro de GPU y VRAM)
		var sp2d = f.get_node_or_null("FighterSprite3D")
		if sp2d:
			sp2d.visible = false
		var old_vp = f.get_node_or_null("ModelViewport")
		if old_vp and old_vp is Viewport:
			old_vp.render_target_update_mode = Viewport.UPDATE_DISABLED
			old_vp.disable_3d = true
			old_vp.size = Vector2(2, 2)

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

	if _fury_cine_active:
		var yaw_c: float = 90.0 * float(_fury_cine_dir)
		var lp: float = clamp(_fury_cine_latch_t / FURY_CINE_LATCH_DUR, 0.0, 1.0)
		var ls: float = lp * lp * (3.0 - 2.0 * lp)
		var atk_d: Dictionary = p_data if _fury_cine_atk == player else r_data
		var vic_d: Dictionary = r_data if _fury_cine_vic == rival else p_data
		var cur_atk_yaw: float = lerp(_fury_cine_atk_start_yaw, yaw_c, ls)
		var cur_vic_yaw: float = lerp(_fury_cine_vic_start_yaw, yaw_c, ls)
		atk_d["model"].rotation_degrees.y = cur_atk_yaw
		vic_d["model"].rotation_degrees.y = cur_vic_yaw
		if ls < 1.0:
			# Compensar el offset de cadera del clip t=0 para que ambos giren sobre su propio eje (sin orbitar en círculo)
			var hip_off_atk := Vector3(0.26, 0.0, -0.31) * STAGE_25D_FIGHTER_SCALE
			var hip_off_vic := Vector3(-0.26, 0.0, 0.31) * STAGE_25D_FIGHTER_SCALE
			var des_atk: Vector3 = _fury_cine_atk_hip_start.linear_interpolate(_fury_cine_atk_hip_end, ls)
			var des_vic: Vector3 = _fury_cine_vic_hip_start.linear_interpolate(_fury_cine_vic_hip_end, ls)
			atk_d["root"].translation = des_atk - hip_off_atk.rotated(Vector3.UP, deg2rad(cur_atk_yaw))
			vic_d["root"].translation = des_vic - hip_off_vic.rotated(Vector3.UP, deg2rad(cur_vic_yaw))
		else:
			atk_d["root"].translation = Vector3(_fury_cine_anchor_x3, 0.0, 0.0)
			vic_d["root"].translation = Vector3(_fury_cine_anchor_x3, 0.0, 0.0)
		for entry_c in [p_data, r_data]:
			entry_c["holder"].translation = Vector3.ZERO
			entry_c["shadow"].visible = false
			entry_c["fury_ring"].visible = false
		_update_impact_flash(delta)
		# Cámara estrictamente 2.5D frontal: solo zoom in/out y shake (sin revelar lados/trasera del escenario)
		var prog: float = clamp(_fury_cine_t / 4.85, 0.0, 1.0)
		var focus_x: float = _fury_cine_anchor_x3 + float(_fury_cine_dir) * lerp(0.0, 0.78, prog)
		var cz: float = 4.05
		var cy: float = 1.62
		var ly: float = 1.08
		if _fury_cine_t < 0.65:
			cz = lerp(5.15, 3.85, _fury_cine_t / 0.65)
		elif _fury_cine_t < 4.15:
			cz = 4.05
		elif _fury_cine_t < 4.85:
			var ts: float = (_fury_cine_t - 4.15) / 0.70
			cz = lerp(4.05, 4.55, ts)
			cy = lerp(1.62, 1.48, ts)
			ly = lerp(1.08, 0.88, ts)
		else:
			var te: float = clamp((_fury_cine_t - 4.85) / 0.55, 0.0, 1.0)
			cz = lerp(3.90, 5.20, te)
			cy = lerp(1.48, 1.78, te)
			ly = lerp(0.88, 1.16, te)
		var tc := Vector3(clamp(focus_x * 0.86, -3.2, 3.2), cy, cz)
		var tl := Vector3(clamp(focus_x, -3.5, 3.5), ly, -0.25)
		var sm_c: float = clamp(7.5 * delta, 0.0, 1.0)
		_cam_25d_pos = _cam_25d_pos.linear_interpolate(tc, sm_c)
		_cam_25d_look = _cam_25d_look.linear_interpolate(tl, sm_c)
		var sh_c := Vector3.ZERO
		if shake_intensity > 0.08:
			var amp_c: float = shake_intensity * 0.018
			sh_c = Vector3(rand_range(-amp_c, amp_c), rand_range(-amp_c, amp_c), 0.0)
		_arena_3d_cam.look_at_from_position(_cam_25d_pos + sh_c, _cam_25d_look + sh_c * 0.4, Vector3.UP)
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

	# Destello puntual de impacto 3D (en shader horneado, 0 pases extra)
	_update_impact_flash(delta)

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

	var target_z: float = clamp(5.15 + sep_x * 0.44 + max_y * 0.45 - _cam_zoom_punch - ko_zoom, 5.05, 7.85)
	var target_cam_x: float = clamp(mid_x * 0.86, -3.5, 3.5)
	var target_cam_y: float = clamp(1.82 + max_y * 0.38 - (0.16 if fight_over else 0.0), 1.62, 2.65)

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
	_cam_zoom_punch = max(_cam_zoom_punch, 0.65)
	trigger_camera_shake(5.0)

func _exit_tree() -> void:
	if get_tree() and get_tree().root and get_tree().root.has_meta("gtp_cinematic_active"):
		get_tree().root.remove_meta("gtp_cinematic_active")
		var sh = get_node_or_null("/root/PlayerStatsHUD")
		if sh and sh.has_method("refresh_stats"):
			sh.refresh_stats()

func _set_cinematic_hud_mode(active: bool) -> void:
	var p_box = get_node_or_null("CanvasLayer/TopPanel/HBox/PlayerBox")
	var vs_lbl = get_node_or_null("CanvasLayer/TopPanel/HBox/VSLabel")
	var r_name = get_node_or_null("CanvasLayer/TopPanel/HBox/RivalBox/RivalName")
	var banner = get_node_or_null("CanvasLayer/BrawlBanner")
	var hint = get_node_or_null("CanvasLayer/ControlsHint")
	if active:
		_cine_saved_hud = {
			"banner": banner.visible if banner else false,
			"hint": hint.visible if hint else false,
			"round": round_label.visible if (round_label and is_instance_valid(round_label)) else false,
		}
		if p_box: p_box.modulate.a = 0.0
		if vs_lbl: vs_lbl.modulate.a = 0.0
		if r_name: r_name.modulate.a = 0.0
		if banner: banner.visible = false
		if hint: hint.visible = false
		if round_label and is_instance_valid(round_label): round_label.visible = false
		if message_label: message_label.visible = false
		if combo_label: combo_label.visible = false
		if get_tree() and get_tree().root:
			get_tree().root.set_meta("gtp_cinematic_active", true)
	else:
		if p_box: p_box.modulate.a = 1.0
		if vs_lbl: vs_lbl.modulate.a = 1.0
		if r_name: r_name.modulate.a = 1.0
		if banner and _cine_saved_hud.has("banner"): banner.visible = bool(_cine_saved_hud["banner"])
		if hint and _cine_saved_hud.has("hint"): hint.visible = bool(_cine_saved_hud["hint"])
		if round_label and is_instance_valid(round_label) and _cine_saved_hud.has("round"):
			round_label.visible = bool(_cine_saved_hud["round"])
		if message_label and not fight_over:
			message_label.visible = false
		_cine_saved_hud.clear()
		if get_tree() and get_tree().root and get_tree().root.has_meta("gtp_cinematic_active"):
			get_tree().root.remove_meta("gtp_cinematic_active")
	var sh = get_node_or_null("/root/PlayerStatsHUD")
	if sh and sh.has_method("refresh_stats"):
		sh.refresh_stats()

func _ensure_cine_overlay() -> void:
	if _cine_layer and is_instance_valid(_cine_layer):
		return
	_cine_layer = CanvasLayer.new()
	_cine_layer.name = "CinematicLetterboxLayer"
	_cine_layer.layer = 100
	_cine_layer.pause_mode = Node.PAUSE_MODE_PROCESS
	add_child(_cine_layer)
	_cine_flash = ColorRect.new()
	_cine_flash.color = Color(1.0, 0.95, 0.85, 0.0)
	_cine_flash.anchor_right = 1.0
	_cine_flash.anchor_bottom = 1.0
	_cine_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cine_layer.add_child(_cine_flash)
	_cine_bar_top = ColorRect.new()
	_cine_bar_top.color = Color(0.0, 0.0, 0.0, 0.98)
	_cine_bar_top.anchor_right = 1.0
	_cine_bar_top.margin_bottom = 0.0
	_cine_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cine_layer.add_child(_cine_bar_top)
	_cine_bar_bot = ColorRect.new()
	_cine_bar_bot.color = Color(0.0, 0.0, 0.0, 0.98)
	_cine_bar_bot.anchor_top = 1.0
	_cine_bar_bot.anchor_right = 1.0
	_cine_bar_bot.anchor_bottom = 1.0
	_cine_bar_bot.margin_top = 0.0
	_cine_bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cine_layer.add_child(_cine_bar_bot)

func start_fury_cinematic(attacker, victim, dmg: float, kb: float, stun: float, stop: float, bounce_y: float) -> bool:
	if _fury_cine_active or not _stage_25d_active or not is_instance_valid(attacker) or not is_instance_valid(victim):
		return false
	if not attacker._ext_anim_player or not attacker._ext_anim_player.has_animation("furia_grab_atk"):
		return false
	if not victim._ext_anim_player or not victim._ext_anim_player.has_animation("furia_grab_vic"):
		return false
	_fury_cine_active = true
	_fury_cine_t = 0.0
	_fury_cine_latch_t = 0.0
	_fury_cine_atk = attacker
	_fury_cine_vic = victim
	_fury_cine_dir = attacker.facing_direction if ("facing_direction" in attacker and attacker.facing_direction != 0) else 1
	var a3: Vector3 = _to_stage_3d_pos(attacker.global_position, attacker.ground_y)
	var v3: Vector3 = _to_stage_3d_pos(victim.global_position, victim.ground_y)
	_fury_cine_anchor_x3 = clamp((a3.x + v3.x) * 0.5, -3.1, 3.1)
	_fury_cine_atk_start_x3 = a3.x + float(_fury_cine_dir) * 0.33
	_fury_cine_vic_start_x3 = v3.x - float(_fury_cine_dir) * 0.33
	var atk_k: String = "player" if attacker == player else "rival"
	var vic_k: String = "rival" if victim == rival else "player"
	_fury_cine_atk_start_yaw = _fighter_3d_nodes[atk_k]["model"].rotation_degrees.y if _fighter_3d_nodes.has(atk_k) else (76.0 * float(_fury_cine_dir))
	_fury_cine_vic_start_yaw = _fighter_3d_nodes[vic_k]["model"].rotation_degrees.y if _fighter_3d_nodes.has(vic_k) else (-76.0 * float(_fury_cine_dir))
	# Asegurar giro natural del rival pasando de frente hacia la espalda por el camino más dramático/corto
	var target_yaw: float = 90.0 * float(_fury_cine_dir)
	var yaw_diff: float = wrapf(target_yaw - _fury_cine_vic_start_yaw, -180.0, 180.0)
	_fury_cine_vic_start_yaw = target_yaw - yaw_diff
	var hip_off_atk := Vector3(0.26, 0.0, -0.31) * STAGE_25D_FIGHTER_SCALE
	var hip_off_vic := Vector3(-0.26, 0.0, 0.31) * STAGE_25D_FIGHTER_SCALE
	_fury_cine_atk_hip_start = Vector3(a3.x, 0.0, 0.0)
	_fury_cine_vic_hip_start = Vector3(v3.x, 0.0, 0.0)
	_fury_cine_atk_hip_end = Vector3(_fury_cine_anchor_x3, 0.0, 0.0) + hip_off_atk.rotated(Vector3.UP, deg2rad(target_yaw))
	_fury_cine_vic_hip_end = Vector3(_fury_cine_anchor_x3, 0.0, 0.0) + hip_off_vic.rotated(Vector3.UP, deg2rad(target_yaw))
	_fury_cine_payload = {"dmg": dmg, "kb": kb, "stun": stun, "stop": stop, "bounce_y": bounce_y}
	_fury_cine_dmg_dealt = 0.0
	_fury_cine_slam_applied = false
	_fury_cine_beat_stage = 0
	for f in [attacker, victim]:
		f.cinematic_locked = true
		f.global_position.y = f.ground_y
		f.is_jumping = false
		f.is_blocking = false
		f.hitstun_timer = 0.0
		f.blockstun_timer = 0.0
		f.dodge_timer = 0.0
	attacker.set_cinematic_pose_clip("furia_grab_atk", 0.0)
	victim.set_cinematic_pose_clip("furia_grab_vic", 0.0)
	_ensure_cine_overlay()
	_set_cinematic_hud_mode(true)
	if message_label:
		message_label.text = "¡AGARRADO!"
		message_label.modulate = Color(1.0, 0.85, 0.2, 1.0)
		message_label.visible = true
	var am_grab = get_node_or_null("/root/AudioManager")
	if am_grab and am_grab.has_method("play_sfx"):
		am_grab.play_sfx("hit_block", true, 0.82, 0.94, 0.0)
	if _cine_flash:
		_cine_flash.color.a = 0.35
	trigger_camera_shake(4.5)
	return true

func _update_fury_cinematic(delta: float) -> void:
	if not is_instance_valid(_fury_cine_atk) or not is_instance_valid(_fury_cine_vic):
		_finish_fury_cinematic()
		return
	var bar_target: float = 0.0 if _fury_cine_t >= 5.05 else 54.0
	if _cine_bar_top:
		_cine_bar_top.margin_bottom = lerp(_cine_bar_top.margin_bottom, bar_target, clamp(12.0 * delta, 0.0, 1.0))
	if _cine_bar_bot:
		_cine_bar_bot.margin_top = lerp(_cine_bar_bot.margin_top, -bar_target, clamp(12.0 * delta, 0.0, 1.0))
	if _cine_flash and _cine_flash.color.a > 0.005:
		_cine_flash.color.a = max(0.0, _cine_flash.color.a - delta * 3.8)

	# Fase de confirmación de agarre (0.36 s): muestra "¡AGARRADO!" y gira suavemente al rival sin voltearlo de golpe
	if _fury_cine_latch_t < FURY_CINE_LATCH_DUR:
		_fury_cine_latch_t += delta
		_fury_cine_atk.set_cinematic_pose_clip("furia_grab_atk", 0.0)
		_fury_cine_vic.set_cinematic_pose_clip("furia_grab_vic", 0.0)
		return
	if message_label and message_label.visible and _fury_cine_t >= 0.22:
		message_label.visible = false

	var spd: float = 1.40
	if _fury_cine_t < 0.45:
		spd = 0.95
	elif _fury_cine_t >= 4.25 and _fury_cine_t < 4.87:
		spd = 0.60
	elif _fury_cine_t >= 4.87:
		spd = 1.15
	_fury_cine_t += delta * spd
	_fury_cine_atk.set_cinematic_pose_clip("furia_grab_atk", _fury_cine_t)
	_fury_cine_vic.set_cinematic_pose_clip("furia_grab_vic", _fury_cine_t)

	var total_dmg: float = float(_fury_cine_payload.get("dmg", 55.0))
	while _fury_cine_beat_stage < FURY_CINE_HITS.size() and _fury_cine_t >= float(FURY_CINE_HITS[_fury_cine_beat_stage]["t"]):
		var hit: Dictionary = FURY_CINE_HITS[_fury_cine_beat_stage]
		_fury_cine_beat_stage += 1
		var chip: float = round(total_dmg * float(hit["frac"]))
		_fury_cine_dmg_dealt += _fury_cine_vic.apply_cinematic_chip_damage(chip)
		trigger_camera_shake(float(hit["shake"]))
		_on_fighter_combo_updated(_fury_cine_atk, _fury_cine_beat_stage, "%d HIT%s!" % [_fury_cine_beat_stage, "S" if _fury_cine_beat_stage > 1 else ""])
		_trigger_impact_flash(
			Vector3(_fury_cine_anchor_x3 + float(_fury_cine_dir) * float(hit["hx"]), float(hit["hy"]), 0.40),
			Color(1.0, 0.72, 0.28),
			4.2,
			0.10
		)
		var am_hit = get_node_or_null("/root/AudioManager")
		if am_hit and am_hit.has_method("play_sfx"):
			var beat_pitch: float = clamp(1.12 - float(_fury_cine_beat_stage) * 0.07, 0.88, 1.12)
			am_hit.play_sfx("hit_heavy", true, beat_pitch - 0.03, beat_pitch + 0.03, 0.5)
	if not _fury_cine_slam_applied and _fury_cine_t >= 4.87:
		_fury_cine_slam_applied = true
		trigger_camera_shake(20.0)
		_on_fighter_combo_updated(_fury_cine_atk, 6, "4 HITS!")
		if _cine_flash:
			_cine_flash.color.a = 0.72
		_trigger_impact_flash(
			Vector3(_fury_cine_anchor_x3 + float(_fury_cine_dir) * 1.48, 0.40, 0.45),
			Color(1.0, 0.48, 0.15),
			6.5,
			0.14
		)
		var am_slam = get_node_or_null("/root/AudioManager")
		if am_slam and am_slam.has_method("play_sfx"):
			am_slam.play_sfx("hit_slam", true, 0.92, 1.02, 1.5)
		var rem_dmg: float = max(1.0, total_dmg - _fury_cine_dmg_dealt)
		if _fury_cine_vic.current_health - rem_dmg < 1.0:
			rem_dmg = _fury_cine_vic.current_health
		_fury_cine_vic.is_blocking = false
		_fury_cine_vic.take_damage(
			rem_dmg,
			0.0,
			float(_fury_cine_payload.get("stun", 0.45)),
			_fury_cine_dir,
			0.0,
			_fury_cine_vic.ANIM_KO,
			0.0,
			0.0
		)

	if _fury_cine_t >= 5.38:
		_finish_fury_cinematic()

func _finish_fury_cinematic() -> void:
	_fury_cine_active = false
	for k in ["player", "rival"]:
		if _fighter_3d_nodes.has(k):
			_fighter_3d_nodes[k]["shadow"].visible = true
	if _cine_bar_top: _cine_bar_top.margin_bottom = 0.0
	if _cine_bar_bot: _cine_bar_bot.margin_top = 0.0
	if _cine_flash:   _cine_flash.color.a = 0.0
	_set_cinematic_hud_mode(false)
	var dir_f: float = float(_fury_cine_dir)
	var atk_x2: float = clamp(512.0 + (_fury_cine_anchor_x3 + dir_f * 0.12) / STAGE_25D_SCALE_X, 60.0, 964.0)
	var vic_x2: float = clamp(512.0 + (_fury_cine_anchor_x3 + dir_f * 1.62) / STAGE_25D_SCALE_X, 60.0, 964.0)
	if is_instance_valid(_fury_cine_atk):
		_fury_cine_atk.global_position = Vector2(atk_x2, _fury_cine_atk.ground_y)
		_fury_cine_atk.cinematic_locked = false
		_fury_cine_atk.can_punch = true
		if _fury_cine_atk._ext_anim_player:
			_fury_cine_atk._ext_anim_player.playback_speed = 1.0
		if not fight_over:
			_fury_cine_atk._change_state(_fury_cine_atk.FighterState.IDLE)
			_fury_cine_atk._play_anim(_fury_cine_atk.ANIM_IDLE, true)
	if is_instance_valid(_fury_cine_vic):
		_fury_cine_vic.global_position = Vector2(vic_x2, _fury_cine_vic.ground_y)
		_fury_cine_vic.cinematic_locked = false
		_fury_cine_vic.knockback_velocity = Vector2.ZERO
		if _fury_cine_vic._ext_anim_player:
			_fury_cine_vic._ext_anim_player.playback_speed = 1.0
		if not _fury_cine_vic.is_dead:
			_fury_cine_vic.start_knockdown(0.78)
	_fury_cine_atk = null
	_fury_cine_vic = null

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

	# Destello de luz 3D en el punto exacto de impacto (uniform en shader, sin añadir pase GLES2)
	var flash_col: Color = Color(0.2, 0.85, 1.0) if is_blocked else (Color(1.0, 0.45, 0.12) if is_heavy else Color(1.0, 0.86, 0.35))
	_trigger_impact_flash(impact_pos + Vector3(0.0, 0.0, 0.45), flash_col, 5.5 if is_heavy else 3.4, 0.12)

	# Chispas 3D arcade (azul bloqueo, dorado golpe, naranja fuego en golpe fuerte)
	_spawn_3d_hit_sparks(impact_pos, is_blocked, is_heavy)
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx"):
		var sfx_id: String = "hit_block" if is_blocked else ("hit_heavy" if is_heavy else "hit_light")
		am.play_sfx(sfx_id, true, 0.88, 1.15, -2.0 if is_blocked else 0.0)

func _spawn_3d_hit_sparks(pos: Vector3, is_blocked: bool, is_heavy: bool) -> void:
	if not _arena_3d_root or not is_inside_tree():
		return
	var spark_col: Color = Color(0.25, 0.92, 1.0, 0.96) if is_blocked else (Color(1.0, 0.42, 0.08, 0.98) if is_heavy else Color(1.0, 0.88, 0.28, 0.96))

	# 1. Onda expansiva 3D estilo Tekken / Street Fighter (reutilizando malla en caché)
	if _spark_torus_mesh == null:
		_spark_torus_mesh = TorusMesh.new()
		_spark_torus_mesh.inner_radius = 0.72
		_spark_torus_mesh.outer_radius = 1.0
		_spark_torus_mesh.rings = 16
		_spark_torus_mesh.ring_segments = 6
	var ring := MeshInstance.new()
	ring.mesh = _spark_torus_mesh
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

	# 2. Estelas finas de chispas 3D (mallas cacheadas para evitar micro-tirones al golpear)
	if _spark_shard_light == null:
		_spark_shard_light = CubeMesh.new()
		_spark_shard_light.size = Vector3(0.022, 0.10, 0.022)
		var lmat := SpatialMaterial.new()
		lmat.flags_unshaded = true
		lmat.flags_transparent = true
		lmat.vertex_color_use_as_albedo = true
		_spark_shard_light.material = lmat
	if _spark_shard_heavy == null:
		_spark_shard_heavy = CubeMesh.new()
		_spark_shard_heavy.size = Vector3(0.022, 0.15, 0.022)
		_spark_shard_heavy.material = _spark_shard_light.material
	var p := CPUParticles.new()
	p.mesh = _spark_shard_heavy if is_heavy else _spark_shard_light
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
		var raw_p: String = gs.get_display_player_name() if (gs and gs.has_method("get_display_player_name")) else (player.fighter_name if (player and "fighter_name" in player) else "Ryu")
		if player and "fighter_name" in player and (player.fighter_name == "" or player.fighter_name == "Ryu Hayama"):
			player.fighter_name = raw_p
		elif player and "fighter_name" in player and player.fighter_name != "Ryu Hayama" and (not gs or not ("player_name" in gs) or gs.player_name.strip_edges() == ""):
			raw_p = player.fighter_name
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

# --- API de Consola Admin F12 ("Modo Director") ---

func admin_heal_player() -> float:
	if not player or not is_instance_valid(player):
		return 0.0
	var max_hp = float(player.max_health) if "max_health" in player else 100.0
	if player.has_method("set_health"):
		player.set_health(max_hp)
	else:
		player.current_health = max_hp
	_on_player_health_changed(player.current_health, max_hp)
	return float(player.current_health)

func admin_set_player_fury(val: float = 100.0) -> float:
	if not player or not is_instance_valid(player):
		return 0.0
	var max_f = float(player.max_fury) if "max_fury" in player else 100.0
	var target = clamp(val, 0.0, max_f)
	if player.has_method("set_fury"):
		player.set_fury(target)
	else:
		player.fury = target
	_on_player_fury_changed(player.fury, max_f)
	return float(player.fury)

func admin_set_rival_hp(val: float = 1.0) -> float:
	if not rival or not is_instance_valid(rival):
		return 0.0
	var max_hp = float(rival.max_health) if "max_health" in rival else 100.0
	var target = clamp(val, 0.0, max_hp)
	if rival.has_method("set_health"):
		rival.set_health(target)
	else:
		rival.current_health = target
	_on_rival_health_changed(rival.current_health, max_hp)
	return float(rival.current_health)

func admin_finish_fight(player_won: bool) -> bool:
	if player_won:
		if rival and is_instance_valid(rival):
			if rival.has_method("set_health"):
				rival.set_health(0.0)
			else:
				rival.current_health = 0.0
			_on_rival_health_changed(0.0, float(rival.max_health) if "max_health" in rival else 100.0)
		if max_rounds > 1:
			player_round_wins = max(player_round_wins, rounds_to_win - 1)
		fight_over = false
		_finish_fight(true)
	else:
		if player and is_instance_valid(player):
			if player.has_method("set_health"):
				player.set_health(0.0)
			else:
				player.current_health = 0.0
			_on_player_health_changed(0.0, float(player.max_health) if "max_health" in player else 100.0)
		if max_rounds > 1:
			rival_round_wins = max(rival_round_wins, rounds_to_win - 1)
		fight_over = false
		_finish_fight(false)
	return fight_over


