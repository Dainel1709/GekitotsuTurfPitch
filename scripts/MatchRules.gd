extends Node

class_name MatchRules

# Controlador completo de Reglas del Fútbol 11:
# - Saque de banda (Throw-in)
# - Saque de meta (Goal kick) y Tiro de esquina (Corner kick)
# - Fuera de juego (Offside)
# - Faltas, Ley de la ventaja, Tiros libres, Penales y Tarjetas (Amarilla / Roja)

enum MatchState { LIVE, STOPPAGE, ADVANTAGE }

const SIDELINE_X: float = 33.5
const ENDLINE_Z: float = 52.6
const GOAL_HALF_WIDTH: float = 3.66
const PENALTY_BOX_X: float = 20.16
const PENALTY_BOX_Z: float = 36.0

const NORTH_PENALTY_SPOT: Vector3 = Vector3(0.0, 0.25, -41.5)
const SOUTH_PENALTY_SPOT: Vector3 = Vector3(0.0, 0.25, 41.5)

var state: int = MatchState.LIVE
var stoppage_timer: float = 0.0
var restart_cooldown: float = 0.0

var last_touch_team: int = 0 # 1 = Aliado, -1 = Rival, 0 = Ninguno
var last_touch_actor: Node = null

var pending_restart_type: String = "" # "throw_in", "corner", "goal_kick", "free_kick", "penalty", "offside"
var pending_restart_team: int = 1
var pending_restart_spot: Vector3 = Vector3(0.0, 0.25, 0.0)

var pending_offside_target: Node = null
var pending_offside_pos: Vector3 = Vector3.ZERO
var pending_offside_team: int = 0
var pending_offside_timer: float = 0.0
var throw_in_no_offside_timer: float = 0.0

var advantage_timer: float = 0.0
var advantage_team: int = 0
var advantage_foul_pos: Vector3 = Vector3.ZERO
var advantage_fouler: Node = null

var ball_ref: RigidBody = null
var referee_ref: Node = null

signal rule_triggered(rule_type, team, spot, message)

func _ready() -> void:
	add_to_group("match_rules")

func _resolve_refs() -> void:
	var tree = get_tree()
	if not tree:
		return
	if ball_ref == null or not is_instance_valid(ball_ref):
		for b in tree.get_nodes_in_group("ball"):
			if b is RigidBody:
				ball_ref = b
				break
	if referee_ref == null or not is_instance_valid(referee_ref):
		var refs = tree.get_nodes_in_group("referee")
		if refs.size() > 0:
			referee_ref = refs[0]

func _physics_process(delta: float) -> void:
	_resolve_refs()
	if restart_cooldown > 0.0:
		restart_cooldown = max(0.0, restart_cooldown - delta)

	if pending_offside_timer > 0.0:
		pending_offside_timer = max(0.0, pending_offside_timer - delta)
		if pending_offside_timer <= 0.0:
			pending_offside_target = null
	if throw_in_no_offside_timer > 0.0:
		throw_in_no_offside_timer = max(0.0, throw_in_no_offside_timer - delta)

	if state == MatchState.STOPPAGE:
		stoppage_timer -= delta
		if ball_ref and is_instance_valid(ball_ref):
			ball_ref.linear_velocity = Vector3.ZERO
			ball_ref.angular_velocity = Vector3.ZERO
			ball_ref.global_transform.origin = pending_restart_spot
		if stoppage_timer <= 0.0:
			_execute_restart()
		return

	if state == MatchState.ADVANTAGE:
		advantage_timer -= delta
		if advantage_timer <= 0.0:
			state = MatchState.LIVE
		elif last_touch_team != 0 and last_touch_team != advantage_team:
			# El equipo que recibió la falta perdió la ventaja -> cobrar tiro libre
			state = MatchState.LIVE
			_trigger_set_piece("free_kick", advantage_team, advantage_foul_pos, "¡FALTA! VENTAJA NO CONCRETADA — TIRO LIBRE")
			return

	if state == MatchState.LIVE and restart_cooldown <= 0.0 and ball_ref and is_instance_valid(ball_ref):
		check_out_of_bounds(ball_ref.global_transform.origin)

func record_touch(actor: Node, is_player_team: bool) -> void:
	var team: int = 1 if is_player_team else -1
	last_touch_team = team
	last_touch_actor = actor

	if pending_offside_target != null and is_instance_valid(pending_offside_target) and actor == pending_offside_target:
		var spot = Vector3(clamp(pending_offside_pos.x, -18.0, 18.0), 0.25, clamp(pending_offside_pos.z, -26.5, 26.5))
		var def_team = pending_offside_team
		pending_offside_target = null
		pending_offside_timer = 0.0
		_trigger_set_piece("offside", def_team, spot, "¡FUERA DE JUEGO! TIRO LIBRE INDIRECTO")

func check_out_of_bounds(ball_pos: Vector3) -> String:
	if state == MatchState.STOPPAGE or restart_cooldown > 0.0:
		return ""

	var team_in_fault = last_touch_team if last_touch_team != 0 else 1
	var restarting_team = -team_in_fault

	# 1. Saque de banda (líneas laterales X = ±19.3)
	if abs(ball_pos.x) >= SIDELINE_X and abs(ball_pos.z) < ENDLINE_Z:
		var spot = Vector3(sign(ball_pos.x) * 18.6, 0.25, clamp(ball_pos.z, -26.5, 26.5))
		var team_str = "ALIADO" if restarting_team == 1 else "RIVAL"
		_trigger_set_piece("throw_in", restarting_team, spot, "¡SAQUE DE BANDA! (%s)" % team_str)
		return "throw_in"

	# 2. Línea de fondo (Z = ±28.1) fuera de los tres palos (|X| > 4.6)
	if abs(ball_pos.z) >= ENDLINE_Z and abs(ball_pos.x) > GOAL_HALF_WIDTH:
		# Norte (z < 0) defendido por Rival (-1); Sur (z > 0) defendido por Aliado (+1)
		var defending_team: int = -1 if ball_pos.z < 0.0 else 1
		var attacking_team: int = -defending_team

		if team_in_fault == defending_team:
			# Tiro de esquina para el equipo atacante
			var corner_x = 18.6 if ball_pos.x >= 0.0 else -18.6
			var corner_z = -27.2 if ball_pos.z < 0.0 else 27.2
			var spot = Vector3(corner_x, 0.25, corner_z)
			var team_str = "ALIADO" if attacking_team == 1 else "RIVAL"
			_trigger_set_piece("corner", attacking_team, spot, "¡TIRO DE ESQUINA! (%s)" % team_str)
			return "corner"
		else:
			# Saque de meta para el equipo defensor
			var gk_x = 3.2 if ball_pos.x >= 0.0 else -3.2
			var gk_z = -25.0 if ball_pos.z < 0.0 else 25.0
			var spot = Vector3(gk_x, 0.25, gk_z)
			var team_str = "ALIADO" if defending_team == 1 else "RIVAL"
			_trigger_set_piece("goal_kick", defending_team, spot, "¡SAQUE DE META! (%s)" % team_str)
			return "goal_kick"

	return ""

func check_offside(passer: Node, receiver: Node, ball_pos: Vector3) -> bool:
	if throw_in_no_offside_timer > 0.0:
		return false
	if not passer or not receiver or passer == receiver:
		return false
	if not ("global_transform" in receiver):
		return false

	var passer_ally: bool = _is_ally(passer)
	var receiver_ally: bool = _is_ally(receiver)
	if passer_ally != receiver_ally:
		return false

	var rec_pos: Vector3 = receiver.global_transform.origin
	var tree = get_tree()
	if not tree:
		return false

	var opp_group = "opponents" if passer_ally else "teammates"
	var opp_z_list: Array = []

	for opp in tree.get_nodes_in_group(opp_group):
		if opp is Spatial and is_instance_valid(opp):
			if "is_sent_off" in opp and opp.is_sent_off:
				continue
			opp_z_list.append(opp.global_transform.origin.z)

	if not passer_ally:
		for p in tree.get_nodes_in_group("player"):
			if p is Spatial and is_instance_valid(p):
				opp_z_list.append(p.global_transform.origin.z)

	if opp_z_list.size() < 2:
		return false

	opp_z_list.sort()
	var is_offside: bool = false

	if passer_ally:
		# Aliado ataca hacia Norte (-Z). Campo rival es z < 0.0
		if rec_pos.z < -0.2 and rec_pos.z < ball_pos.z:
			# Segundo defensor más cercano a la línea de meta Norte (-28): índice 1 en orden ascendente
			var second_last_z: float = opp_z_list[1]
			if rec_pos.z < second_last_z - 0.15:
				is_offside = true
	else:
		# Rival ataca hacia Sur (+Z). Campo rival es z > 0.0
		if rec_pos.z > 0.2 and rec_pos.z > ball_pos.z:
			# Segundo defensor más cercano a la línea de meta Sur (+28): penúltimo en orden ascendente
			var second_last_z: float = opp_z_list[opp_z_list.size() - 2]
			if rec_pos.z > second_last_z + 0.15:
				is_offside = true

	if is_offside:
		pending_offside_target = receiver
		pending_offside_pos = rec_pos
		pending_offside_team = -1 if passer_ally else 1
		pending_offside_timer = 2.5

	return is_offside

func report_foul(fouler: Node, victim: Node, foul_pos: Vector3, severity: float = 1.0, allow_advantage: bool = true) -> Dictionary:
	_resolve_refs()
	var seen: bool = true
	if referee_ref and referee_ref.has_method("can_see_position"):
		seen = referee_ref.can_see_position(foul_pos)

	# Si el árbitro no lo ve en su cono de visión, no pita falta ni saca tarjeta
	if not seen:
		_show_hud_notice("¡EL ÁRBITRO NO VIO LA JUGADA! Sin tarjeta")
		return {"called": false, "reason": "out_of_vision", "card": "none", "restart": "none"}

	var fouler_ally: bool = _is_ally(fouler)
	var victim_team: int = -1 if fouler_ally else 1

	# Tarjeta según gravedad y reincidencia
	var card_result: String = "none"
	if referee_ref and referee_ref.has_method("issue_card") and severity >= 0.9:
		card_result = referee_ref.issue_card(fouler, severity >= 1.8)
		if card_result == "red":
			_handle_red_card(fouler)
		elif card_result == "yellow":
			_show_hud_card("yellow", "¡TARJETA AMARILLA! Falta sancionada por el árbitro")

	# ¿Dentro del área penal del infractor?
	var in_penalty_box: bool = false
	if abs(foul_pos.x) <= PENALTY_BOX_X:
		if fouler_ally and foul_pos.z >= PENALTY_BOX_Z:
			in_penalty_box = true
		elif (not fouler_ally) and foul_pos.z <= -PENALTY_BOX_Z:
			in_penalty_box = true

	if in_penalty_box:
		var spot = SOUTH_PENALTY_SPOT if fouler_ally else NORTH_PENALTY_SPOT
		_trigger_set_piece("penalty", victim_team, spot, "¡PENAL! FALTA EN EL ÁREA")
		return {"called": true, "reason": "penalty", "card": card_result, "restart": "penalty"}

	# Ley de la ventaja si el equipo víctima conserva el balón con espacio
	if allow_advantage and last_touch_team == victim_team and victim and is_instance_valid(victim):
		state = MatchState.ADVANTAGE
		advantage_timer = 1.8
		advantage_team = victim_team
		advantage_foul_pos = foul_pos
		advantage_fouler = fouler
		_show_hud_notice("¡LEY DE LA VENTAJA!")
		return {"called": true, "reason": "advantage", "card": card_result, "restart": "advantage"}

	_trigger_set_piece("free_kick", victim_team, Vector3(clamp(foul_pos.x, -18.0, 18.0), 0.25, clamp(foul_pos.z, -26.5, 26.5)), "¡TIRO LIBRE! FALTA SANCIONADA")
	return {"called": true, "reason": "free_kick", "card": card_result, "restart": "free_kick"}

func _handle_red_card(actor: Node) -> void:
	if not actor or not is_instance_valid(actor):
		return
	if actor.has_method("send_off"):
		actor.send_off()
		_show_hud_card("red", "¡TARJETA ROJA! Jugador expulsado del campo")
	elif actor.is_in_group("player"):
		_show_hud_card("red", "¡TARJETA ROJA! Expulsión de Ryu")

func _trigger_set_piece(rule_type: String, team: int, spot: Vector3, message: String) -> void:
	state = MatchState.STOPPAGE
	stoppage_timer = 0.95
	restart_cooldown = 1.5
	pending_restart_type = rule_type
	pending_restart_team = team
	pending_restart_spot = spot

	if referee_ref and referee_ref.has_method("trigger_whistle_flash"):
		referee_ref.trigger_whistle_flash(1.2)
	if referee_ref and "is_stopped_for_set_piece" in referee_ref:
		referee_ref.is_stopped_for_set_piece = true

	_clear_all_ball_possession()
	if ball_ref and is_instance_valid(ball_ref):
		ball_ref.linear_velocity = Vector3.ZERO
		ball_ref.angular_velocity = Vector3.ZERO
		ball_ref.global_transform.origin = spot

	_position_players_for_restart()
	_show_hud_notice(message)
	emit_signal("rule_triggered", rule_type, team, spot, message)
	print("[MatchRules] %s | Equipo: %s | Punto: %s" % [message, ("Aliado" if team == 1 else "Rival"), str(spot)])

func _position_players_for_restart() -> void:
	var tree = get_tree()
	if not tree:
		return

	var taker = _find_restart_taker(pending_restart_team, pending_restart_type)

	# Acomodar limpios los 22 jugadores en sus home_position y alejar rivales >= 5.5m
	var min_dist: float = 5.5
	for grp in ["teammates", "opponents", "player"]:
		for n in tree.get_nodes_in_group(grp):
			if not (n is Spatial) or not is_instance_valid(n):
				continue
			if "is_sent_off" in n and n.is_sent_off:
				continue

			if "home_position" in n and n.home_position != Vector3.ZERO:
				var hp: Vector3 = n.home_position
				hp.y = 0.8
				n.global_transform.origin = hp
			elif n.is_in_group("player") and "initial_position" in n and n.initial_position != Vector3.ZERO:
				var ip: Vector3 = n.initial_position
				ip.y = 0.8
				n.global_transform.origin = ip

			if n == taker and pending_restart_type == "throw_in":
				var side_x: float = 19.0 if pending_restart_spot.x >= 0.0 else -19.0
				n.global_transform.origin = Vector3(side_x, 0.8, clamp(pending_restart_spot.z, -26.5, 26.5))
			else:
				var n_team = 1 if _is_ally(n) else -1
				if n_team != pending_restart_team:
					var diff = n.global_transform.origin - pending_restart_spot
					diff.y = 0.0
					if diff.length() < min_dist:
						var push_dir = diff.normalized() if diff.length() > 0.01 else Vector3(0, 0, -pending_restart_team)
						var new_pos = pending_restart_spot + push_dir * min_dist
						new_pos.x = clamp(new_pos.x, -18.5, 18.5)
						new_pos.z = clamp(new_pos.z, -27.0, 27.0)
						new_pos.y = 0.8
						n.global_transform.origin = new_pos

			if "velocity" in n:
				n.velocity = Vector3.ZERO

func _execute_restart() -> void:
	state = MatchState.LIVE
	restart_cooldown = 1.4
	if referee_ref and "is_stopped_for_set_piece" in referee_ref:
		referee_ref.is_stopped_for_set_piece = false

	if not ball_ref or not is_instance_valid(ball_ref):
		return

	var taker = _find_restart_taker(pending_restart_team, pending_restart_type)
	if taker and taker is Spatial:
		var taker_pos = pending_restart_spot + Vector3(0.0, 0.55, 0.8 * pending_restart_team)
		if pending_restart_type == "throw_in":
			taker_pos = Vector3(19.0 if pending_restart_spot.x >= 0.0 else -19.0, 0.8, clamp(pending_restart_spot.z, -26.5, 26.5))
		else:
			taker_pos.x = clamp(taker_pos.x, -18.5, 18.5)
			taker_pos.z = clamp(taker_pos.z, -27.2, 27.2)
		taker.global_transform.origin = taker_pos

	var target_dir: Vector3 = Vector3(0.0, 0.0, -1.0 if pending_restart_team == 1 else 1.0)
	var impulse_speed: float = 13.5
	var vy: float = 0.35

	if pending_restart_type == "penalty":
		var goal_z: float = -28.0 if pending_restart_team == 1 else 28.0
		var corner_x: float = rand_range(-3.2, 3.2)
		target_dir = (Vector3(corner_x, 0.4, goal_z) - pending_restart_spot).normalized()
		impulse_speed = 23.0
		vy = 0.9
	elif pending_restart_type == "corner":
		var box_z: float = -22.5 if pending_restart_team == 1 else 22.5
		target_dir = (Vector3(rand_range(-4.0, 4.0), 0.5, box_z) - pending_restart_spot).normalized()
		impulse_speed = 16.5
		vy = 2.4
	elif pending_restart_type == "goal_kick":
		var mid_z: float = -5.0 if pending_restart_team == 1 else 5.0
		target_dir = (Vector3(rand_range(-8.0, 8.0), 0.4, mid_z) - pending_restart_spot).normalized()
		impulse_speed = 19.0
		vy = 1.8
	elif pending_restart_type == "throw_in":
		throw_in_no_offside_timer = 1.8
		var open_mate = _find_open_interior_teammate(pending_restart_team, pending_restart_spot, taker)
		if open_mate and open_mate is Spatial:
			var m_pos = open_mate.global_transform.origin
			m_pos.x = clamp(m_pos.x, -15.5, 15.5)
			m_pos.y = 0.4
			var to_mate = m_pos - pending_restart_spot
			target_dir = to_mate.normalized() if to_mate.length_squared() > 0.01 else Vector3(-sign(pending_restart_spot.x), 0.0, -0.35 * pending_restart_team).normalized()
			impulse_speed = clamp(to_mate.length() * 0.95 + 4.5, 9.5, 15.5)
			vy = 1.35
		else:
			var inward_x: float = -sign(pending_restart_spot.x)
			target_dir = Vector3(inward_x, 0.0, -0.35 * pending_restart_team).normalized()
			impulse_speed = 11.0
			vy = 1.1

	var impulse = Vector3(target_dir.x * impulse_speed, vy, target_dir.z * impulse_speed)
	ball_ref.linear_velocity = impulse
	ball_ref.apply_central_impulse(impulse)
	last_touch_team = pending_restart_team
	last_touch_actor = taker

func _find_open_interior_teammate(team: int, spot: Vector3, taker: Node) -> Node:
	var tree = get_tree()
	if not tree:
		return null
	var grp = "teammates" if team == 1 else "opponents"
	var best: Node = null
	var best_score: float = -999999.0
	var candidates: Array = []
	for m in tree.get_nodes_in_group(grp):
		candidates.append(m)
	if team == 1:
		for p in tree.get_nodes_in_group("player"):
			candidates.append(p)
	for m in candidates:
		if m == taker or not (m is Spatial) or not is_instance_valid(m):
			continue
		if "role" in m and m.role == "goalkeeper":
			continue
		if "is_sent_off" in m and m.is_sent_off:
			continue
		var m_pos = m.global_transform.origin
		if abs(m_pos.x) > 15.5:
			continue
		var dist = m_pos.distance_to(spot)
		if dist < 2.5 or dist > 20.0:
			continue
		var interior_bonus = (16.0 - abs(m_pos.x)) * 0.4
		var score = interior_bonus - abs(dist - 8.5)
		if score > best_score:
			best_score = score
			best = m
	return best

func _find_restart_taker(team: int, rule_type: String) -> Node:
	var tree = get_tree()
	if not tree:
		return null
	if rule_type == "goal_kick":
		for gk in tree.get_nodes_in_group("goalkeepers"):
			if "is_player_team" in gk and gk.is_player_team == (team == 1):
				return gk
	var grp = "teammates" if team == 1 else "opponents"
	if rule_type == "throw_in":
		var want_left: bool = pending_restart_spot.x < 0.0
		var target_slots = ["LB", "LWB"] if want_left else ["RB", "RWB"]
		for m in tree.get_nodes_in_group(grp):
			if m is Spatial and is_instance_valid(m):
				if "is_sent_off" in m and m.is_sent_off:
					continue
				if "tactical_slot" in m and m.tactical_slot in target_slots:
					return m
	var best: Node = null
	var best_dist: float = 999999.0
	for m in tree.get_nodes_in_group(grp):
		if m is Spatial and is_instance_valid(m):
			if "role" in m and m.role == "goalkeeper":
				continue
			if "is_sent_off" in m and m.is_sent_off:
				continue
			var d = m.global_transform.origin.distance_to(pending_restart_spot)
			if d < best_dist:
				best_dist = d
				best = m
	return best

func _clear_all_ball_possession() -> void:
	var tree = get_tree()
	if not tree:
		return
	for grp in ["player", "teammates", "opponents"]:
		for n in tree.get_nodes_in_group(grp):
			if "has_ball" in n:
				n.has_ball = false
			if "is_dribbling" in n:
				n.is_dribbling = false
			if "is_ball_controlled" in n:
				n.is_ball_controlled = false

func _is_ally(actor: Node) -> bool:
	if not actor:
		return false
	if actor.is_in_group("player"):
		return true
	if "is_player_team" in actor:
		return bool(actor.is_player_team)
	return actor.is_in_group("teammates")

func _show_hud_notice(msg: String) -> void:
	var tree = get_tree()
	if not tree:
		return
	var huds = tree.get_nodes_in_group("pitch_hud")
	if huds.size() > 0:
		var hud = huds[0]
		if hud.has_method("show_tactical_notice"):
			hud.show_tactical_notice(msg)

func _show_hud_card(card_type: String, msg: String) -> void:
	var tree = get_tree()
	if not tree:
		return
	var huds = tree.get_nodes_in_group("pitch_hud")
	if huds.size() > 0:
		var hud = huds[0]
		if hud.has_method("show_referee_card"):
			hud.show_referee_card(card_type, msg)
