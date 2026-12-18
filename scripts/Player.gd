extends KinematicBody

class_name Player

const KitPalette = preload("res://scripts/KitPaletteManager.gd")

signal fury_changed(new_fury, max_fury)
signal special_shot_executed()
signal training_pass_executed(assisted)

# Referencia a la clase backend de C++ (FootballMechanics en GDExtension / GDNative)
var mechanics = null

# RPG Stats desde GekitotsuStoryManager (C++)
var combat_stat: int = 0
var discipline_stat: int = 0
var kick_power_mult: float = 1.0
var fury_gain_mult: float = 1.0
var sprint_drain_mult: float = 1.0

# Barra de Furia
var fury: float = 0.0 setget set_fury, get_fury
var max_fury: float = 100.0

export(String) var tactical_slot: String = "ST"
export(Vector3) var home_position: Vector3 = Vector3(0.0, 0.8, 0.6)

# Configuración de Disparo y Balón
export var fallback_base_kick_force: float = 23.0
export var fallback_max_kick_force: float = 36.0
export var fallback_pass_force: float = 10.0
export var fallback_lob_force: float = 17.0
export var fallback_through_force: float = 20.0
export var kick_reach: float = 1.75
export var dribble_distance: float = 1.2
export var dribble_control_radius: float = 1.65
export var turn_speed: float = 16.0
export var charge_speed: float = 1.95 # Carga completa en ~0.51 segundos (sensible a tap vs mantener)
export var lob_charge_speed: float = 2.0 # Carga progresiva de centros / pases bombeados
export var pass_charge_speed: float = 2.0 # Carga progresiva de pases cortos (tap = corto/cercano, mantener = fuerte/lejano)
export var through_charge_speed: float = 1.95 # Carga progresiva de pases al hueco (tap = filtrado corto, mantener = profundo)
export var field_half_x: float = 34.0
export var field_half_z: float = 52.5
const TECHNICAL_ZONE_MARGIN: float = 1.2

# Estado de Controles PPSSPP y Balón
var shot_charge: float = 0.0
var is_charging: bool = false
var lob_charge: float = 0.0
var is_charging_lob: bool = false
var _lob_full_hold_timer: float = 0.0
var pass_charge: float = 0.0
var is_charging_pass: bool = false
var _pass_full_hold_timer: float = 0.0
var through_charge: float = 0.0
var is_charging_through: bool = false
var _through_full_hold_timer: float = 0.0
var _fk_aim_offset: float = 0.0
var _fk_full_hold_timer: float = 0.0
var manual_aim_mode: bool = false
var can_move: bool = true

var facing_direction: Vector3 = Vector3(0.0, 0.0, -1.0) # Orientado hacia portería rival (Z negativo)
var ball_ref: RigidBody = null
var is_colliding_with_ball: bool = false
var is_ball_in_kick_area: bool = false
var is_dribbling: bool = false
var is_ball_controlled: bool = false
var is_sprinting: bool = false

# Timers de conducción y autopase
var kick_cooldown: float = 0.0
var knock_on_boost_timer: float = 0.0
var r_tap_timer: float = 0.0
var prev_btn_r: bool = false

# Recepción asistida de pases
var expecting_pass: bool = false
var pass_receive_timer: float = 0.0

# Cooldown para recepción de faltas
var foul_cooldown: float = 0.0

# Detección de flancos para botones PPSSPP
var prev_btn_cross: bool = false
var prev_btn_circle: bool = false
var prev_btn_square: bool = false
var prev_btn_triangle: bool = false
var prev_btn_l: bool = false

# Acción defensiva: Robo / Entrada (Tackle)
var tackle_cooldown: float = 0.0

# Herramienta de pruebas: congelar rivales (Tecla F)
var prev_key_f: bool = false
var opponents_frozen: bool = false

# Variables de respaldo local (Fallback si la librería nativa no está cargada)
export(bool) var enable_stamina_fatigue: bool = true
var is_exhausted: bool = false
var stun_timer: float = 0.0
var is_in_brawl: bool = false
var prev_both_triggers: bool = false
var pitch_brawls_count: int = 0
var _has_brawl_anchor: bool = false
var _brawl_grants_ball: bool = false
var _brawl_player_pos: Vector3 = Vector3.ZERO
var _brawl_rival_pos: Vector3 = Vector3.ZERO
var _brawl_player_facing: Vector3 = Vector3(0.0, 0.0, -1.0)

var fallback_base_speed: float = 8.2
var stamina: float = 100.0 setget set_stamina, get_stamina
var max_stamina: float = 100.0 setget set_max_stamina, get_max_stamina
var fallback_stamina: float = 100.0
var fallback_max_stamina: float = 100.0

var velocity: Vector3 = Vector3.ZERO
var move_input_dir: Vector3 = Vector3.ZERO
var expected_move_speed: float = 0.0
var _pitch_action_timer: float = 0.0
var _pass_target_ring: MeshInstance = null
var _aim_arrow: MeshInstance = null
var _brawl_target_ring: MeshInstance = null

func _ready() -> void:
	add_to_group("player")
	_sync_pitch_bounds()

	# Si FootballPitch aún no adjuntó el modelo 3D estilizado, mantener fallback azul en PlayerMesh
	if not has_node("CharacterVisual"):
		var player_mat = SpatialMaterial.new()
		player_mat.albedo_color = Color(0.10, 0.60, 1.0)
		player_mat.roughness = 0.3
		player_mat.emission_enabled = true
		player_mat.emission = Color(0.05, 0.25, 0.5)
		player_mat.emission_energy = 0.35
		var player_mesh = get_node_or_null("PlayerMesh")
		if player_mesh and player_mesh is MeshInstance:
			player_mesh.material_override = player_mat
		else:
			for child in get_children():
				if child is MeshInstance and child.name != "IndicatorRing":
					child.material_override = player_mat
					break

	# Conectar KickArea si existe en la escena
	if has_node("KickArea"):
		var kick_area = get_node("KickArea")
		kick_area.connect("body_entered", self, "_on_kick_area_body_entered")
		kick_area.connect("body_exited", self, "_on_kick_area_body_exited")

	# Enlace dinámico con la clase C++ FootballMechanics
	if ClassDB.class_exists("FootballMechanics"):
		if ClassDB.has_method("can_instantiate") and ClassDB.can_instantiate("FootballMechanics"):
			mechanics = ClassDB.instantiate("FootballMechanics")
		elif ClassDB.has_method("can_instance") and ClassDB.can_instance("FootballMechanics"):
			mechanics = ClassDB.instance("FootballMechanics")
		
		if mechanics:
			add_child(mechanics)
			print("[Player] Vinculado exitosamente con FootballMechanics (C++ Backend)")

	# Lectura y vinculación de RPG Stats desde C++ (GekitotsuStoryManager)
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

	apply_rpg_stats(combat, discipline)

func _sync_pitch_bounds() -> void:
	var pitch_ground = get_node_or_null("../PitchGround")
	if pitch_ground and pitch_ground is MeshInstance and pitch_ground.mesh is PlaneMesh:
		var sz: Vector2 = pitch_ground.mesh.size
		if sz.x > 10.0 and sz.y > 10.0:
			field_half_x = sz.x * 0.5
			field_half_z = sz.y * 0.5

func set_fury(val: float) -> void:
	fury = clamp(val, 0.0, max_fury)
	emit_signal("fury_changed", fury, max_fury)

func get_fury() -> float:
	return fury

func add_fury(amount: float) -> void:
	if amount <= 0.0:
		return
	var prev = fury
	fury = clamp(fury + amount, 0.0, max_fury)
	if fury != prev:
		emit_signal("fury_changed", fury, max_fury)

func apply_rpg_stats(p_combat: int, p_discipline: int) -> void:
	combat_stat       = p_combat
	discipline_stat   = p_discipline
	kick_power_mult   = 1.0 + float(p_combat) * 0.008
	fury_gain_mult    = 1.0 + float(p_combat) * 0.015
	sprint_drain_mult = clamp(1.0 - float(p_discipline) * 0.006, 0.55, 1.0)
	dribble_control_radius = 1.65 + float(p_discipline) * 0.005
	if mechanics and mechanics.has_method("apply_rpg_stats"):
		mechanics.apply_rpg_stats(p_combat, p_discipline)
	print("[Player] RPG Stats aplicados: Combate=%d (potencia x%.2f, furia x%.2f) | Disciplina=%d (drenaje sprint x%.2f, control %.2fm)" % [
		p_combat, kick_power_mult, fury_gain_mult, p_discipline, sprint_drain_mult, dribble_control_radius
	])

func _physics_process(delta: float) -> void:
	if not can_move or stun_timer > 0.0:
		if stun_timer > 0.0:
			stun_timer = max(0.0, stun_timer - delta)
			KitPalette.show_stun_ring(self, stun_timer > 0.0)
			if stun_timer > 0.0:
				var cur_p_anim: String = str(get_meta("_pitch_cur_anim")) if has_meta("_pitch_cur_anim") else ""
				if cur_p_anim != "futbol_ko":
					KitPalette.trigger_pitch_action(self, "futbol_ko", 1.15, 0.06)
			else:
				_trigger_pitch_action("futbol_levantarse", 0.85, 1.75)
		else:
			KitPalette.show_stun_ring(self, false)
		_hide_field_indicators()
		_reset_action_charges()
		is_sprinting = false
		velocity = Vector3.ZERO
		return
	KitPalette.show_stun_ring(self, false)

	# 1. Resolver referencia al balón si es necesario
	_resolve_ball_reference()

	# Actualización de temporizadores de juego
	if kick_cooldown > 0.0:
		kick_cooldown = max(0.0, kick_cooldown - delta)
	if knock_on_boost_timer > 0.0:
		knock_on_boost_timer = max(0.0, knock_on_boost_timer - delta)
	if r_tap_timer > 0.0:
		r_tap_timer = max(0.0, r_tap_timer - delta)
	if tackle_cooldown > 0.0:
		tackle_cooldown = max(0.0, tackle_cooldown - delta)
	if pass_receive_timer > 0.0:
		pass_receive_timer = max(0.0, pass_receive_timer - delta)
	if _pitch_action_timer > 0.0:
		_pitch_action_timer = max(0.0, _pitch_action_timer - delta)
		if pass_receive_timer <= 0.0:
			expecting_pass = false
	if foul_cooldown > 0.0:
		foul_cooldown = max(0.0, foul_cooldown - delta)

	# 2. Captura de Movimiento (Exclusivo Flechas + Cruceta/Stick del Mando)
	var input_2d := Vector2.ZERO

	if Input.is_action_pressed("psp_up") or Input.is_key_pressed(KEY_UP):
		input_2d.y -= 1.0
	if Input.is_action_pressed("psp_down") or Input.is_key_pressed(KEY_DOWN):
		input_2d.y += 1.0
	if Input.is_action_pressed("psp_left") or Input.is_key_pressed(KEY_LEFT):
		input_2d.x -= 1.0
	if Input.is_action_pressed("psp_right") or Input.is_key_pressed(KEY_RIGHT):
		input_2d.x += 1.0

	# Lectura del joystick analógico del gamepad
	var joy_x = Input.get_joy_axis(0, JOY_AXIS_0)
	var joy_y = Input.get_joy_axis(0, JOY_AXIS_1)
	if abs(joy_x) > 0.2:
		input_2d.x = joy_x
	if abs(joy_y) > 0.2:
		input_2d.y = joy_y

	# Normalizar input diagonal
	if input_2d.length_squared() > 1.0:
		input_2d = input_2d.normalized()

	# 3. Transformar input 2D en movimiento 3D restringido a X y Z (Y = 0)
	var move_direction := Vector3(input_2d.x, 0.0, input_2d.y)
	var is_moving: bool = move_direction.length_squared() > 0.001
	move_input_dir = move_direction.normalized() if is_moving else Vector3.ZERO

	# Suavizado de facing_direction hacia las flechas de dirección o stick izquierdo (turn_speed = 16.0)
	if is_moving:
		var target_dir = move_direction.normalized()
		var cur_angle = atan2(facing_direction.x, facing_direction.z)
		var target_angle = atan2(target_dir.x, target_dir.z)
		var smoothed_angle = lerp_angle(cur_angle, target_angle, clamp(turn_speed * delta, 0.0, 1.0))
		facing_direction = Vector3(sin(smoothed_angle), 0.0, cos(smoothed_angle)).normalized()

	# Pausa arbitral: permitir a Ryu moverse libremente para desmarcarse en banda/córner/tiro libre/meta (salvo si él mismo saca o en saque inicial)
	var tree_rules = get_tree()
	if tree_rules:
		var rules_list = tree_rules.get_nodes_in_group("match_rules")
		if rules_list.size() > 0:
			var mr = rules_list[0]
			if "state" in mr and mr.state == 1: # MatchState.STOPPAGE
				is_dribbling = false
				is_ball_controlled = false
				_reset_pass_charges()
				var r_type: String = mr.pending_restart_type if ("pending_restart_type" in mr) else ""
				var is_ryu_taker: bool = ("active_restart_taker" in mr and mr.active_restart_taker == self)
				var gs_sp = get_node_or_null("/root/GameSettings")
				var btn_x_sp = gs_sp.get_button_cross(0) if (gs_sp and gs_sp.has_method("get_button_cross")) else JOY_BUTTON_0
				var btn_o_sp = gs_sp.get_button_circle(0) if (gs_sp and gs_sp.has_method("get_button_circle")) else JOY_BUTTON_1
				var btn_sq_sp = gs_sp.get_button_square(0) if (gs_sp and gs_sp.has_method("get_button_square")) else JOY_BUTTON_2
				var btn_tr_sp = gs_sp.get_button_triangle(0) if (gs_sp and gs_sp.has_method("get_button_triangle")) else JOY_BUTTON_3
				var cross_down: bool = Input.is_action_pressed("psp_cross") or Input.is_key_pressed(KEY_Z) or Input.is_joy_button_pressed(0, btn_x_sp)
				var circle_down: bool = Input.is_action_pressed("psp_circle") or Input.is_key_pressed(KEY_X) or Input.is_joy_button_pressed(0, btn_o_sp)
				var square_down: bool = Input.is_action_pressed("psp_square") or Input.is_key_pressed(KEY_A) or Input.is_joy_button_pressed(0, btn_sq_sp)
				var tri_down: bool = Input.is_action_pressed("psp_triangle") or Input.is_key_pressed(KEY_S) or Input.is_joy_button_pressed(0, btn_tr_sp)

				if r_type in ["free_kick", "offside"] and is_ryu_taker and "pending_restart_team" in mr and mr.pending_restart_team == 1:
					velocity = Vector3.ZERO
					expected_move_speed = 0.0
					KitPalette.update_pitch_locomotion(self, 0.0, false, _pitch_action_timer)
					_handle_player_free_kick_stoppage(delta, mr, input_2d, cross_down, circle_down, square_down, tri_down)
					_update_field_indicators(true)
					prev_btn_cross = cross_down
					prev_btn_circle = circle_down
					prev_btn_square = square_down
					prev_btn_triangle = tri_down
					return
				elif r_type in ["kickoff", "match_start"] or is_ryu_taker:
					velocity = Vector3.ZERO
					expected_move_speed = 0.0
					KitPalette.update_pitch_locomotion(self, 0.0, false, _pitch_action_timer)
				else:
					var stop_sprint: bool = (Input.is_action_pressed("psp_r") or Input.is_key_pressed(KEY_W) or Input.is_joy_button_pressed(0, JOY_BUTTON_5)) and not is_exhausted
					var stop_spd: float = fallback_base_speed * (1.48 if stop_sprint else 1.0)
					expected_move_speed = stop_spd if is_moving else 0.0
					velocity = Vector3(move_direction.x * stop_spd, 0.0, move_direction.z * stop_spd)
					velocity = move_and_slide(velocity, Vector3.UP)
					translation.x = clamp(translation.x, -field_half_x, field_half_x)
					translation.z = clamp(translation.z, -field_half_z, field_half_z)
					if "pending_restart_team" in mr and mr.pending_restart_team != 1 and "pending_restart_spot" in mr:
						var min_dist_sp: float = 9.15 if (r_type in ["free_kick", "offside"]) else 6.2
						var diff_spot = translation - mr.pending_restart_spot
						diff_spot.y = 0.0
						if diff_spot.length() < min_dist_sp:
							var push_out = diff_spot.normalized() if diff_spot.length() > 0.01 else Vector3(0.0, 0.0, 1.0)
							translation.x = clamp(mr.pending_restart_spot.x + push_out.x * min_dist_sp, -field_half_x, field_half_x)
							translation.z = clamp(mr.pending_restart_spot.z + push_out.z * min_dist_sp, -field_half_z, field_half_z)
					var stop_look: Vector3 = translation + facing_direction
					stop_look.y = translation.y
					if translation.distance_squared_to(stop_look) > 0.001:
						look_at(stop_look, Vector3.UP)
					var horiz_stop: float = Vector2(velocity.x, velocity.z).length()
					KitPalette.update_pitch_locomotion(self, horiz_stop, stop_sprint, _pitch_action_timer)
				_update_field_indicators(true)
				if "awaiting_player_restart" in mr and mr.awaiting_player_restart and cross_down and not prev_btn_cross:
					mr.execute_player_restart(facing_direction)
				prev_btn_cross = cross_down
				prev_btn_circle = circle_down
				prev_btn_square = square_down
				prev_btn_triangle = tri_down
				return

	# Botón R: Correr (Sprint) / Esprintar -> W | R1 (PS) / RB (Xbox)
	var cur_btn_r: bool = Input.is_action_pressed("psp_r") or Input.is_key_pressed(KEY_W) or Input.is_joy_button_pressed(0, JOY_BUTTON_5)
	# Botón L: Pedir el balón (sin posesión) / Freno y control orientado (con posesión) -> Q | L1 (PS)
	var cur_btn_l = Input.is_action_pressed("psp_l") or Input.is_key_pressed(KEY_Q) or Input.is_joy_button_pressed(0, JOY_BUTTON_4)

	# Detección de flanco de ambos gatillos a la vez (Q + W / L1 + R1) para iniciar Duelo en Cancha
	var both_triggers: bool = cur_btn_l and cur_btn_r
	var both_triggers_just_pressed: bool = both_triggers and not prev_both_triggers
	prev_both_triggers = both_triggers

	if both_triggers:
		# Cancelar timers de autopase y petición L cuando se presionan ambos gatillos a la vez
		r_tap_timer = 0.0
		if both_triggers_just_pressed and fury >= 100.0:
			_trigger_pitch_brawl()

	is_sprinting = cur_btn_r and not both_triggers and not is_exhausted
	var r_just_pressed: bool = cur_btn_r and not prev_btn_r and not both_triggers
	prev_btn_r = cur_btn_r

	# Detección de doble toque en R (ventana < 0.28 s) para autopase largo (knock-on)
	if r_just_pressed:
		if r_tap_timer > 0.0 and is_moving and _is_ball_controlled():
			_execute_knock_on()
			r_tap_timer = 0.0
		else:
			r_tap_timer = 0.28

	var l_just_pressed = cur_btn_l and not prev_btn_l and not both_triggers
	prev_btn_l = cur_btn_l
	if l_just_pressed:
		_on_button_l_pressed()

	# Herramienta de prueba en cancha: Tecla F para frenar / pausar rivales
	var cur_key_f: bool = Input.is_key_pressed(KEY_F)
	if cur_key_f and not prev_key_f:
		var is_shift: bool = Input.is_key_pressed(KEY_SHIFT)
		var is_ctrl: bool = Input.is_key_pressed(KEY_CONTROL)
		var pulse_freeze: bool = is_shift or (opponents_frozen and is_ctrl)
		_toggle_opponents_freeze(pulse_freeze)
	prev_key_f = cur_key_f

	# 4. Procesamiento de acciones PPSSPP (Cruz, Círculo, Triángulo, Cuadrado)
	_handle_ppsspp_actions(delta)

	# 5. Cálculo de velocidad y estamina unificada
	var current_speed: float = 0.0

	if enable_stamina_fatigue:
		# Compartir mismas reglas de estamina que los NPCs
		if not is_exhausted:
			if is_sprinting and is_moving:
				var drain: float = 20.0 * sprint_drain_mult
				stamina = max(0.0, stamina - drain * delta)
			else:
				var rec: float = 12.0 * (1.0 + float(discipline_stat) * 0.008)
				stamina = min(max_stamina, stamina + rec * delta)
			if stamina <= 0.0:
				stamina = 0.0
				is_exhausted = true
		else:
			var rec: float = 12.0 * (1.0 + float(discipline_stat) * 0.008)
			stamina = min(max_stamina, stamina + rec * delta)
			if stamina >= 35.0:
				is_exhausted = false

		fallback_stamina = stamina
		if mechanics and mechanics.has_method("set_stamina"):
			mechanics.set_stamina(stamina)

		var fatigue_mult: float = 0.8 if is_exhausted else 1.0
		var sprint_mult: float = 1.48 if (is_sprinting and not is_exhausted) else 1.0
		current_speed = fallback_base_speed * sprint_mult * fatigue_mult
	else:
		# Si enable_stamina_fatigue == false, ninguno sufre penalización de velocidad por cansancio
		is_exhausted = false
		stamina = max_stamina
		fallback_stamina = max_stamina
		if mechanics and mechanics.has_method("set_stamina"):
			mechanics.set_stamina(max_stamina)
		var sprint_mult: float = 1.48 if is_sprinting else 1.0
		current_speed = fallback_base_speed * sprint_mult

	# Impulso temporal de velocidad por autopase largo (knock-on boost = 0.45 s con 1.22x)
	if knock_on_boost_timer > 0.0:
		current_speed *= 1.22

	# Conducción en Corto con botón L presionado (velocidad al 80% para recortes precisos)
	if cur_btn_l and (is_dribbling or is_ball_controlled):
		current_speed *= 0.8
	elif is_dribbling or is_ball_controlled:
		current_speed *= 0.95

	# Reducción de velocidad mientras prepara un tiro, centro o pase cargado
	if is_charging or is_charging_lob:
		current_speed *= 0.72
	elif is_charging_pass or is_charging_through:
		current_speed *= 0.86

	expected_move_speed = current_speed if is_moving else 0.0
	velocity.x = move_direction.x * current_speed
	velocity.y = 0.0
	velocity.z = move_direction.z * current_speed

	velocity = move_and_slide(velocity, Vector3.UP)

	# Mantener dentro de los límites de la cancha + zona técnica realista (1.2 m), sin atravesar vallas
	var max_x: float = field_half_x + TECHNICAL_ZONE_MARGIN
	var max_z: float = field_half_z + TECHNICAL_ZONE_MARGIN
	translation.x = clamp(translation.x, -max_x, max_x)
	translation.z = clamp(translation.z, -max_z, max_z)

	# Si el jugador cruza la línea de cal llevando el balón conducido, detectar ball_out_of_bounds de inmediato
	if (is_dribbling or is_ball_controlled) and (abs(translation.x) > field_half_x or abs(translation.z) > field_half_z):
		is_dribbling = false
		is_ball_controlled = false
		kick_cooldown = 0.45
		var tree = get_tree()
		if tree:
			var rules_list = tree.get_nodes_in_group("match_rules")
			if rules_list.size() > 0:
				var rules = rules_list[0]
				if rules.has_method("record_touch"):
					rules.record_touch(self, true)
				if rules.has_method("check_out_of_bounds"):
					var oob_pos = ball_ref.global_transform.origin if (ball_ref and is_instance_valid(ball_ref)) else global_transform.origin
					if abs(oob_pos.x) <= field_half_x and abs(oob_pos.z) <= field_half_z:
						oob_pos = Vector3(translation.x, 0.25, translation.z)
					rules.check_out_of_bounds(oob_pos)

	# 6. Conducción controlada del balón (Dribbling en plano X/Z) y detección de colisiones
	is_colliding_with_ball = false
	var slide_count = get_slide_count()
	for i in range(slide_count):
		var col = get_slide_collision(i)
		if col and col.collider:
			if col.collider.is_in_group("ball"):
				is_colliding_with_ball = true
				if col.collider is RigidBody:
					ball_ref = col.collider as RigidBody
			elif col.collider.is_in_group("opponents") or ("role" in col.collider and col.collider.role == "opponent"):
				if foul_cooldown <= 0.0:
					receive_foul(col.collider)

	# Detección de contacto real o entrada cercana con rivales para recibir falta (sin falsos positivos por roce suave)
	if foul_cooldown <= 0.0 and not is_in_brawl:
		var opponents = get_tree().get_nodes_in_group("opponents")
		for opp in opponents:
			if opp != self and is_instance_valid(opp):
				var opp_pos = opp.global_transform.origin
				var dist_opp = global_transform.origin.distance_to(opp_pos)
				var opp_spd: float = opp.velocity.length() if ("velocity" in opp) else 0.0
				var ball_near: bool = false
				if ball_ref and is_instance_valid(ball_ref):
					ball_near = global_transform.origin.distance_to(ball_ref.global_transform.origin) <= 1.8
				if dist_opp <= 1.12 and opp_spd >= 2.8 and (is_dribbling or is_ball_controlled or ball_near):
					receive_foul(opp)
					break

	_update_match_tension_fury(delta)
	_update_ball_dribble(delta, is_moving, is_sprinting)

	# Orientar rotación hacia facing_direction suavizado
	var target_look: Vector3 = translation + facing_direction
	target_look.y = translation.y
	if translation.distance_squared_to(target_look) > 0.001:
		look_at(target_look, Vector3.UP)

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	KitPalette.update_pitch_locomotion(self, horiz_speed, is_sprinting and not is_exhausted, _pitch_action_timer)
	_update_indicator_ring_color()
	_update_field_indicators(false)

func _handle_player_free_kick_stoppage(delta: float, mr, input_2d: Vector2, cross_down: bool, circle_down: bool, square_down: bool, tri_down: bool) -> void:
	var spot: Vector3 = mr.pending_restart_spot if ("pending_restart_spot" in mr) else global_transform.origin
	var goal_pos := Vector3(0.0, 0.25, -field_half_z)
	var base_to_goal: Vector3 = goal_pos - spot
	base_to_goal.y = 0.0
	var base_dir: Vector3 = base_to_goal.normalized() if base_to_goal.length_squared() > 0.01 else Vector3(0.0, 0.0, -1.0)

	# Ajuste suave de apuntado horizontal con Flechas Izq/Der o Stick X
	if abs(input_2d.x) > 0.12:
		_fk_aim_offset = clamp(_fk_aim_offset + input_2d.x * 0.85 * delta, -0.52, 0.52)
	var aim_dir: Vector3 = base_dir.rotated(Vector3.UP, -_fk_aim_offset).normalized()
	facing_direction = aim_dir
	var look_pt: Vector3 = translation + facing_direction
	look_pt.y = translation.y
	if translation.distance_squared_to(look_pt) > 0.001:
		look_at(look_pt, Vector3.UP)

	var can_kick_now: bool = ("awaiting_player_restart" in mr and mr.awaiting_player_restart) or ("set_piece_pause_timer" in mr and mr.set_piece_pause_timer <= 0.35)
	if not can_kick_now:
		return

	var scheme: int = _get_control_scheme()
	var shoot_down: bool = circle_down if scheme == 0 else square_down
	var lob_just: bool = (square_down and not prev_btn_square) if scheme == 0 else (circle_down and not prev_btn_circle)
	var cross_just: bool = cross_down and not prev_btn_cross
	var tri_just: bool = tri_down and not prev_btn_triangle

	# 1. Carga progresiva de potencia para chute en tiro libre (actualiza barra TIRO 0%-100%)
	if shoot_down:
		is_charging = true
		shot_charge = min(1.0, shot_charge + 1.15 * delta)
		if "player_restart_timeout" in mr:
			mr.player_restart_timeout = max(mr.player_restart_timeout, 1.5)
		if shot_charge >= 1.0:
			_fk_full_hold_timer += delta
			if _fk_full_hold_timer >= 0.16:
				_fire_player_free_kick(mr, "shoot", aim_dir, shot_charge, input_2d)
		else:
			_fk_full_hold_timer = 0.0
		return
	elif is_charging:
		_fire_player_free_kick(mr, "shoot", aim_dir, shot_charge, input_2d)
		return

	# 2. Pase corto (Z / Cruz) al compañero en apoyo cercano
	if cross_just:
		_fire_player_free_kick(mr, "short_pass", aim_dir, 0.0, input_2d)
		return

	# 3. Pase al hueco (S / Triángulo) o Centro bombeado (□ / O) hacia los compañeros que atacan el área
	if tri_just:
		_fire_player_free_kick(mr, "through_pass", aim_dir, 0.0, input_2d)
		return
	if lob_just:
		_fire_player_free_kick(mr, "lob_pass", aim_dir, 0.0, input_2d)
		return

func _fire_player_free_kick(mr, action_type: String, aim_dir: Vector3, charge: float, input_2d: Vector2) -> void:
	is_charging = false
	shot_charge = 0.0
	_fk_full_hold_timer = 0.0
	_fk_aim_offset = 0.0
	if mr and mr.has_method("execute_player_free_kick"):
		mr.execute_player_free_kick(action_type, aim_dir, charge, input_2d, kick_power_mult)
	if action_type == "shoot":
		_trigger_camera_juice(0.24 + charge * 0.28, 2.2 + charge * 3.2)
		if ball_ref and is_instance_valid(ball_ref):
			_spawn_impact_ring(ball_ref.global_transform.origin, Color(1.0, 0.65, 0.22, 0.92), 0.38, 1.9 + charge * 0.65, 0.30)
			_spawn_ball_shot_trail(0.42, Color(1.0, 0.65, 0.20, 0.85))
		drain_stamina(8.0 + charge * 12.0)
		add_fury(12.0 * fury_gain_mult)
	else:
		drain_stamina(5.0)
		add_fury(8.0 * fury_gain_mult)

func _ensure_field_indicators() -> void:
	var host = get_parent() if get_parent() else self
	if not is_instance_valid(_pass_target_ring):
		_pass_target_ring = MeshInstance.new()
		_pass_target_ring.name = "PassTargetRing"
		var c = CylinderMesh.new()
		c.top_radius = 0.72
		c.bottom_radius = 0.72
		c.height = 0.02
		c.radial_segments = 24
		_pass_target_ring.mesh = c
		_pass_target_ring.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		var pm = SpatialMaterial.new()
		pm.flags_transparent = true
		pm.flags_unshaded = true
		pm.albedo_color = Color(0.15, 0.90, 1.0, 0.42)
		_pass_target_ring.material_override = pm
		_pass_target_ring.visible = false
		host.add_child(_pass_target_ring)

	if not is_instance_valid(_brawl_target_ring):
		_brawl_target_ring = MeshInstance.new()
		_brawl_target_ring.name = "BrawlTargetRing"
		var cb = CylinderMesh.new()
		cb.top_radius = 0.84
		cb.bottom_radius = 0.84
		cb.height = 0.02
		cb.radial_segments = 24
		_brawl_target_ring.mesh = cb
		_brawl_target_ring.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		var bm = SpatialMaterial.new()
		bm.flags_transparent = true
		bm.flags_unshaded = true
		bm.albedo_color = Color(1.0, 0.36, 0.14, 0.72)
		_brawl_target_ring.material_override = bm
		_brawl_target_ring.visible = false
		host.add_child(_brawl_target_ring)

	if not is_instance_valid(_aim_arrow):
		_aim_arrow = MeshInstance.new()
		_aim_arrow.name = "AimArrow"
		var cone = CylinderMesh.new()
		cone.top_radius = 0.01
		cone.bottom_radius = 0.24
		cone.height = 0.52
		cone.radial_segments = 4
		_aim_arrow.mesh = cone
		_aim_arrow.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		var am = SpatialMaterial.new()
		am.flags_transparent = true
		am.flags_unshaded = true
		am.albedo_color = Color(1.0, 0.84, 0.24, 0.82)
		_aim_arrow.material_override = am
		_aim_arrow.visible = false
		host.add_child(_aim_arrow)

func _hide_field_indicators() -> void:
	if is_instance_valid(_pass_target_ring):
		_pass_target_ring.visible = false
	if is_instance_valid(_brawl_target_ring):
		_brawl_target_ring.visible = false
	if is_instance_valid(_aim_arrow):
		_aim_arrow.visible = false

func _update_field_indicators(in_stoppage: bool = false) -> void:
	if not is_inside_tree():
		return
	_ensure_field_indicators()

	# 1. Receptor de pase asistido (se actualiza dinámicamente según carga actual de pase)
	var active_charge_info: Dictionary = get_active_charge_info()
	var active_c_type: String = active_charge_info["type"]
	var active_c_val: float = active_charge_info["charge"]
	var preview_pass_type: String = "short"
	var preview_charge: float = 0.0
	if active_c_type == "pass":
		preview_pass_type = "short"
		preview_charge = active_c_val
	elif active_c_type == "through":
		preview_pass_type = "through"
		preview_charge = active_c_val
	elif active_c_type == "lob":
		preview_pass_type = "lob"
		preview_charge = active_c_val

	var show_pass_ring: bool = (not in_stoppage) and (not manual_aim_mode) and (_is_ball_controlled() or is_dribbling or is_ball_in_kick_area)
	if show_pass_ring:
		var cand = _find_assisted_teammate(facing_direction, preview_charge, preview_pass_type)
		var mate = cand.get("node", null)
		if mate and mate is Spatial and is_instance_valid(mate):
			var mp = mate.global_transform.origin
			_pass_target_ring.global_transform.origin = Vector3(mp.x, 0.04, mp.z)
			var ring_scale: float = 1.0 + preview_charge * 0.28
			_pass_target_ring.scale = Vector3(ring_scale, 1.0, ring_scale)
			var pm = _pass_target_ring.material_override as SpatialMaterial
			if pm:
				if active_c_type == "through":
					pm.albedo_color = Color(0.28, 0.96, 0.62, 0.55 + preview_charge * 0.30)
				elif active_c_type == "lob":
					pm.albedo_color = Color(0.95, 0.82, 0.28, 0.55 + preview_charge * 0.30)
				elif active_c_type == "pass":
					pm.albedo_color = Color(0.15, 0.90, 1.0, 0.55 + preview_charge * 0.35)
				else:
					pm.albedo_color = Color(0.15, 0.90, 1.0, 0.42)
			_pass_target_ring.visible = true
		else:
			_pass_target_ring.visible = false
	else:
		_pass_target_ring.visible = false

	# 2. Flecha de apuntado en suelo (Manual, Cargando tiro/pase o Saque parado)
	var mr = _find_match_rules()
	var is_restarting = (in_stoppage and mr and "awaiting_player_restart" in mr and mr.awaiting_player_restart)
	var is_any_pass_charging: bool = is_charging_pass or is_charging_through or is_charging_lob
	var show_aim: bool = manual_aim_mode or is_charging or is_any_pass_charging or is_restarting
	if show_aim:
		var fdir = Vector3(facing_direction.x, 0.0, facing_direction.z).normalized()
		if fdir.length_squared() < 0.01:
			fdir = Vector3(0.0, 0.0, -1.0)
		var my_p = global_transform.origin
		_aim_arrow.global_transform.origin = Vector3(my_p.x + fdir.x * 1.25, 0.06, my_p.z + fdir.z * 1.25)
		var yaw = atan2(fdir.x, fdir.z)
		_aim_arrow.rotation = Vector3(deg2rad(90.0), yaw, 0.0)
		var arrow_len: float = 1.0 + active_c_val * 0.45 if (is_charging or is_any_pass_charging) else 1.0
		_aim_arrow.scale = Vector3(1.0, arrow_len, 0.22)
		var am = _aim_arrow.material_override as SpatialMaterial
		if am:
			if is_charging:
				am.albedo_color = Color(1.0, 0.35, 0.25, 0.90)
			elif is_charging_pass:
				am.albedo_color = Color(0.18, 0.88, 1.0, 0.88)
			elif is_charging_through:
				am.albedo_color = Color(0.28, 0.96, 0.62, 0.88)
			elif is_charging_lob:
				am.albedo_color = Color(0.95, 0.82, 0.28, 0.88)
			elif is_restarting:
				am.albedo_color = Color(0.20, 0.92, 0.48, 0.88)
			else:
				am.albedo_color = Color(1.0, 0.84, 0.24, 0.82)
		_aim_arrow.visible = true
	else:
		_aim_arrow.visible = false

	# 3. Rival disponible para duelo cuando Furia == 100%
	if fury >= 100.0 and not in_stoppage and not is_in_brawl:
		var br_rival = _find_nearest_brawl_rival()
		if br_rival and br_rival is Spatial and is_instance_valid(br_rival):
			var rp = br_rival.global_transform.origin
			var pulse = 0.55 + 0.35 * sin(OS.get_ticks_msec() * 0.01)
			_brawl_target_ring.global_transform.origin = Vector3(rp.x, 0.045, rp.z)
			var bm = _brawl_target_ring.material_override as SpatialMaterial
			if bm:
				bm.albedo_color.a = pulse
			_brawl_target_ring.visible = true
		else:
			_brawl_target_ring.visible = false
	else:
		_brawl_target_ring.visible = false

func _exit_tree() -> void:
	for ind in [_pass_target_ring, _aim_arrow, _brawl_target_ring]:
		if is_instance_valid(ind):
			ind.queue_free()

func _update_indicator_ring_color() -> void:
	var ring = get_node_or_null("IndicatorRing")
	if not ring or not (ring is MeshInstance):
		return
	var mat = ring.material_override if ring.material_override is SpatialMaterial else ring.get_active_material(0)
	if not (mat is SpatialMaterial):
		return
	var target_col = Color(0.0, 0.82, 1.0, 0.85)
	var target_scale = Vector3.ONE
	if is_charging and shot_charge > 0.02:
		var pulse = 1.0 + shot_charge * 0.42 + sin(OS.get_ticks_msec() * 0.018) * 0.08 * shot_charge
		target_scale = Vector3(pulse, 1.0, pulse)
		target_col = Color(0.15, 0.86, 1.0, 0.92).linear_interpolate(Color(1.0, 0.42, 0.16, 0.98), shot_charge)
	elif (is_charging_pass and pass_charge > 0.02) or (is_charging_through and through_charge > 0.02) or (is_charging_lob and lob_charge > 0.02):
		var p_ch: float = pass_charge if is_charging_pass else (through_charge if is_charging_through else lob_charge)
		var p_pulse = 1.0 + p_ch * 0.32 + sin(OS.get_ticks_msec() * 0.016) * 0.06 * p_ch
		target_scale = Vector3(p_pulse, 1.0, p_pulse)
		if is_charging_through:
			target_col = Color(0.22, 0.92, 0.68, 0.92).linear_interpolate(Color(0.55, 1.0, 0.35, 0.98), p_ch)
		elif is_charging_lob:
			target_col = Color(0.25, 0.92, 0.78, 0.92).linear_interpolate(Color(1.0, 0.84, 0.25, 0.98), p_ch)
		else:
			target_col = Color(0.15, 0.86, 1.0, 0.92).linear_interpolate(Color(0.25, 0.98, 0.72, 0.98), p_ch)
	elif is_exhausted:
		target_col = Color(1.0, 0.22, 0.25, 0.90)
	elif fury >= 100.0 or knock_on_boost_timer > 0.0:
		target_col = Color(1.0, 0.82, 0.24, 0.95)
	ring.scale = target_scale
	mat.albedo_color = target_col
	if mat.emission_enabled:
		mat.emission = Color(target_col.r * 0.7, target_col.g * 0.7, target_col.b * 0.7, 1.0)

func _trigger_pitch_action(anim_name: String, dur: float, speed_scale: float = 1.0) -> void:
	_pitch_action_timer = dur
	KitPalette.trigger_pitch_action(self, anim_name, speed_scale)

func _update_ball_dribble(delta: float, is_moving: bool, is_sprinting: bool) -> void:
	if kick_cooldown > 0.0:
		is_dribbling = false
		is_ball_controlled = false
		return

	if not ball_ref or not is_instance_valid(ball_ref):
		is_dribbling = false
		is_ball_controlled = false
		return

	var player_pos: Vector3 = global_transform.origin
	var ball_pos: Vector3 = ball_ref.global_transform.origin
	var to_ball: Vector3 = ball_pos - player_pos
	to_ball.y = 0.0
	var dist_to_ball: float = to_ball.length()

	var ball_speed: float = ball_ref.linear_velocity.length()

	var dot: float = 1.0
	if dist_to_ball > 0.001:
		dot = facing_direction.dot(to_ball / dist_to_ball)

	# 1. Bandera booleana is_dribbling y recepción asistida:
	var ball_heading_towards_ryu: bool = (ball_speed > 1.0 and dist_to_ball > 0.01 and ball_ref.linear_velocity.dot(-to_ball.normalized()) > 1.0)
	var is_receiving_pass: bool = (expecting_pass or pass_receive_timer > 0.0 or ball_heading_towards_ryu)
	var max_allowed_speed: float = 26.0 if is_receiving_pass else 15.0
	var effective_radius: float = 1.90 if is_receiving_pass else dribble_control_radius
	var max_ctrl_height: float = 1.45 if is_receiving_pass else 1.25

	var just_started_dribble: bool = false
	if ball_pos.y > max_ctrl_height:
		is_dribbling = false
		is_ball_controlled = false
		return

	if not is_dribbling:
		if (dist_to_ball <= effective_radius or is_colliding_with_ball) and ball_speed <= max_allowed_speed and kick_cooldown <= 0.0 and not _is_rival_near_ball(ball_pos, 0.8):
			if dot >= -0.25 or dist_to_ball <= 0.45 or is_receiving_pass or (is_moving and dot < 0.0):
				is_dribbling = true
				just_started_dribble = true
				if is_receiving_pass:
					# Amortiguar inmediatamente su velocidad horizontal y vertical para evitar rebotes
					ball_ref.linear_velocity.x *= 0.22
					ball_ref.linear_velocity.z *= 0.22
					ball_ref.linear_velocity.y = min(ball_ref.linear_velocity.y, 0.0)
					# Colocarlo suavemente delante de los pies de Ryu sin que rebote contra su colisión física
					var front_pos: Vector3 = player_pos + facing_direction * 0.75
					front_pos.y = clamp(ball_ref.global_transform.origin.y, 0.25, 0.45)
					ball_ref.global_transform.origin = front_pos
					ball_pos = front_pos
					if expecting_pass or pass_receive_timer > 0.0:
						add_fury(6.0 * fury_gain_mult)
					expecting_pass = false
					pass_receive_timer = 0.0
	else:
		if dist_to_ball > 1.85 or kick_cooldown > 0.0:
			is_dribbling = false

	if is_dribbling:
		is_ball_controlled = true

		# 2. Distancia objetivo:
		# Conducción en Corto con L presionado (0.65 m), sprint (1.45 m) o caminar normal (1.0 m)
		var is_holding_l: bool = Input.is_action_pressed("psp_l") or Input.is_key_pressed(KEY_Q) or Input.is_joy_button_pressed(0, JOY_BUTTON_4)
		var target_dist: float = 1.0
		var is_running_forward: bool = is_moving and (velocity.dot(facing_direction) >= -0.1 or velocity.length_squared() < 0.5)
		if is_holding_l:
			target_dist = 0.65
		elif is_running_forward and dot < 0.35:
			target_dist = 1.25 if is_sprinting else 1.0
		elif dot < 0.2:
			target_dist = 0.70
		elif is_sprinting:
			target_dist = 1.45
		else:
			target_dist = 1.0

		var right_vec: Vector3 = facing_direction.cross(Vector3.UP)
		right_vec = right_vec.normalized() if right_vec.length_squared() > 0.001 else Vector3(1.0, 0.0, 0.0)
		var target_pos: Vector3 = player_pos + facing_direction * target_dist + right_vec * 0.24
		var to_target: Vector3 = target_pos - ball_pos
		to_target.y = 0.0

		# Adelantar suavemente hacia el frente con impulso si inicia la conducción o si el balón quedó detrás corriendo al frente
		var should_nudge_forward: bool = (just_started_dribble and (dot < 0.0 or is_moving)) or (is_running_forward and dot < 0.0)
		if should_nudge_forward:
			var forward_dir: Vector3 = to_target.normalized()
			if forward_dir.length_squared() > 0.01:
				var push_force: float = clamp(to_target.length() * 1.5, 0.8, 2.5)
				ball_ref.apply_central_impulse(forward_dir * push_force)

		var vel_carry: Vector3 = velocity * 0.85 if is_moving else Vector3.ZERO
		var target_vel: Vector3 = to_target * 10.0 + vel_carry

		# 3. Limitar (clamp) la velocidad máxima de corrección del balón en X/Z
		# a max_dribble_speed = max(current_speed * 1.35, 12.5) para que al girar 180° el balón orbite,
		# y max_dribble_speed = max(current_speed * 1.85, 16.0) mientras dot < 0.35 para adelantar rápidamente
		var player_speed: float = velocity.length()
		var max_dribble_speed: float = max(player_speed * 1.35, 12.5)
		if dot < 0.35 and (is_running_forward or just_started_dribble):
			max_dribble_speed = max(player_speed * 1.85, 16.0)

		var target_h_speed: float = Vector2(target_vel.x, target_vel.z).length()
		if target_h_speed > max_dribble_speed and target_h_speed > 0.001:
			var scale_factor = max_dribble_speed / target_h_speed
			target_vel.x *= scale_factor
			target_vel.z *= scale_factor

		var lerp_weight: float = clamp((20.0 if dot < 0.35 else 14.0) * delta, 0.0, 1.0)
		ball_ref.linear_velocity.x = lerp(ball_ref.linear_velocity.x, target_vel.x, lerp_weight)
		ball_ref.linear_velocity.z = lerp(ball_ref.linear_velocity.z, target_vel.z, lerp_weight)

		# Clamping de la velocidad horizontal del RigidBody
		var ball_h_speed: float = Vector2(ball_ref.linear_velocity.x, ball_ref.linear_velocity.z).length()
		if ball_h_speed > max_dribble_speed and ball_h_speed > 0.001:
			var scale_b = max_dribble_speed / ball_h_speed
			ball_ref.linear_velocity.x *= scale_b
			ball_ref.linear_velocity.z *= scale_b

		# Actualizar velocidad angular acorde al desplazamiento de rodadura
		var ball_radius: float = 0.25
		ball_ref.angular_velocity = Vector3(
			ball_ref.linear_velocity.z / ball_radius,
			0.0,
			-ball_ref.linear_velocity.x / ball_radius
		)

		# Cargar Furia al conducir en movimiento
		if is_moving:
			add_fury(5.0 * delta * fury_gain_mult)
	else:
		is_ball_controlled = false

func _is_ball_controlled() -> bool:
	if kick_cooldown > 0.0:
		return false
	if is_dribbling:
		return true
	if is_ball_controlled:
		return true
	if not ball_ref or not is_instance_valid(ball_ref):
		return false
	var dist = translation.distance_to(ball_ref.translation)
	var is_receiving_pass: bool = (expecting_pass or pass_receive_timer > 0.0)
	var max_spd: float = 26.0 if is_receiving_pass else 15.0
	var rad: float = 1.85 if is_receiving_pass else dribble_control_radius
	if dist > rad or ball_ref.linear_velocity.length() > max_spd:
		return false
	var to_ball = ball_ref.global_transform.origin - global_transform.origin
	to_ball.y = 0.0
	var dot = facing_direction.dot(to_ball.normalized()) if dist > 0.001 else 1.0
	return (dot >= -0.25 or dist <= 0.45 or is_receiving_pass)

func _execute_knock_on() -> void:
	if not ball_ref or not is_instance_valid(ball_ref):
		return

	var knock_dir = facing_direction.normalized()
	var knock_speed: float = 17.5
	ball_ref.linear_velocity = Vector3(knock_dir.x * knock_speed, 0.06, knock_dir.z * knock_speed)
	_trigger_pitch_action("futbol_pase_correr", 0.28, 1.25)
	_trigger_camera_juice(0.14, 1.5)
	_spawn_impact_ring(ball_ref.global_transform.origin, Color(0.25, 0.90, 1.0, 0.80), 0.32, 1.25, 0.22)
	var ball_radius: float = 0.25
	ball_ref.angular_velocity = Vector3(
		knock_dir.z * knock_speed / ball_radius,
		0.0,
		-knock_dir.x * knock_speed / ball_radius
	)

	kick_cooldown = 0.38
	is_dribbling = false
	is_ball_controlled = false
	knock_on_boost_timer = 0.45
	drain_stamina(10.0)
	add_fury(14.0 * fury_gain_mult)
	print("[Player] ¡Autopase largo (Knock-on) con doble toque en W / R1! Velocidad: ", knock_speed, " | Boost activo")

func _get_control_scheme() -> int:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("get_control_scheme"):
		return gs.get_control_scheme()
	return 0 # 0 = FIFA_CLASSIC, 1 = PES_ALTERNATIVE

func _handle_ppsspp_actions(delta: float) -> void:
	var scheme = _get_control_scheme()
	var gs = get_node_or_null("/root/GameSettings")
	var btn_cross = gs.get_button_cross(0) if (gs and gs.has_method("get_button_cross")) else JOY_BUTTON_0
	var btn_circle = gs.get_button_circle(0) if (gs and gs.has_method("get_button_circle")) else JOY_BUTTON_1
	var btn_square = gs.get_button_square(0) if (gs and gs.has_method("get_button_square")) else JOY_BUTTON_2
	var btn_triangle = gs.get_button_triangle(0) if (gs and gs.has_method("get_button_triangle")) else JOY_BUTTON_3

	# --- 1. Botón X (Cruz): Pase Corto sensible a carga (con balón) / Robo-Entrada inmediato (sin balón) -> Tecla Z | X (PS) / A (Xbox) ---
	var cur_btn_cross = Input.is_action_pressed("psp_cross") or Input.is_key_pressed(KEY_Z) or Input.is_joy_button_pressed(0, btn_cross)
	var cross_just_pressed: bool = cur_btn_cross and not prev_btn_cross
	if is_charging_pass:
		if cur_btn_cross:
			pass_charge = min(1.0, pass_charge + pass_charge_speed * delta)
			if pass_charge >= 1.0:
				_pass_full_hold_timer += delta
				if _pass_full_hold_timer >= 0.16:
					_execute_short_pass(pass_charge)
					is_charging_pass = false
					pass_charge = 0.0
					_pass_full_hold_timer = 0.0
			else:
				_pass_full_hold_timer = 0.0
		else:
			_execute_short_pass(pass_charge)
			is_charging_pass = false
			pass_charge = 0.0
			_pass_full_hold_timer = 0.0
	elif cross_just_pressed:
		if (is_dribbling or is_ball_controlled or _can_kick_ball()) and not is_charging and not is_charging_lob and not is_charging_through:
			is_charging_pass = true
			pass_charge = min(1.0, pass_charge_speed * delta)
			_pass_full_hold_timer = 0.0
		elif not (is_dribbling or is_ball_controlled):
			_execute_tackle()
	prev_btn_cross = cur_btn_cross

	# --- 2. Botón Δ (Triángulo): Pase en profundidad sensible a carga -> Tecla S | Δ (PS) / Y (Xbox) ---
	var cur_btn_triangle = Input.is_action_pressed("psp_triangle") or Input.is_key_pressed(KEY_S) or Input.is_joy_button_pressed(0, btn_triangle)
	if cur_btn_triangle and not is_charging and not is_charging_lob and not is_charging_pass and (is_charging_through or _can_kick_ball()):
		is_charging_through = true
		through_charge = min(1.0, through_charge + through_charge_speed * delta)
		if through_charge >= 1.0:
			_through_full_hold_timer += delta
			if _through_full_hold_timer >= 0.16:
				_execute_through_pass(through_charge)
				is_charging_through = false
				through_charge = 0.0
				_through_full_hold_timer = 0.0
		else:
			_through_full_hold_timer = 0.0
	elif is_charging_through:
		_execute_through_pass(through_charge)
		is_charging_through = false
		through_charge = 0.0
		_through_full_hold_timer = 0.0
	prev_btn_triangle = cur_btn_triangle

	# --- 3. Botón O (Círculo): Tecla X | O (PS) / B (Xbox) ---
	var raw_circle_pressed = Input.is_action_pressed("psp_circle") or Input.is_key_pressed(KEY_X) or Input.is_joy_button_pressed(0, btn_circle)

	# --- 4. Botón □ (Cuadrado): Tecla A | □ (PS) / X (Xbox) ---
	var raw_square_pressed = Input.is_action_pressed("psp_square") or Input.is_key_pressed(KEY_A) or Input.is_joy_button_pressed(0, btn_square)
	
	# --- Comprobación de Tiro Especial (Gekitotsu Shot: L + Disparo con Furia 100%) ---
	var cur_btn_l: bool = Input.is_action_pressed("psp_l") or Input.is_key_pressed(KEY_Q) or Input.is_joy_button_pressed(0, JOY_BUTTON_4)
	if cur_btn_l and fury >= 100.0 and _can_kick_ball():
		var special_triggered: bool = false
		if scheme == 0:
			# FIFA Clásico: Disparo es Círculo
			if raw_circle_pressed and not prev_btn_circle:
				special_triggered = true
		else:
			# PES Alternativo: Disparo es Cuadrado
			if raw_square_pressed and not prev_btn_square:
				special_triggered = true

		if special_triggered:
			is_charging = false
			shot_charge = 0.0
			is_charging_pass = false
			pass_charge = 0.0
			_pass_full_hold_timer = 0.0
			is_charging_through = false
			through_charge = 0.0
			_through_full_hold_timer = 0.0
			is_charging_lob = false
			lob_charge = 0.0
			_lob_full_hold_timer = 0.0
			prev_btn_circle = raw_circle_pressed
			prev_btn_square = raw_square_pressed
			_execute_special_shot()
			return

	var shoot_pressed: bool = false
	var lob_down: bool = false

	if scheme == 0:
		# Clásico (FIFA): Círculo = Disparo | Cuadrado = Centro / Pase bombeado
		shoot_pressed = raw_circle_pressed
		lob_down = raw_square_pressed
	else:
		# Alternativo (PES / PPSSPP): Cuadrado = Disparo | Círculo = Centro / Pase bombeado
		shoot_pressed = raw_square_pressed
		lob_down = raw_circle_pressed

	prev_btn_circle = raw_circle_pressed
	prev_btn_square = raw_square_pressed

	# Ejecutar centro / pase bombeado sensible al tiempo de pulsación (tap = corto/tenso, mantener = largo/bombeado)
	if lob_down and not is_charging and not is_charging_pass and not is_charging_through:
		is_charging_lob = true
		lob_charge = min(1.0, lob_charge + lob_charge_speed * delta)
		if lob_charge >= 1.0:
			_lob_full_hold_timer += delta
			if _lob_full_hold_timer >= 0.16:
				_execute_lob_pass(lob_charge)
				is_charging_lob = false
				lob_charge = 0.0
				_lob_full_hold_timer = 0.0
		else:
			_lob_full_hold_timer = 0.0
	elif is_charging_lob:
		_execute_lob_pass(lob_charge)
		is_charging_lob = false
		lob_charge = 0.0
		_lob_full_hold_timer = 0.0

	# Ejecutar disparo / remate con carga progresiva sensible al tiempo de pulsación
	if shoot_pressed and not is_charging_pass and not is_charging_through:
		is_charging = true
		shot_charge = min(1.0, shot_charge + charge_speed * delta)
	else:
		if is_charging:
			_execute_kick()
			is_charging = false
			shot_charge = 0.0

func _get_action_direction() -> Vector3:
	var dir = Vector3(facing_direction.x, 0.0, facing_direction.z)
	if dir.length_squared() < 0.001:
		dir = Vector3(0.0, 0.0, -1.0)
	else:
		dir = dir.normalized()
	if manual_aim_mode:
		return dir

	if not ball_ref or not is_instance_valid(ball_ref):
		return dir

	# Mantener dirección pura de la mirada/movimiento sin desviar hacia la posición lateral del balón
	if velocity.length_squared() > 1.0:
		var vel_xz = Vector3(velocity.x, 0.0, velocity.z)
		if vel_xz.length_squared() > 0.01:
			dir = (dir * 0.72 + vel_xz.normalized() * 0.28).normalized()

	return dir

func _can_kick_ball() -> bool:
	if not ball_ref or not is_instance_valid(ball_ref):
		return false
	var ball_pos = ball_ref.global_transform.origin
	if ball_pos.y > 1.85:
		return false
	var my_pos = global_transform.origin
	var dist_xz = Vector2(ball_pos.x - my_pos.x, ball_pos.z - my_pos.z).length()
	return is_colliding_with_ball or is_ball_in_kick_area or dist_xz <= kick_reach or is_dribbling or is_ball_controlled

# --- Acción Defensiva: Robo / Entrada (Tackle) — Botón Cruz sin posesión ---
func _execute_tackle() -> void:
	if tackle_cooldown > 0.0:
		return
	_resolve_ball_reference()
	if not ball_ref or not is_instance_valid(ball_ref):
		return

	var my_pos: Vector3 = global_transform.origin
	var ball_pos: Vector3 = ball_ref.global_transform.origin
	var dist_to_ball: float = my_pos.distance_to(ball_pos)

	# Buscar si hay un rival cercano al balón (radio 1.8 m)
	var tree = get_tree()
	if not tree:
		return
	var rivals_found = tree.get_nodes_in_group("opponents")
	var carrier = null
	for r in rivals_found:
		if r is Spatial and is_instance_valid(r):
			var r_pos = r.global_transform.origin
			r_pos.y = ball_pos.y
			if ball_pos.distance_to(r_pos) <= 1.8:
				carrier = r
				break

	# Si no hay rival portador, buscar también en footballai opponents
	if not carrier:
		var opp_groups = tree.get_nodes_in_group("opponents")
		for o in opp_groups:
			if "has_ball" in o and o.has_ball:
				var o_pos = o.global_transform.origin
				o_pos.y = my_pos.y
				if my_pos.distance_to(o_pos) <= 1.8:
					carrier = o
					break

	if carrier and my_pos.distance_to(carrier.global_transform.origin) <= 1.8:
		# Verificar entrada imprudente por detrás con regla de falta y cono arbitral
		if "facing_direction" in carrier and facing_direction.dot(carrier.facing_direction) > 0.7 and randf() < 0.25:
			var rules = _find_match_rules()
			if rules and rules.has_method("report_foul"):
				var sev: float = 1.0 if randf() < 0.35 else 0.6
				var foul_res = rules.report_foul(self, carrier, my_pos, sev, true)
				if foul_res.get("called", false):
					tackle_cooldown = 0.65
					return

		# Robo exitoso: quitar el balón al rival
		if "has_ball" in carrier:
			carrier.has_ball = false
		if "is_dribbling" in carrier:
			carrier.is_dribbling = false
		if "possession_cooldown" in carrier:
			carrier.possession_cooldown = 0.65
		# Tomar posesión
		is_dribbling = true
		is_ball_controlled = true
		kick_cooldown = 0.0
		tackle_cooldown = 0.45
		_record_player_touch()
		add_fury(8.0 * fury_gain_mult)
		_trigger_camera_juice(0.22, 1.8)
		_spawn_impact_ring(my_pos, Color(0.25, 0.95, 0.65, 0.90), 0.35, 1.65, 0.26)
		var am_tk = get_node_or_null("/root/AudioManager")
		if am_tk:
			if am_tk.has_method("play_sfx_var"):
				am_tk.play_sfx_var(["slide_tackle_1", "slide_tackle_2"], true, 0.90, 1.12, 3.0)
			if am_tk.has_method("play_sfx"):
				am_tk.play_sfx("player_collide_1", true, 0.90, 1.12, 1.0)
		print("[Player] ¡ENTRADA / ROBO exitoso! Balón recuperado (Tackle). +8 Furia.")
	elif dist_to_ball <= 1.8 and ball_ref.linear_velocity.length() < 18.0:
		# Balón suelto cerca: tomar control directo
		is_dribbling = true
		is_ball_controlled = true
		kick_cooldown = 0.0
		tackle_cooldown = 0.45
		_record_player_touch()
		add_fury(8.0 * fury_gain_mult)
		_trigger_camera_juice(0.16, 1.2)
		_spawn_impact_ring(my_pos, Color(0.25, 0.95, 0.65, 0.85), 0.32, 1.40, 0.22)
		print("[Player] Balón suelto controlado con entrada. +8 Furia.")
	else:
		# Entrada fallida
		tackle_cooldown = 0.45
		print("[Player] Entrada fallida: sin rival ni balón en rango de 1.8 m.")

# --- Herramienta de Pruebas en Cancha: Congelar / Frenar Rivales y Compañero ---
func _toggle_opponents_freeze(pulse: bool = false) -> void:
	var tree = get_tree()
	if not tree:
		return
	var opponents = tree.get_nodes_in_group("opponents")
	var teammates = tree.get_nodes_in_group("teammates")
	var target_nodes = []
	for opp in opponents:
		target_nodes.append(opp)
	for team in teammates:
		if team != self:
			target_nodes.append(team)

	if pulse:
		opponents_frozen = true
		for actor in target_nodes:
			if "role" in actor and actor.role == "goalkeeper":
				continue
			if actor.has_method("set_test_freeze"):
				actor.set_test_freeze(true, 1.5)
			elif "is_frozen_for_test" in actor:
				actor.is_frozen_for_test = true
				if "test_freeze_timer" in actor:
					actor.test_freeze_timer = 1.5
		print("[Test F] Rivales y Compañero FRENADOS por pulso (1.5s)")
	else:
		opponents_frozen = not opponents_frozen
		for actor in target_nodes:
			if "role" in actor and actor.role == "goalkeeper":
				continue
			if actor.has_method("set_test_freeze"):
				actor.set_test_freeze(opponents_frozen, 0.0)
			elif "is_frozen_for_test" in actor:
				actor.is_frozen_for_test = opponents_frozen
				if "test_freeze_timer" in actor:
					actor.test_freeze_timer = 0.0
		if opponents_frozen:
			print("[Test F] Rivales y Compañero FRENADOS para pruebas")
		else:
			print("[Test F] Rivales y Compañero ACTIVOS")

# --- Asistencia Inteligente de Pase Hacia Compañeros Aliados (sensible a carga y línea limpia) ---
func _compute_player_pass_lane_risk(from_pos: Vector3, to_pos: Vector3, opp_nodes: Array) -> float:
	var a := Vector2(from_pos.x, from_pos.z)
	var b := Vector2(to_pos.x, to_pos.z)
	var ab := b - a
	var ab_len_sq: float = ab.length_squared()
	if ab_len_sq < 0.01:
		return 0.0
	var risk: float = 0.0
	var min_rec_opp: float = 99.0
	for opp in opp_nodes:
		if not (opp is Spatial) or not is_instance_valid(opp):
			continue
		if "is_sent_off" in opp and opp.is_sent_off:
			continue
		var op: Vector3 = opp.global_transform.origin
		var p := Vector2(op.x, op.z)
		var rec_d: float = p.distance_to(b)
		if rec_d < min_rec_opp:
			min_rec_opp = rec_d
		var t: float = clamp((p - a).dot(ab) / ab_len_sq, 0.0, 1.0)
		if t > 0.08 and t < 0.94:
			var perp_d: float = p.distance_to(a + ab * t)
			if perp_d < 1.55:
				risk += 1.15
			elif perp_d < 2.8:
				risk += (2.8 - perp_d) * 0.42
	if min_rec_opp < 2.0:
		risk += 0.65
	elif min_rec_opp < 3.6:
		risk += (3.6 - min_rec_opp) * 0.20
	return risk

func _compute_rival_offside_z_for_player() -> float:
	var tree = get_tree()
	if not tree:
		return -48.0
	var z_list: Array = []
	for opp in tree.get_nodes_in_group("opponents"):
		if opp is Spatial and is_instance_valid(opp) and not ("is_sent_off" in opp and opp.is_sent_off):
			z_list.append(opp.global_transform.origin.z)
	for gk in tree.get_nodes_in_group("goalkeepers"):
		if gk is Spatial and is_instance_valid(gk) and "is_player_team" in gk and not gk.is_player_team:
			z_list.append(gk.global_transform.origin.z)
	if z_list.size() < 2:
		return -48.0
	z_list.sort()
	return z_list[1]

func _find_assisted_teammate(base_dir: Vector3, charge: float = 0.0, pass_type: String = "short") -> Dictionary:
	if manual_aim_mode:
		return {}

	var tree = get_tree()
	if not tree:
		return {}

	var ch: float = clamp(charge, 0.0, 1.0)
	var ideal_dist: float = lerp(8.5, 29.0, ch)
	var max_range: float = 38.0
	if pass_type == "through":
		ideal_dist = lerp(12.0, 34.0, ch)
		max_range = 42.0
	elif pass_type == "lob":
		ideal_dist = lerp(14.0, 38.0, ch)
		max_range = 46.0

	var teammates = tree.get_nodes_in_group("teammates")
	var opponents = tree.get_nodes_in_group("opponents")
	var offside_z: float = _compute_rival_offside_z_for_player()
	var best_teammate = null
	var best_score: float = -999.0
	var best_dist: float = 0.0
	var best_dir: Vector3 = Vector3.ZERO
	var my_pos: Vector3 = global_transform.origin
	var b_z: float = ball_ref.global_transform.origin.z if (ball_ref and is_instance_valid(ball_ref)) else my_pos.z

	for t in teammates:
		if t == self or not (t is Spatial) or not is_instance_valid(t):
			continue
		if not t.visible:
			continue
		if "is_sent_off" in t and t.is_sent_off:
			continue
		var t_pos: Vector3 = t.global_transform.origin
		var to_t: Vector3 = t_pos - my_pos
		to_t.y = 0.0
		var dist: float = to_t.length()
		if dist < 0.5 or dist > max_range:
			continue
		var dir_to_t: Vector3 = to_t.normalized()
		var dot: float = base_dir.dot(dir_to_t)
		if dot < 0.48:
			continue

		var role_penalty: float = 0.6 if ("role" in t and t.role == "goalkeeper") else 0.0
		# Distancia ideal según tiempo de pulsación (tap = compañero cercano, mantener = compañero lejano)
		var dist_fit_penalty: float = (abs(dist - ideal_dist) / 26.0) * (0.95 if ch > 0.08 else 0.55)
		# Seguridad de línea de pase (evitar pasar a un compañero tapado si hay otro libre en ángulo similar)
		var lane_risk: float = _compute_player_pass_lane_risk(my_pos, t_pos, opponents)
		var risk_penalty: float = lane_risk * (0.18 if pass_type == "lob" else 0.42)
		# Penalización suave por fuera de juego claro
		var offside_penalty: float = 0.45 if (t_pos.z < -0.2 and t_pos.z < b_z - 0.2 and t_pos.z < offside_z - 0.15) else 0.0
		# Bonus de desmarque ofensivo para pases al hueco
		var run_bonus: float = 0.0
		if pass_type == "through" and "velocity" in t and t.velocity.length_squared() > 1.0:
			var vel_dir := Vector3(t.velocity.x, 0.0, t.velocity.z).normalized()
			run_bonus = clamp(vel_dir.dot(Vector3(0.0, 0.0, -1.0)), 0.0, 1.0) * 0.28

		var score: float = dot * 2.35 - dist_fit_penalty - risk_penalty - role_penalty - offside_penalty + run_bonus
		if score > best_score:
			best_score = score
			best_teammate = t
			best_dist = dist
			best_dir = dir_to_t

	if best_teammate != null:
		return {
			"node": best_teammate,
			"dist": best_dist,
			"dir": best_dir
		}
	return {}

func _get_assisted_pass_vector(base_dir: Vector3, pass_type: String, charge: float = 0.0) -> Dictionary:
	var ch: float = clamp(charge, 0.0, 1.0)
	var assist_info = _find_assisted_teammate(base_dir, ch, pass_type)
	var final_dir: Vector3 = base_dir
	var dist: float = 0.0
	var has_assist: bool = false
	var target_node = null

	if not assist_info.empty():
		has_assist = true
		dist = assist_info["dist"]
		target_node = assist_info["node"]
		var target_pos: Vector3 = target_node.global_transform.origin
		var target_dir: Vector3 = assist_info["dir"]
		var aim_point: Vector3 = target_pos

		if pass_type == "through":
			var lead_mult: float = lerp(0.80, 1.55, ch)
			var lead_offset: Vector3 = Vector3(0, 0, -3.5 * lead_mult)
			if "velocity" in target_node and target_node.velocity.length_squared() > 1.0:
				lead_offset = target_node.velocity.normalized() * clamp(target_node.velocity.length() * 0.55 * lead_mult, 2.6, 8.2)
			elif "facing_direction" in target_node and target_node.facing_direction.length_squared() > 0.01:
				lead_offset = target_node.facing_direction.normalized() * (3.6 * lead_mult)
			var lead_pos: Vector3 = target_pos + lead_offset
			lead_pos.x = clamp(lead_pos.x, -field_half_x + 1.5, field_half_x - 1.5)
			lead_pos.z = clamp(lead_pos.z, -field_half_z + 1.5, field_half_z - 1.5)
			aim_point = lead_pos
			var to_lead: Vector3 = lead_pos - global_transform.origin
			to_lead.y = 0.0
			if to_lead.length() > 0.5:
				target_dir = to_lead.normalized()
				dist = to_lead.length()
		elif pass_type == "short" and "velocity" in target_node and target_node.velocity.length_squared() > 0.4:
			var est_spd: float = clamp(dist * 0.85 + 6.8, 10.5, 22.0)
			var lead_t: float = clamp((dist / est_spd) * lerp(0.42, 0.62, ch), 0.14, 0.72)
			var s_lead: Vector3 = target_pos + Vector3(target_node.velocity.x, 0.0, target_node.velocity.z) * lead_t
			s_lead.x = clamp(s_lead.x, -field_half_x + 1.5, field_half_x - 1.5)
			s_lead.z = clamp(s_lead.z, -field_half_z + 1.5, field_half_z - 1.5)
			aim_point = s_lead
			var to_s: Vector3 = s_lead - global_transform.origin
			to_s.y = 0.0
			if to_s.length() > 0.5:
				target_dir = to_s.normalized()
				dist = to_s.length()
		elif pass_type == "lob":
			var lob_lead: Vector3 = target_pos
			if "velocity" in target_node and target_node.velocity.length_squared() > 0.5:
				lob_lead += target_node.velocity.normalized() * clamp(target_node.velocity.length() * lerp(0.32, 0.55, ch), 1.0, 4.2)
			aim_point = lob_lead
			var to_l: Vector3 = lob_lead - global_transform.origin
			to_l.y = 0.0
			if to_l.length() > 0.5:
				target_dir = to_l.normalized()
				dist = to_l.length()

		# Máxima precisión hacia el compañero/espacio elegido
		var assist_weight: float = 0.98 if pass_type == "short" else 0.95
		final_dir = (base_dir * (1.0 - assist_weight) + target_dir * assist_weight).normalized()

		return {
			"dir": final_dir,
			"dist": dist,
			"assisted": has_assist,
			"node": target_node,
			"target_pos": aim_point
		}

	return {
		"dir": final_dir,
		"dist": dist,
		"assisted": has_assist,
		"node": target_node
	}

func _align_ball_to_dominant_foot(kick_dir: Vector3, forward_dist: float = 0.78) -> void:
	if not ball_ref or not is_instance_valid(ball_ref):
		return
	var fdir = Vector3(kick_dir.x, 0.0, kick_dir.z)
	if fdir.length_squared() > 0.001:
		fdir = fdir.normalized()
	else:
		fdir = Vector3(facing_direction.x, 0.0, facing_direction.z).normalized()
	if fdir.length_squared() < 0.001:
		fdir = Vector3(0.0, 0.0, -1.0)
	var right_vec: Vector3 = fdir.cross(Vector3.UP)
	right_vec = right_vec.normalized() if right_vec.length_squared() > 0.001 else Vector3(1.0, 0.0, 0.0)
	ball_ref.global_transform.origin = Vector3(
		global_transform.origin.x + fdir.x * forward_dist + right_vec.x * 0.26,
		max(ball_ref.global_transform.origin.y, 0.25),
		global_transform.origin.z + fdir.z * forward_dist + right_vec.z * 0.26
	)

func _pick_motion_anim(quiet_anim: String, run_anim: String) -> String:
	var hspd: float = Vector2(velocity.x, velocity.z).length()
	return run_anim if hspd > 2.2 else quiet_anim

# --- Botón X: Pase Corto Raso (sensible a duración de pulsación igual que el chute) ---
func _execute_short_pass(charge_override: float = -1.0) -> void:
	if not _can_kick_ball():
		return

	var ch: float = clamp(pass_charge if charge_override < 0.0 else charge_override, 0.0, 1.0)
	var base_dir = _get_action_direction()
	var assist_data = _get_assisted_pass_vector(base_dir, "short", ch)
	var pass_dir: Vector3 = assist_data["dir"]
	if not assist_data["assisted"]:
		var fdir = Vector3(facing_direction.x, 0.0, facing_direction.z)
		pass_dir = fdir.normalized() if fdir.length_squared() > 0.001 else base_dir
	_align_ball_to_dominant_foot(pass_dir, 0.78)

	var base_manual_spd: float = clamp(fallback_pass_force, 8.5, 12.5)
	var pass_speed: float = lerp(base_manual_spd, 22.5, ch)
	if assist_data["assisted"]:
		var dist_exact: float = assist_data["dist"]
		if assist_data.has("target_pos"):
			var to_exact: Vector3 = assist_data["target_pos"] - ball_ref.global_transform.origin
			to_exact.y = 0.0
			if to_exact.length_squared() > 0.04:
				pass_dir = to_exact.normalized()
				dist_exact = to_exact.length()
		var assisted_spd: float = clamp(dist_exact * 0.82 + 6.4, 9.5, 21.0)
		pass_speed = clamp(lerp(assisted_spd * 0.88, max(assisted_spd * 1.18, 22.0), ch), 9.5, 23.5)

	var pass_impulse: Vector3 = Vector3(pass_dir.x * pass_speed, 0.12 + ch * 0.14, pass_dir.z * pass_speed)

	var target_node = assist_data.get("node", null)
	if target_node and is_instance_valid(target_node):
		var rules = _find_match_rules()
		if rules and rules.has_method("check_offside"):
			rules.check_offside(self, target_node, ball_ref.global_transform.origin)
		if target_node.has_method("on_incoming_pass"):
			target_node.on_incoming_pass()

	var is_aerial_pass: bool = (ball_ref.global_transform.origin.y >= 1.15)
	ball_ref.linear_velocity = pass_impulse
	ball_ref.angular_velocity = Vector3.ZERO
	var am_p = get_node_or_null("/root/AudioManager")
	if am_p and am_p.has_method("play_football_kick"):
		am_p.play_football_kick("header" if is_aerial_pass else "soft", true)
	_trigger_pitch_action("futbol_cabezazo" if is_aerial_pass else _pick_motion_anim("futbol_pase_quieto", "futbol_pase_correr"), 0.50 if is_aerial_pass else 0.38, 1.25 if is_aerial_pass else 1.15)
	_trigger_camera_juice(0.10 + ch * 0.12, 0.7 + ch * 0.9)
	_spawn_impact_ring(ball_ref.global_transform.origin, Color(0.25, 0.90, 1.0, 0.85), 0.32, 1.25 + ch * 0.45, 0.24)
	if ch >= 0.45:
		_spawn_ball_shot_trail(0.22 + ch * 0.10, Color(0.25, 0.90, 1.0, 0.65))
	_record_player_touch()
	drain_stamina(3.5 + ch * 4.5)
	add_fury(8.0 * fury_gain_mult)
	kick_cooldown = 0.25
	is_dribbling = false
	is_ball_controlled = false
	emit_signal("training_pass_executed", bool(assist_data["assisted"]))
	print("[PPSSPP] Botón X (Cruz): Pase corto (carga %.0f%%) -> %s (Asistido: %s)" % [ch * 100.0, str(pass_impulse), str(assist_data["assisted"])])

# --- Botón O / □: Centro / Pase Bombeado (sensible a duración de pulsación) ---
func _execute_lob_pass(charge_override: float = -1.0) -> void:
	if not _can_kick_ball():
		return

	var ch: float = clamp(lob_charge if charge_override < 0.0 else charge_override, 0.0, 1.0)
	var base_dir = _get_action_direction()
	var assist_data = _get_assisted_pass_vector(base_dir, "lob", ch)
	var pass_dir: Vector3 = assist_data["dir"]
	if not assist_data["assisted"]:
		var fdir = Vector3(facing_direction.x, 0.0, facing_direction.z)
		pass_dir = fdir.normalized() if fdir.length_squared() > 0.001 else base_dir
	_align_ball_to_dominant_foot(pass_dir, 0.84)

	# Tap rápido (ch bajo): centro corto/tenso; sostener (ch alto): centro largo y bombeado hacia el área
	var pass_speed: float = lerp(12.5, 23.5, ch)
	var lob_vy: float = lerp(3.0, 8.2, ch)
	if assist_data["assisted"]:
		var dist_exact: float = assist_data["dist"]
		if assist_data.has("target_pos"):
			var to_exact: Vector3 = assist_data["target_pos"] - ball_ref.global_transform.origin
			to_exact.y = 0.0
			if to_exact.length_squared() > 0.04:
				pass_dir = to_exact.normalized()
				dist_exact = to_exact.length()
		var assisted_spd: float = clamp(dist_exact * 0.72 + 6.2, 11.5, 21.0)
		pass_speed = clamp(lerp(assisted_spd * 0.88, max(assisted_spd * 1.18, 22.5), ch), 11.5, 24.5)
		lob_vy = clamp(lerp(3.2, clamp(6.6 + dist_exact * 0.07, 6.8, 8.4), ch), 3.0, 8.4)

	var lob_impulse: Vector3 = Vector3(pass_dir.x * pass_speed, lob_vy, pass_dir.z * pass_speed)

	var target_node = assist_data.get("node", null)
	if target_node and is_instance_valid(target_node):
		var rules = _find_match_rules()
		if rules and rules.has_method("check_offside"):
			rules.check_offside(self, target_node, ball_ref.global_transform.origin)
		if target_node.has_method("on_incoming_pass"):
			target_node.on_incoming_pass()

	var is_aerial_lob: bool = (ball_ref.global_transform.origin.y >= 1.15)
	ball_ref.linear_velocity = lob_impulse
	ball_ref.angular_velocity = Vector3(lob_impulse.z * 0.9, move_input_dir.x * 2.2, -lob_impulse.x * 0.9)
	var am_l = get_node_or_null("/root/AudioManager")
	if am_l and am_l.has_method("play_football_kick"):
		am_l.play_football_kick("header" if is_aerial_lob else "lofted", true)
	if ball_ref.has_method("set_spin"):
		var cross_spin: float = clamp(move_input_dir.x * (1.2 + ch * 2.4), -3.6, 3.6)
		ball_ref.set_spin(cross_spin, 0.0)
	_trigger_pitch_action("futbol_cabezazo" if is_aerial_lob else _pick_motion_anim("futbol_disparo_quieto", "futbol_disparo_correr"), 0.52 if is_aerial_lob else 0.44, 1.2 if is_aerial_lob else 1.1)
	_trigger_camera_juice(0.16 + ch * 0.14, 1.4 + ch * 1.4)
	_spawn_impact_ring(ball_ref.global_transform.origin, Color(0.95, 0.82, 0.28, 0.88), 0.35, 1.45 + ch * 0.45, 0.26)
	_spawn_ball_shot_trail(0.28 + ch * 0.12, Color(0.95, 0.85, 0.35, 0.75))
	_record_player_touch()
	drain_stamina(5.0 + ch * 5.0)
	add_fury(10.0 * fury_gain_mult)
	kick_cooldown = 0.28
	is_dribbling = false
	is_ball_controlled = false
	emit_signal("training_pass_executed", bool(assist_data["assisted"]))
	print("[PPSSPP] Centro / Pase bombeado (carga %.0f%%) -> %s (Asistido: %s)" % [ch * 100.0, str(lob_impulse), str(assist_data["assisted"])])

# --- Botón Δ: Pase en Profundidad / al Hueco (sensible a duración de pulsación igual que el chute) ---
func _execute_through_pass(charge_override: float = -1.0) -> void:
	if not _can_kick_ball():
		return

	var ch: float = clamp(through_charge if charge_override < 0.0 else charge_override, 0.0, 1.0)
	var base_dir = _get_action_direction()
	var assist_data = _get_assisted_pass_vector(base_dir, "through", ch)
	var pass_dir: Vector3 = assist_data["dir"]
	if not assist_data["assisted"]:
		var fdir = Vector3(facing_direction.x, 0.0, facing_direction.z)
		pass_dir = fdir.normalized() if fdir.length_squared() > 0.001 else base_dir
	_align_ball_to_dominant_foot(pass_dir, 0.80)

	var pass_speed: float = lerp(12.5, 25.0, ch)
	if assist_data["assisted"]:
		var dist_exact: float = assist_data["dist"]
		if assist_data.has("target_pos"):
			var to_exact: Vector3 = assist_data["target_pos"] - ball_ref.global_transform.origin
			to_exact.y = 0.0
			if to_exact.length_squared() > 0.04:
				pass_dir = to_exact.normalized()
				dist_exact = to_exact.length()
		var assisted_spd: float = clamp(dist_exact * 0.85 + 7.0, 11.5, 22.0)
		pass_speed = clamp(lerp(assisted_spd * 0.90, max(assisted_spd * 1.20, 24.0), ch), 11.5, 25.5)

	var through_impulse: Vector3 = Vector3(pass_dir.x * pass_speed, 0.22 + ch * 0.28, pass_dir.z * pass_speed)

	var target_node = assist_data.get("node", null)
	if target_node and is_instance_valid(target_node):
		var rules = _find_match_rules()
		if rules and rules.has_method("check_offside"):
			rules.check_offside(self, target_node, ball_ref.global_transform.origin)
		if target_node.has_method("on_incoming_pass"):
			target_node.on_incoming_pass()

	var is_aerial_through: bool = (ball_ref.global_transform.origin.y >= 1.15)
	ball_ref.linear_velocity = through_impulse
	ball_ref.angular_velocity = Vector3.ZERO
	var am_t = get_node_or_null("/root/AudioManager")
	if am_t and am_t.has_method("play_football_kick"):
		am_t.play_football_kick("header" if is_aerial_through else "hard", true)
	_trigger_pitch_action("futbol_cabezazo" if is_aerial_through else _pick_motion_anim("futbol_pase_quieto", "futbol_pase_correr"), 0.50 if is_aerial_through else 0.38, 1.25 if is_aerial_through else 1.15)
	_trigger_camera_juice(0.14 + ch * 0.14, 1.0 + ch * 1.2)
	_spawn_impact_ring(ball_ref.global_transform.origin, Color(0.35, 0.95, 0.70, 0.88), 0.32, 1.35 + ch * 0.50, 0.24)
	_spawn_ball_shot_trail(0.24 + ch * 0.14, Color(0.35, 0.95, 0.75, 0.72))
	_record_player_touch()
	drain_stamina(5.5 + ch * 5.5)
	add_fury(12.0 * fury_gain_mult)
	kick_cooldown = 0.25
	is_dribbling = false
	is_ball_controlled = false
	emit_signal("training_pass_executed", bool(assist_data["assisted"]))
	print("[PPSSPP] Botón Δ (Triángulo): Pase en profundidad (carga %.0f%%) -> %s (Asistido: %s)" % [ch * 100.0, str(through_impulse), str(assist_data["assisted"])])

# --- Botón □: Disparo / Remate a Portería ---
func _execute_kick() -> void:
	if not _can_kick_ball():
		return

	var kick_dir = _get_action_direction()
	var kick_impulse: Vector3 = _calculate_kick_vector(kick_dir, shot_charge)

	var is_aerial_shot: bool = (ball_ref.global_transform.origin.y >= 1.15)
	if not is_aerial_shot:
		_align_ball_to_dominant_foot(kick_dir, 0.82)
	ball_ref.linear_velocity = kick_impulse
	ball_ref.angular_velocity = Vector3(kick_impulse.z * 1.4, 2.5, -kick_impulse.x * 1.4)
	var am_k = get_node_or_null("/root/AudioManager")
	if am_k and am_k.has_method("play_football_kick"):
		am_k.play_football_kick("header" if is_aerial_shot else ("power" if shot_charge >= 0.35 else "hard"), true)
	if ball_ref.has_method("set_spin"):
		var subtle_spin: float = clamp(move_input_dir.x * 1.4, -1.8, 1.8)
		ball_ref.set_spin(subtle_spin, 1.2 if shot_charge >= 0.55 else 0.0)
	_trigger_pitch_action("futbol_cabezazo" if is_aerial_shot else _pick_motion_anim("futbol_disparo_quieto", "futbol_disparo_correr"), 0.54 if is_aerial_shot else 0.44, 1.2 if is_aerial_shot else 1.1)
	_trigger_camera_juice(0.22 + shot_charge * 0.26, 2.0 + shot_charge * 3.5)
	_spawn_impact_ring(ball_ref.global_transform.origin, Color(1.0, 0.65, 0.22, 0.92), 0.38, 1.85 + shot_charge * 0.65, 0.30)
	_spawn_ball_shot_trail(0.38, Color(1.0, 0.65, 0.20, 0.85))
	_record_player_touch()
	var stamina_cost = 8.0 + shot_charge * 14.0
	drain_stamina(stamina_cost)
	add_fury(12.0 * fury_gain_mult)
	kick_cooldown = 0.28
	is_dribbling = false
	is_ball_controlled = false
	print("[PPSSPP] Botón □ (Cuadrado): Disparo ejecutado -> Potencia: ", stepify(shot_charge * 100, 1), "% | Vector: ", kick_impulse)

# --- Tiro Especial ("Gekitotsu Shot" — Activado con L + Disparo) ---
func _execute_special_shot() -> void:
	if not _can_kick_ball():
		return

	fury = 0.0
	emit_signal("fury_changed", fury, max_fury)
	emit_signal("special_shot_executed")

	# Orientar hacia la portería rival (RivalGoalArea en Z negativo)
	var rival_goal = get_node_or_null("../RivalGoalArea")
	var target_goal_pos = Vector3(0.0, 0.6, -44.2)
	if rival_goal:
		target_goal_pos = rival_goal.global_transform.origin
		target_goal_pos.y = 0.6

	var to_goal = target_goal_pos - ball_ref.global_transform.origin
	var shot_dir = to_goal.normalized()
	if to_goal.length_squared() < 0.01:
		shot_dir = facing_direction.normalized()

	var shot_speed: float = 38.0 * kick_power_mult
	var special_impulse = Vector3(shot_dir.x * shot_speed, 2.8, shot_dir.z * shot_speed)

	_align_ball_to_dominant_foot(shot_dir, 0.84)
	ball_ref.linear_velocity = special_impulse
	ball_ref.apply_central_impulse(special_impulse)
	ball_ref.angular_velocity = Vector3(special_impulse.z * 1.8, 4.0, -special_impulse.x * 1.8)
	var am_sp = get_node_or_null("/root/AudioManager")
	if am_sp and am_sp.has_method("play_football_kick"):
		am_sp.play_football_kick("special", true)
	_trigger_pitch_action("futbol_tiro_especial", 0.65, 1.2)
	_record_player_touch()

	_flash_ball()
	_trigger_camera_juice(0.55, 6.0)
	_spawn_impact_ring(ball_ref.global_transform.origin, Color(1.0, 0.85, 0.20, 1.0), 0.45, 2.8, 0.38)
	_spawn_ball_shot_trail(0.55, Color(1.0, 0.82, 0.15, 0.95))
	drain_stamina(12.0)
	kick_cooldown = 0.35
	is_dribbling = false
	is_ball_controlled = false

	print("[Player] ¡¡¡GEKITOTSU SHOT (TIRO ESPECIAL) ACTIVADO CON L + DISPARO!!! Potencia: %.1f" % shot_speed)

func _flash_ball() -> void:
	if not ball_ref or not is_instance_valid(ball_ref):
		return
	var mesh_inst = ball_ref.get_node_or_null("MeshInstance")
	if mesh_inst and mesh_inst is MeshInstance:
		var mat = mesh_inst.get_surface_material(0)
		if mat and mat is SpatialMaterial:
			var orig_emission = mat.emission_enabled
			var orig_color = mat.emission
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.85, 0.2)
			if get_tree():
				yield(get_tree().create_timer(0.2), "timeout")
				if mat and is_instance_valid(mat):
					mat.emission_enabled = orig_emission
					mat.emission = orig_color

func _trigger_camera_juice(trauma: float, fov_impulse: float = 0.0) -> void:
	var tree = get_tree()
	if not tree:
		return
	var cams = tree.get_nodes_in_group("pitch_camera")
	for c in cams:
		if is_instance_valid(c) and c.has_method("add_trauma"):
			c.add_trauma(trauma, fov_impulse)
			return
	var vp = get_viewport()
	if vp:
		var cam = vp.get_camera()
		if cam and is_instance_valid(cam) and cam.has_method("add_trauma"):
			cam.add_trauma(trauma, fov_impulse)

func _spawn_impact_ring(pos: Vector3, col: Color, start_r: float = 0.35, end_r: float = 1.65, dur: float = 0.28) -> void:
	var host = get_parent()
	if not host or not is_inside_tree():
		return
	var ring = MeshInstance.new()
	var torus = TorusMesh.new()
	torus.inner_radius = 0.78
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 8
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_unshaded = true
	mat.albedo_color = col
	ring.material_override = mat
	ring.translation = Vector3(pos.x, 0.06, pos.z)
	ring.scale = Vector3(start_r, 0.35, start_r)
	host.add_child(ring)
	var tw = Tween.new()
	ring.add_child(tw)
	tw.interpolate_property(ring, "scale", Vector3(start_r, 0.35, start_r), Vector3(end_r, 0.15, end_r), dur, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	tw.interpolate_property(mat, "albedo_color", col, Color(col.r, col.g, col.b, 0.0), dur, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tw.connect("tween_all_completed", ring, "queue_free")
	tw.start()

func _spawn_ball_shot_trail(dur: float = 0.32, col: Color = Color(1.0, 0.72, 0.2, 0.75)) -> void:
	if not ball_ref or not is_instance_valid(ball_ref) or not is_inside_tree():
		return
	var p = CPUParticles.new()
	var smesh = SphereMesh.new()
	smesh.radius = 0.14
	smesh.height = 0.28
	smesh.radial_segments = 8
	smesh.rings = 4
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_unshaded = true
	mat.albedo_color = col
	smesh.material = mat
	p.mesh = smesh
	p.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	p.amount = 16
	p.lifetime = dur
	p.one_shot = true
	p.explosiveness = 0.15
	p.local_coords = false
	p.gravity = Vector3(0.0, -0.5, 0.0)
	p.initial_velocity = 1.2
	p.scale_amount = 1.0
	p.scale_amount_random = 0.3
	p.color = col
	p.emitting = true
	ball_ref.add_child(p)
	var t = Timer.new()
	t.wait_time = dur + 0.4
	t.one_shot = true
	t.autostart = true
	t.connect("timeout", p, "queue_free")
	p.add_child(t)

func get_predicted_velocity() -> Vector3:
	if move_input_dir.length_squared() > 0.01:
		var spd: float = max(expected_move_speed, Vector2(velocity.x, velocity.z).length())
		if spd < 0.5:
			spd = fallback_base_speed
		return move_input_dir * spd
	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	if hvel.length_squared() > 0.25:
		return hvel * 0.45
	return Vector3.ZERO

# --- Detección de Rivales y Compañeros para Posesión de Balón ---
func _is_rival_near_ball(ball_pos: Vector3, max_dist: float = 2.2) -> bool:
	var tree = get_tree()
	if not tree:
		return false
	var rival_groups = ["opponents", "rivals", "enemy"]
	for grp in rival_groups:
		var nodes = tree.get_nodes_in_group(grp)
		for node in nodes:
			if node is Spatial and is_instance_valid(node) and not node.is_queued_for_deletion():
				var n_pos = node.global_transform.origin
				n_pos.y = ball_pos.y
				if ball_pos.distance_to(n_pos) <= max_dist:
					return true
	return false

func _get_allied_teammate_near_ball(ball_pos: Vector3, max_dist: float = 4.5) -> Spatial:
	var tree = get_tree()
	if not tree:
		return null
	var ally_groups = ["teammates", "allies"]
	for grp in ally_groups:
		var nodes = tree.get_nodes_in_group(grp)
		for node in nodes:
			if node != self and node is Spatial and is_instance_valid(node) and not node.is_queued_for_deletion():
				if "role" in node and node.role == "goalkeeper":
					continue
				if "has_ball" in node and node.has_ball:
					return node as Spatial
				if "is_dribbling" in node and node.is_dribbling:
					return node as Spatial
				var n_pos = node.global_transform.origin
				n_pos.y = ball_pos.y
				if ball_pos.distance_to(n_pos) <= max_dist:
					return node as Spatial
	return null

# --- Botón L (Q / L1): Pedir el balón o Control Orientado ---
func _on_button_l_pressed() -> void:
	_resolve_ball_reference()
	if not ball_ref or not is_instance_valid(ball_ref):
		return

	var ball_pos: Vector3 = ball_ref.global_transform.origin
	var player_pos: Vector3 = global_transform.origin
	var to_player: Vector3 = ball_pos - player_pos
	to_player.y = 0.0
	var dist_to_player: float = to_player.length()

	# 1. Si existe algún rival a menos de 2.2 m del balón (el rival tiene posesión),
	# presionar L NO debe pasar ni atraer el balón hacia el jugador; ignora la petición.
	if _is_rival_near_ball(ball_pos, 2.2):
		print("[Futbol] Botón L (Q / L1): Posesión rival (< 2.2m); petición ignorada.")
		return

	# 2. Si el balón está a <= 2.2 m del propio jugador (y no lo tiene un rival):
	# Recepción / Control Orientado (frena el balón a 0.65 m delante del jugador)
	if dist_to_player <= 2.2:
		facing_direction = Vector3(0.0, 0.0, -1.0)
		var target_pos = player_pos + facing_direction * 0.65
		target_pos.y = ball_pos.y
		ball_ref.global_transform.origin = target_pos
		ball_ref.linear_velocity = Vector3.ZERO
		ball_ref.angular_velocity = Vector3.ZERO
		is_dribbling = true
		is_ball_controlled = true
		kick_cooldown = 0.0
		print("[Futbol] Botón L (Q / L1): Recepción / Control orientado a 0.65 m hacia portería.")
		return

	# 3. Si el balón está lejos (> 2.2 m):
	on_incoming_pass()
	# Buscar si un compañero aliado tiene el balón o está a <= 4.5 m del balón suelto
	var ally = _get_allied_teammate_near_ball(ball_pos, 4.5)
	if ally != null:
		if ally.has_method("receive_pass_call"):
			ally.receive_pass_call(self)
			print("[Futbol] Botón L (Q / L1): Compañero aliado pasa a Ryu y se desmarca.")
			return
		else:
			var pass_target = player_pos + (facing_direction * 1.0)
			var pass_vec = pass_target - ball_pos
			pass_vec.y = 0.0
			var pass_dist = pass_vec.length()
			if pass_dist > 0.1:
				var pass_dir = pass_vec.normalized()
				var pass_speed = clamp(pass_dist * 0.85, 8.0, 18.0)
				var impulse = Vector3(pass_dir.x * pass_speed, 0.08, pass_dir.z * pass_speed)
				ball_ref.linear_velocity = impulse
				ball_ref.apply_central_impulse(impulse)
				var am_ap = get_node_or_null("/root/AudioManager")
				if am_ap and am_ap.has_method("play_football_kick"):
					am_ap.play_football_kick("soft", false)
				print("[Futbol] Botón L (Q / L1): Compañero aliado realiza pase hacia Ryu.")
				return

	# Si hay otros compañeros en el grupo teammates con receive_pass_call a <= 4.5m o con balón
	var teammates = get_tree().get_nodes_in_group("teammates")
	for t in teammates:
		if t != self and t.has_method("receive_pass_call"):
			var t_pos = t.global_transform.origin
			t_pos.y = ball_pos.y
			var t_dist = t_pos.distance_to(ball_pos)
			var has_it = ("has_ball" in t and t.has_ball) or ("is_dribbling" in t and t.is_dribbling)
			if has_it or t_dist <= 4.5:
				t.receive_pass_call(self)
				print("[Futbol] Botón L (Q / L1): Teammate llamado a pasar y desmarcarse.")
				return

	# 4. Balón suelto en la cancha y no hay nadie cerca:
	# Se elimina por completo la atracción magnética desde lejos. No hacer nada.
	print("[Futbol] Botón L (Q / L1): Balón suelto sin compañeros cerca (< 4.5m); petición ignorada.")
		
func _calculate_kick_vector(kick_dir: Vector3, charge: float) -> Vector3:
	var charge_clamped: float = clamp(charge, 0.0, 1.0)
	var shot_vy: float = lerp(1.4, 4.2, charge_clamped)
	var raw_force: float = lerp(fallback_base_kick_force, fallback_max_kick_force, charge_clamped)
	var stamina_ratio: float = fallback_stamina / max(fallback_max_stamina, 1.0)
	var stamina_factor: float = 1.0 if stamina_ratio >= 0.3 else (0.65 + 0.35 * (stamina_ratio / 0.3))
	var scaled_force: float = clamp(raw_force * stamina_factor * kick_power_mult, 21.0, 42.0)

	if mechanics and mechanics.has_method("calculate_kick_force"):
		var res = mechanics.calculate_kick_force(kick_dir.x, kick_dir.z, charge_clamped)
		if typeof(res) == TYPE_VECTOR3:
			var h_mag: float = Vector2(res.x, res.z).length()
			var eff_mag: float = clamp(max(h_mag, scaled_force), 21.0, 42.0)
			return Vector3(kick_dir.x * eff_mag, clamp(max(res.y, shot_vy), 1.4, 4.2), kick_dir.z * eff_mag)
		elif typeof(res) == TYPE_REAL or typeof(res) == TYPE_INT:
			var eff_m: float = clamp(max(float(res), scaled_force), 21.0, 42.0)
			return Vector3(kick_dir.x * eff_m, shot_vy, kick_dir.z * eff_m)

	return Vector3(kick_dir.x * scaled_force, shot_vy, kick_dir.z * scaled_force)

func drain_stamina(amount: float) -> void:
	if not enable_stamina_fatigue:
		return
	stamina = max(0.0, stamina - amount)
	fallback_stamina = stamina
	if mechanics:
		if mechanics.has_method("drain_stamina"):
			mechanics.drain_stamina(amount)
		elif mechanics.has_method("set_stamina"):
			mechanics.set_stamina(stamina)
	if stamina <= 0.0:
		stamina = 0.0
		is_exhausted = true

func _on_kick_area_body_entered(body: Node) -> void:
	if body.is_in_group("ball"):
		is_ball_in_kick_area = true
		if body is RigidBody:
			ball_ref = body as RigidBody

func _on_kick_area_body_exited(body: Node) -> void:
	if body == ball_ref or body.is_in_group("ball"):
		is_ball_in_kick_area = false

func _resolve_ball_reference() -> void:
	if ball_ref == null or not is_instance_valid(ball_ref):
		var balls = get_tree().get_nodes_in_group("ball")
		for b in balls:
			if b is RigidBody:
				ball_ref = b
				break

func _reset_pass_charges() -> void:
	is_charging_pass = false
	pass_charge = 0.0
	_pass_full_hold_timer = 0.0
	is_charging_through = false
	through_charge = 0.0
	_through_full_hold_timer = 0.0
	is_charging_lob = false
	lob_charge = 0.0
	_lob_full_hold_timer = 0.0

func _reset_action_charges() -> void:
	is_charging = false
	shot_charge = 0.0
	_reset_pass_charges()

func get_shot_charge() -> float:
	return shot_charge

func get_lob_charge() -> float:
	return lob_charge

func get_pass_charge() -> float:
	return pass_charge

func get_through_charge() -> float:
	return through_charge

func get_active_charge_info() -> Dictionary:
	if is_charging or shot_charge > 0.01:
		return {"type": "shot", "charge": shot_charge}
	if is_charging_pass or pass_charge > 0.01:
		return {"type": "pass", "charge": pass_charge}
	if is_charging_through or through_charge > 0.01:
		return {"type": "through", "charge": through_charge}
	if is_charging_lob or lob_charge > 0.01:
		return {"type": "lob", "charge": lob_charge}
	return {"type": "none", "charge": 0.0}

func on_incoming_pass() -> void:
	expecting_pass = true
	pass_receive_timer = 2.5

func receive_foul(opponent = null) -> void:
	if foul_cooldown > 0.0:
		return
	foul_cooldown = 1.2
	add_fury(30.0 * fury_gain_mult)
	print("[Player] ¡FALTA RECIBIDA! Choque físico con rival (+30 Furia).")
	var hud = _find_pitch_hud()
	if hud and hud.has_method("show_foul_notice"):
		hud.show_foul_notice("¡FALTA RECIBIDA! +30 FURIA")

func on_goal_conceded() -> void:
	add_fury(25.0 * fury_gain_mult)
	print("[Player] Gol recibido en contra (+25 Furia).")

func _update_match_tension_fury(delta: float) -> void:
	if is_in_brawl or get_tree().paused:
		return

	var p_goals: int = 0
	var r_goals: int = 0
	var match_min: int = 0

	var hud = _find_pitch_hud()
	if hud:
		if hud.has_method("get_player_score"):
			p_goals = hud.get_player_score()
		if hud.has_method("get_opponent_score"):
			r_goals = hud.get_opponent_score()
		if hud.has_method("get_match_minute"):
			match_min = hud.get_match_minute()
		elif "real_elapsed_time" in hud:
			match_min = int((hud.real_elapsed_time * 30.0) / 60.0)
	elif mechanics:
		if mechanics.has_method("get_player_score"):
			p_goals = mechanics.get_player_score()
		if mechanics.has_method("get_opponent_score"):
			r_goals = mechanics.get_opponent_score()

	var tension_rate: float = 0.0
	var diff: int = r_goals - p_goals

	if diff >= 2:
		tension_rate += 5.0
	elif diff == 1:
		tension_rate += 3.0

	# En los últimos 15 minutos (>= 75') empatado o perdiendo suma +2.0 * delta
	if match_min >= 75 and diff >= 0:
		tension_rate += 2.0

	if tension_rate > 0.0:
		add_fury(tension_rate * delta * fury_gain_mult)

func is_charging_shot() -> bool:
	return is_charging

func set_stamina(val: float) -> void:
	stamina = clamp(val, 0.0, max_stamina)
	fallback_stamina = stamina
	if enable_stamina_fatigue and stamina <= 0.0:
		is_exhausted = true
	elif is_exhausted and stamina >= 35.0:
		is_exhausted = false
	if mechanics and mechanics.has_method("set_stamina"):
		mechanics.set_stamina(stamina)

func get_stamina() -> float:
	if mechanics and mechanics.has_method("get_stamina"):
		return mechanics.get_stamina()
	return stamina

func set_max_stamina(val: float) -> void:
	max_stamina = max(1.0, val)
	fallback_max_stamina = max_stamina

func get_max_stamina() -> float:
	if mechanics and mechanics.has_method("get_max_stamina"):
		return mechanics.get_max_stamina()
	return max_stamina

func get_current_speed() -> float:
	var spd = fallback_base_speed
	if enable_stamina_fatigue and is_exhausted:
		spd *= 0.8
	if knock_on_boost_timer > 0.0:
		spd *= 1.22
	var cur_btn_l: bool = Input.is_action_pressed("psp_l") or Input.is_key_pressed(KEY_Q) or Input.is_joy_button_pressed(0, JOY_BUTTON_4)
	if cur_btn_l and (is_dribbling or is_ball_controlled):
		spd *= 0.8
	return spd

func get_facing_direction() -> Vector3:
	return facing_direction

# ---------------------------------------------------------------------------
# Sistema de Duelo Superpuesto en Cancha (Pitch Brawl) y Aturdimiento
# ---------------------------------------------------------------------------
func set_stun(duration: float = 8.0) -> void:
	stun_timer = max(0.0, duration)
	velocity = Vector3.ZERO
	if stun_timer > 0.0:
		KitPalette.trigger_pitch_action(self, "futbol_ko", 1.15, 0.06)
		KitPalette.show_stun_ring(self, true)
	else:
		KitPalette.show_stun_ring(self, false)

func _find_nearest_brawl_rival() -> Spatial:
	var tree = get_tree()
	if not tree:
		return null
	var candidate_groups = ["opponents", "rivals"]
	var my_pos = global_transform.origin
	var nearest_rival: Spatial = null
	var min_dist: float = 999999.0

	for grp in candidate_groups:
		var nodes = tree.get_nodes_in_group(grp)
		for node in nodes:
			if node != self and node is Spatial and is_instance_valid(node) and not node.is_queued_for_deletion():
				var node_pos = node.global_transform.origin
				var dist_xz = Vector2(node_pos.x - my_pos.x, node_pos.z - my_pos.z).length()
				if dist_xz <= 4.0 and dist_xz < min_dist:
					min_dist = dist_xz
					nearest_rival = node as Spatial
	return nearest_rival

func _find_pitch_camera():
	var tree = get_tree()
	if not tree:
		return null
	var cams = tree.get_nodes_in_group("pitch_camera")
	if cams.size() > 0:
		return cams[0]
	if has_node("../PitchCamera"):
		return get_node("../PitchCamera")
	if has_node("../OverheadCamera"):
		return get_node("../OverheadCamera")
	return null

func _find_pitch_hud():
	var tree = get_tree()
	if not tree:
		return null
	var huds = tree.get_nodes_in_group("pitch_hud")
	if huds.size() > 0:
		return huds[0]
	if has_node("../PitchHUD"):
		return get_node("../PitchHUD")
	return null

func _find_match_rules():
	var tree = get_tree()
	if not tree:
		return null
	var rules = tree.get_nodes_in_group("match_rules")
	if rules.size() > 0:
		return rules[0]
	return null

func _record_player_touch() -> void:
	var rules = _find_match_rules()
	if rules and rules.has_method("record_touch"):
		rules.record_touch(self, true)

func _show_brawl_warning_in_hud(msg: String) -> void:
	var hud = _find_pitch_hud()
	if hud and hud.has_method("show_brawl_warning"):
		hud.show_brawl_warning(msg)

func _should_duel_grant_ball(rival) -> bool:
	if is_ball_controlled or is_dribbling:
		return true
	if not rival or not is_instance_valid(rival):
		return false
	if ("has_ball" in rival and rival.has_ball) or ("is_dribbling" in rival and rival.is_dribbling):
		return true
	var tree_now = get_tree()
	if (not ball_ref or not is_instance_valid(ball_ref)) and tree_now:
		for b in tree_now.get_nodes_in_group("ball"):
			if b is RigidBody:
				ball_ref = b
				break
	if not ball_ref or not is_instance_valid(ball_ref) or not ("global_transform" in rival):
		return false
	var bpos = ball_ref.global_transform.origin
	var rpos = rival.global_transform.origin
	var rival_dist = Vector2(rpos.x - bpos.x, rpos.z - bpos.z).length()
	if not tree_now:
		return false
	for grp_n in ["teammates", "opponents", "player"]:
		for act in tree_now.get_nodes_in_group(grp_n):
			if act == rival or not (act is Spatial) or not is_instance_valid(act):
				continue
			if "is_sent_off" in act and act.is_sent_off:
				continue
			var apos = act.global_transform.origin
			var adist = Vector2(apos.x - bpos.x, apos.z - bpos.z).length()
			if adist < rival_dist - 0.15:
				return false
	return true

func trigger_pitch_brawl(instant: bool = false) -> bool:
	return _trigger_pitch_brawl(instant)

func _trigger_pitch_brawl(instant: bool = false) -> bool:
	if is_in_brawl or get_tree().paused:
		return false

	var rival = _find_nearest_brawl_rival()
	if not rival:
		print("[Player] No hay rivales a <= 4.0m para iniciar duelo.")
		_show_brawl_warning_in_hud("¡ACÉRCATE A UN RIVAL PARA INICIAR DUELO!")
		return false

	is_in_brawl = true

	# Guardar posición exacta de Ryu y del rival para mantener el dinamismo al volver
	var my_pos = global_transform.origin
	var rival_pos = rival.global_transform.origin if "global_transform" in rival else my_pos
	_has_brawl_anchor = true
	_brawl_grants_ball = _should_duel_grant_ball(rival)
	_brawl_player_pos = my_pos
	_brawl_rival_pos = rival_pos
	_brawl_player_facing = facing_direction
	velocity = Vector3.ZERO
	if (not ball_ref or not is_instance_valid(ball_ref)) and get_tree():
		for b in get_tree().get_nodes_in_group("ball"):
			if b is RigidBody:
				ball_ref = b
				break
	if _brawl_grants_ball and ball_ref and is_instance_valid(ball_ref):
		ball_ref.linear_velocity = Vector3.ZERO
		ball_ref.angular_velocity = Vector3.ZERO

	# 1. Transición cinematográfica: Zoom rápido de PitchCamera al punto medio entre Ryu y el rival
	var midpoint: Vector3 = (my_pos + rival_pos) * 0.5

	var cam = _find_pitch_camera()
	if cam and cam.has_method("start_cinematic_zoom"):
		cam.start_cinematic_zoom(midpoint)

	# 2. Flash de pantalla breve y banner '¡CHISPA EN EL CÉSPED! ¡DUELO 1 VS 1!' en PitchHUD
	var hud = _find_pitch_hud()
	if hud and hud.has_method("play_brawl_transition"):
		hud.play_brawl_transition("¡CHISPA EN EL CÉSPED! ¡DUELO 1 VS 1!")

	# Pausar la cancha para que los jugadores y el balón se detengan
	get_tree().paused = true

	# 3. Micro-secuencia de 0.35s compatible con pausa antes de desplegar FightArena
	if not instant and get_tree() and get_tree().current_scene != null:
		_delayed_start_pitch_brawl_overlay(rival)
		return true

	var layer = _start_pitch_brawl_overlay(rival)
	return layer != null

func _delayed_start_pitch_brawl_overlay(rival) -> void:
	# Sincronizado con el pico del flash en PitchHUD.play_brawl_transition() (~0.86s)
	yield(get_tree().create_timer(0.86, true), "timeout")
	if is_in_brawl:
		_start_pitch_brawl_overlay(rival)

func start_pitch_brawl(rival = null):
	if rival == null:
		rival = _find_nearest_brawl_rival()
	if not rival:
		_show_brawl_warning_in_hud("¡ACÉRCATE A UN RIVAL PARA INICIAR DUELO!")
		return null

	is_in_brawl = true
	var my_pos = global_transform.origin
	var rival_pos = rival.global_transform.origin if "global_transform" in rival else my_pos
	_has_brawl_anchor = true
	_brawl_grants_ball = _should_duel_grant_ball(rival)
	_brawl_player_pos = my_pos
	_brawl_rival_pos = rival_pos
	_brawl_player_facing = facing_direction
	velocity = Vector3.ZERO
	if (not ball_ref or not is_instance_valid(ball_ref)) and get_tree():
		for b in get_tree().get_nodes_in_group("ball"):
			if b is RigidBody:
				ball_ref = b
				break
	if _brawl_grants_ball and ball_ref and is_instance_valid(ball_ref):
		ball_ref.linear_velocity = Vector3.ZERO
		ball_ref.angular_velocity = Vector3.ZERO
	var midpoint: Vector3 = (my_pos + rival_pos) * 0.5

	var cam = _find_pitch_camera()
	if cam and cam.has_method("start_cinematic_zoom"):
		cam.start_cinematic_zoom(midpoint)

	var hud = _find_pitch_hud()
	if hud and hud.has_method("play_brawl_transition"):
		hud.play_brawl_transition("¡CHISPA EN EL CÉSPED! ¡DUELO 1 VS 1!")

	return _start_pitch_brawl_overlay(rival)

func _start_pitch_brawl_overlay(rival):
	is_in_brawl = true

	# 1. CanvasLayer (BrawlOverlayLayer, layer = 20)
	var brawl_layer = CanvasLayer.new()
	brawl_layer.name = "BrawlOverlayLayer"
	brawl_layer.layer = 20
	brawl_layer.pause_mode = Node.PAUSE_MODE_PROCESS

	# 2. ViewportContainer + Viewport con transparent_bg = true y own_world = true
	var vp_container = ViewportContainer.new()
	vp_container.name = "BrawlViewportContainer"
	vp_container.pause_mode = Node.PAUSE_MODE_PROCESS
	vp_container.anchor_right = 1.0
	vp_container.anchor_bottom = 1.0
	vp_container.stretch = true

	var vp = Viewport.new()
	vp.name = "BrawlViewport"
	vp.pause_mode = Node.PAUSE_MODE_PROCESS
	vp.transparent_bg = false
	vp.own_world = true
	vp.disable_3d = true
	vp.hdr = false
	vp.msaa = Viewport.MSAA_DISABLED
	vp.size = Vector2(1024, 600)
	vp.set_size_override(true, Vector2(1024, 600))
	vp.size_override_stretch = true
	vp.render_target_update_mode = Viewport.UPDATE_ALWAYS

	# 3. Instanciar res://scenes/FightArena.tscn
	var arena_scene = load("res://scenes/FightArena.tscn")
	if not arena_scene:
		push_error("[Player] Error al cargar res://scenes/FightArena.tscn")
		is_in_brawl = false
		return null

	var arena = arena_scene.instance()
	arena.name = "FightArena"
	arena.pause_mode = Node.PAUSE_MODE_PROCESS
	arena.is_pitch_brawl = true
	var pitch_node = get_parent()
	if pitch_node:
		if "_player_kit" in pitch_node and pitch_node._player_kit is Dictionary:
			arena.pitch_player_kit = pitch_node._player_kit.duplicate()
		var is_gk_rival: bool = rival and is_instance_valid(rival) and rival.is_in_group("goalkeepers")
		if is_gk_rival and "_rival_gk_kit" in pitch_node and pitch_node._rival_gk_kit is Dictionary:
			arena.pitch_rival_kit = pitch_node._rival_gk_kit.duplicate()
		elif "_rival_kit" in pitch_node and pitch_node._rival_kit is Dictionary:
			arena.pitch_rival_kit = pitch_node._rival_kit.duplicate()

	arena.connect("brawl_finished", self, "_on_brawl_finished", [brawl_layer, rival])

	vp.add_child(arena)
	vp_container.add_child(vp)
	brawl_layer.add_child(vp_container)

	if get_parent():
		get_parent().add_child(brawl_layer)
	elif get_tree() and get_tree().root:
		get_tree().root.add_child(brawl_layer)
	else:
		add_child(brawl_layer)

	# Ocultar el mundo 3D del estadio principal mientras dura el duelo: evita renderizar 2 estadios
	# completos + 22 jugadores (~335 draw calls ocultos) detrás del overlay opaco.
	if pitch_node and is_instance_valid(pitch_node) and pitch_node is Spatial:
		pitch_node.visible = false

	get_tree().paused = true
	print("[Player] ¡DUELO INICIADO EN LA CANCHA! Cancha pausada, overlay 2.5D activo.")
	return brawl_layer

func _on_brawl_finished(player_won: bool, brawl_layer, rival) -> void:
	pitch_brawls_count += 1

	# 0. Restaurar visibilidad del estadio 3D principal y ambiente de estadio (sin música)
	var am = get_node_or_null("/root/AudioManager")
	if am:
		if am.has_method("stop_music"):
			am.stop_music()
		if am.has_method("play_ambience"):
			am.play_ambience("stadium", 2.0)
	var pitch_node = get_parent()
	if pitch_node and is_instance_valid(pitch_node) and pitch_node is Spatial:
		pitch_node.visible = true

	# 1. Destruir overlay
	if brawl_layer and is_instance_valid(brawl_layer):
		brawl_layer.queue_free()

	# 1b. Restaurar posición exacta donde comenzó el duelo (gane o pierda)
	var grant_ball: bool = _brawl_grants_ball
	_brawl_grants_ball = false
	if _has_brawl_anchor:
		global_transform.origin = _brawl_player_pos
		facing_direction = _brawl_player_facing
		velocity = Vector3.ZERO
		if rival and is_instance_valid(rival) and "global_transform" in rival:
			rival.global_transform.origin = _brawl_rival_pos
			if "velocity" in rival:
				rival.velocity = Vector3.ZERO
			if "target_velocity" in rival:
				rival.target_velocity = Vector3.ZERO
		_has_brawl_anchor = false

	# 2. Restaurar zoom de PitchCamera suavemente
	var cam = _find_pitch_camera()
	if cam and cam.has_method("reset_cinematic_zoom"):
		cam.reset_cinematic_zoom()

	# 3. Reiniciar furia
	fury = 0.0
	emit_signal("fury_changed", fury, max_fury)

	# 4. Mostrar resultado del duelo en PitchHUD y cortinilla de salida
	var hud = _find_pitch_hud()
	if hud and hud.has_method("play_brawl_exit_transition"):
		hud.play_brawl_exit_transition()
	if hud and hud.has_method("show_duel_result"):
		var _gs_res = get_node_or_null("/root/GameSettings")
		var _pname_res: String = _gs_res.get_display_player_name().to_upper() if (_gs_res and _gs_res.has_method("get_display_player_name")) else "RYU"
		var result_msg = ("¡RIVAL NOQUEADO! +BALÓN Y ADRENALINA" if grant_ball else "¡RIVAL NOQUEADO! +ADRENALINA") if player_won else ("¡%s ATURDIDO!" % _pname_res)
		hud.show_duel_result(result_msg, player_won)

	# 5. Recompensas por victoria (balón solo si el rival lo tenía o era el más cercano, adrenalina, debuff rival) o KO a Ryu
	var tree_now = get_tree()
	if player_won:
		if rival and is_instance_valid(rival):
			if rival.has_method("set_stun"):
				rival.set_stun(14.0)
			elif "stun_timer" in rival:
				rival.stun_timer = 14.0
			if "post_stun_debuff_timer" in rival:
				rival.post_stun_debuff_timer = 15.0
			if "possession_cooldown" in rival:
				rival.possession_cooldown = 2.0
			if "velocity" in rival:
				rival.velocity = Vector3.ZERO
			if "target_velocity" in rival:
				rival.target_velocity = Vector3.ZERO
		if grant_ball:
			# Quitar posesión previa a cualquier NPC y entregar balón directo al pie derecho de Ryu
			if tree_now:
				for grp_n in ["teammates", "opponents"]:
					for npc in tree_now.get_nodes_in_group(grp_n):
						if npc and is_instance_valid(npc):
							if "has_ball" in npc:
								npc.has_ball = false
							if "is_dribbling" in npc:
								npc.is_dribbling = false
			if (not ball_ref or not is_instance_valid(ball_ref)) and tree_now:
				for b in tree_now.get_nodes_in_group("ball"):
					if b is RigidBody:
						ball_ref = b
						break
			if ball_ref and is_instance_valid(ball_ref):
				var fdir = Vector3(facing_direction.x, 0.0, facing_direction.z)
				fdir = fdir.normalized() if fdir.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)
				var rvec: Vector3 = fdir.cross(Vector3.UP)
				rvec = rvec.normalized() if rvec.length_squared() > 0.001 else Vector3(1.0, 0.0, 0.0)
				ball_ref.global_transform.origin = Vector3(
					global_transform.origin.x + fdir.x * 0.92 + rvec.x * 0.24,
					0.25,
					global_transform.origin.z + fdir.z * 0.92 + rvec.z * 0.24
				)
				ball_ref.linear_velocity = Vector3.ZERO
				ball_ref.angular_velocity = Vector3.ZERO
			is_ball_controlled = true
			is_dribbling = true
			kick_cooldown = 0.0
			expecting_pass = false
			_record_player_touch()
		foul_cooldown = 1.6
		stamina = min(max_stamina, stamina + 35.0)
		is_exhausted = false
		fallback_stamina = stamina
		if mechanics and mechanics.has_method("set_stamina"):
			mechanics.set_stamina(stamina)
		print("[Player] ¡Ryu venció en el duelo! Balón recuperado=%s, +35 estamina, rival aturdido 14.0s." % str(grant_ball))
	else:
		stun_timer = 8.0
		velocity = Vector3.ZERO
		KitPalette.trigger_pitch_action(self, "futbol_ko", 1.15)
		KitPalette.show_stun_ring(self, true)
		if cam and cam.has_method("focus_knocked_out_player"):
			cam.focus_knocked_out_player(global_transform.origin, 2.6)
		print("[Player] ¡Ryu fue derrotado en el duelo! Aturdido por 8.0s en su posición.")

	# 6. Consecuencia arbitral por pelear en la cancha (SOLO si el árbitro principal ve la jugada)
	var refs = tree_now.get_nodes_in_group("referee") if tree_now else []
	var ref = refs[0] if refs.size() > 0 else null
	var ref_saw: bool = true
	if ref and ref.has_method("can_see_position"):
		ref_saw = ref.can_see_position(global_transform.origin)

	if not ref_saw:
		if player_won and tree_now and tree_now.root:
			var unseen_stats = tree_now.root.get_meta("gtp_stats") if tree_now.root.has_meta("gtp_stats") else {
				"discipline": discipline_stat, "combat": combat_stat, "money": 0, "reputation": 0
			}
			unseen_stats["money"] = int(unseen_stats.get("money", 0)) + 75
			unseen_stats["reputation"] = int(unseen_stats.get("reputation", 0)) + 5
			unseen_stats["combat"] = int(unseen_stats.get("combat", combat_stat)) + 2
			tree_now.root.set_meta("gtp_stats", unseen_stats)
			apply_rpg_stats(int(unseen_stats["combat"]), int(unseen_stats.get("discipline", discipline_stat)))
			if hud and hud.has_method("show_referee_card"):
				hud.show_referee_card("none", "GOLPE LIMPIO (NO VISTO) +$75 +5 REP")
		elif hud and hud.has_method("show_referee_card"):
			hud.show_referee_card("none", "SIN TARJETA (NO VISTO)")
		get_tree().paused = false
		is_in_brawl = false
		print("[Player] ¡EL ÁRBITRO NO VIO LA JUGADA! Sin tarjeta tras duelo en cancha.")
		return

	var cur_stats = get_tree().root.get_meta("gtp_stats") if (get_tree() and get_tree().root and get_tree().root.has_meta("gtp_stats")) else {
		"discipline": discipline_stat, "combat": combat_stat, "money": 0, "reputation": 0
	}
	var cur_disc: int = int(cur_stats.get("discipline", discipline_stat))

	var card_type: String = "yellow" if pitch_brawls_count == 1 else "red"
	if ref and ref.has_method("issue_card"):
		card_type = ref.issue_card(self, false)

	if card_type == "yellow":
		# 1er duelo visto: Tarjeta Amarilla y descuento de Disciplina
		cur_stats["discipline"] = max(0, cur_disc - 15)
		if get_tree() and get_tree().root:
			get_tree().root.set_meta("gtp_stats", cur_stats)

		if ClassDB.class_exists("GekitotsuStoryManager"):
			var sm = null
			if ClassDB.has_method("can_instantiate") and ClassDB.can_instantiate("GekitotsuStoryManager"):
				sm = ClassDB.instantiate("GekitotsuStoryManager")
			elif ClassDB.has_method("can_instance") and ClassDB.can_instance("GekitotsuStoryManager"):
				sm = ClassDB.instance("GekitotsuStoryManager")
			if sm and sm.has_method("add_sports_discipline"):
				sm.add_sports_discipline(-15)

		if hud and hud.has_method("show_referee_card"):
			hud.show_referee_card("yellow", "¡TARJETA AMARILLA! Última advertencia del árbitro")

		# Reanudar partido
		get_tree().paused = false
		is_in_brawl = false
		apply_rpg_stats(int(cur_stats.get("combat", combat_stat)), int(cur_stats.get("discipline", discipline_stat)))
		print("[Player] Árbitro muestra Tarjeta Amarilla (duelo visto). Disciplina descontada. Partido reanudado.")

		# Ocultar aviso de tarjeta tras 2.2s
		yield(get_tree().create_timer(2.2, true), "timeout")
		if hud and hud.has_method("hide_referee_card"):
			hud.hide_referee_card()

	else:
		# 2do duelo o disciplina agotada: Tarjeta Roja (Expulsión por conducta antideportiva)
		cur_stats["discipline"] = max(0, cur_disc - 30)
		cur_stats["reputation"] = cur_stats.get("reputation", 0) + 20
		if get_tree() and get_tree().root:
			get_tree().root.set_meta("gtp_stats", cur_stats)

		if ClassDB.class_exists("GekitotsuStoryManager"):
			var sm = null
			if ClassDB.has_method("can_instantiate") and ClassDB.can_instantiate("GekitotsuStoryManager"):
				sm = ClassDB.instantiate("GekitotsuStoryManager")
			elif ClassDB.has_method("can_instance") and ClassDB.can_instance("GekitotsuStoryManager"):
				sm = ClassDB.instance("GekitotsuStoryManager")
			if sm and sm.has_method("add_sports_discipline"):
				sm.add_sports_discipline(-30)

		# Asegurar que el overlay de FightArena esté destruido (queue_free) ANTES de finish_match_disqualification
		if brawl_layer and is_instance_valid(brawl_layer):
			brawl_layer.queue_free()

		var found_layer = get_tree().root.find_node("BrawlOverlayLayer", true, false) if (get_tree() and get_tree().root) else null
		if found_layer and is_instance_valid(found_layer):
			found_layer.queue_free()

		if hud and hud.has_method("show_referee_card"):
			hud.show_referee_card("red", "¡TARJETA ROJA! Expulsión por conducta antideportiva")
		if hud and hud.has_method("finish_match_disqualification"):
			hud.finish_match_disqualification()

		print("[Player] Árbitro muestra Tarjeta Roja (2do duelo o disciplina en 0). Expulsión.")

		# Esperar 2.5s y regresar a MainGame.tscn
		yield(get_tree().create_timer(2.5, true), "timeout")
		get_tree().paused = false
		is_in_brawl = false
		get_tree().change_scene("res://scenes/MainGame.tscn")
