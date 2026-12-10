extends KinematicBody

class_name FootballAI

const TacticalDecisionTreeScript = preload("res://scripts/TacticalDecisionTree.gd")

# Roles disponibles: "goalkeeper", "opponent", "teammate"
export(String, "goalkeeper", "opponent", "teammate") var role: String = "opponent"
export(bool) var is_player_team: bool = false
export(String) var tactical_slot: String = ""
export(Vector3) var home_position: Vector3 = Vector3.ZERO
export(String) var formation_name: String = ""
# Velocidades equilibradas — ritmo pausado para destacar al Canterano Ryu
export(float) var move_speed: float = 4.6
export(float) var sprint_speed: float = 6.3
export(float) var dribble_speed: float = 4.4
export(float) var kick_reach: float = 1.6
# Estamina y IA
export(bool) var enable_stamina_fatigue: bool = true
export(float) var stamina: float = 100.0 setget set_stamina, get_stamina
export(float) var max_stamina: float = 100.0
var is_exhausted: bool = false
var is_sent_off: bool = false
var stun_timer: float = 0.0
var ai_decision_timer: float = 0.0
var separation_radius: float = 4.5

# Variables de prueba en cancha (Frenar / Pausar)
export(bool) var is_frozen_for_test: bool = false
var test_freeze_timer: float = 0.0

# Temporizadores de pase a Ryu y desmarque asistido
var pass_to_player_cooldown: float = 0.0
var unmark_timer: float = 0.0
var expecting_pass: bool = false
var pass_receive_timer: float = 0.0

var velocity: Vector3 = Vector3.ZERO
var target_velocity: Vector3 = Vector3.ZERO
var facing_direction: Vector3 = Vector3(0, 0, 1)
var target_facing: Vector3 = Vector3(0, 0, 1)
var initial_position: Vector3 = Vector3.ZERO
var initial_facing: Vector3 = Vector3(0, 0, 1)

var ball_ref = null
var has_ball: bool = false
var is_dribbling: bool = false

var possession_cooldown: float = 0.0
var kick_cooldown: float = 0.0
var tackle_cooldown: float = 0.0

func _ready() -> void:
	initial_position = global_transform.origin
	if home_position == Vector3.ZERO:
		home_position = initial_position

	# Asignación de grupos según rol y equipo
	if role == "goalkeeper":
		add_to_group("goalkeepers")
		if is_player_team:
			add_to_group("teammates")
			facing_direction = Vector3(0, 0, -1)
		else:
			add_to_group("opponents")
			facing_direction = Vector3(0, 0, 1)
	elif role == "teammate":
		is_player_team = true
		add_to_group("teammates")
		facing_direction = Vector3(0, 0, -1)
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

		var scale_factor: float = clamp(float(matchday - 1) * 0.035, 0.0, 0.35)
		move_speed = 4.6 * (1.0 + scale_factor)
		sprint_speed = 6.3 * (1.0 + scale_factor)
		dribble_speed = 4.4 * (1.0 + scale_factor * 0.5)

	initial_facing = facing_direction

	# Aplicar material independiente sobre el nodo hijo MeshInstance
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

func set_stun(duration: float = 7.0) -> void:
	stun_timer = max(0.0, duration)
	velocity = Vector3.ZERO
	target_velocity = Vector3.ZERO
	has_ball = false
	is_dribbling = false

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
	possession_cooldown = 0.0
	kick_cooldown = 0.0
	tackle_cooldown = 0.0
	is_frozen_for_test = false
	test_freeze_timer = 0.0
	pass_to_player_cooldown = 0.0
	unmark_timer = 0.0
	stun_timer = 0.0
	is_exhausted = false
	stamina = max_stamina

func lose_ball() -> void:
	has_ball = false
	is_dribbling = false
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

	var rules = _find_match_rules()
	if rules and "state" in rules and rules.state == 1:
		_process_set_piece_movement(delta, rules)
		return

	# Estado de aturdimiento (por resultado de duelo o impacto)
	if stun_timer > 0.0:
		stun_timer = max(0.0, stun_timer - delta)
		velocity = Vector3.ZERO
		target_velocity = Vector3.ZERO
		has_ball = false
		is_dribbling = false
		return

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

	# Pausa arbitral durante saque de banda / meta / córner / tiro libre
	if rules and "state" in rules and rules.state == 1:
		_process_set_piece_movement(delta, rules)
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

	# Temporizadores generales
	if possession_cooldown > 0.0:
		possession_cooldown = max(0.0, possession_cooldown - delta)
	if kick_cooldown > 0.0:
		kick_cooldown = max(0.0, kick_cooldown - delta)
	if tackle_cooldown > 0.0:
		tackle_cooldown = max(0.0, tackle_cooldown - delta)

	# IA decision timer (conservado alrededor de 0.16–0.22 s para reactividad y ritmo fluido)
	ai_decision_timer -= delta
	var decision_ready = ai_decision_timer <= 0.0
	if decision_ready:
		ai_decision_timer = 0.18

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

	# Mantener dentro de los límites del campo (excepto porteros)
	# Regla estricta: ningún defensa/jugador de campo baja más atrás que su portero
	if role != "goalkeeper":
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

	# Separación entre compañeros del mismo equipo (radio 4.5 m, repulsión lateral clara)
	var team_group = "teammates" if is_player_team else "opponents"
	var allies = get_tree().get_nodes_in_group(team_group)
	for ally in allies:
		if ally == self:
			continue
		if not (ally is Spatial):
			continue
		var diff = global_transform.origin - ally.global_transform.origin
		var dist = diff.length()
		if dist < separation_radius and dist > 0.001:
			var push = diff.normalized() * (separation_radius - dist) * 0.8
			translation += push * delta

func on_incoming_pass() -> void:
	expecting_pass = true
	pass_receive_timer = 2.5

func _process_set_piece_movement(delta: float, rules: Node) -> void:
	has_ball = false
	is_dribbling = false
	expecting_pass = false
	pass_receive_timer = 0.0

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

	var target_look: Vector3 = translation + facing_direction
	target_look.y = translation.y
	if translation.distance_squared_to(target_look) > 0.001:
		look_at(target_look, Vector3.UP)

# -------------------------------------------------------------------------
# 1. COMPORTAMIENTO DE PORTEROS ("goalkeeper")
# -------------------------------------------------------------------------
func _process_goalkeeper(_delta: float, decision_ready: bool = true) -> void:
	if not ball_ref or not is_instance_valid(ball_ref):
		target_velocity = Vector3.ZERO
		return

	var ball_pos: Vector3 = ball_ref.global_transform.origin
	var my_pos: Vector3 = global_transform.origin

	# Movimiento lateral en X estrictamente dentro de los postes (±3.6 m)
	var target_x: float = clamp(ball_pos.x, -3.6, 3.6)
	var diff_x: float = target_x - my_pos.x
	if abs(diff_x) > 0.08:
		target_velocity.x = sign(diff_x) * min(abs(diff_x) * 6.0, move_speed)
	else:
		target_velocity.x = 0.0

	# Posición Z en el arco real (±50.2 m en campo 105 m)
	var target_z: float = 50.2 if is_player_team else -50.2
	var diff_z: float = target_z - my_pos.z
	target_velocity.z = clamp(diff_z * 4.5, -move_speed, move_speed)
	target_velocity.y = 0.0

	translation.x = clamp(translation.x, -3.6, 3.6)

	# Detección de parada / despeje
	if decision_ready:
		var dist_to_ball: float = my_pos.distance_to(ball_pos)
		var in_save_area: bool = false
		if is_player_team:
			if ball_pos.z >= 44.0 and ball_pos.z <= 52.8 and abs(ball_pos.x) <= 4.5:
				in_save_area = true
		else:
			if ball_pos.z <= -44.0 and ball_pos.z >= -52.8 and abs(ball_pos.x) <= 4.5:
				in_save_area = true
		if dist_to_ball <= 2.2:
			in_save_area = true

		if in_save_area and kick_cooldown <= 0.0:
			var ball_speed: float = ball_ref.linear_velocity.length()
			if ball_speed < 26.0:
				var forward_z: float = 1.0 if not is_player_team else -1.0
				var side_x: float = rand_range(-0.6, 0.6)
				var clear_dir = Vector3(side_x, 0.1, forward_z).normalized()
				var clear_speed = 19.0
				var clear_impulse = Vector3(clear_dir.x * clear_speed, 1.4, clear_dir.z * clear_speed)
				ball_ref.linear_velocity = clear_impulse
				_record_ball_touch()
				kick_cooldown = 0.55
				print("[AI Goalkeeper] Parada y despeje en %s! Vel. balón: %.1f" % [("Sur" if is_player_team else "Norte"), ball_speed])
			else:
				print("[AI Goalkeeper] Disparo imparable superó al portero! Vel: %.1f" % ball_speed)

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
			var flank_x: float = 7.0 if ryu_pos.x <= 0.0 else -7.0
			var unmark_z: float = clamp(ryu_pos.z - 4.5, -25.0, 24.0)
			var target_pos = Vector3(flank_x, 0.8, unmark_z)

			var diff_ryu = target_pos - ryu_pos
			diff_ryu.y = 0.0
			if diff_ryu.length() < 4.5:
				var away_dir = diff_ryu.normalized() if diff_ryu.length() > 0.01 else Vector3(1, 0, 0)
				target_pos = ryu_pos + away_dir * 4.8

			var to_target = target_pos - my_pos
			to_target.y = 0.0
			if to_target.length() > 0.4:
				target_facing = to_target.normalized()
				target_velocity = target_facing * move_speed * speed_mult
			else:
				target_velocity = Vector3.ZERO
				target_facing = Vector3(0, 0, -1)
		return

	_process_field_player(delta, decision_ready)

func get_tactical_decision_family() -> String:
	return TacticalDecisionTreeScript.get_position_family(tactical_slot, role)

func evaluate_tactical_decision(decision_ready: bool = true) -> Dictionary:
	var ctx = _build_tactical_context(decision_ready)
	return TacticalDecisionTreeScript.evaluate(self, ctx)

func _build_tactical_context(decision_ready: bool) -> Dictionary:
	var my_pos: Vector3 = global_transform.origin
	var ball_pos: Vector3 = ball_ref.global_transform.origin if (ball_ref and is_instance_valid(ball_ref)) else my_pos
	var attack_dir_z: float = -1.0 if is_player_team else 1.0

	var carrier = _find_any_ball_carrier()
	var carrier_is_ally: bool = false
	if carrier != null:
		if carrier.is_in_group("player"):
			carrier_is_ally = true
		elif "is_player_team" in carrier:
			carrier_is_ally = carrier.is_player_team

	var team_has_ball: bool = (carrier != null and carrier != self and carrier_is_ally == is_player_team)
	var chase_target: Vector3 = carrier.global_transform.origin if (carrier and is_instance_valid(carrier)) else ball_pos

	var opp_info = _find_nearest_opponent_info()
	var pass_options = _find_best_pass_options(attack_dir_z)

	return {
		"my_pos": my_pos,
		"ball_pos": ball_pos,
		"attack_dir_z": attack_dir_z,
		"decision_ready": decision_ready,
		"dist_to_ball": my_pos.distance_to(ball_pos),
		"is_presser": _is_among_closest_to_ball(1),
		"team_has_ball": team_has_ball,
		"carrier": carrier,
		"chase_target": chase_target,
		"tactical_home": _get_tactical_home_pos(ball_pos, team_has_ball) + _get_separation_vector(4.5),
		"nearest_opp_dist": opp_info["dist"],
		"best_mid_pass": pass_options["mid"],
		"best_forward_pass": pass_options["forward"],
		"best_box_target": pass_options["box"]
	}

func _process_field_player(_delta: float, decision_ready: bool = true) -> void:
	if not ball_ref or not is_instance_valid(ball_ref):
		target_velocity = Vector3.ZERO
		return

	var my_pos: Vector3 = global_transform.origin
	var ball_pos: Vector3 = ball_ref.global_transform.origin
	var speed_mult: float = 0.8 if (enable_stamina_fatigue and is_exhausted) else 1.0
	var ctx = _build_tactical_context(decision_ready)
	var decision = TacticalDecisionTreeScript.evaluate(self, ctx)
	var action: String = decision.get("action", "hold_line")
	var target: Vector3 = decision.get("target", my_pos)
	var speed_mode: String = decision.get("speed_mode", "move")

	if has_ball:
		if ball_pos.y > 1.55:
			has_ball = false
			is_dribbling = false
			return
		_record_ball_touch()
		if action == "shoot" and kick_cooldown <= 0.0:
			var goal_z: float = -52.5 if is_player_team else 52.5
			var shot_target = Vector3(rand_range(-2.6, 2.6), 0.5, goal_z)
			var shot_dir = (shot_target - ball_pos).normalized()
			var shot_vy = rand_range(1.6, 3.4)
			var shot_impulse = Vector3(shot_dir.x * 22.0, shot_vy, shot_dir.z * 22.0)
			ball_ref.linear_velocity = shot_impulse
			ball_ref.angular_velocity = Vector3(shot_impulse.z * 1.3, 1.8, -shot_impulse.x * 1.3)
			has_ball = false
			is_dribbling = false
			kick_cooldown = 2.2
			possession_cooldown = 1.0
			return
		elif (action == "pass" or action == "lob_pass") and kick_cooldown <= 0.0:
			var p_target = decision.get("pass_target", null)
			if p_target and is_instance_valid(p_target):
				_execute_ai_pass(p_target, action == "lob_pass")
				return
		elif action == "clear" and kick_cooldown <= 0.0:
			var clear_dir = (target - ball_pos)
			clear_dir.y = 0.0
			clear_dir = clear_dir.normalized() if clear_dir.length_squared() > 0.01 else Vector3(0, 0, ctx["attack_dir_z"])
			var clear_imp = Vector3(clear_dir.x * 18.0, 2.2, clear_dir.z * 18.0)
			ball_ref.linear_velocity = clear_imp
			has_ball = false
			is_dribbling = false
			kick_cooldown = 1.5
			possession_cooldown = 0.8
			return

		var dribble_target = Vector3(clamp(target.x, -32.0, 32.0), target.y, target.z)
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
	var is_receiving: bool = expecting_pass or ball_moving_to_me
	var rec_radius: float = 1.85 if is_receiving else 1.45
	var rec_max_spd: float = 24.0 if is_receiving else 17.5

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
		expecting_pass = false
		pass_receive_timer = 0.0
		_record_ball_touch()
		return

	# Si espera un pase cercano, ir al encuentro del balón en vez de alejarse
	if expecting_pass and not carrier and dist_xz_ball <= 7.0:
		var meet_vec: Vector3 = ball_pos - my_pos
		meet_vec.y = 0.0
		if meet_vec.length() > 0.25:
			target_facing = meet_vec.normalized()
			target_velocity = target_facing * move_speed * speed_mult
		else:
			target_velocity = Vector3.ZERO
		return

	# Sin balón: ejecución de movimiento según árbol táctico
	var to_dest = target - my_pos
	to_dest.y = 0.0
	var dist = to_dest.length()

	if action == "press":
		if dist > 0.1:
			target_facing = to_dest.normalized()
			var chase_spd: float = move_speed if (enable_stamina_fatigue and is_exhausted) else sprint_speed
			target_velocity = target_facing * chase_spd * speed_mult
		else:
			target_velocity = Vector3.ZERO

		var carrier = ctx.get("carrier", null)
		var carrier_is_ally: bool = false
		if carrier != null:
			carrier_is_ally = carrier.is_in_group("player") or ("is_player_team" in carrier and carrier.is_player_team)

		if carrier and carrier != self and carrier_is_ally != is_player_team and dist <= 1.35 and possession_cooldown <= 0.0:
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
			possession_cooldown = 0.55
			_record_ball_touch()
		elif not carrier and ball_pos.y <= 1.25 and Vector2(ball_pos.x - my_pos.x, ball_pos.z - my_pos.z).length() <= 1.4 and ball_ref.linear_velocity.length() < 18.0 and possession_cooldown <= 0.0 and pass_to_player_cooldown <= 0.0:
			has_ball = true
			is_dribbling = true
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
		var player_lead = Vector3.ZERO
		if target_player:
			if "velocity" in target_player and target_player.velocity.length_squared() > 1.0:
				player_lead = target_player.velocity.normalized() * clamp(target_player.velocity.length() * 0.25, 0.8, 2.2)
			elif "facing_direction" in target_player and target_player.facing_direction.length_squared() > 0.01:
				player_lead = target_player.facing_direction.normalized() * 1.0

		var target_pos = (target_player.global_transform.origin + player_lead) if target_player else Vector3(0, 0, 3.5)
		var to_target = target_pos - ball_pos
		to_target.y = 0.0
		var dist = to_target.length()
		var pass_dir = to_target.normalized() if dist > 0.01 else -facing_direction
		var pass_speed = clamp(dist * 0.72 + 5.2, 8.5, 16.5)
		var pass_impulse = Vector3(pass_dir.x * pass_speed, 0.08, pass_dir.z * pass_speed)

		ball_ref.linear_velocity = pass_impulse
		ball_ref.angular_velocity = Vector3.ZERO
		if target_player and target_player.has_method("on_incoming_pass"):
			target_player.on_incoming_pass()
		_record_ball_touch()
		has_ball = false
		is_dribbling = false
		pass_to_player_cooldown = 1.6
		unmark_timer = 2.2
		possession_cooldown = 2.2
		kick_cooldown = 0.5
		print("[AI Teammate] ¡Pase de compañero hacia Ryu ejecutado tras llamada con L (Q / L1)! Vel: %.1f | Desmarque activado" % pass_speed)

# -------------------------------------------------------------------------
# 5. MÉTODOS AUXILIARES (Uso total del campo 68x105 m y basculación de líneas)
# -------------------------------------------------------------------------
func _get_own_gk_z() -> float:
	var tree = get_tree()
	if tree:
		for gk in tree.get_nodes_in_group("goalkeepers"):
			if gk is Spatial and is_instance_valid(gk) and "is_player_team" in gk and gk.is_player_team == is_player_team:
				return gk.global_transform.origin.z
	return 50.2 if is_player_team else -50.2

func _get_tactical_home_pos(ball_pos: Vector3, team_has_ball: bool = false) -> Vector3:
	var base_pos = home_position if home_position != Vector3.ZERO else initial_position
	var family = get_tactical_decision_family()
	var atk_dir: float = -1.0 if is_player_team else 1.0

	# Mapear la profundidad base de saque (0..22m) a todo el largo del campo (105m -> ±52.5m)
	var scaled_base_z: float = base_pos.z * 1.95
	var width_mult: float = 1.0
	var shift_x: float = clamp(ball_pos.x * 0.36, -12.0, 12.0)

	# Progreso del balón hacia campo rival: -1 (área propia) .. +1 (área rival)
	var ball_progress: float = clamp((ball_pos.z * atk_dir) / 52.5, -1.0, 1.0)
	var shift_z: float = 0.0

	if team_has_ball:
		# ATAQUE: amplitud total en carriles laterales y subida progresiva de todas las líneas
		if family in ["FB", "WING"]:
			width_mult = 1.24
		elif family == "CB":
			width_mult = 1.06
		else:
			width_mult = 0.96
		shift_z = atk_dir * clamp(14.0 + ball_progress * 26.0, -4.0, 38.0)
	else:
		# REPLIEGUE / TRANSICIÓN: compactar bloque sin amontonar en una franja estrecha
		width_mult = 0.76
		shift_x = clamp(ball_pos.x * 0.45, -14.0, 14.0)
		shift_z = atk_dir * clamp(-4.0 + ball_progress * 24.0, -24.0, 22.0)

	var tac = _get_team_tactic_index()
	if is_player_team:
		if tac == 1:
			shift_z -= 7.0
		elif tac == 2:
			shift_z += 7.0
	else:
		if formation_name in ["4-3-3", "5-2-3"]:
			shift_z += 5.5
		elif formation_name in ["5-3-2"]:
			shift_z -= 5.0

	var target_x: float = base_pos.x * width_mult + shift_x
	var target_z: float = scaled_base_z + shift_z

	# Línea defensiva compacta y coordinada para centrales (CB/LCB/RCB)
	if family == "CB":
		var def_anchor_z: float = (41.0 * (-atk_dir)) + shift_z
		target_z = def_anchor_z

	# Mantener carriles izquierdo, central y derecho bien diferenciados por rol
	if family == "WING":
		if tactical_slot in ["LW", "LM"]:
			target_x = min(target_x, -16.0)
		elif tactical_slot in ["RW", "RM"]:
			target_x = max(target_x, 16.0)

	var target = Vector3(target_x, 0.8, target_z)
	target.x = clamp(target.x, -32.2, 32.2)

	# Nunca bajar más atrás que el propio portero
	var own_gk_z: float = _get_own_gk_z()
	if is_player_team:
		var max_back_z: float = min(48.5, own_gk_z - 2.0)
		target.z = clamp(target.z, -49.5, max_back_z)
	else:
		var min_back_z: float = max(-48.5, own_gk_z + 2.0)
		target.z = clamp(target.z, min_back_z, 49.5)
	return target

func _is_among_closest_to_ball(count: int = 2) -> bool:
	if not ball_ref or not is_instance_valid(ball_ref):
		return false
	var team_group = "teammates" if is_player_team else "opponents"
	var members = get_tree().get_nodes_in_group(team_group)
	var ball_pos = ball_ref.global_transform.origin
	var my_dist = global_transform.origin.distance_to(ball_pos)
	var closer_count = 0
	for m in members:
		if m == self or not (m is Spatial):
			continue
		if "role" in m and m.role == "goalkeeper":
			continue
		if "has_ball" in m and m.has_ball:
			continue
		var d = m.global_transform.origin.distance_to(ball_pos)
		if d < my_dist:
			closer_count += 1
			if closer_count >= count:
				return false
	return true

func _get_separation_vector(min_separation: float = 3.5) -> Vector3:
	var sep = Vector3.ZERO
	var team_group = "teammates" if is_player_team else "opponents"
	var allies = get_tree().get_nodes_in_group(team_group)
	var my_pos = global_transform.origin
	for ally in allies:
		if ally == self or not (ally is Spatial):
			continue
		var diff = my_pos - ally.global_transform.origin
		diff.y = 0.0
		var dist = diff.length()
		if dist < min_separation and dist > 0.001:
			sep += diff.normalized() * (min_separation - dist)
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
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		return players[0]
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
	for grp in ["teammates", "opponents"]:
		for n in tree.get_nodes_in_group(grp):
			if "has_ball" in n and n.has_ball:
				return n
	return null

func _find_nearest_opponent_info() -> Dictionary:
	var tree = get_tree()
	if not tree:
		return {"node": null, "dist": 999.0}
	var opp_group = "opponents" if is_player_team else "teammates"
	var my_pos = global_transform.origin
	var best_node: Node = null
	var min_d: float = 999.0
	for n in tree.get_nodes_in_group(opp_group):
		if n is Spatial and is_instance_valid(n):
			if "is_sent_off" in n and n.is_sent_off:
				continue
			var d = my_pos.distance_to(n.global_transform.origin)
			if d < min_d:
				min_d = d
				best_node = n
	if not is_player_team:
		for p in tree.get_nodes_in_group("player"):
			if p is Spatial and is_instance_valid(p):
				var d = my_pos.distance_to(p.global_transform.origin)
				if d < min_d:
					min_d = d
					best_node = p
	return {"node": best_node, "dist": min_d}

func _find_best_pass_options(attack_dir_z: float) -> Dictionary:
	var tree = get_tree()
	var res = {"mid": null, "forward": null, "box": null}
	if not tree:
		return res
	var my_pos = global_transform.origin
	var candidates: Array = []
	var grp = "teammates" if is_player_team else "opponents"
	for m in tree.get_nodes_in_group(grp):
		if m == self or not (m is Spatial) or not is_instance_valid(m):
			continue
		if "role" in m and m.role == "goalkeeper":
			continue
		if "is_sent_off" in m and m.is_sent_off:
			continue
		candidates.append(m)
	if is_player_team:
		for p in tree.get_nodes_in_group("player"):
			if p is Spatial and is_instance_valid(p):
				candidates.append(p)

	var best_fwd_score: float = -9999.0
	var best_mid_score: float = -9999.0
	var best_box_score: float = -9999.0

	for c in candidates:
		var c_pos = c.global_transform.origin
		var dist = my_pos.distance_to(c_pos)
		if dist < 2.5 or dist > 36.0:
			continue
		var advance = (c_pos.z - my_pos.z) * attack_dir_z
		var slot_bonus: float = 0.0
		if "tactical_slot" in c and c.tactical_slot in ["ST", "LST", "RST", "CAM"]:
			slot_bonus = 6.0
		if c.is_in_group("player"):
			slot_bonus += 5.0
		var fwd_score = advance + slot_bonus - dist * 0.25
		if advance > 1.0 and fwd_score > best_fwd_score:
			best_fwd_score = fwd_score
			res["forward"] = c
		var mid_score = 15.0 - abs(dist - 9.0) + (slot_bonus * 0.3)
		if mid_score > best_mid_score:
			best_mid_score = mid_score
			res["mid"] = c
		if ("tactical_slot" in c and c.tactical_slot in ["ST", "LST", "RST", "LW", "RW"]) or c.is_in_group("player"):
			var box_score = advance + slot_bonus
			if box_score > best_box_score:
				best_box_score = box_score
				res["box"] = c

	return res

func _execute_ai_pass(target_node: Node, is_lob: bool = false) -> void:
	if not ball_ref or not is_instance_valid(ball_ref) or not target_node:
		return
	var ball_pos = ball_ref.global_transform.origin
	var target_pos = target_node.global_transform.origin
	if "velocity" in target_node and target_node.velocity.length_squared() > 0.5:
		target_pos += target_node.velocity.normalized() * clamp(target_node.velocity.length() * 0.22, 0.4, 1.8)
	target_pos.x = clamp(target_pos.x, -32.5, 32.5)
	target_pos.z = clamp(target_pos.z, -50.5, 50.5)
	var rules = _find_match_rules()
	if rules and rules.has_method("check_offside"):
		rules.check_offside(self, target_node, ball_pos)
	var to_t = target_pos - ball_pos
	to_t.y = 0.0
	var dist = to_t.length()
	var dir = to_t.normalized() if dist > 0.01 else facing_direction
	var spd = clamp(dist * 0.68 + 5.2, 8.5, 17.5) if is_lob else clamp(dist * 0.72 + 5.0, 8.5, 16.5)
	var vy = clamp(5.8 + dist * 0.08, 5.8, 7.6) if is_lob else 0.12
	var imp = Vector3(dir.x * spd, vy, dir.z * spd)
	ball_ref.linear_velocity = imp
	ball_ref.angular_velocity = Vector3.ZERO
	if target_node.has_method("on_incoming_pass"):
		target_node.on_incoming_pass()
	_record_ball_touch()
	has_ball = false
	is_dribbling = false
	kick_cooldown = 0.9
	possession_cooldown = 0.8

func _find_match_rules() -> Node:
	var tree = get_tree()
	if not tree:
		return null
	var rules = tree.get_nodes_in_group("match_rules")
	if rules.size() > 0:
		return rules[0]
	return null

func _record_ball_touch() -> void:
	var rules = _find_match_rules()
	if rules and rules.has_method("record_touch"):
		rules.record_touch(self, is_player_team)
