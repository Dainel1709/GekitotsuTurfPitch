extends Node

class_name MatchRules

const KitPalette = preload("res://scripts/KitPaletteManager.gd")

# Controlador completo de Reglas del Fútbol 11:
# - Saque de banda (Throw-in)
# - Saque de meta (Goal kick) y Tiro de esquina (Corner kick)
# - Fuera de juego (Offside)
# - Faltas, Ley de la ventaja, Tiros libres, Penales y Tarjetas (Amarilla / Roja)

enum MatchState { LIVE, STOPPAGE, ADVANTAGE }

const SIDELINE_X: float = 34.0
const ENDLINE_Z: float = 52.5
const GOAL_HALF_WIDTH: float = 3.66
const PENALTY_BOX_X: float = 20.16
const PENALTY_BOX_Z: float = 36.0
const SET_PIECE_PAUSE_TIME: float = 2.2
const THROW_IN_HOLD_TIME: float = 0.19
const WALL_DISTANCE: float = 9.15
const WALL_PLAYER_SPACING: float = 0.72
const FREE_KICK_DANGER_DIST: float = 38.0
const FREE_KICK_NEAR_ATTACK_DIST: float = 36.0

const NORTH_PENALTY_SPOT: Vector3 = Vector3(0.0, 0.25, -41.5)
const SOUTH_PENALTY_SPOT: Vector3 = Vector3(0.0, 0.25, 41.5)

var state: int = MatchState.LIVE
var stoppage_timer: float = 0.0
var set_piece_pause_timer: float = 0.0
var free_kick_pause_timer: float = 0.0
var is_taking_free_kick: bool = false
var free_kick_post_kick_timer: float = 0.0
var free_kick_wall_nodes: Array = []
var free_kick_wall_positions: Dictionary = {}
var free_kick_ally_positions: Dictionary = {}
var free_kick_attack_run_targets: Dictionary = {}
var restart_cooldown: float = 0.0
var active_restart_taker: Node = null
var awaiting_player_restart: bool = false
var player_restart_timeout: float = 0.0
var _last_countdown_sec: int = -1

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
	if free_kick_post_kick_timer > 0.0:
		free_kick_post_kick_timer = max(0.0, free_kick_post_kick_timer - delta)
		if free_kick_post_kick_timer <= 0.0:
			free_kick_attack_run_targets.clear()

	if state == MatchState.STOPPAGE:
		if is_taking_free_kick:
			free_kick_pause_timer = max(0.0, set_piece_pause_timer)
		if awaiting_player_restart:
			player_restart_timeout -= delta
			if pending_restart_type == "throw_in":
				_hold_throw_in_ball_in_hands()
			elif ball_ref and is_instance_valid(ball_ref):
				ball_ref.gravity_scale = 1.0
				ball_ref.linear_velocity = Vector3.ZERO
				ball_ref.angular_velocity = Vector3.ZERO
				ball_ref.global_transform.origin = pending_restart_spot
			if player_restart_timeout <= 0.0:
				awaiting_player_restart = false
				_execute_restart()
			return

		set_piece_pause_timer = max(0.0, set_piece_pause_timer - delta)
		stoppage_timer = set_piece_pause_timer
		if is_taking_free_kick:
			free_kick_pause_timer = set_piece_pause_timer
		if pending_restart_type == "match_start":
			if ball_ref and is_instance_valid(ball_ref):
				ball_ref.gravity_scale = 1.0
				ball_ref.linear_velocity = Vector3.ZERO
				ball_ref.angular_velocity = Vector3.ZERO
				ball_ref.global_transform.origin = pending_restart_spot
			var cur_sec: int = int(ceil(set_piece_pause_timer))
			if cur_sec > 0 and cur_sec != _last_countdown_sec:
				_last_countdown_sec = cur_sec
				_show_hud_notice("SAQUE INICIAL... %d" % cur_sec)
			if set_piece_pause_timer <= 0.0:
				_execute_restart()
			return

		_move_taker_into_position(delta)
		if pending_restart_type == "throw_in":
			_hold_throw_in_ball_in_hands()
		elif ball_ref and is_instance_valid(ball_ref):
			ball_ref.gravity_scale = 1.0
			ball_ref.linear_velocity = Vector3.ZERO
			ball_ref.angular_velocity = Vector3.ZERO
			ball_ref.global_transform.origin = pending_restart_spot
		if set_piece_pause_timer <= 0.0:
			if pending_restart_type == "kickoff":
				_execute_restart()
			elif pending_restart_team == 1 and pending_restart_type in ["throw_in", "corner", "free_kick", "offside"] and _has_active_player():
				awaiting_player_restart = true
				player_restart_timeout = 6.5 if pending_restart_type in ["free_kick", "offside"] else 3.4
				var gs = get_node_or_null("/root/GameSettings")
				var using_pad: bool = (gs and gs.has_method("is_using_gamepad") and gs.is_using_gamepad())
				if pending_restart_type in ["free_kick", "offside"]:
					var fk_hint = "O/□: CHUTE (MANTENER) | CRUZ: CORTO | Δ: CENTRO" if using_pad else "X/A: CHUTE (MANTENER) | Z: CORTO | S: CENTRO"
					_show_hud_notice("%s  |  %s" % [_get_set_piece_banner(pending_restart_type, pending_restart_team), fk_hint])
				else:
					var btn_txt = "A / CRUZ" if using_pad else "Z"
					_show_hud_notice("%s  |  PULSA %s" % [_get_set_piece_banner(pending_restart_type, pending_restart_team), btn_txt])
			else:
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

	if pending_offside_target != null and is_instance_valid(pending_offside_target):
		if actor == pending_offside_target:
			var spot = Vector3(clamp(pending_offside_pos.x, -32.5, 32.5), 0.25, clamp(pending_offside_pos.z, -51.0, 51.0))
			var def_team = pending_offside_team
			pending_offside_target = null
			pending_offside_timer = 0.0
			_trigger_set_piece("offside", def_team, spot, "FUERA DE JUEGO - TIRO LIBRE INDIRECTO")
		else:
			# Otro jugador intervino primero: limpiar fuera de juego pendiente
			pending_offside_target = null
			pending_offside_timer = 0.0

func _get_set_piece_banner(rule_type: String, team: int) -> String:
	var team_str = "EQUIPO ALIADO" if team == 1 else "RIVAL"
	if rule_type == "throw_in":
		return "SAQUE DE BANDA - %s" % team_str
	elif rule_type == "goal_kick":
		return "SAQUE DE META - %s" % team_str
	elif rule_type == "corner":
		return "TIRO DE ESQUINA - %s" % team_str
	elif rule_type == "penalty":
		return "PENALTI - %s" % team_str
	elif rule_type == "offside":
		return "FUERA DE JUEGO - %s" % team_str
	return "TIRO LIBRE - %s" % team_str

func _is_training_mode() -> bool:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and "pitch_mode" in gs and gs.pitch_mode == "TRAINING":
		return true
	var tree = get_tree()
	if tree:
		for fp in tree.get_nodes_in_group("football_pitch"):
			if "is_training_mode" in fp and fp.is_training_mode:
				return true
	return false

func check_out_of_bounds(ball_pos: Vector3) -> String:
	if state == MatchState.STOPPAGE or restart_cooldown > 0.0:
		return ""
	if _is_training_mode():
		if abs(ball_pos.x) > SIDELINE_X or abs(ball_pos.z) > ENDLINE_Z:
			restart_cooldown = 0.6
			var tree_tr = get_tree()
			if tree_tr:
				for fp in tree_tr.get_nodes_in_group("football_pitch"):
					if fp.has_method("reset_training_rep"):
						fp.reset_training_rep()
						break
		return ""

	var team_in_fault = last_touch_team if last_touch_team != 0 else 1
	var restarting_team = -team_in_fault

	# 1. Saque de banda (líneas laterales X = ±34.0)
	if abs(ball_pos.x) >= SIDELINE_X and abs(ball_pos.z) < ENDLINE_Z:
		var spot = Vector3(sign(ball_pos.x) * 33.6, 0.25, clamp(ball_pos.z, -51.5, 51.5))
		_trigger_set_piece("throw_in", restarting_team, spot, _get_set_piece_banner("throw_in", restarting_team))
		return "throw_in"

	# 2. Línea de fondo (Z = ±52.5) fuera de los tres palos (|X| > 3.66)
	if abs(ball_pos.z) >= ENDLINE_Z and abs(ball_pos.x) > GOAL_HALF_WIDTH:
		# Norte (z < 0) defendido por Rival (-1); Sur (z > 0) defendido por Aliado (+1)
		var defending_team: int = -1 if ball_pos.z < 0.0 else 1
		var attacking_team: int = -defending_team

		if team_in_fault == defending_team:
			# Tiro de esquina para el equipo atacante
			var corner_x = 33.4 if ball_pos.x >= 0.0 else -33.4
			var corner_z = -51.8 if ball_pos.z < 0.0 else 51.8
			var spot = Vector3(corner_x, 0.25, corner_z)
			_trigger_set_piece("corner", attacking_team, spot, _get_set_piece_banner("corner", attacking_team))
			return "corner"
		else:
			# Saque de meta para el equipo defensor
			var gk_x = 5.5 if ball_pos.x >= 0.0 else -5.5
			var gk_z = -47.0 if ball_pos.z < 0.0 else 47.0
			var spot = Vector3(gk_x, 0.25, gk_z)
			_trigger_set_piece("goal_kick", defending_team, spot, _get_set_piece_banner("goal_kick", defending_team))
			return "goal_kick"

	return ""

func check_offside(passer: Node, receiver: Node, ball_pos: Vector3) -> bool:
	if _is_training_mode():
		return false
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

	for gk in tree.get_nodes_in_group("goalkeepers"):
		if gk is Spatial and is_instance_valid(gk):
			if "is_sent_off" in gk and gk.is_sent_off:
				continue
			if "is_player_team" in gk and gk.is_player_team != passer_ally:
				opp_z_list.append(gk.global_transform.origin.z)

	if not passer_ally:
		for p in tree.get_nodes_in_group("player"):
			if p is Spatial and is_instance_valid(p):
				opp_z_list.append(p.global_transform.origin.z)

	if opp_z_list.size() < 2:
		return false

	opp_z_list.sort()
	var is_offside: bool = false

	if passer_ally:
		# Aliado ataca hacia Norte (-Z). Campo rival es z < 0.0.
		# Solo hay fuera de juego si el pase es hacia adelante (receptor más adelantado que el balón) y en campo rival
		if rec_pos.z < -0.15 and rec_pos.z < ball_pos.z - 0.15:
			# Segundo defensor más cercano a la línea de meta Norte (-52.5): índice 1 en orden ascendente
			var second_last_z: float = opp_z_list[1]
			if rec_pos.z < second_last_z - 0.15:
				is_offside = true
	else:
		# Rival ataca hacia Sur (+Z). Campo rival es z > 0.0.
		# Solo hay fuera de juego si el pase es hacia adelante (receptor más adelantado que el balón) y en campo rival
		if rec_pos.z > 0.15 and rec_pos.z > ball_pos.z + 0.15:
			# Segundo defensor más cercano a la línea de meta Sur (+52.5): penúltimo en orden ascendente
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
	if _is_training_mode():
		return {"called": false, "advantage": false, "card": "none", "penalty": false}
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
	if referee_ref and referee_ref.has_method("issue_card"):
		if severity >= 1.0:
			card_result = referee_ref.issue_card(fouler, severity >= 2.2)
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
		var am_fp = get_node_or_null("/root/AudioManager")
		if am_fp and am_fp.has_method("play_sfx"):
			am_fp.play_sfx("whistle_foul", true, 0.96, 1.04, 0.5)
			am_fp.play_sfx("player_collide_1", true, 0.90, 1.10, 0.5)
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

	var am_ff = get_node_or_null("/root/AudioManager")
	if am_ff and am_ff.has_method("play_sfx"):
		am_ff.play_sfx("whistle_foul", true, 0.96, 1.04, 0.0)
		am_ff.play_sfx("player_collide_1", true, 0.90, 1.10, 0.0)
	_trigger_set_piece("free_kick", victim_team, Vector3(clamp(foul_pos.x, -32.5, 32.5), 0.25, clamp(foul_pos.z, -51.0, 51.0)), "TIRO LIBRE - FALTA SANCIONADA")
	return {"called": true, "reason": "free_kick", "card": card_result, "restart": "free_kick"}

func _handle_red_card(actor: Node) -> void:
	if not actor or not is_instance_valid(actor):
		return
	if actor.has_method("send_off"):
		actor.send_off()
		_show_hud_card("red", "¡TARJETA ROJA! Jugador expulsado del campo")
	elif actor.is_in_group("player"):
		var _gs_rc = get_node_or_null("/root/GameSettings")
		var _pname_rc: String = _gs_rc.get_display_player_name() if (_gs_rc and _gs_rc.has_method("get_display_player_name")) else "Ryu"
		_show_hud_card("red", "¡TARJETA ROJA! Expulsión de %s" % _pname_rc)

func trigger_match_start_countdown(duration: float = 3.0) -> void:
	_resolve_refs()
	state = MatchState.STOPPAGE
	pending_restart_type = "match_start"
	pending_restart_team = 1
	pending_restart_spot = Vector3(0.0, 0.25, 0.0)
	active_restart_taker = null
	awaiting_player_restart = false
	player_restart_timeout = 0.0
	set_piece_pause_timer = duration
	stoppage_timer = duration
	restart_cooldown = duration + 0.2
	_last_countdown_sec = int(ceil(duration))
	_clear_all_ball_possession()
	if referee_ref and "is_stopped_for_set_piece" in referee_ref:
		referee_ref.is_stopped_for_set_piece = true
	if ball_ref and is_instance_valid(ball_ref):
		ball_ref.gravity_scale = 1.0
		ball_ref.linear_velocity = Vector3.ZERO
		ball_ref.angular_velocity = Vector3.ZERO
		ball_ref.global_transform.origin = pending_restart_spot
	_show_hud_notice("SAQUE INICIAL... %d" % _last_countdown_sec)

func trigger_kickoff_pause(scored_by_player: bool) -> void:
	_resolve_refs()
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx"):
		am.play_sfx("crowd_goal", false, 1.0, 1.0, 1.0)
		am.play_sfx("whistle_start", true, 0.96, 1.04, -1.0)
	state = MatchState.STOPPAGE
	pending_restart_type = "kickoff"
	pending_restart_team = -1 if scored_by_player else 1
	pending_restart_spot = Vector3(0.0, 0.25, 0.0)
	active_restart_taker = null
	awaiting_player_restart = false
	player_restart_timeout = 0.0
	set_piece_pause_timer = 2.2
	stoppage_timer = 2.2
	restart_cooldown = 2.4
	_clear_all_ball_possession()
	if referee_ref and "is_stopped_for_set_piece" in referee_ref:
		referee_ref.is_stopped_for_set_piece = true
	if ball_ref and is_instance_valid(ball_ref):
		ball_ref.linear_velocity = Vector3.ZERO
		ball_ref.angular_velocity = Vector3.ZERO
		ball_ref.global_transform.origin = pending_restart_spot
	_position_players_for_restart()

func _trigger_set_piece(rule_type: String, team: int, spot: Vector3, message: String) -> void:
	state = MatchState.STOPPAGE
	restart_cooldown = 2.2
	awaiting_player_restart = false
	player_restart_timeout = 0.0
	pending_restart_type = rule_type
	pending_restart_team = team
	pending_restart_spot = spot
	is_taking_free_kick = (rule_type in ["free_kick", "offside"])
	free_kick_wall_nodes.clear()
	free_kick_wall_positions.clear()
	free_kick_ally_positions.clear()
	free_kick_attack_run_targets.clear()
	free_kick_post_kick_timer = 0.0
	active_restart_taker = _find_restart_taker(pending_restart_team, pending_restart_type)

	var pause_duration: float = SET_PIECE_PAUSE_TIME
	if is_taking_free_kick:
		pause_duration = 1.4 if (pending_restart_team == 1 and _has_active_player()) else 1.8
	elif (rule_type == "throw_in" or rule_type == "goal_kick") and active_restart_taker and active_restart_taker is Spatial and is_instance_valid(active_restart_taker):
		var dist_to_spot = active_restart_taker.global_transform.origin.distance_to(_get_taker_target_pos())
		pause_duration = clamp(1.6 + dist_to_spot / 10.0, 2.0, 3.2)
	set_piece_pause_timer = pause_duration
	stoppage_timer = pause_duration
	free_kick_pause_timer = pause_duration if is_taking_free_kick else 0.0

	if is_taking_free_kick:
		_setup_free_kick_formation()

	if referee_ref and referee_ref.has_method("trigger_whistle_flash"):
		referee_ref.trigger_whistle_flash(pause_duration)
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

func _hold_throw_in_ball_in_hands() -> void:
	if not ball_ref or not is_instance_valid(ball_ref):
		return
	var target_pos: Vector3 = _get_taker_target_pos()
	if active_restart_taker and active_restart_taker is Spatial and is_instance_valid(active_restart_taker):
		var tpos: Vector3 = active_restart_taker.global_transform.origin
		var dist_xz: float = Vector2(target_pos.x - tpos.x, target_pos.z - tpos.z).length()
		if dist_xz <= 1.6:
			var inward = Vector3(-sign(pending_restart_spot.x), 0.0, 0.0)
			if inward.length_squared() < 0.01:
				inward = Vector3(1.0, 0.0, 0.0)
			if "facing_direction" in active_restart_taker:
				active_restart_taker.facing_direction = inward
			if "target_facing" in active_restart_taker:
				active_restart_taker.target_facing = inward
			var look_pt: Vector3 = tpos + inward
			look_pt.y = tpos.y
			if tpos.distance_squared_to(look_pt) > 0.001:
				active_restart_taker.look_at(look_pt, Vector3.UP)
			ball_ref.gravity_scale = 0.0
			ball_ref.linear_velocity = Vector3.ZERO
			ball_ref.angular_velocity = Vector3.ZERO
			ball_ref.global_transform.origin = tpos + Vector3(0.0, 1.35, 0.0) + inward * 0.05
			if "_pitch_action_timer" in active_restart_taker:
				active_restart_taker._pitch_action_timer = 0.18
			KitPalette.hold_pitch_action_frame(active_restart_taker, "futbol_saque_banda", THROW_IN_HOLD_TIME)
			return
	ball_ref.gravity_scale = 1.0
	ball_ref.linear_velocity = Vector3.ZERO
	ball_ref.angular_velocity = Vector3.ZERO
	ball_ref.global_transform.origin = pending_restart_spot

func _get_taker_target_pos() -> Vector3:
	if pending_restart_type == "throw_in":
		var side_x: float = 34.2 if pending_restart_spot.x >= 0.0 else -34.2
		return Vector3(side_x, 0.8, clamp(pending_restart_spot.z, -51.5, 51.5))
	var offset_z: float = 1.0 if pending_restart_team == 1 else -1.0
	return Vector3(
		clamp(pending_restart_spot.x, -33.2, 33.2),
		0.8,
		clamp(pending_restart_spot.z + offset_z, -52.0, 52.0)
	)

func _move_taker_into_position(delta: float) -> void:
	if not active_restart_taker or not (active_restart_taker is Spatial) or not is_instance_valid(active_restart_taker):
		return
	var target_pos: Vector3 = _get_taker_target_pos()
	var cur_pos: Vector3 = active_restart_taker.global_transform.origin
	var diff: Vector3 = target_pos - cur_pos
	diff.y = 0.0
	if diff.length() > 0.15:
		var step_dist: float = min(diff.length(), 14.0 * delta)
		var next_pos: Vector3 = cur_pos + diff.normalized() * step_dist
		next_pos.y = 0.8
		active_restart_taker.global_transform.origin = next_pos
	else:
		active_restart_taker.global_transform.origin = target_pos

func _has_active_player() -> bool:
	var tree = get_tree()
	if not tree:
		return false
	for p in tree.get_nodes_in_group("player"):
		if p is Spatial and is_instance_valid(p):
			return true
	return false

func _position_players_for_restart() -> void:
	var tree = get_tree()
	if not tree:
		return

	# Desacelerar suavemente a todos los jugadores y sacarlos del área rival en saque de meta
	for grp in ["teammates", "opponents", "goalkeepers", "player"]:
		for n in tree.get_nodes_in_group(grp):
			if not (n is Spatial) or not is_instance_valid(n):
				continue
			if "is_sent_off" in n and n.is_sent_off:
				continue
			if "velocity" in n:
				n.velocity = Vector3.ZERO if pending_restart_type == "kickoff" else (n.velocity * 0.35)
			if n == active_restart_taker:
				continue
			if pending_restart_type == "goal_kick":
				var n_ally = _is_ally(n)
				if pending_restart_team == -1 and n_ally and n.global_transform.origin.z < -31.0:
					n.global_transform.origin.z = -30.5
					n.global_transform.origin.x = clamp(n.global_transform.origin.x, -22.0, 22.0)
				elif pending_restart_team == 1 and (not n_ally) and n.global_transform.origin.z > 31.0:
					n.global_transform.origin.z = 30.5
					n.global_transform.origin.x = clamp(n.global_transform.origin.x, -22.0, 22.0)
			elif pending_restart_type in ["free_kick", "offside"]:
				var nid: int = n.get_instance_id()
				if free_kick_wall_positions.has(nid):
					var wpos: Vector3 = free_kick_wall_positions[nid]
					n.global_transform.origin = wpos
					var to_b: Vector3 = pending_restart_spot - wpos
					to_b.y = 0.0
					if to_b.length_squared() > 0.01:
						var f_dir: Vector3 = to_b.normalized()
						if "facing_direction" in n:
							n.facing_direction = f_dir
						if "target_facing" in n:
							n.target_facing = f_dir
				elif free_kick_ally_positions.has(nid):
					n.global_transform.origin = free_kick_ally_positions[nid]
				elif _is_ally(n) != (pending_restart_team == 1):
					var d_sp = n.global_transform.origin - pending_restart_spot
					d_sp.y = 0.0
					if d_sp.length() < WALL_DISTANCE:
						var push_d = d_sp.normalized() if d_sp.length() > 0.05 else Vector3(0.0, 0.0, -pending_restart_team)
						n.global_transform.origin = pending_restart_spot + push_d * WALL_DISTANCE
						n.global_transform.origin.x = clamp(n.global_transform.origin.x, -32.8, 32.8)
						n.global_transform.origin.z = clamp(n.global_transform.origin.z, -50.8, 50.8)
						n.global_transform.origin.y = 0.8
			elif pending_restart_type in ["corner", "penalty"]:
				if _is_ally(n) != (pending_restart_team == 1):
					var d_sp = n.global_transform.origin - pending_restart_spot
					d_sp.y = 0.0
					if d_sp.length() < 6.5:
						var push_d = d_sp.normalized() if d_sp.length() > 0.05 else Vector3(0.0, 0.0, -pending_restart_team)
						n.global_transform.origin = pending_restart_spot + push_d * 6.5
						n.global_transform.origin.y = 0.8

func _setup_free_kick_formation() -> void:
	free_kick_wall_nodes.clear()
	free_kick_wall_positions.clear()
	free_kick_ally_positions.clear()
	free_kick_attack_run_targets.clear()

	var tree = get_tree()
	if not tree:
		return

	var spot: Vector3 = pending_restart_spot
	var atk_team: int = pending_restart_team
	var atk_dir: float = -1.0 if atk_team == 1 else 1.0
	var target_goal_z: float = -ENDLINE_Z if atk_team == 1 else ENDLINE_Z
	var goal_pos: Vector3 = Vector3(0.0, 0.25, target_goal_z)

	var to_goal: Vector3 = goal_pos - spot
	to_goal.y = 0.0
	var dist_to_goal: float = to_goal.length()
	var dir_to_goal: Vector3 = to_goal.normalized() if dist_to_goal > 0.05 else Vector3(0.0, 0.0, atk_dir)
	var perp: Vector3 = Vector3(-dir_to_goal.z, 0.0, dir_to_goal.x).normalized()

	# --- 1. Barrera rival reglamentaria a 9.15 m ---
	var def_group: String = "opponents" if atk_team == 1 else "teammates"
	var def_candidates: Array = []
	for d in tree.get_nodes_in_group(def_group):
		if not (d is Spatial) or not is_instance_valid(d):
			continue
		if ("role" in d and d.role == "goalkeeper") or ("tactical_slot" in d and d.tactical_slot == "GK"):
			continue
		if "is_sent_off" in d and d.is_sent_off:
			continue
		if "stun_timer" in d and d.stun_timer > 0.0:
			continue
		def_candidates.append(d)

	var wall_count: int = 0
	if dist_to_goal <= FREE_KICK_DANGER_DIST:
		if dist_to_goal <= 24.0:
			wall_count = 5
		elif dist_to_goal <= 31.0:
			wall_count = 4
		else:
			wall_count = 3
	else:
		wall_count = 2 if dist_to_goal <= 48.0 else 1
	wall_count = int(min(wall_count, def_candidates.size()))

	var wall_center: Vector3 = spot + dir_to_goal * WALL_DISTANCE
	# Ordenar defensores por cercanía al eje balón-portería (wall_center)
	var scored_defs: Array = []
	for d in def_candidates:
		var dp: Vector3 = d.global_transform.origin
		var dist_axis: float = Vector2(dp.x - wall_center.x, dp.z - wall_center.z).length()
		scored_defs.append({"node": d, "dist": dist_axis})
	scored_defs.sort_custom(self, "_sort_by_dist_asc")

	# Sesgo hacia el palo cercano para cubrir el ángulo directo
	var near_post_bias: float = 0.0
	if abs(spot.x) > 2.5:
		var near_post_pt: Vector3 = Vector3(sign(spot.x) * GOAL_HALF_WIDTH, 0.25, target_goal_z)
		var near_vec: Vector3 = (near_post_pt - spot)
		near_vec.y = 0.0
		var perp_sign: float = sign(near_vec.dot(perp))
		near_post_bias = perp_sign * 0.42

	var wall_id_set: Dictionary = {}
	for i in range(wall_count):
		var wnode = scored_defs[i]["node"]
		var offset_idx: float = float(i) - float(wall_count - 1) * 0.5
		var raw_wpos: Vector3 = wall_center + perp * (offset_idx * WALL_PLAYER_SPACING + near_post_bias)
		# Garantizar distancia mínima exacta >= 9.15 m desde el balón
		var from_ball: Vector3 = raw_wpos - spot
		from_ball.y = 0.0
		if from_ball.length() < WALL_DISTANCE:
			from_ball = (from_ball.normalized() if from_ball.length() > 0.01 else dir_to_goal) * WALL_DISTANCE
		var final_wpos: Vector3 = Vector3(
			clamp(spot.x + from_ball.x, -32.6, 32.6),
			0.8,
			clamp(spot.z + from_ball.z, -50.5, 50.5)
		)
		free_kick_wall_nodes.append(wnode)
		free_kick_wall_positions[wnode.get_instance_id()] = final_wpos
		wall_id_set[wnode.get_instance_id()] = true

	# Calcular línea legal de fuera de juego según defensores restantes + barrera
	var def_z_list: Array = []
	for d in def_candidates:
		var did: int = d.get_instance_id()
		if free_kick_wall_positions.has(did):
			def_z_list.append(free_kick_wall_positions[did].z)
		else:
			def_z_list.append(d.global_transform.origin.z)
	for gk in tree.get_nodes_in_group("goalkeepers"):
		if gk is Spatial and is_instance_valid(gk) and "is_player_team" in gk and gk.is_player_team != (atk_team == 1):
			def_z_list.append(gk.global_transform.origin.z)
	def_z_list.sort()
	var offside_line_z: float = (-45.5 if atk_team == 1 else 45.5)
	if def_z_list.size() >= 2:
		offside_line_z = def_z_list[1] if atk_team == 1 else def_z_list[def_z_list.size() - 2]

	# --- 2. Subida de compañeros al ataque y apoyos en tiro libre ---
	var atk_group: String = "teammates" if atk_team == 1 else "opponents"
	var atk_allies: Array = []
	for a in tree.get_nodes_in_group(atk_group):
		if a == active_restart_taker or not (a is Spatial) or not is_instance_valid(a):
			continue
		if ("role" in a and a.role == "goalkeeper") or ("tactical_slot" in a and a.tactical_slot == "GK"):
			continue
		if "is_sent_off" in a and a.is_sent_off:
			continue
		atk_allies.append(a)

	if dist_to_goal <= FREE_KICK_NEAR_ATTACK_DIST:
		# Tiros libres cercanos/frontales (<= 36 m): 3-4 atacantes en frontal/área + 1-2 apoyos cortos (6-10 m)
		var box_slots: Array = ["ST", "LST", "RST", "CAM", "LW", "RW", "LCB", "RCB", "CB", "CM", "LCM", "RCM"]
		var box_attackers: Array = []
		var short_supports: Array = []
		var rest_allies: Array = []

		for a in atk_allies:
			var sl: String = a.tactical_slot if "tactical_slot" in a else ""
			if sl in box_slots and box_attackers.size() < 4:
				box_attackers.append(a)
			elif short_supports.size() < 2 and sl in ["CM", "LCM", "RCM", "CDM", "LDM", "RDM", "LM", "RM", "LB", "RB", "CAM", "LW", "RW"]:
				short_supports.append(a)
			else:
				rest_allies.append(a)
		while box_attackers.size() < 3 and rest_allies.size() > 0:
			box_attackers.append(rest_allies.pop_front())
		while short_supports.size() < 2 and rest_allies.size() > 0:
			short_supports.append(rest_allies.pop_front())

		# Posiciones ofensivas en frontal y área rival (Z entre -36.0 y -45.5 para equipo aliado), respetando fuera de juego
		var far_side: float = -1.0 if spot.x >= 0.0 else 1.0
		var box_coords: Array = [
			Vector3(far_side * 6.5, 0.8, atk_dir * 43.5),
			Vector3(0.0, 0.8, atk_dir * 41.5),
			Vector3(-far_side * 6.2, 0.8, atk_dir * 40.0),
			Vector3(far_side * 2.5, 0.8, atk_dir * 36.8)
		]
		var post_run_coords: Array = [
			Vector3(far_side * 4.6, 0.8, atk_dir * 47.8),  # Segundo palo
			Vector3(0.0, 0.8, atk_dir * 41.5),             # Punto de penalti
			Vector3(-far_side * 4.2, 0.8, atk_dir * 46.5), # Primer palo
			Vector3(0.0, 0.8, atk_dir * 38.0)              # Rechace en frontal
		]

		for idx in range(box_attackers.size()):
			var ally = box_attackers[idx]
			var bc: Vector3 = box_coords[idx % box_coords.size()]
			# Respetar fuera de juego (no más adelantado que offside_line_z ni que la línea del balón si aplica)
			if atk_team == 1:
				var legal_min_z: float = max(-45.5, min(spot.z, offside_line_z + 0.85))
				bc.z = clamp(max(bc.z, legal_min_z), -45.5, -36.0)
			else:
				var legal_max_z: float = min(45.5, max(spot.z, offside_line_z - 0.85))
				bc.z = clamp(min(bc.z, legal_max_z), 36.0, 45.5)
			bc.x = clamp(bc.x, -20.0, 20.0)
			free_kick_ally_positions[ally.get_instance_id()] = bc
			free_kick_attack_run_targets[ally.get_instance_id()] = post_run_coords[idx % post_run_coords.size()]

		# 1-2 apoyos cercanos (6-10 m) para jugada ensayada / pase corto
		for s_idx in range(short_supports.size()):
			var sup = short_supports[s_idx]
			var side_s: float = 1.0 if (s_idx % 2 == 0) else -1.0
			var sup_pos: Vector3 = spot + perp * (side_s * 7.6) + dir_to_goal * (2.2 if s_idx == 0 else -1.4)
			sup_pos.x = clamp(sup_pos.x, -30.5, 30.5)
			sup_pos.z = clamp(sup_pos.z, -48.0, 48.0)
			sup_pos.y = 0.8
			free_kick_ally_positions[sup.get_instance_id()] = sup_pos

		# Cobertura defensiva atrás para el resto
		for r_idx in range(rest_allies.size()):
			var cov = rest_allies[r_idx]
			var cx: float = -10.0 + float(r_idx) * 10.0
			var cz: float = clamp(spot.z - atk_dir * 16.0, -40.0, 40.0)
			free_kick_ally_positions[cov.get_instance_id()] = Vector3(clamp(cx, -24.0, 24.0), 0.8, cz)
	else:
		# Tiros libres lejanos (> 36 m): abrir bandas con laterales/extremos y adelantar líneas de apoyo
		for a in atk_allies:
			var sl: String = a.tactical_slot if "tactical_slot" in a else ""
			var home_p: Vector3 = a.home_position if ("home_position" in a and a.home_position != Vector3.ZERO) else a.global_transform.origin
			var side_h: float = -1.0 if home_p.x < 0.0 else 1.0
			var target_a: Vector3 = home_p
			if sl in ["LW", "RW", "LM", "RM"]:
				target_a = Vector3(side_h * 27.5, 0.8, clamp(spot.z + atk_dir * 18.0, -45.0, 45.0))
			elif sl in ["LB", "RB", "LWB", "RWB"]:
				target_a = Vector3(side_h * 25.0, 0.8, clamp(spot.z + atk_dir * 8.0, -42.0, 42.0))
			elif sl in ["ST", "LST", "RST", "CAM"]:
				target_a = Vector3(clamp(home_p.x * 0.65, -10.0, 10.0), 0.8, clamp(spot.z + atk_dir * 22.0, -45.0, 45.0))
			elif sl in ["CM", "LCM", "RCM", "CDM", "LDM", "RDM"]:
				target_a = Vector3(clamp(home_p.x * 0.8, -14.0, 14.0), 0.8, clamp(spot.z + atk_dir * 10.0, -42.0, 42.0))
			else:
				target_a = Vector3(clamp(home_p.x * 0.85, -16.0, 16.0), 0.8, clamp(spot.z - atk_dir * 10.0, -44.0, 44.0))
			# Mantener onside
			if atk_team == 1 and target_a.z < offside_line_z + 0.85:
				target_a.z = clamp(offside_line_z + 0.85, -45.0, 45.0)
			elif atk_team == -1 and target_a.z > offside_line_z - 0.85:
				target_a.z = clamp(offside_line_z - 0.85, -45.0, 45.0)
			free_kick_ally_positions[a.get_instance_id()] = target_a

func _sort_by_dist_asc(a: Dictionary, b: Dictionary) -> bool:
	return float(a["dist"]) < float(b["dist"])

func get_set_piece_target_for_actor(actor: Node) -> Vector3:
	if not actor or not (actor is Spatial) or not is_instance_valid(actor):
		return Vector3.ZERO

	if pending_restart_type == "kickoff":
		return actor.home_position if ("home_position" in actor and actor.home_position != Vector3.ZERO) else actor.global_transform.origin

	if actor == active_restart_taker:
		return _get_taker_target_pos()

	var actor_team: int = 1 if _is_ally(actor) else -1
	var slot: String = actor.tactical_slot if "tactical_slot" in actor else ""
	var role_name: String = actor.role if "role" in actor else ""
	var is_gk: bool = (role_name == "goalkeeper" or slot == "GK")
	var atk_dir: float = -1.0 if actor_team == 1 else 1.0

	if is_gk:
		var gk_z: float = 49.5 if actor_team == 1 else -49.5
		var gk_x: float = clamp(pending_restart_spot.x * 0.12, -3.2, 3.2)
		return Vector3(gk_x, 0.8, gk_z)

	var base_home: Vector3 = actor.home_position if ("home_position" in actor and actor.home_position != Vector3.ZERO) else actor.global_transform.origin
	var target: Vector3 = base_home

	if pending_restart_type in ["free_kick", "offside"]:
		var aid: int = actor.get_instance_id()
		if free_kick_wall_positions.has(aid):
			return free_kick_wall_positions[aid]
		if free_kick_ally_positions.has(aid):
			return free_kick_ally_positions[aid]
		if actor_team != pending_restart_team:
			# Resto del equipo defensor repliega en zona respetando los 9.15 m
			var goal_z_def: float = -ENDLINE_Z if pending_restart_team == 1 else ENDLINE_Z
			target = Vector3(
				clamp(base_home.x * 0.72, -22.0, 22.0),
				0.8,
				clamp(lerp(pending_restart_spot.z, goal_z_def, 0.55), -46.5, 46.5)
			)
			var dfk: Vector3 = target - pending_restart_spot
			dfk.y = 0.0
			if dfk.length() < WALL_DISTANCE:
				var pdir: Vector3 = dfk.normalized() if dfk.length() > 0.01 else Vector3(0.0, 0.0, -pending_restart_team)
				target = pending_restart_spot + pdir * WALL_DISTANCE
			target.x = clamp(target.x, -32.8, 32.8)
			target.z = clamp(target.z, -50.8, 50.8)
			target.y = 0.8
			return target

	if pending_restart_type == "throw_in":
		var side_sign: float = 1.0 if pending_restart_spot.x >= 0.0 else -1.0
		var spot_z: float = pending_restart_spot.z
		if actor_team == pending_restart_team:
			# Equipo que saca de banda: apoyos en banda/centro y cobertura atrás
			if slot in ["CAM", "LCM", "RCM", "CM"]:
				target = Vector3(side_sign * 21.0, 0.8, clamp(spot_z + atk_dir * 4.0, -48.0, 48.0))
			elif slot in ["LW", "RW", "LM", "RM"]:
				var same_side: bool = (sign(base_home.x) == side_sign)
				if same_side:
					target = Vector3(side_sign * 26.5, 0.8, clamp(spot_z + atk_dir * 10.0, -49.0, 49.0))
				else:
					target = Vector3(-side_sign * 18.0, 0.8, clamp(spot_z + atk_dir * 6.0, -46.0, 46.0))
			elif slot in ["ST", "LST", "RST"]:
				target = Vector3(side_sign * 13.0, 0.8, clamp(spot_z + atk_dir * 12.0, -48.0, 48.0))
			elif slot in ["LDM", "RDM", "CDM"]:
				var dm_x: float = side_sign * 11.0 if sign(base_home.x) == side_sign else -side_sign * 6.0
				target = Vector3(dm_x, 0.8, clamp(spot_z - atk_dir * 6.0, -46.0, 46.0))
			else:
				# Defensas en cobertura escalonada detrás de la línea del balón
				target = Vector3(clamp(base_home.x * 0.85 + side_sign * 5.0, -28.0, 28.0), 0.8, clamp(spot_z - atk_dir * 15.0, -46.0, 46.0))
		else:
			# Equipo rival: bascular hacia la banda del saque, cerrando líneas sin invadir los 5.5m
			if slot in ["LW", "RW", "LM", "RM", "CAM"]:
				target = Vector3(side_sign * 22.0, 0.8, clamp(spot_z + atk_dir * 3.0, -47.0, 47.0))
			elif slot in ["LDM", "RDM", "CDM", "LCM", "RCM", "CM"]:
				target = Vector3(side_sign * 14.0, 0.8, clamp(spot_z - atk_dir * 4.0, -46.0, 46.0))
			elif slot in ["ST", "LST", "RST"]:
				target = Vector3(side_sign * 8.0, 0.8, clamp(spot_z + atk_dir * 10.0, -45.0, 45.0))
			else:
				target = Vector3(clamp(base_home.x * 0.78 + side_sign * 6.0, -27.0, 27.0), 0.8, clamp(spot_z - atk_dir * 14.0, -46.0, 46.0))
	elif pending_restart_type == "goal_kick":
		var own_half_sign: float = 1.0 if actor_team == 1 else -1.0
		if actor_team == pending_restart_team:
			# Equipo que saca de meta: salida abierta con centrales, laterales y opciones en medio/arriba
			if slot in ["LCB", "RCB", "CB"]:
				var cb_x: float = -16.5 if (slot == "LCB" or base_home.x < 0.0) else 16.5
				target = Vector3(cb_x, 0.8, own_half_sign * 39.0)
			elif slot in ["LB", "RB", "LWB", "RWB"]:
				var fb_x: float = -27.5 if (slot in ["LB", "LWB"] or base_home.x < 0.0) else 27.5
				target = Vector3(fb_x, 0.8, own_half_sign * 26.0)
			elif slot in ["LDM", "RDM", "CDM", "LCM", "RCM", "CM"]:
				var mid_x: float = -9.5 if base_home.x < 0.0 else 9.5
				target = Vector3(mid_x, 0.8, own_half_sign * 20.0)
			elif slot == "CAM":
				target = Vector3(0.0, 0.8, own_half_sign * 6.0)
			elif slot in ["LW", "RW", "LM", "RM"]:
				var w_x: float = -25.0 if (slot in ["LW", "LM"] or base_home.x < 0.0) else 25.0
				target = Vector3(w_x, 0.8, -own_half_sign * 4.0)
			else:
				target = Vector3(clamp(base_home.x * 0.7, -10.0, 10.0), 0.8, -own_half_sign * 8.0)
		else:
			# Equipo rival: esperar fuera del área grande en bloque medio-alto
			if slot in ["ST", "LST", "RST"]:
				target = Vector3(clamp(base_home.x, -12.0, 12.0), 0.8, -own_half_sign * 31.0)
			elif slot in ["LW", "RW", "LM", "RM", "CAM"]:
				target = Vector3(clamp(base_home.x * 0.9, -24.0, 24.0), 0.8, -own_half_sign * 23.0)
			elif slot in ["LDM", "RDM", "CDM", "LCM", "RCM", "CM"]:
				target = Vector3(clamp(base_home.x * 0.85, -16.0, 16.0), 0.8, -own_half_sign * 10.0)
			else:
				target = Vector3(clamp(base_home.x * 0.85, -24.0, 24.0), 0.8, own_half_sign * 10.0)
	elif pending_restart_type == "corner":
		var box_z: float = pending_restart_spot.z
		var box_sign: float = -1.0 if box_z < 0.0 else 1.0
		if actor_team == pending_restart_team:
			if slot in ["ST", "LST", "RST", "CAM"]:
				target = Vector3(clamp(base_home.x * 0.35, -6.5, 6.5), 0.8, box_sign * 44.0)
			elif slot in ["LW", "RW", "LM", "RM"]:
				target = Vector3(clamp(-sign(pending_restart_spot.x) * 10.0, -14.0, 14.0), 0.8, box_sign * 41.0)
			elif slot in ["LDM", "RDM", "LCM", "RCM", "CM"]:
				target = Vector3(clamp(base_home.x * 0.6, -12.0, 12.0), 0.8, box_sign * 31.0)
			else:
				target = Vector3(clamp(base_home.x * 0.7, -18.0, 18.0), 0.8, box_sign * 12.0)
		else:
			if slot in ["LCB", "RCB", "CB", "LDM", "RDM"]:
				target = Vector3(clamp(base_home.x * 0.45, -7.5, 7.5), 0.8, box_sign * 46.0)
			elif slot in ["LB", "RB", "LWB", "RWB"]:
				target = Vector3(clamp(base_home.x * 0.6, -12.0, 12.0), 0.8, box_sign * 43.0)
			else:
				target = Vector3(clamp(base_home.x * 0.6, -16.0, 16.0), 0.8, box_sign * 32.0)

	# Asegurar distancia mínima reglamentaria para el equipo que defiende el saque
	if actor_team != pending_restart_team:
		var min_sep: float = WALL_DISTANCE if pending_restart_type in ["free_kick", "offside"] else 6.0
		var diff: Vector3 = target - pending_restart_spot
		diff.y = 0.0
		if diff.length() < min_sep:
			var push_dir: Vector3 = diff.normalized() if diff.length() > 0.01 else Vector3(0.0, 0.0, -pending_restart_team)
			target = pending_restart_spot + push_dir * min_sep

	target.x = clamp(target.x, -32.8, 32.8)
	target.z = clamp(target.z, -50.8, 50.8)
	target.y = 0.8
	return target

func execute_player_free_kick(action_type: String, aim_dir: Vector3, charge: float = 0.5, input_2d: Vector2 = Vector2.ZERO, power_mult: float = 1.0) -> bool:
	if state != MatchState.STOPPAGE or not (pending_restart_type in ["free_kick", "offside"]):
		return false
	awaiting_player_restart = false
	is_taking_free_kick = false
	free_kick_pause_timer = 0.0
	state = MatchState.LIVE
	restart_cooldown = 1.6
	if referee_ref and "is_stopped_for_set_piece" in referee_ref:
		referee_ref.is_stopped_for_set_piece = false
	if not ball_ref or not is_instance_valid(ball_ref):
		return false

	ball_ref.gravity_scale = 2.2
	ball_ref.global_transform.origin = pending_restart_spot

	var taker = active_restart_taker if (active_restart_taker and is_instance_valid(active_restart_taker)) else _find_restart_taker(pending_restart_team, pending_restart_type)
	var dir: Vector3 = Vector3(aim_dir.x, 0.0, aim_dir.z)
	if dir.length_squared() < 0.01:
		dir = Vector3(0.0, 0.0, -1.0 if pending_restart_team == 1 else 1.0)
	else:
		dir = dir.normalized()

	var speed: float = 24.0
	var vy: float = 3.2
	var lat_spin: float = 0.0
	var dip: float = 0.0

	if action_type == "shoot":
		var ch: float = clamp(charge, 0.0, 1.0)
		var base_fk_spd: float = lerp(22.5, 36.5, ch) * clamp(power_mult, 0.85, 1.45)
		# Arriba (input_2d.y < -0.25): disparo tenso y descendente; Abajo (input_2d.y > 0.25): elevado por encima de la barrera
		if input_2d.y < -0.25:
			speed = clamp(base_fk_spd * 1.06, 23.0, 39.5)
			vy = lerp(2.2, 4.0, ch)
			dip = lerp(4.5, 7.8, ch)
		elif input_2d.y > 0.25:
			speed = clamp(base_fk_spd * 0.90, 20.0, 33.5)
			vy = lerp(5.4, 8.6, ch)
			dip = lerp(1.5, 3.0, ch)
		else:
			speed = clamp(base_fk_spd, 22.0, 37.5)
			vy = lerp(3.4, 6.2, ch)
			dip = lerp(2.0, 4.2, ch)
		# Efecto lateral (Magnus) con Flechas Izquierda / Derecha o Stick X
		if abs(input_2d.x) > 0.15:
			lat_spin = clamp(input_2d.x * (3.8 + ch * 2.8), -6.5, 6.5)
	elif action_type == "short_pass":
		var mate = _find_free_kick_support_target(pending_restart_team, pending_restart_spot, taker, false)
		if mate and mate is Spatial and is_instance_valid(mate):
			var to_m: Vector3 = mate.global_transform.origin - pending_restart_spot
			to_m.y = 0.0
			var d_m: float = to_m.length()
			if d_m > 0.5:
				dir = to_m.normalized()
				speed = clamp(d_m * 0.92 + 6.5, 11.0, 19.5)
			if mate.has_method("on_incoming_pass"):
				mate.on_incoming_pass()
		else:
			speed = 13.5
		vy = 0.18
	else:
		# Pase al hueco / centro hacia los compañeros que entran al área
		var box_mate = _find_free_kick_support_target(pending_restart_team, pending_restart_spot, taker, true)
		if box_mate and box_mate is Spatial and is_instance_valid(box_mate):
			var lead_pt: Vector3 = box_mate.global_transform.origin
			if free_kick_attack_run_targets.has(box_mate.get_instance_id()):
				lead_pt = lead_pt.linear_interpolate(free_kick_attack_run_targets[box_mate.get_instance_id()], 0.45)
			var to_bm: Vector3 = lead_pt - pending_restart_spot
			to_bm.y = 0.0
			var d_bm: float = to_bm.length()
			if d_bm > 0.5:
				dir = to_bm.normalized()
				speed = clamp(d_bm * 0.78 + 7.0, 13.5, 22.5)
				vy = clamp(5.2 + d_bm * 0.08, 5.2, 7.8) if action_type == "lob_pass" else clamp(2.0 + d_bm * 0.05, 2.0, 4.2)
			if box_mate.has_method("on_incoming_pass"):
				box_mate.on_incoming_pass()
		else:
			speed = 19.0
			vy = 5.6 if action_type == "lob_pass" else 1.8

	var impulse := Vector3(dir.x * speed, vy, dir.z * speed)
	ball_ref.linear_velocity = impulse
	ball_ref.angular_velocity = Vector3(impulse.z * 1.4, lat_spin * 3.0, -impulse.x * 1.4)
	var am_sp1 = get_node_or_null("/root/AudioManager")
	if am_sp1 and am_sp1.has_method("play_football_kick"):
		am_sp1.play_football_kick("lofted" if action_type == "lob_pass" else "power", true)
	if ball_ref.has_method("set_spin"):
		ball_ref.set_spin(lat_spin, dip)
	elif "magnus_spin" in ball_ref:
		ball_ref.magnus_spin = lat_spin
	last_touch_team = pending_restart_team
	last_touch_actor = taker

	if taker and is_instance_valid(taker):
		if "kick_cooldown" in taker:
			taker.kick_cooldown = 0.35
		if "is_dribbling" in taker:
			taker.is_dribbling = false
		if "is_ball_controlled" in taker:
			taker.is_ball_controlled = false
		var anim_n: String = "futbol_pase_quieto" if action_type == "short_pass" else "futbol_tiro_libre"
		var anim_d: float = 0.45 if action_type == "short_pass" else 0.62
		var anim_s: float = 1.15 if action_type == "short_pass" else 1.25
		if taker.has_method("_trigger_pitch_action"):
			taker._trigger_pitch_action(anim_n, anim_d, anim_s)
		else:
			if "_pitch_action_timer" in taker:
				taker._pitch_action_timer = anim_d
			KitPalette.trigger_pitch_action(taker, anim_n, anim_s)

	_on_free_kick_struck(action_type == "shoot" or action_type == "lob_pass")
	return true

func _find_free_kick_support_target(team: int, spot: Vector3, taker: Node, prefer_box: bool) -> Node:
	var tree = get_tree()
	if not tree:
		return null
	var grp: String = "teammates" if team == 1 else "opponents"
	var best: Node = null
	var best_score: float = -9999.0
	var goal_z: float = -ENDLINE_Z if team == 1 else ENDLINE_Z
	for m in tree.get_nodes_in_group(grp):
		if m == taker or not (m is Spatial) or not is_instance_valid(m):
			continue
		if ("role" in m and m.role == "goalkeeper") or ("tactical_slot" in m and m.tactical_slot == "GK"):
			continue
		if "is_sent_off" in m and m.is_sent_off:
			continue
		var mp: Vector3 = m.global_transform.origin
		var dist: float = Vector2(mp.x - spot.x, mp.z - spot.z).length()
		if prefer_box:
			if dist < 6.0 or dist > 38.0:
				continue
			var goal_prox: float = 55.0 - abs(mp.z - goal_z)
			var box_bonus: float = 12.0 if free_kick_attack_run_targets.has(m.get_instance_id()) else 0.0
			var sc: float = goal_prox + box_bonus - abs(mp.x) * 0.25
			if sc > best_score:
				best_score = sc
				best = m
		else:
			if dist < 3.5 or dist > 16.0:
				continue
			var sc_short: float = 20.0 - abs(dist - 8.0) * 1.8
			if sc_short > best_score:
				best_score = sc_short
				best = m
	return best

func _on_free_kick_struck(trigger_wall_jump: bool) -> void:
	free_kick_post_kick_timer = 1.9
	if trigger_wall_jump:
		for w in free_kick_wall_nodes:
			if w and is_instance_valid(w) and w.has_method("trigger_wall_jump"):
				w.trigger_wall_jump()

func execute_player_restart(aim_dir: Vector3) -> bool:
	if state != MatchState.STOPPAGE or not awaiting_player_restart:
		return false
	awaiting_player_restart = false
	var dir: Vector3 = aim_dir
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = Vector3(0.0, 0.0, -1.0)
	else:
		dir = dir.normalized()

	# Si Ryu no es quien saca, enviar el saque hacia su posición desmarcada cuando esté en rango
	var tree = get_tree()
	if tree and pending_restart_team == 1 and pending_restart_type in ["throw_in", "corner"]:
		for ryu in tree.get_nodes_in_group("player"):
			if ryu != active_restart_taker and ryu is Spatial and is_instance_valid(ryu):
				var rpos: Vector3 = ryu.global_transform.origin
				var lead_vel: Vector3 = ryu.velocity * 0.35 if ("velocity" in ryu) else Vector3.ZERO
				var target_pt = Vector3(clamp(rpos.x + lead_vel.x, -32.0, 32.0), 0.25, clamp(rpos.z + lead_vel.z, -50.0, 50.0))
				var to_ryu = target_pt - pending_restart_spot
				to_ryu.y = 0.0
				var d_ryu = to_ryu.length()
				if d_ryu >= 3.0 and d_ryu <= 28.0:
					dir = to_ryu.normalized()
					if ryu.has_method("on_incoming_pass"):
						ryu.on_incoming_pass()
				break

	_execute_restart(dir)
	return true

func _execute_restart(override_dir: Vector3 = Vector3.ZERO) -> void:
	var was_free_kick: bool = (pending_restart_type in ["free_kick", "offside"])
	state = MatchState.LIVE
	awaiting_player_restart = false
	is_taking_free_kick = false
	free_kick_pause_timer = 0.0
	restart_cooldown = 1.6
	if referee_ref and "is_stopped_for_set_piece" in referee_ref:
		referee_ref.is_stopped_for_set_piece = false

	if pending_restart_type == "match_start":
		last_touch_team = 0
		last_touch_actor = null
		if referee_ref and referee_ref.has_method("trigger_whistle_flash"):
			referee_ref.trigger_whistle_flash(0.9)
		var am_ko = get_node_or_null("/root/AudioManager")
		if am_ko and am_ko.has_method("play_sfx"):
			am_ko.play_sfx("whistle_start", false, 1.0, 1.0, 0.0)
		_show_hud_notice("¡COMIENZA EL PARTIDO!")
		return

	if pending_restart_type == "kickoff":
		last_touch_team = 0
		last_touch_actor = null
		return

	if not ball_ref or not is_instance_valid(ball_ref):
		return

	ball_ref.gravity_scale = 1.0
	var taker = active_restart_taker if (active_restart_taker and is_instance_valid(active_restart_taker)) else _find_restart_taker(pending_restart_team, pending_restart_type)
	if taker and taker is Spatial:
		taker.global_transform.origin = _get_taker_target_pos()

	var target_dir: Vector3 = Vector3(0.0, 0.0, -1.0 if pending_restart_team == 1 else 1.0)
	var impulse_speed: float = 13.5
	var vy: float = 0.35
	var throw_mate: Node = null

	if pending_restart_type == "throw_in":
		throw_in_no_offside_timer = 1.8
		throw_mate = _find_open_interior_teammate(pending_restart_team, pending_restart_spot, taker)
		if override_dir.length_squared() > 0.01:
			target_dir = Vector3(override_dir.x, 0.0, override_dir.z).normalized()
			impulse_speed = 14.5
		elif throw_mate and throw_mate is Spatial:
			var m_pos = throw_mate.global_transform.origin
			m_pos.x = clamp(m_pos.x, -30.0, 30.0)
			m_pos.y = 0.4
			var to_mate = m_pos - pending_restart_spot
			to_mate.y = 0.0
			target_dir = to_mate.normalized() if to_mate.length_squared() > 0.01 else Vector3(-sign(pending_restart_spot.x), 0.0, -0.35 * pending_restart_team).normalized()
			impulse_speed = clamp(to_mate.length() * 0.95 + 5.0, 10.5, 17.5)
		else:
			var inward_x: float = -sign(pending_restart_spot.x)
			target_dir = Vector3(inward_x, 0.0, -0.35 * pending_restart_team).normalized()
			impulse_speed = 12.5
		vy = clamp(3.4 + (impulse_speed - 10.0) * 0.16, 3.4, 4.8)

		var launch_dir = Vector3(target_dir.x, 0.0, target_dir.z).normalized()
		if launch_dir.length_squared() < 0.01:
			launch_dir = Vector3(-sign(pending_restart_spot.x), 0.0, 0.0).normalized()
		if taker and taker is Spatial and is_instance_valid(taker):
			if "facing_direction" in taker:
				taker.facing_direction = launch_dir
			if "target_facing" in taker:
				taker.target_facing = launch_dir
			var look_p = taker.global_transform.origin + launch_dir
			look_p.y = taker.global_transform.origin.y
			if taker.global_transform.origin.distance_squared_to(look_p) > 0.001:
				taker.look_at(look_p, Vector3.UP)
			ball_ref.global_transform.origin = taker.global_transform.origin + Vector3(0.0, 1.25, 0.0) + launch_dir * 0.85
			if "has_ball" in taker:
				taker.has_ball = false
			if "is_dribbling" in taker:
				taker.is_dribbling = false
			if "is_ball_controlled" in taker:
				taker.is_ball_controlled = false
			if "possession_cooldown" in taker:
				taker.possession_cooldown = 1.35
			if "kick_cooldown" in taker:
				taker.kick_cooldown = 1.0
		else:
			ball_ref.global_transform.origin = pending_restart_spot + Vector3(0.0, 1.8, 0.0)
		if throw_mate and is_instance_valid(throw_mate) and throw_mate.has_method("on_incoming_pass"):
			throw_mate.on_incoming_pass()
	elif override_dir.length_squared() > 0.01:
		target_dir = override_dir.normalized()
		impulse_speed = 15.0
		vy = 1.25
	elif pending_restart_type == "penalty":
		var goal_z: float = -52.5 if pending_restart_team == 1 else 52.5
		var corner_x: float = rand_range(-3.2, 3.2)
		target_dir = (Vector3(corner_x, 0.4, goal_z) - pending_restart_spot).normalized()
		impulse_speed = 23.0
		vy = 0.9
	elif pending_restart_type == "corner":
		throw_in_no_offside_timer = 1.8
		var box_z: float = -42.0 if pending_restart_team == 1 else 42.0
		target_dir = (Vector3(rand_range(-6.0, 6.0), 0.5, box_z) - pending_restart_spot).normalized()
		impulse_speed = 18.5
		vy = 2.6
	elif pending_restart_type == "goal_kick":
		throw_in_no_offside_timer = 1.8
		var mid_z: float = -10.0 if pending_restart_team == 1 else 10.0
		target_dir = (Vector3(rand_range(-12.0, 12.0), 0.4, mid_z) - pending_restart_spot).normalized()
		impulse_speed = 21.0
		vy = 2.1
	elif was_free_kick:
		var fk_goal_z: float = -ENDLINE_Z if pending_restart_team == 1 else ENDLINE_Z
		var fk_dist: float = Vector2(pending_restart_spot.x, pending_restart_spot.z - fk_goal_z).length()
		if fk_dist <= 30.0:
			var aim_x: float = rand_range(-2.8, 2.8)
			target_dir = (Vector3(aim_x, 0.5, fk_goal_z) - pending_restart_spot).normalized()
			impulse_speed = clamp(22.0 + fk_dist * 0.30, 23.0, 31.0)
			vy = clamp(4.2 + fk_dist * 0.06, 4.4, 6.2)
		else:
			var fk_mate = _find_free_kick_support_target(pending_restart_team, pending_restart_spot, taker, true)
			if fk_mate and fk_mate is Spatial and is_instance_valid(fk_mate):
				var to_m = fk_mate.global_transform.origin - pending_restart_spot
				to_m.y = 0.0
				target_dir = to_m.normalized() if to_m.length_squared() > 0.01 else Vector3(0.0, 0.0, -1.0 if pending_restart_team == 1 else 1.0)
				impulse_speed = clamp(to_m.length() * 0.8 + 7.5, 14.0, 23.0)
				vy = 3.2
				if fk_mate.has_method("on_incoming_pass"):
					fk_mate.on_incoming_pass()
			else:
				impulse_speed = 20.0
				vy = 2.6

	var impulse = Vector3(target_dir.x * impulse_speed, vy, target_dir.z * impulse_speed)
	ball_ref.linear_velocity = impulse
	ball_ref.angular_velocity = Vector3.ZERO
	var am_sp2 = get_node_or_null("/root/AudioManager")
	if am_sp2 and am_sp2.has_method("play_football_kick"):
		am_sp2.play_football_kick("hard", false)
	if ball_ref.has_method("clear_spin"):
		ball_ref.clear_spin()
	last_touch_team = pending_restart_team
	last_touch_actor = taker
	if was_free_kick:
		_on_free_kick_struck(true)
	if taker and is_instance_valid(taker):
		var anim_name: String = "futbol_disparo"
		var anim_dur: float = 0.48
		var anim_spd: float = 1.15
		var start_t: float = -1.0
		if pending_restart_type == "throw_in":
			anim_name = "futbol_saque_banda"
			anim_dur = 0.65
			anim_spd = 1.35
			start_t = THROW_IN_HOLD_TIME
		elif pending_restart_type == "goal_kick":
			anim_name = "gk_despeje"
			anim_dur = 0.65
			anim_spd = 1.15
		elif was_free_kick or pending_restart_type in ["free_kick", "offside", "corner"]:
			anim_name = "futbol_tiro_libre"
			anim_dur = 0.62
			anim_spd = 1.25
		if "_pitch_action_timer" in taker:
			taker._pitch_action_timer = anim_dur
		if start_t >= 0.0:
			KitPalette.trigger_pitch_action(taker, anim_name, anim_spd, start_t)
		elif taker.has_method("_trigger_pitch_action"):
			taker._trigger_pitch_action(anim_name, anim_dur, anim_spd)
		else:
			KitPalette.trigger_pitch_action(taker, anim_name, anim_spd)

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
		if abs(m_pos.x) > 30.0:
			continue
		var dist = m_pos.distance_to(spot)
		if dist < 2.5 or dist > 26.0:
			continue
		var interior_bonus = (31.0 - abs(m_pos.x)) * 0.4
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
	if team == 1 and rule_type in ["free_kick", "offside"]:
		for p in tree.get_nodes_in_group("player"):
			if p is Spatial and is_instance_valid(p):
				return p
	var grp = "teammates" if team == 1 else "opponents"
	if rule_type == "throw_in":
		var want_left: bool = pending_restart_spot.x < 0.0
		var primary_slots = ["LB", "LWB"] if want_left else ["RB", "RWB"]
		for m in tree.get_nodes_in_group(grp):
			if m is Spatial and is_instance_valid(m):
				if ("role" in m and m.role == "goalkeeper") or ("tactical_slot" in m and m.tactical_slot == "GK"):
					continue
				if "is_sent_off" in m and m.is_sent_off:
					continue
				if "tactical_slot" in m and m.tactical_slot in primary_slots:
					return m
		var fallback_slots = ["LW", "LM", "LCM", "LDM"] if want_left else ["RW", "RM", "RCM", "RDM"]
		for m in tree.get_nodes_in_group(grp):
			if m is Spatial and is_instance_valid(m):
				if ("role" in m and m.role == "goalkeeper") or ("tactical_slot" in m and m.tactical_slot == "GK"):
					continue
				if "is_sent_off" in m and m.is_sent_off:
					continue
				if "tactical_slot" in m and m.tactical_slot in fallback_slots:
					return m
	var best: Node = null
	var best_dist: float = 999999.0
	for m in tree.get_nodes_in_group(grp):
		if m is Spatial and is_instance_valid(m):
			if ("role" in m and m.role == "goalkeeper") or ("tactical_slot" in m and m.tactical_slot == "GK"):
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
	for grp in ["player", "teammates", "opponents", "goalkeepers"]:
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
