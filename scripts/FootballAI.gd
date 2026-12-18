extends KinematicBody

class_name FootballAI

const TacticalDecisionTreeScript = preload("res://scripts/TacticalDecisionTree.gd")
const KitPalette = preload("res://scripts/KitPaletteManager.gd")

# Roles disponibles: "goalkeeper", "opponent", "teammate"
export(String, "goalkeeper", "opponent", "teammate") var role: String = "opponent"
export(bool) var is_player_team: bool = false
export(String) var tactical_slot: String = ""
export(Vector3) var home_position: Vector3 = Vector3.ZERO
export(String) var formation_name: String = ""
# Velocidades competitivas pero con ventaja atlética clara para el Canterano Ryu
export(float) var move_speed: float = 5.4
export(float) var sprint_speed: float = 7.2
export(float) var dribble_speed: float = 5.2
export(float) var kick_reach: float = 1.6
# Estamina y IA
export(bool) var enable_stamina_fatigue: bool = true
export(float) var stamina: float = 100.0 setget set_stamina, get_stamina
export(float) var max_stamina: float = 100.0
var is_exhausted: bool = false
var is_sent_off: bool = false
var stun_timer: float = 0.0
var post_stun_debuff_timer: float = 0.0
var ai_decision_timer: float = 0.0
var separation_radius: float = 4.5

# Variables de prueba en cancha (Frenar / Pausar) y Entrenamiento
export(bool) var is_frozen_for_test: bool = false
var test_freeze_timer: float = 0.0
var training_drill_mode: int = 0

# Temporizadores de pase a Ryu y desmarque asistido
var pass_to_player_cooldown: float = 0.0
var unmark_timer: float = 0.0
var expecting_pass: bool = false
var pass_receive_timer: float = 0.0
var last_passer_id: int = 0
var last_pass_received_timer: float = 0.0

var velocity: Vector3 = Vector3.ZERO
var target_velocity: Vector3 = Vector3.ZERO
var facing_direction: Vector3 = Vector3(0, 0, 1)
var target_facing: Vector3 = Vector3(0, 0, 1)
var initial_position: Vector3 = Vector3.ZERO
var initial_facing: Vector3 = Vector3(0, 0, 1)

var ball_ref = null
var has_ball: bool = false
var is_dribbling: bool = false
var ball_hold_time: float = 0.5

var possession_cooldown: float = 0.0
var kick_cooldown: float = 0.0
var tackle_cooldown: float = 0.0
var _pitch_action_timer: float = 0.0
var _wall_jump_timer: float = 0.0
var _gk_reaction_timer: float = 0.0
var _gk_shot_seen: bool = false
var _gk_shot_delay: float = 0.0
var _gk_pred_error: float = 0.0
const WALL_JUMP_DURATION: float = 0.44
const GK_MAX_X: float = 3.22
const GK_LINE_Z: float = 50.2
const GK_MIN_DEPTH_Z: float = 46.8
const GK_MAX_DEPTH_Z: float = 51.35

var current_matchday: int = 1
var matchday_press_intensity: float = 0.0
var _decision_interval: float = 0.18

var _cached_rules: Node = null
var _cached_ryu: Node = null
var _cached_allies: Array = []
var _cached_opponents: Array = []
var _group_cache_timer: float = 0.0
var _stun_ring_shown: bool = false

var _cached_ctx: Dictionary = {}
var _cached_decision: Dictionary = {}
var _prev_has_ball: bool = false
var _prev_expecting_pass: bool = false

func _ready() -> void:
	initial_position = global_transform.origin
	if home_position == Vector3.ZERO:
		home_position = initial_position

	# Asignación de grupos según rol y equipo
	if role == "goalkeeper":
		add_to_group("goalkeepers")
		if is_player_team:
			facing_direction = Vector3(0, 0, -1)
		else:
			facing_direction = Vector3(0, 0, 1)
	elif role == "teammate":
		is_player_team = true
		add_to_group("teammates")
		facing_direction = Vector3(0, 0, -1)
		matchday_press_intensity = 0.25
		_decision_interval = 0.18
	elif role == "opponent":
		is_player_team = false
		add_to_group("opponents")
		facing_direction = Vector3(0, 0, 1)

		# Escalar ligeramente velocidad y ritmo de la IA rival según la jornada de liga
		var matchday: int = 1
		var gs = get_node_or_null("/root/GameSettings")
		if gs and gs.has_method("load_progress"):
			var save_d = gs.load_progress()
			matchday = int(save_d.get("matchday", 1))
		elif get_tree() and get_tree().root and get_tree().root.has_meta("gtp_stats"):
			var s = get_tree().root.get_meta("gtp_stats")
			matchday = int(s.get("matchday", 1))

		current_matchday = matchday
		matchday_press_intensity = clamp(float(matchday - 1) / 7.0, 0.0, 1.0)
		_decision_interval = lerp(0.22, 0.13, matchday_press_intensity)

		var scale_factor: float = clamp(float(matchday - 1) * 0.035, 0.0, 0.35)
		move_speed = 5.4 * (1.0 + scale_factor)
		sprint_speed = 7.2 * (1.0 + scale_factor)
		dribble_speed = 5.2 * (1.0 + scale_factor * 0.5)

	ai_decision_timer = rand_range(0.02, _decision_interval)
	initial_facing = facing_direction

	# Aplicar material independiente sobre el nodo hijo MeshInstance solo si no hay modelo 3D
	if not has_node("CharacterVisual"):
		var mat = SpatialMaterial.new()
		mat.roughness = 0.4
		match role:
			"goalkeeper":
				if is_player_team:
					mat.albedo_color = Color(0.10, 0.30, 0.75)
				else:
					mat.albedo_color = Color(0.75, 0.28, 0.10)
			"teammate":
				mat.albedo_color = Color(0.15, 0.85, 0.55)
			"opponent":
				mat.albedo_color = Color(0.90, 0.16, 0.16)

		for child in get_children():
			if child is MeshInstance:
				child.material_override = mat
				break

func set_test_freeze(frozen: bool, duration: float = 0.0) -> void:
	if role == "goalkeeper":
		return
	is_frozen_for_test = frozen
	test_freeze_timer = max(0.0, duration)
	if is_frozen_for_test or test_freeze_timer > 0.0:
		velocity = Vector3.ZERO
		target_velocity = Vector3.ZERO
		has_ball = false
		is_dribbling = false

func drain_stamina(amount: float) -> void:
	if not enable_stamina_fatigue:
		return
	stamina = max(0.0, stamina - amount)
	if stamina <= 0.0:
		stamina = 0.0
		is_exhausted = true

func set_stamina(val: float) -> void:
	stamina = clamp(val, 0.0, max_stamina)
	if enable_stamina_fatigue and stamina <= 0.0:
		is_exhausted = true
	elif is_exhausted and stamina >= 35.0:
		is_exhausted = false

func get_stamina() -> float:
	return stamina

func set_stun(duration: float = 14.0) -> void:
	stun_timer = max(0.0, duration)
	velocity = Vector3.ZERO
	target_velocity = Vector3.ZERO
	has_ball = false
	is_dribbling = false
	if stun_timer > 0.0:
		_pitch_action_timer = 0.0
		_stun_ring_shown = true
		KitPalette.trigger_pitch_action(self, "futbol_ko", 1.15, 0.06)
		KitPalette.show_stun_ring(self, true)
	else:
		_stun_ring_shown = false
		KitPalette.show_stun_ring(self, false)

func send_off() -> void:
	is_sent_off = true
	has_ball = false
	is_dribbling = false
	velocity = Vector3.ZERO
	target_velocity = Vector3.ZERO
	visible = false
	collision_layer = 0
	collision_mask = 0
	global_transform.origin = Vector3(-24.0, 0.8, 0.0)

func reset_position() -> void:
	if home_position != Vector3.ZERO:
		global_transform.origin = home_position
	else:
		global_transform.origin = initial_position
	facing_direction = Vector3(0, 0, -1) if is_player_team else Vector3(0, 0, 1)
	target_facing = facing_direction
	velocity = Vector3.ZERO
	target_velocity = Vector3.ZERO
	has_ball = false
	is_dribbling = false
	ball_hold_time = 0.5
	possession_cooldown = 0.0
	kick_cooldown = 0.0
	tackle_cooldown = 0.0
	is_frozen_for_test = false
	test_freeze_timer = 0.0
	pass_to_player_cooldown = 0.0
	unmark_timer = 0.0
	expecting_pass = false
	pass_receive_timer = 0.0
	last_passer_id = 0
	last_pass_received_timer = 0.0
	stun_timer = 0.0
	post_stun_debuff_timer = 0.0
	is_exhausted = false
	stamina = max_stamina
	_cached_ctx.clear()
	_cached_decision.clear()
	_prev_has_ball = false
	_prev_expecting_pass = false

func lose_ball() -> void:
	has_ball = false
	is_dribbling = false
	ball_hold_time = 0.5
	possession_cooldown = 0.65

func _resolve_ball() -> void:
	if ball_ref == null or not is_instance_valid(ball_ref):
		var balls = get_tree().get_nodes_in_group("ball")
		for b in balls:
			if b is RigidBody:
				ball_ref = b
				break

func _physics_process(delta: float) -> void:
	if is_sent_off:
		velocity = Vector3.ZERO
		target_velocity = Vector3.ZERO
		return

	_resolve_ball()

	# Estado de aturdimiento/KO (prioridad absoluta incluso durante pausas arbitrales)
	if stun_timer > 0.0:
		stun_timer = max(0.0, stun_timer - delta)
		velocity = Vector3.ZERO
		target_velocity = Vector3.ZERO
		has_ball = false
		is_dribbling = false
		if not _stun_ring_shown:
			KitPalette.show_stun_ring(self, true)
			_stun_ring_shown = true
		var cur_anim: String = str(get_meta("_pitch_cur_anim")) if has_meta("_pitch_cur_anim") else ""
		if cur_anim != "futbol_ko":
			KitPalette.trigger_pitch_action(self, "futbol_ko", 1.15, 0.06)
		return
	if _stun_ring_shown:
		KitPalette.show_stun_ring(self, false)
		_stun_ring_shown = false
		_pitch_action_timer = 0.85
		KitPalette.trigger_pitch_action(self, "futbol_levantarse", 1.75)

	var rules = _find_match_rules()
	if rules and "state" in rules and rules.state == 1:
		_process_set_piece_movement(delta, rules)
		return
	if post_stun_debuff_timer > 0.0:
		post_stun_debuff_timer = max(0.0, post_stun_debuff_timer - delta)

	# Manejo de congelamiento para pruebas en cancha (tecla F: rivales y compañero)
	if role == "opponent" or role == "teammate":
		if test_freeze_timer > 0.0:
			test_freeze_timer = max(0.0, test_freeze_timer - delta)
			if test_freeze_timer <= 0.0:
				test_freeze_timer = 0.0
				is_frozen_for_test = false

		if is_frozen_for_test or test_freeze_timer > 0.0:
			velocity = Vector3.ZERO
			target_velocity = Vector3.ZERO
			has_ball = false
			is_dribbling = false
			return

	# Temporizadores de desmarque tras pase al jugador
	if pass_to_player_cooldown > 0.0:
		pass_to_player_cooldown = max(0.0, pass_to_player_cooldown - delta)
	if unmark_timer > 0.0:
		unmark_timer = max(0.0, unmark_timer - delta)
	if pass_receive_timer > 0.0:
		pass_receive_timer = max(0.0, pass_receive_timer - delta)
		if pass_receive_timer <= 0.0:
			expecting_pass = false
	if last_pass_received_timer > 0.0:
		last_pass_received_timer = max(0.0, last_pass_received_timer - delta)
		if last_pass_received_timer <= 0.0:
			last_passer_id = 0

	# Temporizadores generales
	if possession_cooldown > 0.0:
		possession_cooldown = max(0.0, possession_cooldown - delta)
	if kick_cooldown > 0.0:
		kick_cooldown = max(0.0, kick_cooldown - delta)
	if tackle_cooldown > 0.0:
		tackle_cooldown = max(0.0, tackle_cooldown - delta)
	if _pitch_action_timer > 0.0:
		_pitch_action_timer = max(0.0, _pitch_action_timer - delta)
	if _wall_jump_timer > 0.0:
		_wall_jump_timer = max(0.0, _wall_jump_timer - delta)
		var jp: float = 1.0 - (_wall_jump_timer / WALL_JUMP_DURATION)
		translation.y = 0.8 + sin(jp * PI) * 0.62
	elif abs(translation.y - 0.8) > 0.02:
		translation.y = 0.8

	if has_ball:
		ball_hold_time += delta

	# IA decision timer (conservado con escalado por jornada y desfase entre agentes)
	ai_decision_timer -= delta
	var decision_ready = ai_decision_timer <= 0.0
	if decision_ready:
		ai_decision_timer = _decision_interval

	_group_cache_timer -= delta
	if _group_cache_timer <= 0.0 or _cached_allies.empty():
		var team_grp = "teammates" if is_player_team else "opponents"
		var opp_grp = "opponents" if is_player_team else "teammates"
		_cached_allies = get_tree().get_nodes_in_group(team_grp)
		_cached_opponents = get_tree().get_nodes_in_group(opp_grp)
		_group_cache_timer = 0.6

	# Estamina y agotamiento compartidos (drena al esprintar y recupera al caminar/trotar o detenerse)
	if enable_stamina_fatigue:
		var is_sprinting_now: bool = velocity.length() > move_speed + 0.5
		if not is_exhausted:
			if is_sprinting_now:
				stamina = max(0.0, stamina - 20.0 * delta)
			else:
				stamina = min(max_stamina, stamina + 12.0 * delta)
			if stamina <= 0.0:
				stamina = 0.0
				is_exhausted = true
		else:
			stamina = min(max_stamina, stamina + 12.0 * delta)
			if stamina >= 35.0:
				is_exhausted = false
	else:
		is_exhausted = false

	# Selección de comportamiento según rol
	match role:
		"goalkeeper":
			_process_goalkeeper(delta, decision_ready)
		"opponent":
			_process_opponent(delta, decision_ready)
		"teammate":
			_process_teammate(delta, decision_ready)

	# Penalización táctica temporal al reincorporarse tras perder un duelo
	if post_stun_debuff_timer > 0.0:
		target_velocity *= 0.78

	# Interpolación suave de velocity y facing_direction
	velocity = velocity.linear_interpolate(target_velocity, clamp(10.0 * delta, 0.0, 1.0))
	if target_facing.length_squared() > 0.001:
		facing_direction = facing_direction.linear_interpolate(target_facing, clamp(8.5 * delta, 0.0, 1.0)).normalized()

	# Movimiento físico continuo y fluido
	velocity = move_and_slide(velocity, Vector3.UP)

	# Conducción fluida del balón cuando el NPC tiene la posesión
	if has_ball and ball_ref and is_instance_valid(ball_ref):
		var ball_pos = ball_ref.global_transform.origin
		var target_ball = global_transform.origin + facing_direction * 0.95
		target_ball.y = ball_pos.y
		var to_b = target_ball - ball_pos
		to_b.y = 0.0
		ball_ref.linear_velocity = to_b * 9.0 + velocity * 0.85

	# Mantener dentro de los límites del campo (porteros en área chica sin tocar postes/línea de gol)
	if role == "goalkeeper":
		_clamp_goalkeeper_zone()
	else:
		translation.x = clamp(translation.x, -34.0, 34.0)
		if is_player_team:
			translation.z = clamp(translation.z, -52.5, 50.0)
		else:
			translation.z = clamp(translation.z, -50.0, 52.5)

	# Rotación suave hacia facing_direction
	var target_look = translation + facing_direction
	target_look.y = translation.y
	if translation.distance_squared_to(target_look) > 0.001:
		look_at(target_look, Vector3.UP)

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	KitPalette.update_pitch_locomotion(self, horiz_speed, horiz_speed > 6.2, _pitch_action_timer)

	# Separación entre compañeros del mismo equipo (radio 4.5 m, repulsión lateral clara)
	for ally in _cached_allies:
		if ally == self or not is_instance_valid(ally):
			continue
		if not (ally is Spatial):
			continue
		if "is_sent_off" in ally and ally.is_sent_off:
			continue
		var diff = global_transform.origin - ally.global_transform.origin
		diff.y = 0.0
		var dist = diff.length()
		if dist < separation_radius and dist > 0.001:
			var push = diff.normalized() * (separation_radius - dist) * 1.35
			translation += push * delta

	# Separación suave entre rivales sin balón para evitar amontonamiento encima del portador o balón dividido
	if not has_ball and ball_ref and is_instance_valid(ball_ref):
		var bpos = ball_ref.global_transform.origin
		bpos.y = translation.y
		if translation.distance_to(bpos) > 1.6:
			for opp in _cached_opponents:
				if not is_instance_valid(opp) or not (opp is Spatial):
					continue
				if "is_sent_off" in opp and opp.is_sent_off:
					continue
				var odiff = global_transform.origin - opp.global_transform.origin
				odiff.y = 0.0
				var odist = odiff.length()
				if odist < 2.4 and odist > 0.001:
					translation += odiff.normalized() * (2.4 - odist) * 0.95 * delta

	# Separación respetuosa respecto a Ryu cuando controla el balón para no estorbar su conducción
	if is_player_team and role != "goalkeeper" and not has_ball:
		var ryu = _find_ryu()
		if ryu and ryu is Spatial and is_instance_valid(ryu):
			var ryu_carrying: bool = ("is_dribbling" in ryu and ryu.is_dribbling) or ("is_ball_controlled" in ryu and ryu.is_ball_controlled)
			if ryu_carrying:
				var diff_r = global_transform.origin - ryu.global_transform.origin
				diff_r.y = 0.0
				var dist_r = diff_r.length()
				if dist_r < separation_radius and dist_r > 0.001:
					translation += diff_r.normalized() * (separation_radius - dist_r) * 0.85 * delta

func trigger_wall_jump() -> void:
	if is_sent_off or role == "goalkeeper":
		return
	_wall_jump_timer = WALL_JUMP_DURATION

func on_incoming_pass(passer_id: int = 0) -> void:
	expecting_pass = true
	pass_receive_timer = 2.5
	if passer_id != 0:
		last_passer_id = passer_id
		last_pass_received_timer = 1.6

func _process_set_piece_movement(delta: float, rules: Node) -> void:
	has_ball = false
	is_dribbling = false
	expecting_pass = false
	pass_receive_timer = 0.0
	last_passer_id = 0
	last_pass_received_timer = 0.0
	if _pitch_action_timer > 0.0:
		_pitch_action_timer = max(0.0, _pitch_action_timer - delta)
	if _wall_jump_timer > 0.0:
		_wall_jump_timer = max(0.0, _wall_jump_timer - delta)
		var jp: float = 1.0 - (_wall_jump_timer / WALL_JUMP_DURATION)
		translation.y = 0.8 + sin(jp * PI) * 0.62
	elif abs(translation.y - 0.8) > 0.02:
		translation.y = 0.8

	var target_pos: Vector3 = global_transform.origin
	if rules and rules.has_method("get_set_piece_target_for_actor"):
		target_pos = rules.get_set_piece_target_for_actor(self)
	elif home_position != Vector3.ZERO:
		target_pos = home_position

	var my_pos: Vector3 = global_transform.origin
	var to_target: Vector3 = target_pos - my_pos
	to_target.y = 0.0
	var dist: float = to_target.length()

	if dist > 0.25:
		var spd: float = sprint_speed if dist > 5.0 else move_speed
		target_facing = to_target.normalized()
		target_velocity = target_facing * spd
	else:
		target_velocity = Vector3.ZERO
		if ball_ref and is_instance_valid(ball_ref):
			var to_b: Vector3 = ball_ref.global_transform.origin - my_pos
			to_b.y = 0.0
			if to_b.length_squared() > 0.01:
				target_facing = to_b.normalized()

	velocity = velocity.linear_interpolate(target_velocity, clamp(10.0 * delta, 0.0, 1.0))
	if target_facing.length_squared() > 0.001:
		facing_direction = facing_direction.linear_interpolate(target_facing, clamp(8.5 * delta, 0.0, 1.0)).normalized()
	velocity = move_and_slide(velocity, Vector3.UP)

	# En tiro libre activo, impedir que cualquier jugador defensor avance a menos de 9.15 m del balón
	if rules and ("is_taking_free_kick" in rules and rules.is_taking_free_kick or ("free_kick_pause_timer" in rules and rules.free_kick_pause_timer > 0.0)):
		var is_defending_fk: bool = ("pending_restart_team" in rules and (is_player_team != (rules.pending_restart_team == 1)))
		if is_defending_fk and role != "goalkeeper" and "pending_restart_spot" in rules:
			var spot_fk: Vector3 = rules.pending_restart_spot
			var diff_fk: Vector3 = translation - spot_fk
			diff_fk.y = 0.0
			if diff_fk.length() < 9.15:
				var push_fk: Vector3 = diff_fk.normalized() if diff_fk.length() > 0.01 else Vector3(0.0, 0.0, -rules.pending_restart_team)
				translation.x = clamp(spot_fk.x + push_fk.x * 9.15, -32.8, 32.8)
				translation.z = clamp(spot_fk.z + push_fk.z * 9.15, -50.8, 50.8)
			var to_ball_fk: Vector3 = spot_fk - translation
			to_ball_fk.y = 0.0
			if to_ball_fk.length_squared() > 0.01:
				facing_direction = to_ball_fk.normalized()
				target_facing = facing_direction

	var target_look: Vector3 = translation + facing_direction
	target_look.y = translation.y
	if translation.distance_squared_to(target_look) > 0.001:
		look_at(target_look, Vector3.UP)

	var set_piece_spd: float = Vector2(velocity.x, velocity.z).length()
	KitPalette.update_pitch_locomotion(self, set_piece_spd, set_piece_spd > 6.2, _pitch_action_timer)

# -------------------------------------------------------------------------
# 1. COMPORTAMIENTO DE PORTEROS ("goalkeeper")
# -------------------------------------------------------------------------
func _process_goalkeeper(delta: float, _decision_ready: bool = true) -> void:
	if not ball_ref or not is_instance_valid(ball_ref):
		target_velocity = Vector3.ZERO
		return

	if _gk_reaction_timer > 0.0:
		_gk_reaction_timer = max(0.0, _gk_reaction_timer - delta)
	if _gk_shot_delay > 0.0:
		_gk_shot_delay = max(0.0, _gk_shot_delay - delta)

	# Curva de dificultad del portero por jornada (J1=0.0 accesible -> J8=1.0 exigente; aliado equilibrado)
	var gk_t: float = clamp(0.35 + matchday_press_intensity * 0.45, 0.35, 0.80) if is_player_team else clamp(matchday_press_intensity, 0.0, 1.0)

	var ball_pos: Vector3 = ball_ref.global_transform.origin
	var ball_vel: Vector3 = ball_ref.linear_velocity
	var my_pos: Vector3 = global_transform.origin
	var own_goal_z: float = 52.5 if is_player_team else -52.5
	var atk_dir: float = -1.0 if is_player_team else 1.0
	var ball_dist_z: float = abs(ball_pos.z - own_goal_z)

	# Si el balón ya cruzó la línea de gol, no desviarlo ni atajarlo de forma antinatural
	var ball_already_in_goal: bool = (ball_pos.z >= 52.35) if is_player_team else (ball_pos.z <= -52.35)
	if ball_already_in_goal:
		target_velocity = Vector3.ZERO
		_clamp_goalkeeper_zone()
		return

	# Lectura de disparos entrantes vs centros altos vs 1v1 (achique) vs balón suelto en área chica
	var h_ball_vel := Vector3(ball_vel.x, 0.0, ball_vel.z)
	var h_ball_spd: float = h_ball_vel.length()
	var moving_towards_goal: bool = ((ball_vel.z > 3.2) if is_player_team else (ball_vel.z < -3.2)) and ball_dist_z <= 36.0
	var is_incoming_shot: bool = moving_towards_goal and ((h_ball_spd >= 8.5 and abs(ball_pos.x) <= 22.0) or (ball_dist_z <= 14.5 and h_ball_spd >= 5.5 and abs(ball_pos.x) <= 15.0))
	var is_high_cross: bool = (ball_pos.y > 1.35) and ball_dist_z <= 13.0 and abs(ball_pos.x) <= 12.5
	var carrier = _find_any_ball_carrier()
	var carrier_is_opp: bool = false
	if carrier != null and is_instance_valid(carrier):
		var c_is_ally: bool = carrier.is_in_group("player") or ("is_player_team" in carrier and carrier.is_player_team)
		carrier_is_opp = (c_is_ally != is_player_team)
	var is_opp_breakaway: bool = carrier_is_opp and ball_dist_z <= 17.5 and abs(ball_pos.x) <= 18.0 and _is_gk_1v1_threat(ball_pos, atk_dir)
	var is_loose_box_ball: bool = (carrier == null) and (not is_incoming_shot) and ball_pos.y <= 1.25 and ball_dist_z <= 7.2 and abs(ball_pos.x) <= 4.6 and h_ball_spd < 7.5

	# Detectar inicio de nuevo disparo para aplicar tiempo de reacción y error de lectura humano
	if is_incoming_shot:
		if not _gk_shot_seen:
			_gk_shot_seen = true
			_gk_shot_delay = lerp(0.24, 0.04, gk_t)
			var err_span: float = lerp(0.95, 0.10, gk_t)
			_gk_pred_error = rand_range(-err_span, err_span)
	else:
		_gk_shot_seen = false
		_gk_pred_error = 0.0

	# Posición Z inteligente dentro del área chica (achique en 1v1, salida a balón suelto o centro)
	var base_gk_z: float = GK_LINE_Z if is_player_team else -GK_LINE_Z
	var step_out: float = 0.0
	if is_loose_box_ball:
		step_out = (ball_pos.z - base_gk_z)
	elif is_opp_breakaway:
		# Achique agresivo hacia el límite del área chica para reducir el ángulo de tiro
		step_out = atk_dir * lerp(2.2, 3.3, gk_t)
	elif is_high_cross and ball_dist_z <= 9.5 and abs(ball_pos.x) <= 7.5:
		step_out = atk_dir * lerp(1.6, 2.2, gk_t)
	elif ball_dist_z <= 18.0 and abs(ball_pos.x) <= 18.0:
		step_out = atk_dir * lerp(1.25, 2.0, gk_t)
	var target_z: float = base_gk_z + step_out
	if is_player_team:
		target_z = clamp(target_z, GK_MIN_DEPTH_Z, GK_MAX_DEPTH_Z)
	else:
		target_z = clamp(target_z, -GK_MAX_DEPTH_Z, -GK_MIN_DEPTH_Z)

	var target_x: float = 0.0
	var move_cap_x: float = move_speed * lerp(0.72, 1.0, gk_t)
	if is_incoming_shot and abs(ball_vel.z) > 0.5:
		if _gk_shot_delay > 0.0:
			target_x = clamp(ball_pos.x * 0.45, -GK_MAX_X, GK_MAX_X)
			move_cap_x = move_speed * 0.50
		else:
			var t_cross: float = clamp((my_pos.z - ball_pos.z) / ball_vel.z, 0.0, 1.15)
			var curve_shift: float = 0.0
			if "magnus_spin" in ball_ref and abs(ball_ref.magnus_spin) > 0.05:
				curve_shift = float(ball_ref.magnus_spin) * 1.45 * 0.5 * t_cross * t_cross * lerp(0.25, 0.75, gk_t)
			var pred_x: float = ball_pos.x + ball_vel.x * t_cross + curve_shift + _gk_pred_error
			if abs(pred_x) <= 4.6:
				target_x = clamp(pred_x, -GK_MAX_X, GK_MAX_X)
				move_cap_x = sprint_speed * lerp(0.62, 1.0, gk_t)
			else:
				# Disparo desviado fuera de postes: cubrir el palo cercano sin tirarse fuera de sitio
				target_x = clamp(sign(pred_x) * 2.2, -GK_MAX_X, GK_MAX_X)
				move_cap_x = move_speed * 0.75
	elif is_loose_box_ball:
		target_x = clamp(ball_pos.x, -GK_MAX_X, GK_MAX_X)
		move_cap_x = sprint_speed * lerp(0.75, 1.0, gk_t)
	elif is_high_cross:
		target_x = clamp(ball_pos.x * lerp(0.65, 0.90, gk_t), -GK_MAX_X, GK_MAX_X)
		move_cap_x = sprint_speed * lerp(0.62, 0.95, gk_t)
	else:
		# Bisectriz geométrica entre el balón y el centro de portería + cobertura del palo cercano
		var gk_depth_from_line: float = abs(target_z - own_goal_z)
		var geom_ratio: float = clamp(gk_depth_from_line / max(ball_dist_z, 2.0), 0.12, 0.92)
		var bisector_x: float = ball_pos.x * geom_ratio
		var near_post_bias: float = 0.0
		if ball_dist_z <= 22.0 and abs(ball_pos.x) > 3.5:
			near_post_bias = clamp(ball_pos.x * 0.16, -1.0, 1.0)
		var track_blend: float = lerp(0.75, 1.0, gk_t)
		target_x = clamp((bisector_x + near_post_bias) * track_blend, -GK_MAX_X, GK_MAX_X)
		if is_opp_breakaway:
			move_cap_x = sprint_speed * lerp(0.72, 0.98, gk_t)

	var diff_x: float = target_x - my_pos.x
	var track_gain: float = lerp(4.6, 7.6, gk_t)
	if abs(diff_x) > 0.08:
		target_velocity.x = sign(diff_x) * min(abs(diff_x) * track_gain, move_cap_x)
	else:
		target_velocity.x = 0.0

	var diff_z: float = target_z - my_pos.z
	var z_cap: float = sprint_speed if (is_opp_breakaway or is_loose_box_ball) else move_speed
	target_velocity.z = clamp(diff_z * 5.5, -z_cap, z_cap)
	target_velocity.y = 0.0

	_clamp_goalkeeper_zone()

	var to_ball_look: Vector3 = ball_pos - my_pos
	to_ball_look.y = 0.0
	if to_ball_look.length_squared() > 0.05:
		target_facing = to_ball_look.normalized()

	# Parada / desvío seguro / distribución inteligente (corta vs larga) escalada por jornada
	if kick_cooldown <= 0.0 and _gk_reaction_timer <= 0.0 and _gk_shot_delay <= 0.05 and ball_pos.y <= 2.55:
		var dist_xz: float = Vector2(ball_pos.x - my_pos.x, ball_pos.z - my_pos.z).length()
		var ball_speed: float = ball_vel.length()
		var save_reach: float = lerp(1.28, 1.90, gk_t) if (is_incoming_shot or is_high_cross or is_opp_breakaway) else lerp(1.18, 1.60, gk_t)
		var max_save_speed: float = lerp(21.0, 30.0, gk_t)
		var in_box_reach: bool = (ball_dist_z <= 7.5 and abs(ball_pos.x) <= 4.6 and dist_xz <= save_reach)
		if dist_xz <= save_reach or in_box_reach:
			if ball_speed < max_save_speed:
				var clear_dir: Vector3
				var clear_speed: float
				var clear_vy: float
				var gk_save_anim: String = "gk_despeje"
				var gk_save_dur: float = 0.58
				var gk_save_spd: float = 1.15
				var gk_save_start: float = -1.0
				var dist_receiver = null
				var must_parry: bool = (is_incoming_shot and (ball_speed >= 23.0 or (ball_dist_z <= 8.5 and ball_speed >= 17.5)))
				if must_parry:
					# Desvío seguro hacia la banda/córner con menos rivales (evitar rebotes al delantero)
					var parry_side: float = _choose_safe_parry_side(ball_pos, own_goal_z)
					clear_dir = Vector3(parry_side * 0.84, 0.0, atk_dir * 0.54).normalized()
					clear_speed = clamp(ball_speed * 0.58, 12.5, 19.5)
					clear_vy = 2.1
					var dive_right: bool = (ball_pos - my_pos).dot(global_transform.basis.x) >= 0.0
					gk_save_anim = "gk_estirada_r" if dive_right else "gk_estirada_l"
					gk_save_dur = 0.72
					gk_save_spd = 1.35
					gk_save_start = 0.34
				else:
					# Controla y decide salida limpia (pase corto/mano si hay carril libre o despeje largo)
					var plan: Dictionary = _find_gk_distribution_plan(ball_pos, atk_dir)
					var clear_target: Vector3 = plan["pos"]
					dist_receiver = plan["node"]
					var is_short_build: bool = plan["is_short"]
					var clear_vec: Vector3 = clear_target - ball_pos
					clear_vec.y = 0.0
					clear_dir = clear_vec.normalized() if clear_vec.length_squared() > 0.01 else Vector3(0.0, 0.0, atk_dir)
					if is_short_build:
						clear_speed = clamp(clear_vec.length() * 0.76 + 6.8, 13.5, 20.5)
						clear_vy = 1.6
					else:
						clear_speed = clamp(clear_vec.length() * 0.74 + 10.5, 20.5, 26.8)
						clear_vy = 3.8
					if ball_pos.y > 1.05:
						gk_save_anim = "gk_atajar"
						gk_save_dur = 0.62
						gk_save_spd = 1.2
					elif is_short_build:
						gk_save_anim = "gk_saque_mano"
						gk_save_dur = 0.65
						gk_save_spd = 1.25
				var clear_impulse = Vector3(clear_dir.x * clear_speed, clear_vy, clear_dir.z * clear_speed)
				ball_ref.linear_velocity = clear_impulse
				ball_ref.angular_velocity = Vector3(clear_impulse.z * 0.8, 0.0, -clear_impulse.x * 0.8)
				var am_gk = get_node_or_null("/root/AudioManager")
				if am_gk and am_gk.has_method("play_football_kick"):
					am_gk.play_football_kick("power", false)
				if ball_ref.has_method("clear_spin"):
					ball_ref.clear_spin()
				if dist_receiver and is_instance_valid(dist_receiver) and dist_receiver.has_method("on_incoming_pass"):
					if "last_passer_id" in dist_receiver:
						dist_receiver.on_incoming_pass(get_instance_id())
					else:
						dist_receiver.on_incoming_pass()
				_record_ball_touch()
				kick_cooldown = lerp(0.85, 0.56, gk_t)
				_gk_reaction_timer = lerp(0.36, 0.14, gk_t)
				_pitch_action_timer = gk_save_dur
				KitPalette.trigger_pitch_action(self, gk_save_anim, gk_save_spd, gk_save_start)
				print("[AI Goalkeeper] Parada y distribución (%s) en %s! Vel. balón: %.1f" % [("desvío" if must_parry else "salida"), ("Sur" if is_player_team else "Norte"), ball_speed])
			else:
				_gk_reaction_timer = 0.18
				print("[AI Goalkeeper] Disparo imparable superó al portero! Vel: %.1f" % ball_speed)

func _is_gk_1v1_threat(ball_pos: Vector3, atk_dir: float) -> bool:
	var own_goal_z: float = 52.5 if is_player_team else -52.5
	var ball_to_goal: float = abs(ball_pos.z - own_goal_z)
	var tree = get_tree()
	if not tree:
		return false
	var ally_grp: String = "teammates" if is_player_team else "opponents"
	for m in tree.get_nodes_in_group(ally_grp):
		if m == self or not _is_actor_active_outfield(m):
			continue
		var mp: Vector3 = m.global_transform.origin
		var m_to_goal: float = abs(mp.z - own_goal_z)
		# Si un defensor nuestro está entre el atacante y nuestra portería a poca distancia lateral, no es 1v1 puro
		if m_to_goal < ball_to_goal - 0.5 and abs(mp.x - ball_pos.x) <= 5.5:
			return false
	return true

func _choose_safe_parry_side(ball_pos: Vector3, own_goal_z: float) -> float:
	var opp_nodes: Array = _get_active_opponents()
	var left_danger: float = 0.0
	var right_danger: float = 0.0
	for n in opp_nodes:
		var op: Vector3 = n.global_transform.origin
		if abs(op.z - own_goal_z) > 22.0:
			continue
		var d: float = max(1.5, Vector2(op.x - ball_pos.x, op.z - ball_pos.z).length())
		if op.x < 0.0:
			left_danger += 12.0 / d
		else:
			right_danger += 12.0 / d
	if abs(left_danger - right_danger) > 0.35:
		return 1.0 if left_danger > right_danger else -1.0
	return sign(ball_pos.x) if abs(ball_pos.x) > 0.35 else (1.0 if randf() >= 0.5 else -1.0)

func _clamp_goalkeeper_zone() -> void:
	translation.x = clamp(translation.x, -GK_MAX_X, GK_MAX_X)
	if is_player_team:
		translation.z = clamp(translation.z, GK_MIN_DEPTH_Z, GK_MAX_DEPTH_Z)
	else:
		translation.z = clamp(translation.z, -GK_MAX_DEPTH_Z, -GK_MIN_DEPTH_Z)

func _find_gk_distribution_plan(ball_pos: Vector3, atk_dir: float) -> Dictionary:
	var tree = get_tree()
	if tree:
		var grp: String = "teammates" if is_player_team else "opponents"
		var opp_nodes: Array = _get_active_opponents()
		var candidates: Array = []
		for m in tree.get_nodes_in_group(grp):
			if _is_actor_active_outfield(m):
				candidates.append(m)
		if is_player_team:
			for p in tree.get_nodes_in_group("player"):
				if p is Spatial and is_instance_valid(p):
					candidates.append(p)

		var best_short_node = null
		var best_short_pos: Vector3 = Vector3.ZERO
		var best_short_score: float = -9999.0
		var best_long_node = null
		var best_long_pos: Vector3 = Vector3.ZERO
		var best_long_score: float = -9999.0

		for m in candidates:
			var m_pos: Vector3 = m.global_transform.origin
			var advance: float = (m_pos.z - ball_pos.z) * atk_dir
			var dist: float = ball_pos.distance_to(m_pos)
			if advance < 7.0 or dist > 46.0:
				continue
			var nearest_opp: float = _min_dist_to_nodes(m_pos, opp_nodes)
			var lane_risk: float = _compute_pass_lane_risk(ball_pos, m_pos, opp_nodes)
			var wide_bonus: float = abs(m_pos.x) * 0.38

			# Opción 1: Salida corta limpia (saque de mano / pase raso a lateral o pivote libre)
			if dist <= 26.0 and nearest_opp >= 3.8 and lane_risk < 6.0:
				var s_score: float = 16.0 + nearest_opp * 1.6 + wide_bonus - lane_risk * 1.8 + advance * 0.20
				if s_score > best_short_score:
					best_short_score = s_score
					best_short_pos = m_pos
					best_short_node = m

			# Opción 2: Salida larga a banda o delantero desmarcado
			if advance >= 16.0 and nearest_opp >= 3.2 and lane_risk < 10.5:
				var atk_bonus: float = 4.5 if (m.is_in_group("player") or ("tactical_slot" in m and m.tactical_slot in ["ST", "LST", "RST", "LW", "RW"])) else 0.0
				var l_score: float = 12.0 + nearest_opp * 1.4 + wide_bonus + advance * 0.28 + atk_bonus - lane_risk * 1.1
				if l_score > best_long_score:
					best_long_score = l_score
					best_long_pos = m_pos
					best_long_node = m

		# Preferir salida corta limpia si existe con muy bajo riesgo; si presionan arriba, lanzar largo
		if best_short_node != null and (best_long_node == null or best_short_score >= best_long_score - 3.0):
			return {"pos": best_short_pos, "node": best_short_node, "is_short": true}
		if best_long_node != null:
			return {"pos": best_long_pos, "node": best_long_node, "is_short": false}

	var own_goal_z: float = 52.5 if is_player_team else -52.5
	var safe_side: float = _choose_safe_parry_side(ball_pos, own_goal_z)
	return {"pos": Vector3(safe_side * 23.0, 0.8, ball_pos.z + atk_dir * 32.0), "node": null, "is_short": false}

func _find_gk_distribution_target(ball_pos: Vector3, atk_dir: float) -> Vector3:
	return _find_gk_distribution_plan(ball_pos, atk_dir)["pos"]

# -------------------------------------------------------------------------
# 2. COMPORTAMIENTO DE RIVALES DE CAMPO ("opponent")
# -------------------------------------------------------------------------
func _process_opponent(delta: float, decision_ready: bool = true) -> void:
	_process_field_player(delta, decision_ready)

# -------------------------------------------------------------------------
# 3. COMPORTAMIENTO DE COMPAÑERO ALIADO ("teammate")
# -------------------------------------------------------------------------
func _process_teammate(delta: float, decision_ready: bool = true) -> void:
	if not ball_ref or not is_instance_valid(ball_ref):
		target_velocity = Vector3.ZERO
		return

	var my_pos: Vector3 = global_transform.origin
	var speed_mult: float = 0.8 if (enable_stamina_fatigue and is_exhausted) else 1.0

	# Estado prioritario de desmarque y no-intercepción tras dar el pase a Ryu
	if unmark_timer > 0.0:
		has_ball = false
		is_dribbling = false
		var ryu = _find_ryu()
		if ryu:
			var ryu_pos = ryu.global_transform.origin
			var flank_x: float = 12.0 if ryu_pos.x <= 0.0 else -12.0
			var unmark_z: float = clamp(ryu_pos.z - 6.5, -44.0, 44.0)
			var target_pos = Vector3(flank_x, 0.8, unmark_z)

			var diff_ryu = target_pos - ryu_pos
			diff_ryu.y = 0.0
			if diff_ryu.length() < 5.0:
				var away_dir = diff_ryu.normalized() if diff_ryu.length() > 0.01 else Vector3(1, 0, 0)
				target_pos = ryu_pos + away_dir * 5.2

			var to_target = target_pos - my_pos
			to_target.y = 0.0
			if to_target.length() > 0.4:
				target_facing = to_target.normalized()
				target_velocity = target_facing * move_speed * speed_mult
			else:
				target_velocity = Vector3.ZERO
				target_facing = Vector3(0, 0, -1)
		return

	# En Entrenamiento Etapa 1 (Rondo de Pases): mantener estación y devolver el pase a Ryu
	if training_drill_mode == 1:
		var ryu_t = _find_ryu()
		if has_ball:
			target_velocity = Vector3.ZERO
			if ryu_t and is_instance_valid(ryu_t):
				var to_r: Vector3 = ryu_t.global_transform.origin - my_pos
				to_r.y = 0.0
				if to_r.length_squared() > 0.01:
					target_facing = to_r.normalized()
				if ball_hold_time >= 0.45:
					receive_pass_call(ryu_t)
					unmark_timer = 0.0
					pass_to_player_cooldown = 0.35
					possession_cooldown = 0.35
			return
		# Recepción limpia de pases de Ryu en el rondo (incluyendo pases manuales)
		var b_pos_t: Vector3 = ball_ref.global_transform.origin
		var dist_b_t: float = Vector2(b_pos_t.x - my_pos.x, b_pos_t.z - my_pos.z).length()
		var ryu_ctrl_t: bool = ryu_t != null and (("is_dribbling" in ryu_t and ryu_t.is_dribbling) or ("is_ball_controlled" in ryu_t and ryu_t.is_ball_controlled))
		if not ryu_ctrl_t and dist_b_t <= 2.3 and b_pos_t.y <= 1.5 and kick_cooldown <= 0.0 and possession_cooldown <= 0.0:
			ball_ref.linear_velocity *= 0.2
			has_ball = true
			is_dribbling = true
			ball_hold_time = 0.0
			expecting_pass = false
			pass_receive_timer = 0.0
			if ryu_t and "manual_aim_mode" in ryu_t and ryu_t.manual_aim_mode:
				var hud_t = _find_pitch_hud()
				if hud_t and hud_t.has_method("on_training_manual_pass_received"):
					hud_t.on_training_manual_pass_received()
			return
		# Mantener posición en la estación de rondo mirando hacia Ryu/balón
		var to_home: Vector3 = home_position - my_pos
		to_home.y = 0.0
		if expecting_pass and not ryu_ctrl_t and dist_b_t <= 10.0:
			var to_bt: Vector3 = b_pos_t - my_pos
			to_bt.y = 0.0
			if to_bt.length() > 0.3:
				target_facing = to_bt.normalized()
				target_velocity = target_facing * move_speed
			else:
				target_velocity = Vector3.ZERO
		elif to_home.length() > 0.6:
			target_facing = to_home.normalized()
			target_velocity = target_facing * move_speed
		else:
			target_velocity = Vector3.ZERO
			var look_v: Vector3 = (ryu_t.global_transform.origin if ryu_t else b_pos_t) - my_pos
			look_v.y = 0.0
			if look_v.length_squared() > 0.01:
				target_facing = look_v.normalized()
		return

	_process_field_player(delta, decision_ready)

func get_tactical_decision_family() -> String:
	return TacticalDecisionTreeScript.get_position_family(tactical_slot, role)

func evaluate_tactical_decision(decision_ready: bool = true) -> Dictionary:
	var ctx = _build_tactical_context(decision_ready)
	return TacticalDecisionTreeScript.evaluate(self, ctx)

func _determine_possession_phase(carrier: Node, carrier_is_ally: bool, ball_pos: Vector3, opp_nodes: Array) -> String:
	if has_ball:
		return "self_has_ball"
	if carrier != null:
		return "team_attack" if (carrier_is_ally == is_player_team) else "team_defend"

	# Balón en vuelo o suelto: mantener continuidad ofensiva/defensiva durante pases
	var ally_expecting: bool = _any_team_member_expecting_pass(is_player_team)
	var opp_expecting: bool = _any_team_member_expecting_pass(not is_player_team)
	if ally_expecting and not opp_expecting:
		return "team_attack"
	if opp_expecting and not ally_expecting:
		return "team_defend"

	var ball_spd: float = ball_ref.linear_velocity.length() if (ball_ref and is_instance_valid(ball_ref)) else 0.0
	if ball_spd > 3.5:
		var rules = _find_match_rules()
		if rules and "last_touch_team" in rules and rules.last_touch_team != 0:
			var my_team_sign: int = 1 if is_player_team else -1
			var nearest_opp_to_ball: float = _min_dist_to_nodes(ball_pos, opp_nodes)
			if rules.last_touch_team == my_team_sign and nearest_opp_to_ball > 2.8:
				return "team_attack"
			elif rules.last_touch_team == -my_team_sign:
				return "team_defend"

	return "contested"

func _build_tactical_context(decision_ready: bool) -> Dictionary:
	_resolve_ball()
	var my_pos: Vector3 = global_transform.origin
	var ball_pos: Vector3 = ball_ref.global_transform.origin if (ball_ref and is_instance_valid(ball_ref)) else my_pos
	var attack_dir_z: float = -1.0 if is_player_team else 1.0
	var opp_goal_z: float = -52.5 if attack_dir_z < 0.0 else 52.5
	var own_goal_z: float = 52.5 if attack_dir_z < 0.0 else -52.5

	var carrier = _find_any_ball_carrier()
	var carrier_is_ally: bool = false
	if carrier != null:
		if carrier.is_in_group("player"):
			carrier_is_ally = true
		elif "is_player_team" in carrier:
			carrier_is_ally = carrier.is_player_team

	var opp_nodes: Array = _get_active_opponents()
	var possession_phase: String = _determine_possession_phase(carrier, carrier_is_ally, ball_pos, opp_nodes)
	var team_has_ball: bool = (possession_phase == "team_attack")
	var raw_chase_target: Vector3 = carrier.global_transform.origin if (carrier and is_instance_valid(carrier)) else ball_pos
	if carrier and is_instance_valid(carrier) and "velocity" in carrier:
		var cvel: Vector3 = carrier.velocity
		cvel.y = 0.0
		if cvel.length_squared() > 1.0:
			raw_chase_target += cvel * 0.15
	elif ball_ref and is_instance_valid(ball_ref):
		var bvel: Vector3 = ball_ref.linear_velocity
		bvel.y = 0.0
		if bvel.length_squared() > 1.5:
			raw_chase_target += bvel * 0.18

	# En defensa contra portador lejano, aproximar ligeramente perfilado hacia portería propia (goal-side)
	var chase_target: Vector3 = raw_chase_target
	if possession_phase == "team_defend" and carrier and is_instance_valid(carrier):
		var dist_to_carrier: float = Vector2(raw_chase_target.x - my_pos.x, raw_chase_target.z - my_pos.z).length()
		if dist_to_carrier > 2.8:
			var to_own_goal: Vector3 = Vector3(0.0, 0.0, own_goal_z) - raw_chase_target
			to_own_goal.y = 0.0
			if to_own_goal.length_squared() > 0.01:
				chase_target = raw_chase_target + to_own_goal.normalized() * 0.65
				chase_target.y = 0.8

	var my_zone: String = TacticalDecisionTreeScript.classify_zone(my_pos, attack_dir_z)
	var ball_zone: String = TacticalDecisionTreeScript.classify_zone(ball_pos, attack_dir_z)
	var my_lane: String = TacticalDecisionTreeScript.classify_lane(my_pos)
	var ball_lane: String = TacticalDecisionTreeScript.classify_lane(ball_pos)
	var offside_line_z: float = _compute_opponent_offside_line_z(attack_dir_z)
	var team_tactic: int = _get_effective_tactic_index()

	var press_rank: int = _get_press_rank(raw_chase_target)
	var is_presser: bool = (press_rank == 0)
	var is_second_presser: bool = (press_rank == 1)

	var tactical_home: Vector3 = _get_tactical_home_pos(ball_pos, team_has_ball or has_ball) + _get_separation_vector(4.5)
	tactical_home.x = clamp(tactical_home.x, -32.2, 32.2)
	var own_gk_z: float = _get_own_gk_z()
	if is_player_team:
		tactical_home.z = clamp(tactical_home.z, -49.5, min(48.5, own_gk_z - 2.6))
	else:
		tactical_home.z = clamp(tactical_home.z, max(-48.5, own_gk_z + 2.6), 49.5)

	var opp_info: Dictionary = _analyze_opponent_pressure(attack_dir_z, opp_nodes)
	var opp_goal_dist: float = Vector2(my_pos.x, my_pos.z - opp_goal_z).length()
	var own_goal_dist: float = Vector2(ball_pos.x, ball_pos.z - own_goal_z).length()

	var pass_options: Dictionary = {"safe": null, "mid": null, "forward": null, "switch": null, "box": null, "through": null, "box_shot_quality": 0.0}
	var has_clear_shot: bool = false
	var shot_quality: float = 0.0
	var dribble_space_target: Vector3 = Vector3(my_pos.x, 0.8, my_pos.z + attack_dir_z * 8.0)

	if has_ball:
		pass_options = _find_best_pass_options(attack_dir_z, ball_pos, offside_line_z, my_zone, opp_nodes)
		shot_quality = _evaluate_shot_quality_from(my_pos, attack_dir_z, opp_nodes)
		has_clear_shot = shot_quality > 0.0
		dribble_space_target = _compute_evasive_dribble_target(attack_dir_z, my_zone, opp_nodes)

	var intercept_info: Dictionary = {"can_intercept": false, "target": ball_pos}
	var cover_target: Vector3 = tactical_home
	var mark_target = null
	var support_spot: Vector3 = tactical_home
	if team_has_ball and not has_ball:
		support_spot = _compute_best_support_spot(ball_pos, carrier, attack_dir_z, tactical_home, offside_line_z, opp_nodes)
	if not has_ball and not team_has_ball:
		intercept_info = _compute_interception_info(ball_pos, carrier)
		cover_target = _compute_cover_target(raw_chase_target, attack_dir_z, ball_zone)
		mark_target = _compute_mark_target(tactical_home, attack_dir_z, ball_zone, carrier, opp_nodes)

	return {
		"my_pos": my_pos,
		"ball_pos": ball_pos,
		"attack_dir_z": attack_dir_z,
		"decision_ready": decision_ready,
		"dist_to_ball": my_pos.distance_to(ball_pos),
		"possession_phase": possession_phase,
		"team_has_ball": team_has_ball,
		"carrier": carrier,
		"chase_target": chase_target,
		"support_spot": support_spot,
		"my_zone": my_zone,
		"ball_zone": ball_zone,
		"my_lane": my_lane,
		"ball_lane": ball_lane,
		"ball_progress": clamp((ball_pos.z * attack_dir_z) / 52.5, -1.0, 1.0),
		"my_progress": clamp((my_pos.z * attack_dir_z) / 52.5, -1.0, 1.0),
		"opp_goal_dist": opp_goal_dist,
		"own_goal_dist": own_goal_dist,
		"offside_line_z": offside_line_z,
		"team_tactic": team_tactic,
		"press_rank": press_rank,
		"is_presser": is_presser,
		"is_second_presser": is_second_presser,
		"tactical_home": tactical_home,
		"nearest_opp_dist": opp_info["dist"],
		"nearest_opp_pos": opp_info["pos"],
		"opp_in_front_dist": opp_info["front_dist"],
		"pressure_count": opp_info["pressure_count"],
		"is_under_pressure": opp_info["is_under_pressure"],
		"is_heavy_pressure": opp_info["is_heavy_pressure"],
		"ball_hold_time": ball_hold_time,
		"matchday": current_matchday,
		"press_intensity": matchday_press_intensity,
		"has_clear_shot": has_clear_shot,
		"shot_quality": shot_quality,
		"front_space_clear": (opp_info["front_dist"] > 7.5 and opp_info["dist"] > 4.6),
		"dribble_space_target": dribble_space_target,
		"best_safe_pass": pass_options["safe"],
		"best_mid_pass": pass_options["mid"],
		"best_forward_pass": pass_options["forward"],
		"best_switch_pass": pass_options["switch"],
		"best_box_target": pass_options["box"],
		"best_through_pass": pass_options["through"],
		"box_target_shot_quality": pass_options["box_shot_quality"],
		"can_intercept": intercept_info["can_intercept"],
		"intercept_target": intercept_info["target"],
		"cover_target": cover_target,
		"mark_target": mark_target
	}

func _process_field_player(_delta: float, decision_ready: bool = true) -> void:
	if not ball_ref or not is_instance_valid(ball_ref):
		target_velocity = Vector3.ZERO
		return

	var my_pos: Vector3 = global_transform.origin
	var ball_pos: Vector3 = ball_ref.global_transform.origin
	var speed_mult: float = 0.8 if (enable_stamina_fatigue and is_exhausted) else 1.0
	var urgent_ball_eval: bool = false
	if has_ball:
		var opp_gz_now: float = -52.5 if is_player_team else 52.5
		if abs(my_pos.z - opp_gz_now) <= 18.0 and abs(my_pos.x) <= 21.0:
			urgent_ball_eval = true
		elif _cached_ctx.get("nearest_opp_dist", 99.0) < 2.6:
			urgent_ball_eval = true
	var needs_eval: bool = decision_ready or urgent_ball_eval or _cached_decision.empty() or _cached_ctx.empty() or (has_ball != _prev_has_ball) or (expecting_pass != _prev_expecting_pass)
	var ctx: Dictionary
	var decision: Dictionary
	if needs_eval:
		ctx = _build_tactical_context(true)
		decision = TacticalDecisionTreeScript.evaluate(self, ctx)
		_cached_ctx = ctx
		_cached_decision = decision
		_prev_has_ball = has_ball
		_prev_expecting_pass = expecting_pass
	else:
		ctx = _cached_ctx
		decision = _cached_decision
		var c = ctx.get("carrier", null)
		if c != null:
			if not is_instance_valid(c):
				ctx["carrier"] = null
			else:
				var still_has: bool = ("has_ball" in c and c.has_ball) or ("is_dribbling" in c and c.is_dribbling) or ("is_ball_controlled" in c and c.is_ball_controlled)
				if not still_has:
					ctx["carrier"] = null
	var action: String = decision.get("action", "hold_line")
	var target: Vector3 = decision.get("target", my_pos)
	var speed_mode: String = decision.get("speed_mode", "move")
	if not needs_eval and action == "press" and not has_ball:
		var live_carrier = ctx.get("carrier", null)
		target = live_carrier.global_transform.origin if (live_carrier and is_instance_valid(live_carrier)) else ball_pos

	if has_ball:
		if ball_pos.y > 1.55:
			has_ball = false
			is_dribbling = false
			ball_hold_time = 0.5
			return
		_record_ball_touch()
		if action == "shoot" and kick_cooldown <= 0.0:
			var goal_z: float = -52.5 if is_player_team else 52.5
			# Apuntar al palo contrario a la posición del portero rival
			var opp_gk_x: float = _get_opp_gk_x()
			var aim_x: float
			if opp_gk_x > 0.35:
				aim_x = rand_range(-3.0, -1.4)
			elif opp_gk_x < -0.35:
				aim_x = rand_range(1.4, 3.0)
			else:
				aim_x = rand_range(-2.8, 2.8)
			var shot_target = Vector3(aim_x, 0.5, goal_z)
			var shot_vec = shot_target - ball_pos
			var shot_dist: float = Vector2(shot_vec.x, shot_vec.z).length()
			var shot_dir = shot_vec.normalized()
			var shot_spd: float = clamp(22.5 + shot_dist * 0.35, 23.0, 29.5)
			var shot_vy: float = clamp(rand_range(1.4, 3.0) + shot_dist * 0.035, 1.5, 3.8)
			var shot_impulse = Vector3(shot_dir.x * shot_spd, shot_vy, shot_dir.z * shot_spd)
			ball_ref.linear_velocity = shot_impulse
			ball_ref.angular_velocity = Vector3(shot_impulse.z * 1.4, 1.8, -shot_impulse.x * 1.4)
			var am_sh = get_node_or_null("/root/AudioManager")
			if am_sh and am_sh.has_method("play_football_kick"):
				am_sh.play_football_kick("header" if ball_pos.y >= 1.15 else "power", false)
			if ball_ref.has_method("clear_spin"):
				ball_ref.clear_spin()
			has_ball = false
			is_dribbling = false
			ball_hold_time = 0.5
			kick_cooldown = 2.0
			possession_cooldown = 0.95
			_pitch_action_timer = 0.52 if ball_pos.y >= 1.15 else 0.44
			var shot_anim = "futbol_cabezazo" if ball_pos.y >= 1.15 else ("futbol_disparo_correr" if Vector2(velocity.x, velocity.z).length() > 2.2 else "futbol_disparo_quieto")
			KitPalette.trigger_pitch_action(self, shot_anim, 1.2 if ball_pos.y >= 1.15 else 1.1)
			return
		elif (action == "pass" or action == "lob_pass" or action == "through_pass") and kick_cooldown <= 0.0:
			var p_target = decision.get("pass_target", null)
			if p_target and is_instance_valid(p_target):
				_execute_ai_pass(p_target, action == "lob_pass", action == "through_pass")
				return
		elif action == "clear" and kick_cooldown <= 0.0:
			var clear_dir = (target - ball_pos)
			clear_dir.y = 0.0
			clear_dir = clear_dir.normalized() if clear_dir.length_squared() > 0.01 else Vector3(0, 0, ctx["attack_dir_z"])
			var clear_imp = Vector3(clear_dir.x * 24.5, 4.4, clear_dir.z * 24.5)
			ball_ref.linear_velocity = clear_imp
			var am_cl = get_node_or_null("/root/AudioManager")
			if am_cl and am_cl.has_method("play_football_kick"):
				am_cl.play_football_kick("header" if ball_pos.y >= 1.15 else "power", false)
			if ball_ref.has_method("clear_spin"):
				ball_ref.clear_spin()
			has_ball = false
			is_dribbling = false
			ball_hold_time = 0.5
			kick_cooldown = 1.4
			possession_cooldown = 0.75
			_pitch_action_timer = 0.50 if ball_pos.y >= 1.15 else 0.42
			KitPalette.trigger_pitch_action(self, "futbol_cabezazo" if ball_pos.y >= 1.15 else "futbol_disparo", 1.2 if ball_pos.y >= 1.15 else 1.1)
			return

		var dribble_target = Vector3(clamp(target.x, -31.2, 31.2), target.y, clamp(target.z, -49.5, 49.5))
		var to_goal = dribble_target - my_pos
		to_goal.y = 0.0
		if to_goal.length_squared() > 0.01:
			target_facing = to_goal.normalized()
			target_velocity = target_facing * dribble_speed * speed_mult
		return

	# Sin balón: recepción limpia de pases entrantes o balones sueltos en cualquier estado táctico
	var carrier = ctx.get("carrier", null)
	var dist_xz_ball: float = Vector2(ball_pos.x - my_pos.x, ball_pos.z - my_pos.z).length()
	var ball_spd_now: float = ball_ref.linear_velocity.length()
	var to_me_vec: Vector3 = my_pos - ball_pos
	to_me_vec.y = 0.0
	var ball_moving_to_me: bool = (ball_spd_now > 1.0 and to_me_vec.length_squared() > 0.01 and ball_ref.linear_velocity.dot(to_me_vec.normalized()) > 1.0)
	var is_receiving: bool = expecting_pass or ball_moving_to_me or (action == "intercept")
	var rec_radius: float = 2.25 if is_receiving else 1.55
	var rec_max_spd: float = 26.0 if is_receiving else 18.5

	if not carrier and ball_pos.y <= 1.45 and dist_xz_ball <= rec_radius and ball_spd_now <= rec_max_spd and kick_cooldown <= 0.0 and possession_cooldown <= 0.0 and pass_to_player_cooldown <= 0.0:
		# Amortiguar suavemente la velocidad del balón al tomar posesión para evitar rebotes bruscos
		ball_ref.linear_velocity.x *= 0.25
		ball_ref.linear_velocity.z *= 0.25
		ball_ref.linear_velocity.y = min(ball_ref.linear_velocity.y, 0.0)
		var front_pos: Vector3 = my_pos + facing_direction * 0.85
		front_pos.y = clamp(ball_pos.y, 0.25, 0.45)
		ball_ref.global_transform.origin = front_pos
		has_ball = true
		is_dribbling = true
		ball_hold_time = 0.0
		expecting_pass = false
		pass_receive_timer = 0.0
		_record_ball_touch()
		return

	# Si espera un pase cercano, ir al encuentro del balón en vez de alejarse
	if expecting_pass and not carrier and dist_xz_ball <= 14.0:
		var meet_vec: Vector3 = ball_pos - my_pos
		meet_vec.y = 0.0
		if meet_vec.length() > 0.25:
			target_facing = meet_vec.normalized()
			var meet_spd: float = sprint_speed if dist_xz_ball > 3.5 and not (enable_stamina_fatigue and is_exhausted) else move_speed
			target_velocity = target_facing * meet_spd * speed_mult
		else:
			target_velocity = Vector3.ZERO
		return

	# Si el equipo acaba de cobrar un tiro libre, atacar segundo palo / punto de penalti / rechaces
	var fk_rules = _find_match_rules()
	if fk_rules and "free_kick_post_kick_timer" in fk_rules and fk_rules.free_kick_post_kick_timer > 0.0 and not carrier:
		var my_id: int = get_instance_id()
		if "free_kick_attack_run_targets" in fk_rules and fk_rules.free_kick_attack_run_targets.has(my_id):
			var run_pt: Vector3 = fk_rules.free_kick_attack_run_targets[my_id]
			var to_run: Vector3 = run_pt - my_pos
			to_run.y = 0.0
			if to_run.length() > 0.55:
				target_facing = to_run.normalized()
				var run_spd: float = sprint_speed if not (enable_stamina_fatigue and is_exhausted) else move_speed
				target_velocity = target_facing * run_spd * speed_mult
				return

	# Sin balón: ejecución de movimiento según árbol táctico
	var to_dest = target - my_pos
	to_dest.y = 0.0
	var dist = to_dest.length()

	if action == "press" or action == "intercept":
		if dist > 0.1:
			target_facing = to_dest.normalized()
			var chase_spd: float = move_speed if (enable_stamina_fatigue and is_exhausted) else sprint_speed
			target_velocity = target_facing * chase_spd * speed_mult
		else:
			target_velocity = Vector3.ZERO

		if action == "press":
			carrier = ctx.get("carrier", null)
			var carrier_is_ally: bool = false
			if carrier != null:
				carrier_is_ally = carrier.is_in_group("player") or ("is_player_team" in carrier and carrier.is_player_team)

			var dist_to_carrier: float = my_pos.distance_to(carrier.global_transform.origin) if (carrier and is_instance_valid(carrier)) else dist
			if carrier and carrier != self and carrier_is_ally != is_player_team and dist_to_carrier <= 1.30 and possession_cooldown <= 0.0:
				# Posible falta excepcional solo por entrada fuerte directamente por detrás
				if tackle_cooldown <= 0.0 and "facing_direction" in carrier:
					var dot_behind = facing_direction.dot(carrier.facing_direction)
					if dot_behind > 0.82 and randf() < 0.04:
						tackle_cooldown = 4.0
						var rules = _find_match_rules()
						if rules and rules.has_method("report_foul"):
							var ai_sev: float = 1.0 if randf() < 0.25 else 0.6
							rules.report_foul(self, carrier, my_pos, ai_sev, true)
							return

				if "is_dribbling" in carrier:
					carrier.is_dribbling = false
				if "is_ball_controlled" in carrier:
					carrier.is_ball_controlled = false
				if "has_ball" in carrier:
					carrier.has_ball = false
				if carrier.has_method("lose_ball"):
					carrier.lose_ball()
				has_ball = true
				is_dribbling = true
				ball_hold_time = 0.0
				possession_cooldown = 0.75
				_record_ball_touch()
			elif not carrier and ball_pos.y <= 1.25 and Vector2(ball_pos.x - my_pos.x, ball_pos.z - my_pos.z).length() <= 1.4 and ball_ref.linear_velocity.length() < 18.0 and possession_cooldown <= 0.0 and pass_to_player_cooldown <= 0.0:
				has_ball = true
				is_dribbling = true
				ball_hold_time = 0.0
				_record_ball_touch()
	else:
		if dist > 0.35:
			target_facing = to_dest.normalized()
			var spd = sprint_speed if (speed_mode == "sprint" and not (enable_stamina_fatigue and is_exhausted)) else move_speed
			target_velocity = target_facing * spd * speed_mult
		else:
			target_velocity = Vector3.ZERO
			var to_b = ball_pos - my_pos
			to_b.y = 0.0
			if to_b.length() > 0.1:
				target_facing = to_b.normalized()

func _predict_pass_target_pos(target_node: Node, ball_pos: Vector3, is_lob: bool, is_through: bool = false) -> Dictionary:
	var raw_pos: Vector3 = target_node.global_transform.origin
	var target_vel := Vector3.ZERO
	if target_node.has_method("get_predicted_velocity"):
		target_vel = target_node.get_predicted_velocity()
	elif "velocity" in target_node:
		target_vel = Vector3(target_node.velocity.x, 0.0, target_node.velocity.z)
	target_vel.y = 0.0

	var is_human: bool = target_node.is_in_group("player")
	var lead_weight: float = (1.18 if is_human else 1.05) if is_through else (0.94 if is_human else 0.72)

	var pred: Vector3 = raw_pos
	if target_vel.length_squared() > 0.25:
		var d1: float = Vector2(raw_pos.x - ball_pos.x, raw_pos.z - ball_pos.z).length()
		var spd1: float = clamp(d1 * 0.72 + 6.4, 11.0, 18.5) if is_lob else (clamp(d1 * 0.84 + 7.8, 13.0, 23.0) if is_through else clamp(d1 * 0.78 + 7.2, 11.5, 20.5))
		var t1: float = clamp((d1 / max(spd1, 1.0)) * (1.22 if is_through else 1.06), 0.14, 1.30 if is_through else 1.15)
		pred = raw_pos + target_vel * t1 * lead_weight
		var d2: float = Vector2(pred.x - ball_pos.x, pred.z - ball_pos.z).length()
		var spd2: float = clamp(d2 * 0.72 + 6.4, 11.0, 18.5) if is_lob else (clamp(d2 * 0.84 + 7.8, 13.0, 23.0) if is_through else clamp(d2 * 0.78 + 7.2, 11.5, 20.5))
		var t2: float = clamp((d2 / max(spd2, 1.0)) * (1.22 if is_through else 1.06), 0.14, 1.30 if is_through else 1.15)
		pred = raw_pos + target_vel * t2 * lead_weight
	elif is_through:
		var atk_dir_t: float = -1.0 if is_player_team else 1.0
		pred = raw_pos + Vector3(0.0, 0.0, atk_dir_t * 4.5)
	elif "facing_direction" in target_node and target_node.facing_direction.length_squared() > 0.01:
		var fdir := Vector3(target_node.facing_direction.x, 0.0, target_node.facing_direction.z)
		if fdir.length_squared() > 0.001:
			pred = raw_pos + fdir.normalized() * 0.45

	pred.x = clamp(pred.x, -32.5, 32.5)
	pred.z = clamp(pred.z, -50.5, 50.5)
	var final_dist: float = Vector2(pred.x - ball_pos.x, pred.z - ball_pos.z).length()
	var final_spd: float = clamp(final_dist * 0.72 + 6.4, 11.0, 18.5) if is_lob else (clamp(final_dist * 0.84 + 7.8, 13.0, 23.5) if is_through else clamp(final_dist * 0.78 + 7.2, 11.5, 20.5))
	return {"pos": pred, "speed": final_spd}

# -------------------------------------------------------------------------
# 4. PETICIÓN DE PASE DESDE RYU (Botón L1 / Q)
# -------------------------------------------------------------------------
func receive_pass_call(target_player: Node) -> void:
	_resolve_ball()
	if not ball_ref or not is_instance_valid(ball_ref):
		return

	var ball_pos = ball_ref.global_transform.origin
	var my_pos = global_transform.origin
	var dist_to_ball = my_pos.distance_to(ball_pos)

	if has_ball or is_dribbling or dist_to_ball <= 4.5:
		var target_pos: Vector3 = Vector3(0, 0, 3.5)
		var pass_speed: float = 11.5
		if target_player and is_instance_valid(target_player):
			var pred_info: Dictionary = _predict_pass_target_pos(target_player, ball_pos, false)
			target_pos = pred_info["pos"]
			pass_speed = pred_info["speed"]

		var to_target = target_pos - ball_pos
		to_target.y = 0.0
		var dist = to_target.length()
		var pass_dir = to_target.normalized() if dist > 0.01 else -facing_direction
		var pass_impulse = Vector3(pass_dir.x * pass_speed, 0.08, pass_dir.z * pass_speed)

		ball_ref.linear_velocity = pass_impulse
		ball_ref.angular_velocity = Vector3.ZERO
		var am_ps = get_node_or_null("/root/AudioManager")
		if am_ps and am_ps.has_method("play_football_kick"):
			am_ps.play_football_kick("soft", false)
		if target_player and target_player.has_method("on_incoming_pass"):
			target_player.on_incoming_pass()
		_record_ball_touch()
		has_ball = false
		is_dribbling = false
		ball_hold_time = 0.5
		pass_to_player_cooldown = 1.6
		unmark_timer = 2.2
		possession_cooldown = 2.2
		kick_cooldown = 0.5
		print("[AI Teammate] ¡Pase de compañero hacia Ryu ejecutado tras llamada con L (Q / L1)! Vel: %.1f | Desmarque activado" % pass_speed)

# -------------------------------------------------------------------------
# 5. MÉTODOS AUXILIARES (Uso total del campo 68x105 m, zonas y basculación)
# -------------------------------------------------------------------------
func _get_own_gk_z() -> float:
	var tree = get_tree()
	if tree:
		for gk in tree.get_nodes_in_group("goalkeepers"):
			if gk is Spatial and is_instance_valid(gk) and "is_player_team" in gk and gk.is_player_team == is_player_team:
				return gk.global_transform.origin.z
	return 50.2 if is_player_team else -50.2

func _get_opp_gk_x() -> float:
	var tree = get_tree()
	if tree:
		for gk in tree.get_nodes_in_group("goalkeepers"):
			if gk is Spatial and is_instance_valid(gk) and "is_player_team" in gk and gk.is_player_team != is_player_team:
				return gk.global_transform.origin.x
	return 0.0

func _get_effective_tactic_index() -> int:
	if is_player_team:
		return _get_team_tactic_index()
	if formation_name in ["4-3-3", "5-2-3"]:
		return 1 # Ofensivo
	elif formation_name in ["5-3-2"]:
		return 2 # Defensivo
	return 0 # Equilibrado

func _get_tactical_home_pos(ball_pos: Vector3, team_has_ball: bool = false) -> Vector3:
	var base_pos = home_position if home_position != Vector3.ZERO else initial_position
	var family = get_tactical_decision_family()
	var atk_dir: float = -1.0 if is_player_team else 1.0

	# Progreso del balón hacia campo rival: -1 (área propia) .. +1 (área rival)
	var ball_progress: float = clamp((ball_pos.z * atk_dir) / 52.5, -1.0, 1.0)
	var tac: int = _get_effective_tactic_index()
	var tactic_bias: float = 0.0 # positivo = avanzar hacia portería rival
	if tac == 1:
		tactic_bias = 6.5
	elif tac == 2:
		tactic_bias = -6.5

	var width_mult: float = 1.0
	var shift_x: float = 0.0
	var target_z: float = 0.0

	if team_has_ball:
		# ATAQUE: amplitud total en carriles laterales y escalonamiento progresivo por zona del balón
		if family in ["FB", "WING"]:
			width_mult = 1.24
		elif family == "CB":
			width_mult = 1.18 if ball_progress < -0.25 else 1.06
		else:
			width_mult = 0.96
		shift_x = clamp(ball_pos.x * 0.34, -11.5, 11.5)

		# Línea base de ataque coordinada según altura del balón (evita partir el equipo en dos)
		var cb_depth_atk: float = clamp(24.0 - ball_progress * 20.0 - tactic_bias * 0.65, 2.0, 42.0)
		match family:
			"CB":
				target_z = (-atk_dir) * cb_depth_atk
			"FB":
				target_z = (-atk_dir) * (cb_depth_atk - 7.5)
			"CDM":
				target_z = (-atk_dir) * (cb_depth_atk - 14.5)
			"CM":
				target_z = (-atk_dir) * (cb_depth_atk - 22.0)
			"CAM":
				target_z = (-atk_dir) * (cb_depth_atk - 30.0)
			"WING":
				target_z = (-atk_dir) * (cb_depth_atk - 35.0)
			"ST":
				target_z = (-atk_dir) * (cb_depth_atk - 39.0)
			_:
				target_z = base_pos.z * 1.65 + atk_dir * clamp(14.0 + ball_progress * 24.0 + tactic_bias, -6.0, 38.0)
	else:
		# DEFENSA / BLOQUE COMPACTO: estrechar horizontalmente y bascular en bloque hacia el balón
		width_mult = 0.74
		shift_x = clamp(ball_pos.x * 0.48, -14.0, 14.0)

		# Profundidad de la línea de centrales (distancia desde el centro hacia nuestra meta):
		# balón en área rival (+1) -> CB en ~12m; mediocampo (0) -> ~25m; área propia (-1) -> ~40m
		var cb_depth_def: float = clamp(25.5 - ball_progress * 15.0 - tactic_bias * 0.75, 10.0, 42.5)
		match family:
			"CB":
				target_z = (-atk_dir) * cb_depth_def
			"FB":
				target_z = (-atk_dir) * (cb_depth_def - 1.5)
			"CDM":
				target_z = (-atk_dir) * (cb_depth_def - 10.5)
			"CM":
				target_z = (-atk_dir) * (cb_depth_def - 17.5)
			"CAM":
				target_z = (-atk_dir) * (cb_depth_def - 24.0)
			"WING":
				target_z = (-atk_dir) * (cb_depth_def - 25.5)
			"ST":
				target_z = (-atk_dir) * (cb_depth_def - 31.0)
			_:
				target_z = base_pos.z * 1.55 + atk_dir * clamp(-4.0 + ball_progress * 22.0 + tactic_bias, -24.0, 22.0)

	var target_x: float = base_pos.x * width_mult + shift_x

	# En defensa profunda, el lateral del lado débil cierra un poco hacia el área para proteger el segundo palo
	if not team_has_ball and family == "FB" and ball_progress < -0.35:
		var my_side: float = -1.0 if base_pos.x < 0.0 else 1.0
		if sign(ball_pos.x) == -my_side and abs(ball_pos.x) > 8.0:
			target_x = clamp(my_side * 12.5 + ball_pos.x * 0.2, -22.0, 22.0)

	# En ataque, mantener extremos abiertos cuando el balón no está en el extremo contrario del área
	if team_has_ball and family == "WING":
		if tactical_slot in ["LW", "LM"]:
			target_x = min(target_x, -16.0)
		elif tactical_slot in ["RW", "RM"]:
			target_x = max(target_x, 16.0)

	var target = Vector3(target_x, 0.8, target_z)
	target.x = clamp(target.x, -32.2, 32.2)

	# Regla estricta: ningún jugador de campo baja más atrás que su propio portero
	var own_gk_z: float = _get_own_gk_z()
	if is_player_team:
		var max_back_z: float = min(48.5, own_gk_z - 2.6)
		target.z = clamp(target.z, -49.5, max_back_z)
	else:
		var min_back_z: float = max(-48.5, own_gk_z + 2.6)
		target.z = clamp(target.z, min_back_z, 49.5)
	return target

func _is_actor_active_outfield(node: Node) -> bool:
	if not node or not (node is Spatial) or not is_instance_valid(node):
		return false
	if not node.visible:
		return false
	if "role" in node and node.role == "goalkeeper":
		return false
	if "tactical_slot" in node and node.tactical_slot == "GK":
		return false
	if "is_sent_off" in node and node.is_sent_off:
		return false
	if "stun_timer" in node and node.stun_timer > 0.0:
		return false
	if "is_frozen_for_test" in node and node.is_frozen_for_test:
		return false
	return true

func _get_press_rank(target_pos: Vector3) -> int:
	var tree = get_tree()
	if not tree:
		return 0
	var team_group = "teammates" if is_player_team else "opponents"
	var my_dist: float = global_transform.origin.distance_to(target_pos)
	var closer_count: int = 0
	var members: Array = []
	for m in tree.get_nodes_in_group(team_group):
		members.append(m)
	if is_player_team:
		for p in tree.get_nodes_in_group("player"):
			members.append(p)
	for m in members:
		if m == self or not _is_actor_active_outfield(m):
			continue
		if "has_ball" in m and m.has_ball:
			continue
		if "is_dribbling" in m and m.is_dribbling:
			continue
		var d: float = m.global_transform.origin.distance_to(target_pos)
		if d < my_dist:
			closer_count += 1
	return closer_count

func _is_among_closest_to_ball(count: int = 2) -> bool:
	if not ball_ref or not is_instance_valid(ball_ref):
		return false
	return _get_press_rank(ball_ref.global_transform.origin) < count

func _any_team_member_expecting_pass(player_team_flag: bool) -> bool:
	var tree = get_tree()
	if not tree:
		return false
	var grp = "teammates" if player_team_flag else "opponents"
	for m in tree.get_nodes_in_group(grp):
		if is_instance_valid(m) and "expecting_pass" in m and m.expecting_pass:
			if not ("is_sent_off" in m and m.is_sent_off):
				return true
	if player_team_flag:
		for p in tree.get_nodes_in_group("player"):
			if is_instance_valid(p) and "expecting_pass" in p and p.expecting_pass:
				return true
	return false

func _get_active_opponents() -> Array:
	var res: Array = []
	var tree = get_tree()
	if not tree:
		return res
	var opp_group = "opponents" if is_player_team else "teammates"
	for n in tree.get_nodes_in_group(opp_group):
		if n is Spatial and is_instance_valid(n):
			if "is_sent_off" in n and n.is_sent_off:
				continue
			res.append(n)
	if not is_player_team:
		for p in tree.get_nodes_in_group("player"):
			if p is Spatial and is_instance_valid(p):
				res.append(p)
	return res

func _min_dist_to_nodes(pos: Vector3, nodes: Array) -> float:
	var min_d: float = 999.0
	for n in nodes:
		if n is Spatial and is_instance_valid(n):
			var d: float = pos.distance_to(n.global_transform.origin)
			if d < min_d:
				min_d = d
	return min_d

func _compute_opponent_offside_line_z(attack_dir_z: float) -> float:
	var tree = get_tree()
	if not tree:
		return -45.0 if attack_dir_z < 0.0 else 45.0
	var opp_z_list: Array = []
	for n in _get_active_opponents():
		opp_z_list.append(n.global_transform.origin.z)
	for gk in tree.get_nodes_in_group("goalkeepers"):
		if gk is Spatial and is_instance_valid(gk):
			if "is_sent_off" in gk and gk.is_sent_off:
				continue
			if "is_player_team" in gk and gk.is_player_team != is_player_team:
				opp_z_list.append(gk.global_transform.origin.z)
	if opp_z_list.size() < 2:
		return -45.0 if attack_dir_z < 0.0 else 45.0
	opp_z_list.sort()
	if attack_dir_z < 0.0:
		return opp_z_list[1]
	return opp_z_list[opp_z_list.size() - 2]

func _is_candidate_offside(c_pos: Vector3, ball_pos: Vector3, attack_dir_z: float, offside_line_z: float) -> bool:
	if attack_dir_z < 0.0:
		return c_pos.z < -0.15 and c_pos.z < ball_pos.z - 0.15 and c_pos.z < offside_line_z - 0.10
	return c_pos.z > 0.15 and c_pos.z > ball_pos.z + 0.15 and c_pos.z > offside_line_z + 0.10

func _analyze_opponent_pressure(attack_dir_z: float, opp_nodes: Array) -> Dictionary:
	var my_pos: Vector3 = global_transform.origin
	var min_d: float = 999.0
	var nearest_pos: Vector3 = my_pos + Vector3(0, 0, attack_dir_z * 20.0)
	var front_d: float = 999.0
	var pressure_count: int = 0
	var fwd_vec: Vector3 = Vector3(0.0, 0.0, attack_dir_z)

	for n in opp_nodes:
		var o_pos: Vector3 = n.global_transform.origin
		var diff: Vector3 = o_pos - my_pos
		diff.y = 0.0
		var d: float = diff.length()
		if d < min_d:
			min_d = d
			nearest_pos = o_pos
		if d <= 5.5:
			pressure_count += 1
		if d > 0.01 and diff.normalized().dot(fwd_vec) > 0.35 and d < front_d:
			front_d = d

	return {
		"dist": min_d,
		"pos": nearest_pos,
		"front_dist": front_d,
		"pressure_count": pressure_count,
		"is_under_pressure": (min_d < 4.5 or pressure_count >= 2),
		"is_heavy_pressure": (min_d < 2.8 or pressure_count >= 2)
	}

func _evaluate_shot_quality_from(shooter_pos: Vector3, attack_dir_z: float, opp_nodes: Array) -> float:
	var opp_goal_z: float = -52.5 if attack_dir_z < 0.0 else 52.5
	var z_dist: float = abs(shooter_pos.z - opp_goal_z)
	var goal_dist: float = Vector2(shooter_pos.x, shooter_pos.z - opp_goal_z).length()

	if goal_dist > 23.0:
		return 0.0
	# Ángulo demasiado cerrado pegado a la línea de fondo
	if z_dist < 7.0 and abs(shooter_pos.x) > 12.5:
		return 0.0
	if abs(shooter_pos.x) > 16.5:
		return 0.0

	# Comprobar si un defensor rival bloquea directamente la línea de tiro
	var a: Vector2 = Vector2(shooter_pos.x, shooter_pos.z)
	var b: Vector2 = Vector2(0.0, opp_goal_z)
	var ab: Vector2 = b - a
	var ab_len_sq: float = ab.length_squared()
	if ab_len_sq < 0.01:
		return 1.0

	var med_block_pen: float = 0.0
	for n in opp_nodes:
		var o_pos: Vector3 = n.global_transform.origin
		var d_self: float = Vector2(o_pos.x - shooter_pos.x, o_pos.z - shooter_pos.z).length()
		if d_self > 7.0:
			continue
		var p: Vector2 = Vector2(o_pos.x, o_pos.z)
		var t: float = clamp((p - a).dot(ab) / ab_len_sq, 0.0, 1.0)
		if t > 0.05 and t < 0.9:
			var perp: float = p.distance_to(a + ab * t)
			if d_self <= 4.5 and perp < 1.05:
				return 0.0
			elif d_self <= 7.0 and perp < 1.25:
				med_block_pen = max(med_block_pen, 0.22)

	var dist_factor: float = clamp(1.0 - max(0.0, goal_dist - 6.0) / 20.0, 0.20, 1.0)
	var angle_factor: float = clamp(1.0 - abs(shooter_pos.x) / 18.0, 0.25, 1.0)
	return clamp(dist_factor * 0.58 + angle_factor * 0.42 - med_block_pen, 0.05, 1.0)

func _evaluate_clear_shot(attack_dir_z: float, opp_nodes: Array) -> bool:
	return _evaluate_shot_quality_from(global_transform.origin, attack_dir_z, opp_nodes) > 0.0

func _compute_evasive_dribble_target(attack_dir_z: float, my_zone: String, opp_nodes: Array) -> Vector3:
	var my_pos: Vector3 = global_transform.origin
	var opp_goal_z: float = -52.5 if attack_dir_z < 0.0 else 52.5
	var base_dir: Vector3 = Vector3(0.0, 0.0, attack_dir_z)

	if my_zone in ["attacking_third", "opp_box"]:
		var to_goal: Vector3 = Vector3(0.0, 0.0, opp_goal_z) - my_pos
		to_goal.y = 0.0
		if to_goal.length_squared() > 0.01:
			base_dir = to_goal.normalized()

	var avoid_x: float = 0.0
	for n in opp_nodes:
		var diff: Vector3 = n.global_transform.origin - my_pos
		diff.y = 0.0
		var d: float = diff.length()
		if d < 6.2 and d > 0.05:
			var forward_dot: float = diff.normalized().dot(base_dir)
			if forward_dot > 0.15:
				# Esquivar hacia el lado opuesto al defensor (o hacia el centro si estamos pegados a la línea)
				var side_away: float = -sign(diff.x) if abs(diff.x) > 0.4 else (-sign(my_pos.x) if abs(my_pos.x) > 10.0 else 1.0)
				if my_pos.x > 26.0:
					side_away = -1.0
				elif my_pos.x < -26.0:
					side_away = 1.0
				avoid_x += side_away * (6.2 - d) * 1.15

	var dest: Vector3 = my_pos + base_dir * 8.5 + Vector3(clamp(avoid_x, -7.5, 7.5), 0.0, 0.0)
	dest.x = clamp(dest.x, -30.5, 30.5)
	dest.z = clamp(dest.z, -49.0, 49.0)
	dest.y = 0.8
	return dest

func _compute_pass_lane_risk(from_pos: Vector3, to_pos: Vector3, opp_nodes: Array) -> float:
	var a: Vector2 = Vector2(from_pos.x, from_pos.z)
	var b: Vector2 = Vector2(to_pos.x, to_pos.z)
	var ab: Vector2 = b - a
	var ab_len_sq: float = ab.length_squared()
	if ab_len_sq < 0.01:
		return 20.0

	var risk: float = 0.0
	var min_rec_opp: float = 99.0

	for n in opp_nodes:
		var o_pos: Vector3 = n.global_transform.origin
		var p: Vector2 = Vector2(o_pos.x, o_pos.z)
		var rec_d: float = p.distance_to(b)
		if rec_d < min_rec_opp:
			min_rec_opp = rec_d

		var t: float = clamp((p - a).dot(ab) / ab_len_sq, 0.0, 1.0)
		if t > 0.08 and t < 0.95:
			var perp_d: float = p.distance_to(a + ab * t)
			if perp_d < 1.8:
				risk += 14.0
			elif perp_d < 3.4:
				risk += (3.4 - perp_d) * 4.2

	if min_rec_opp < 2.2:
		risk += 10.5
	elif min_rec_opp < 4.2:
		risk += (4.2 - min_rec_opp) * 3.0

	return risk

func _compute_interception_info(ball_pos: Vector3, carrier: Node) -> Dictionary:
	var res = {"can_intercept": false, "target": ball_pos}
	if carrier != null or not ball_ref or not is_instance_valid(ball_ref):
		return res
	if ball_pos.y > 1.65:
		return res
	var b_vel: Vector3 = ball_ref.linear_velocity
	b_vel.y = 0.0
	var b_spd: float = b_vel.length()
	if b_spd < 4.0:
		return res

	var my_pos: Vector3 = global_transform.origin
	var rel: Vector3 = my_pos - ball_pos
	rel.y = 0.0
	var b_dir: Vector3 = b_vel / b_spd
	var proj_len: float = rel.dot(b_dir)
	if proj_len < 0.5 or proj_len > 14.0:
		return res

	var t_ball: float = clamp(proj_len / b_spd, 0.08, 0.75)
	var intercept_pt: Vector3 = ball_pos + b_vel * t_ball
	intercept_pt.y = 0.8
	var dist_to_pt: float = Vector2(intercept_pt.x - my_pos.x, intercept_pt.z - my_pos.z).length()
	if dist_to_pt <= 6.2 and dist_to_pt <= sprint_speed * (t_ball + 0.25):
		res["can_intercept"] = true
		res["target"] = intercept_pt
	return res

# Calculador de Support Spot (basado en Mat Buckland / Simple Soccer):
# Evalúa una rejilla 3x3 alrededor del punto táctico buscando líneas limpias de pase,
# distancia óptima para triangular y buena separación respecto a otros compañeros.
func _compute_best_support_spot(ball_pos: Vector3, carrier: Node, attack_dir_z: float, tactical_home: Vector3, offside_line_z: float, opp_nodes: Array) -> Vector3:
	var tree = get_tree()
	if not tree:
		return tactical_home
	var grp = "teammates" if is_player_team else "opponents"
	var allies: Array = []
	for m in tree.get_nodes_in_group(grp):
		if m != self and m != carrier and _is_actor_active_outfield(m):
			allies.append(m.global_transform.origin)
	if is_player_team:
		for p in tree.get_nodes_in_group("player"):
			if p != carrier and p is Spatial and is_instance_valid(p):
				allies.append(p.global_transform.origin)

	var best_spot: Vector3 = tactical_home
	var best_score: float = -99999.0
	var dx_opts = [-6.5, 0.0, 6.5]
	var dz_opts = [-4.5, 2.0, 8.5]
	for dx in dx_opts:
		for dz in dz_opts:
			var cx: float = clamp(tactical_home.x + dx, -30.0, 30.0)
			var raw_cz: float = tactical_home.z + dz * attack_dir_z
			var cz: float = raw_cz
			if attack_dir_z < 0.0:
				var min_legal_z: float = min(0.0, min(ball_pos.z, offside_line_z + 0.9))
				cz = clamp(max(raw_cz, min_legal_z), -48.0, 48.0)
			else:
				var max_legal_z: float = max(0.0, max(ball_pos.z, offside_line_z - 0.9))
				cz = clamp(min(raw_cz, max_legal_z), -48.0, 48.0)

			var cand = Vector3(cx, 0.8, cz)
			var dist_ball: float = Vector2(cand.x - ball_pos.x, cand.z - ball_pos.z).length()
			if dist_ball < 5.5 or dist_ball > 30.0:
				continue
			var risk: float = _compute_pass_lane_risk(ball_pos, cand, opp_nodes)
			var score: float = 14.0 - risk * 1.45 - abs(dist_ball - 13.0) * 0.45
			score += clamp((cand.z - ball_pos.z) * attack_dir_z * 0.35, -4.0, 6.5)
			for apos in allies:
				if Vector2(apos.x - cand.x, apos.z - cand.z).length() < 6.5:
					score -= 9.0
			if score > best_score:
				best_score = score
				best_spot = cand
	return best_spot

func _compute_cover_target(chase_target: Vector3, attack_dir_z: float, ball_zone: String) -> Vector3:
	var own_goal_z: float = 52.5 if attack_dir_z < 0.0 else -52.5
	var to_own_goal: Vector3 = Vector3(0.0, 0.0, own_goal_z) - chase_target
	to_own_goal.y = 0.0
	var goal_dir: Vector3 = to_own_goal.normalized() if to_own_goal.length_squared() > 0.01 else Vector3(0.0, 0.0, -attack_dir_z)
	var cover_dist: float = 4.6 if ball_zone == "own_box" else 6.8
	var cover_pos: Vector3 = chase_target + goal_dir * cover_dist
	# Perfilar ligeramente hacia la línea de pase del rival atacante más peligroso cercano
	var opp_nodes: Array = _get_active_opponents()
	var best_lane_x: float = 0.0
	var best_lane_threat: float = 0.0
	for n in opp_nodes:
		var op: Vector3 = n.global_transform.origin
		var d_ball: float = Vector2(op.x - chase_target.x, op.z - chase_target.z).length()
		if d_ball < 3.5 or d_ball > 18.0:
			continue
		var d_own: float = abs(op.z - own_goal_z)
		var threat: float = (40.0 - min(d_own, 40.0)) - d_ball * 0.8
		if threat > best_lane_threat:
			best_lane_threat = threat
			best_lane_x = clamp((op.x - cover_pos.x) * 0.25, -2.2, 2.2)
	cover_pos.x = clamp(cover_pos.x * 0.86 + best_lane_x, -30.5, 30.5)
	cover_pos.y = 0.8

	var own_gk_z: float = _get_own_gk_z()
	if is_player_team:
		cover_pos.z = clamp(cover_pos.z, -48.5, min(48.0, own_gk_z - 2.6))
	else:
		cover_pos.z = clamp(cover_pos.z, max(-48.0, own_gk_z + 2.6), 48.5)
	return cover_pos

func _compute_mark_target(tactical_home: Vector3, attack_dir_z: float, ball_zone: String, carrier: Node, opp_nodes: Array):
	var own_goal_z: float = 52.5 if attack_dir_z < 0.0 else -52.5
	var best_pos = null
	var best_threat: float = -999.0
	var search_radius: float = 15.5 if ball_zone in ["own_box", "defensive_third"] else 11.5

	for n in opp_nodes:
		if n == carrier:
			continue
		var o_pos: Vector3 = n.global_transform.origin
		var dist_home: float = Vector2(o_pos.x - tactical_home.x, o_pos.z - tactical_home.z).length()
		if dist_home > search_radius:
			continue
		# Solo marcar rivales peligrosos que estén en nuestra mitad o acercándose a nuestra zona
		var dist_own_goal: float = Vector2(o_pos.x, o_pos.z - own_goal_z).length()
		if dist_own_goal > 56.0:
			continue
		var box_attacker_bonus: float = 0.0
		if dist_own_goal <= 20.0 and (n.is_in_group("player") or ("tactical_slot" in n and n.tactical_slot in ["ST", "LST", "RST", "CAM", "LW", "RW"])):
			box_attacker_bonus = 9.0
		# Evitar doble marcaje innecesario si otro compañero ya lo está cubriendo de cerca
		var already_marked_pen: float = 0.0
		for ally in _cached_allies:
			if ally == self or not _is_actor_active_outfield(ally):
				continue
			if Vector2(ally.global_transform.origin.x - o_pos.x, ally.global_transform.origin.z - o_pos.z).length() < 2.6:
				already_marked_pen = 8.0
				break
		var threat: float = (60.0 - dist_own_goal) + box_attacker_bonus - already_marked_pen - dist_home * 1.6
		if threat > best_threat:
			best_threat = threat
			var to_goal: Vector3 = Vector3(0.0, 0.0, own_goal_z) - o_pos
			to_goal.y = 0.0
			var g_dir: Vector3 = to_goal.normalized() if to_goal.length_squared() > 0.01 else Vector3(0.0, 0.0, -attack_dir_z)
			var m_pos: Vector3 = o_pos + g_dir * 2.1
			m_pos.x = clamp(m_pos.x, -31.5, 31.5)
			var own_gk_z: float = _get_own_gk_z()
			if is_player_team:
				m_pos.z = clamp(m_pos.z, -48.5, min(48.0, own_gk_z - 2.6))
			else:
				m_pos.z = clamp(m_pos.z, max(-48.0, own_gk_z + 2.6), 48.5)
			m_pos.y = 0.8
			best_pos = m_pos
	return best_pos

func _get_separation_vector(min_separation: float = 3.5) -> Vector3:
	var sep = Vector3.ZERO
	var team_group = "teammates" if is_player_team else "opponents"
	var allies = get_tree().get_nodes_in_group(team_group)
	var my_pos = global_transform.origin
	for ally in allies:
		if ally == self or not (ally is Spatial):
			continue
		if "is_sent_off" in ally and ally.is_sent_off:
			continue
		var diff = my_pos - ally.global_transform.origin
		diff.y = 0.0
		var dist = diff.length()
		if dist < min_separation and dist > 0.001:
			sep += diff.normalized() * (min_separation - dist)
	if is_player_team and not has_ball:
		var ryu = _find_ryu()
		if ryu and ryu is Spatial and is_instance_valid(ryu):
			var diff_r = my_pos - ryu.global_transform.origin
			diff_r.y = 0.0
			var dist_r = diff_r.length()
			if dist_r < min_separation and dist_r > 0.001:
				sep += diff_r.normalized() * (min_separation - dist_r)
	return sep

func _get_team_tactic_index() -> int:
	var hud = _find_pitch_hud()
	if hud and "tactic_index" in hud:
		return hud.tactic_index
	return 0

func _find_pitch_hud() -> Node:
	var huds = get_tree().get_nodes_in_group("pitch_hud")
	if huds.size() > 0:
		return huds[0]
	return null

func _find_ryu() -> Node:
	if _cached_ryu != null and is_instance_valid(_cached_ryu):
		return _cached_ryu
	var tree = get_tree()
	if not tree:
		return null
	var players = tree.get_nodes_in_group("player")
	if players.size() > 0:
		_cached_ryu = players[0]
		return _cached_ryu
	return null

func _find_allied_ball_carrier() -> Node:
	var players = get_tree().get_nodes_in_group("player")
	for p in players:
		if "is_dribbling" in p and p.is_dribbling:
			return p
	var teammates = get_tree().get_nodes_in_group("teammates")
	for t in teammates:
		if t != self and "has_ball" in t and t.has_ball:
			return t
	return null

func _find_any_ball_carrier() -> Node:
	var tree = get_tree()
	if not tree:
		return null
	for p in tree.get_nodes_in_group("player"):
		if ("is_dribbling" in p and p.is_dribbling) or ("is_ball_controlled" in p and p.is_ball_controlled):
			return p
	for grp in ["teammates", "opponents", "goalkeepers"]:
		for n in tree.get_nodes_in_group(grp):
			if "has_ball" in n and n.has_ball:
				return n
	return null

func _find_nearest_opponent_info() -> Dictionary:
	var opp_nodes: Array = _get_active_opponents()
	var my_pos: Vector3 = global_transform.origin
	var best_node: Node = null
	var min_d: float = 999.0
	for n in opp_nodes:
		var d: float = my_pos.distance_to(n.global_transform.origin)
		if d < min_d:
			min_d = d
			best_node = n
	return {"node": best_node, "dist": min_d}

func _find_best_pass_options(attack_dir_z: float, ball_pos: Vector3 = Vector3.ZERO, offside_line_z: float = 0.0, my_zone: String = "middle_third", opp_nodes: Array = []) -> Dictionary:
	var tree = get_tree()
	var res = {"safe": null, "mid": null, "forward": null, "switch": null, "box": null, "through": null, "box_shot_quality": 0.0}
	if not tree:
		return res

	var my_pos = global_transform.origin
	var opp_goal_z: float = -52.5 if attack_dir_z < 0.0 else 52.5
	var own_goal_z: float = 52.5 if attack_dir_z < 0.0 else -52.5
	var b_pos: Vector3 = ball_pos if ball_pos != Vector3.ZERO else my_pos
	var opps: Array = opp_nodes if not opp_nodes.empty() else _get_active_opponents()
	var off_z: float = offside_line_z if offside_line_z != 0.0 else _compute_opponent_offside_line_z(attack_dir_z)

	var candidates: Array = []
	var grp = "teammates" if is_player_team else "opponents"
	for m in tree.get_nodes_in_group(grp):
		if m == self or not _is_actor_active_outfield(m):
			continue
		candidates.append(m)
	if is_player_team:
		for p in tree.get_nodes_in_group("player"):
			if p is Spatial and is_instance_valid(p):
				candidates.append(p)

	var best_safe_score: float = -9999.0
	var best_mid_score: float = -9999.0
	var best_fwd_score: float = -9999.0
	var best_switch_score: float = -9999.0
	var best_box_score: float = -9999.0
	var best_through_score: float = -9999.0

	for c in candidates:
		var c_pos: Vector3 = c.global_transform.origin
		var dist: float = my_pos.distance_to(c_pos)
		if dist < 3.0 or dist > 42.0:
			continue

		# Nunca elegir un receptor que caería en fuera de juego
		if _is_candidate_offside(c_pos, b_pos, attack_dir_z, off_z):
			continue

		var advance: float = (c_pos.z - my_pos.z) * attack_dir_z
		var risk: float = _compute_pass_lane_risk(my_pos, c_pos, opps)
		var c_zone: String = TacticalDecisionTreeScript.classify_zone(c_pos, attack_dir_z)
		var openness: float = _min_dist_to_nodes(c_pos, opps)
		var open_bonus: float = clamp(openness - 2.5, -2.0, 4.5) * 0.65

		# Penalizar pases de ping-pong inmediatos al último pasador salvo pared progresiva (1-2)
		var pingpong_pen: float = 0.0
		if last_pass_received_timer > 0.0 and c.get_instance_id() == last_passer_id and advance < 4.0:
			pingpong_pen = 5.5

		# Impulso ofensivo del receptor (desmarque hacia portería rival)
		var forward_run_bonus: float = 0.0
		if "velocity" in c and c.velocity.length_squared() > 1.0:
			var c_vdir := Vector3(c.velocity.x, 0.0, c.velocity.z).normalized()
			forward_run_bonus = clamp(c_vdir.z * attack_dir_z, -0.3, 1.0) * 3.2

		# Prohibir pases peligrosos cruzando por delante de nuestra propia portería
		var own_box_penalty: float = 0.0
		if my_zone == "own_box" and c_zone == "own_box":
			if abs(c_pos.x) < 11.0 or (sign(c_pos.x) != sign(my_pos.x) and abs(my_pos.x) > 4.0):
				own_box_penalty = 25.0
			elif abs(c_pos.z - own_goal_z) < abs(my_pos.z - own_goal_z):
				own_box_penalty = 18.0

		var slot_bonus: float = 0.0
		if "tactical_slot" in c and c.tactical_slot in ["ST", "LST", "RST", "CAM"]:
			slot_bonus = 5.5
		elif "tactical_slot" in c and c.tactical_slot in ["LW", "RW"]:
			slot_bonus = 3.5
		if c.is_in_group("player"):
			slot_bonus += 5.0

		# 1. Pase seguro (escape de presión / circulación limpia)
		if dist <= 24.0 and risk < 9.5 and own_box_penalty < 10.0:
			var safe_advance_bonus: float = clamp(advance * 0.35, -3.5, 4.5)
			var safe_score: float = 18.0 - risk * 1.4 - abs(dist - 10.5) * 0.45 + safe_advance_bonus + open_bonus + (slot_bonus * 0.25) - pingpong_pen
			if safe_score > best_safe_score:
				best_safe_score = safe_score
				res["safe"] = c

		# 2. Pase conector / apoyo medio
		if dist <= 28.0 and risk < 13.5 and own_box_penalty < 15.0:
			var mid_score: float = 16.0 - abs(dist - 11.0) * 0.45 - risk * 1.15 + clamp(advance * 0.4, -4.0, 6.0) + open_bonus + (slot_bonus * 0.35) - pingpong_pen * 0.8
			if mid_score > best_mid_score:
				best_mid_score = mid_score
				res["mid"] = c

		# 3. Pase progresivo hacia adelante
		if advance > 1.5 and dist <= 36.0 and risk < 13.5:
			var fwd_score: float = advance * 0.9 + slot_bonus + open_bonus + forward_run_bonus * 0.6 - dist * 0.22 - risk * 1.15
			if fwd_score > best_fwd_score:
				best_fwd_score = fwd_score
				res["forward"] = c

		# 4. Cambio de orientación hacia la banda opuesta abierta
		var lateral_span: float = abs(c_pos.x - my_pos.x)
		if lateral_span >= 16.0 and (sign(c_pos.x) != sign(my_pos.x) or abs(c_pos.x) >= 18.0) and advance >= -4.0 and risk < 10.5:
			var switch_score: float = lateral_span * 0.45 + clamp(advance * 0.5, -2.0, 10.0) + open_bonus - risk * 1.2 + slot_bonus * 0.3
			if switch_score > best_switch_score:
				best_switch_score = switch_score
				res["switch"] = c

		# 5. Objetivo en área rival / rematador para centro o pase de la muerte
		var c_opp_goal_z_dist: float = abs(c_pos.z - opp_goal_z)
		var is_attacker: bool = ("tactical_slot" in c and c.tactical_slot in ["ST", "LST", "RST", "LW", "RW", "CAM"]) or c.is_in_group("player")
		if (c_zone == "opp_box" or (is_attacker and c_opp_goal_z_dist <= 24.0)) and dist <= 38.0 and risk < 15.0:
			var c_shot_q: float = _evaluate_shot_quality_from(c_pos, attack_dir_z, opps)
			var central_box_bonus: float = clamp(14.0 - abs(c_pos.x), 0.0, 14.0) * 0.55
			var box_score: float = (26.0 - c_opp_goal_z_dist) + central_box_bonus + slot_bonus + c_shot_q * 9.0 + open_bonus - risk * 0.75
			if box_score > best_box_score:
				best_box_score = box_score
				res["box"] = c
				res["box_shot_quality"] = c_shot_q

		# 6. Pase filtrado al hueco (espacio a la espalda de la defensa)
		var is_runner: bool = is_attacker or ("tactical_slot" in c and c.tactical_slot in ["CM", "LCM", "RCM", "LM", "RM"])
		if my_zone != "own_box" and is_runner and advance > 3.5 and dist >= 8.0 and dist <= 36.0:
			var lead_dir := Vector3(0.0, 0.0, attack_dir_z)
			if "velocity" in c and c.velocity.length_squared() > 1.5:
				var cv := Vector3(c.velocity.x, 0.0, c.velocity.z).normalized()
				if cv.z * attack_dir_z > 0.2:
					lead_dir = cv
			var lead_pt := Vector3(clamp(c_pos.x + lead_dir.x * 6.0, -30.5, 30.5), 0.8, clamp(c_pos.z + lead_dir.z * 6.0, -48.5, 48.5))
			var space_at_lead: float = _min_dist_to_nodes(lead_pt, opps)
			var lead_risk: float = _compute_pass_lane_risk(my_pos, lead_pt, opps)
			if space_at_lead >= 2.8 and lead_risk < 10.5:
				var through_score: float = advance * 0.85 + min(space_at_lead, 9.0) * 1.35 + forward_run_bonus * 1.4 + slot_bonus - lead_risk * 1.15
				if through_score > best_through_score:
					best_through_score = through_score
					res["through"] = c

	return res

func _execute_ai_pass(target_node: Node, is_lob: bool = false, is_through: bool = false) -> void:
	if not ball_ref or not is_instance_valid(ball_ref) or not target_node or not is_instance_valid(target_node):
		return
	var ball_pos = ball_ref.global_transform.origin
	var pred_info: Dictionary = _predict_pass_target_pos(target_node, ball_pos, is_lob, is_through)
	var target_pos: Vector3 = pred_info["pos"]
	var spd: float = pred_info["speed"]
	var rules = _find_match_rules()
	if rules and rules.has_method("check_offside"):
		rules.check_offside(self, target_node, ball_pos)
	var to_t = target_pos - ball_pos
	to_t.y = 0.0
	var dist = to_t.length()
	var dir = to_t.normalized() if dist > 0.01 else facing_direction
	facing_direction = dir
	target_facing = dir
	var vy = clamp(5.8 + dist * 0.08, 5.8, 7.6) if is_lob else (0.26 if is_through else 0.12)
	var imp = Vector3(dir.x * spd, vy, dir.z * spd)
	ball_ref.linear_velocity = imp
	ball_ref.angular_velocity = Vector3.ZERO
	var am_ep = get_node_or_null("/root/AudioManager")
	if am_ep and am_ep.has_method("play_football_kick"):
		am_ep.play_football_kick("lofted" if is_lob else "hard", false)
	if target_node.has_method("on_incoming_pass"):
		if "last_passer_id" in target_node:
			target_node.on_incoming_pass(get_instance_id())
		else:
			target_node.on_incoming_pass()
	_record_ball_touch()
	has_ball = false
	is_dribbling = false
	ball_hold_time = 0.5
	kick_cooldown = 0.9
	possession_cooldown = 0.8
	_pitch_action_timer = 0.38
	var pass_anim = "futbol_pase_correr" if Vector2(velocity.x, velocity.z).length() > 2.2 else "futbol_pase_quieto"
	KitPalette.trigger_pitch_action(self, pass_anim, 1.15)

func _find_match_rules() -> Node:
	if _cached_rules != null and is_instance_valid(_cached_rules):
		return _cached_rules
	var tree = get_tree()
	if not tree:
		return null
	var rules = tree.get_nodes_in_group("match_rules")
	if rules.size() > 0:
		_cached_rules = rules[0]
		return _cached_rules
	return null

func _record_ball_touch() -> void:
	var rules = _find_match_rules()
	if rules and rules.has_method("record_touch"):
		rules.record_touch(self, is_player_team)
