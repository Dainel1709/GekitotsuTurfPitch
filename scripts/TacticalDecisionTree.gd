extends Reference

class_name TacticalDecisionTree

# Árboles de decisión tácticos por posición, fase de posesión y zona del campo:
# - Familias: GK, CB (LCB/RCB/CB), FB (LB/RB/LWB/RWB), CDM (LDM/RDM/CDM),
#             CM (CM/LCM/RCM/LM/RM), CAM, WING (LW/RW), ST (ST/LST/RST).
# - Zonas longitudinales (relativas a attack_dir_z):
#     "own_box", "defensive_third", "middle_third", "attacking_third", "opp_box"
# - Carriles laterales:
#     "left_wing", "left_halfspace", "center", "right_halfspace", "right_wing"
# - Fases de posesión:
#     "self_has_ball", "team_attack", "team_defend", "contested"

static func get_position_family(slot: String, role: String = "") -> String:
	if role == "goalkeeper" or slot == "GK":
		return "GK"
	match slot:
		"CB", "LCB", "RCB":
			return "CB"
		"LB", "RB", "LWB", "RWB":
			return "FB"
		"CDM", "LDM", "RDM":
			return "CDM"
		"CM", "LCM", "RCM", "LM", "RM":
			return "CM"
		"CAM":
			return "CAM"
		"LW", "RW":
			return "WING"
		"ST", "LST", "RST":
			return "ST"
	return "CM"

static func classify_zone(pos: Vector3, atk_dir: float) -> String:
	var own_goal_z: float = 52.5 if atk_dir < 0.0 else -52.5
	var opp_goal_z: float = -52.5 if atk_dir < 0.0 else 52.5
	var own_z_dist: float = abs(pos.z - own_goal_z)
	var opp_z_dist: float = abs(pos.z - opp_goal_z)

	if own_z_dist <= 18.0 and abs(pos.x) <= 22.0:
		return "own_box"
	if opp_z_dist <= 17.5 and abs(pos.x) <= 21.0:
		return "opp_box"

	var progress: float = clamp((pos.z * atk_dir) / 52.5, -1.0, 1.0)
	if progress < -0.33:
		return "defensive_third"
	if progress > 0.33:
		return "attacking_third"
	return "middle_third"

static func classify_lane(pos: Vector3) -> String:
	if pos.x < -16.0:
		return "left_wing"
	elif pos.x < -7.5:
		return "left_halfspace"
	elif pos.x <= 7.5:
		return "center"
	elif pos.x <= 16.0:
		return "right_halfspace"
	return "right_wing"

static func evaluate(ai, ctx: Dictionary) -> Dictionary:
	var slot: String = ai.tactical_slot if "tactical_slot" in ai else ""
	var role: String = ai.role if "role" in ai else ""
	var family: String = get_position_family(slot, role)

	match family:
		"GK":
			return _tree_gk(ai, ctx)
		"CB":
			return _tree_cb(ai, ctx)
		"FB":
			return _tree_fb(ai, ctx)
		"CDM":
			return _tree_cdm(ai, ctx)
		"CM":
			return _tree_cm(ai, ctx)
		"CAM":
			return _tree_cam(ai, ctx)
		"WING":
			return _tree_wing(ai, ctx)
		"ST":
			return _tree_st(ai, ctx)
	return _tree_cm(ai, ctx)

# -------------------------------------------------------------------------
# HELPERS COMUNES (Onside, despeje, presión/cobertura defensiva y con balón)
# -------------------------------------------------------------------------
static func _clamp_onside_z(desired_z: float, ctx: Dictionary) -> float:
	var atk_dir: float = ctx["attack_dir_z"]
	var ball_z: float = ctx["ball_pos"].z
	var offside_z: float = ctx.get("offside_line_z", -45.0 if atk_dir < 0.0 else 45.0)
	if atk_dir < 0.0:
		var min_legal_z: float = min(0.0, min(ball_z, offside_z + 0.85))
		return clamp(max(desired_z, min_legal_z), -48.5, 48.5)
	else:
		var max_legal_z: float = max(0.0, max(ball_z, offside_z - 0.85))
		return clamp(min(desired_z, max_legal_z), -48.5, 48.5)

static func _make_safe_clear_target(my_pos: Vector3, atk_dir: float) -> Vector3:
	# Despejar siempre hacia la banda más cercana y hacia adelante, nunca al centro propio
	var side_sign: float = -1.0 if my_pos.x < 0.0 else 1.0
	var clear_x: float = clamp(my_pos.x + side_sign * 14.0, -31.5, 31.5)
	var clear_z: float = clamp(my_pos.z + atk_dir * 26.0, -49.0, 49.0)
	return Vector3(clear_x, 0.8, clear_z)

static func _dribble_target(ctx: Dictionary, fallback: Vector3) -> Vector3:
	return ctx.get("dribble_space_target", fallback)

static func _can_attempt_non_urgent_pass(ctx: Dictionary, min_hold: float = 0.22) -> bool:
	return ctx.get("decision_ready", true) and ctx.get("ball_hold_time", 0.5) >= min_hold

static func _pick_pass_action(target_node, is_lob: bool = false, is_through: bool = false) -> Dictionary:
	var act: String = "lob_pass" if is_lob else ("through_pass" if is_through else "pass")
	return {
		"action": act,
		"target": target_node.global_transform.origin,
		"pass_target": target_node,
		"speed_mode": "dribble"
	}

static func _should_extra_pass_in_box(ctx: Dictionary) -> bool:
	var box_t = ctx.get("best_box_target", null)
	if box_t == null:
		return false
	var my_q: float = float(ctx.get("shot_quality", 0.0))
	var mate_q: float = float(ctx.get("box_target_shot_quality", 0.0))
	return mate_q > my_q + 0.22 and mate_q >= 0.58

static func _evaluate_common_own_box_with_ball(my_pos: Vector3, atk_dir: float, ctx: Dictionary) -> Dictionary:
	# En área propia (zona de máximo riesgo): seguridad primero, nunca rifar por el centro
	var nearest_opp: float = ctx.get("nearest_opp_dist", 99.0)
	var pressure_cnt: int = ctx.get("pressure_count", 0)
	var safe_pass = ctx.get("best_safe_pass", null)
	var mid_pass = ctx.get("best_mid_pass", null)
	var switch_pass = ctx.get("best_switch_pass", null)

	if nearest_opp < 5.5 or pressure_cnt >= 1:
		if safe_pass:
			return _pick_pass_action(safe_pass, false)
		if mid_pass and nearest_opp >= 3.2:
			return _pick_pass_action(mid_pass, false)
		return {
			"action": "clear",
			"target": _make_safe_clear_target(my_pos, atk_dir),
			"pass_target": null,
			"speed_mode": "dribble"
		}

	# Sin presión inmediata: salir jugando limpio por fuera o hacia pivote/lateral
	if _can_attempt_non_urgent_pass(ctx, 0.18):
		if mid_pass:
			return _pick_pass_action(mid_pass, false)
		if safe_pass:
			return _pick_pass_action(safe_pass, false)
		if switch_pass:
			return _pick_pass_action(switch_pass, true)

	var side_sign: float = -1.0 if my_pos.x < 0.0 else 1.0
	var carry_out = Vector3(clamp(my_pos.x + side_sign * 5.0, -28.0, 28.0), 0.8, my_pos.z + atk_dir * 8.0)
	return {"action": "dribble", "target": _dribble_target(ctx, carry_out), "pass_target": null, "speed_mode": "dribble"}

static func _evaluate_defensive_without_ball(family: String, ai, ctx: Dictionary) -> Dictionary:
	var phase: String = ctx.get("possession_phase", "team_defend")
	var ball_zone: String = ctx.get("ball_zone", "middle_third")
	var is_presser: bool = ctx.get("is_presser", false)
	var is_second: bool = ctx.get("is_second_presser", false)
	var dist_ball: float = ctx.get("dist_to_ball", 99.0)
	var own_goal_dist: float = ctx.get("own_goal_dist", 50.0)
	var team_tactic: int = ctx.get("team_tactic", 0) # 0=Equilibrado, 1=Ofensivo, 2=Defensivo
	var atk_dir: float = ctx["attack_dir_z"]
	var ball_pos: Vector3 = ctx["ball_pos"]
	var press_int: float = clamp(float(ctx.get("press_intensity", 0.0)), 0.0, 1.0)
	var close_press_bonus: float = press_int * 1.4

	# 1. Balón dividido / suelto: el más cercano ataca (y en jornadas altas J6-J8, 2.º si está muy cerca)
	if phase == "contested":
		if is_presser or (press_int >= 0.65 and is_second and dist_ball <= 4.0 + close_press_bonus):
			return {"action": "press", "target": ctx["chase_target"], "pass_target": null, "speed_mode": "sprint"}
		if ctx.get("can_intercept", false):
			return {"action": "intercept", "target": ctx["intercept_target"], "pass_target": null, "speed_mode": "sprint"}
		if is_second and dist_ball <= 12.0:
			return {"action": "cover", "target": ctx.get("cover_target", ctx["tactical_home"]), "pass_target": null, "speed_mode": "move"}
		return {"action": "hold_line", "target": ctx["tactical_home"], "pass_target": null, "speed_mode": "move"}

	# 2. Corte / intercepción de pase rival en vuelo (evitar que todos salten si ya hay presser muy encima)
	if ctx.get("can_intercept", false) and (is_presser or is_second or dist_ball > 6.5):
		return {"action": "intercept", "target": ctx["intercept_target"], "pass_target": null, "speed_mode": "sprint"}

	# 3. Decisión de presión según rol, zona del balón, mentalidad e intensidad por jornada
	var ball_in_our_half: bool = (ball_zone in ["own_box", "defensive_third"]) or ((ball_pos.z * atk_dir) < 4.0)
	var should_press: bool = false
	var second_trap: bool = (press_int >= 0.65 and is_second and dist_ball <= 4.0 + close_press_bonus and ball_zone in ["own_box", "defensive_third", "middle_third"])

	match family:
		"CB":
			# Centrales presionan si es el presser asignado en zona peligrosa o el rival invade su zona
			if ball_zone in ["own_box", "defensive_third"]:
				should_press = is_presser or second_trap or dist_ball <= (2.4 + close_press_bonus)
			else:
				should_press = (is_presser and own_goal_dist < (36.0 + press_int * 8.0)) or dist_ball <= (2.0 + close_press_bonus)
		"FB":
			if ball_zone in ["own_box", "defensive_third", "middle_third"]:
				should_press = is_presser or second_trap or dist_ball <= (2.2 + close_press_bonus)
			else:
				should_press = (is_presser and (team_tactic == 1 or press_int >= 0.55)) or dist_ball <= (1.8 + close_press_bonus)
		"CDM":
			if ball_zone in ["own_box", "defensive_third", "middle_third"]:
				should_press = is_presser or second_trap or dist_ball <= (2.3 + close_press_bonus)
			else:
				should_press = (is_presser and (team_tactic == 1 or press_int >= 0.55)) or dist_ball <= (1.8 + close_press_bonus)
		"CM":
			if team_tactic == 2 and press_int < 0.55:
				should_press = (is_presser and ball_in_our_half) or dist_ball <= (2.0 + close_press_bonus)
			else:
				should_press = is_presser or second_trap or dist_ball <= (2.1 + close_press_bonus)
		"CAM", "WING", "ST":
			# En jornadas altas (press_int >= 0.55), los delanteros y extremos presionan arriba aunque la táctica sea defensiva
			if team_tactic == 2 and ball_zone in ["attacking_third", "opp_box"] and press_int < 0.55:
				should_press = is_presser and dist_ball <= 8.0
			else:
				should_press = is_presser or second_trap or dist_ball <= (1.9 + close_press_bonus)

	if should_press:
		return {"action": "press", "target": ctx["chase_target"], "pass_target": null, "speed_mode": "sprint"}

	# 4. Segundo defensor: cobertura escalonada entre balón y portería propia (nunca amontonarse)
	if is_second:
		var allow_cover: bool = true
		if family == "CB" and ball_zone in ["attacking_third", "opp_box"]:
			allow_cover = false
		if family in ["ST", "WING"] and ball_zone in ["own_box", "defensive_third"]:
			allow_cover = false
		if allow_cover:
			var cover_spd: String = "sprint" if (ball_zone in ["own_box", "defensive_third"] or (press_int >= 0.40 and ball_zone == "middle_third")) else "move"
			return {"action": "cover", "target": ctx.get("cover_target", ctx["tactical_home"]), "pass_target": null, "speed_mode": cover_spd}

	# 5. Marcaje al hombre en zona defensiva / borde del área para defensores y pivotes
	if family in ["CB", "FB", "CDM", "CM"] and ball_zone in ["own_box", "defensive_third", "middle_third"]:
		var mark_pos = ctx.get("mark_target", null)
		if mark_pos != null:
			var mark_spd: String = "sprint" if (ball_zone == "own_box" or (press_int >= 0.60 and ball_zone == "defensive_third")) else "move"
			return {"action": "mark", "target": mark_pos, "pass_target": null, "speed_mode": mark_spd}

	# 6. Delanteros y extremo lejano preparados para contragolpe si el balón está en nuestra área
	if family == "ST" and ball_zone in ["own_box", "defensive_third"]:
		var counter_z: float = clamp(atk_dir * 4.0, -14.0, 14.0)
		var counter_x: float = clamp(ai.home_position.x * 0.75 + ball_pos.x * 0.2, -16.0, 16.0)
		return {"action": "hold_line", "target": Vector3(counter_x, 0.8, counter_z), "pass_target": null, "speed_mode": "move"}

	if family == "WING" and ball_zone == "own_box":
		var my_side: float = -1.0 if ai.tactical_slot == "LW" else 1.0
		var same_side: bool = (sign(ball_pos.x) == my_side and abs(ball_pos.x) > 4.0)
		if not same_side:
			# Extremo de banda contraria queda abierto en mediocampo listo para contraataque
			var outlet_z: float = clamp(-atk_dir * 10.0, -20.0, 20.0)
			return {"action": "hold_line", "target": Vector3(my_side * 22.0, 0.8, outlet_z), "pass_target": null, "speed_mode": "move"}

	# 7. Basculación compacta en bloque hacia tactical_home
	var home_spd: String = "sprint" if (ball_zone == "own_box" and family in ["CB", "FB", "CDM"]) else "move"
	return {"action": "hold_line", "target": ctx["tactical_home"], "pass_target": null, "speed_mode": home_spd}

# -------------------------------------------------------------------------
# 1. PORTERO (GK)
# -------------------------------------------------------------------------
static func _tree_gk(ai, ctx: Dictionary) -> Dictionary:
	var ball_pos: Vector3 = ctx["ball_pos"]
	var target_x: float = clamp(ball_pos.x, -3.6, 3.6)
	var target_z: float = ai.home_position.z if ai.home_position != Vector3.ZERO else ai.initial_position.z
	return {
		"action": "gk_track",
		"target": Vector3(target_x, 0.8, target_z),
		"pass_target": null,
		"speed_mode": "move"
	}

# -------------------------------------------------------------------------
# 2. DEFENSA CENTRAL (CB / LCB / RCB)
# -------------------------------------------------------------------------
static func _tree_cb(ai, ctx: Dictionary) -> Dictionary:
	var my_pos: Vector3 = ctx["my_pos"]
	var ball_pos: Vector3 = ctx["ball_pos"]
	var atk_dir: float = ctx["attack_dir_z"]
	var my_zone: String = ctx.get("my_zone", classify_zone(my_pos, atk_dir))
	var ball_zone: String = ctx.get("ball_zone", classify_zone(ball_pos, atk_dir))
	var opp_goal_z: float = -52.5 if atk_dir < 0.0 else 52.5

	if ai.has_ball:
		if my_zone == "own_box":
			return _evaluate_common_own_box_with_ball(my_pos, atk_dir, ctx)

		var nearest_opp: float = ctx.get("nearest_opp_dist", 99.0)
		var safe_pass = ctx.get("best_safe_pass", null)
		var mid_pass = ctx.get("best_mid_pass", null)
		var fwd_pass = ctx.get("best_forward_pass", null)
		var switch_pass = ctx.get("best_switch_pass", null)

		# En área rival (ej. tras un córner): rematar si hay ángulo claro o asistir
		if my_zone == "opp_box":
			if ctx.get("has_clear_shot", false) and ctx["decision_ready"]:
				return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
			var box_t = ctx.get("best_box_target", null)
			if box_t and ctx["decision_ready"]:
				return _pick_pass_action(box_t, false)

		# En tercio defensivo: salida limpia; si hay presión, pase seguro o despeje
		if my_zone == "defensive_third":
			if nearest_opp < 4.8 or ctx.get("is_heavy_pressure", false):
				if safe_pass:
					return _pick_pass_action(safe_pass, false)
				if mid_pass:
					return _pick_pass_action(mid_pass, false)
				return {"action": "clear", "target": _make_safe_clear_target(my_pos, atk_dir), "pass_target": null, "speed_mode": "dribble"}
			if _can_attempt_non_urgent_pass(ctx, 0.25):
				if fwd_pass:
					return _pick_pass_action(fwd_pass, false)
				if mid_pass:
					return _pick_pass_action(mid_pass, false)
				if switch_pass:
					return _pick_pass_action(switch_pass, true)
			return {"action": "dribble", "target": _dribble_target(ctx, Vector3(my_pos.x, 0.8, my_pos.z + atk_dir * 7.0)), "pass_target": null, "speed_mode": "dribble"}

		# En mediocampo o ataque: no sobreexponerse, descargar rápido hacia creadores o bandas
		if ctx["decision_ready"]:
			if fwd_pass:
				return _pick_pass_action(fwd_pass, false)
			if switch_pass:
				return _pick_pass_action(switch_pass, true)
			if mid_pass:
				return _pick_pass_action(mid_pass, false)
			if safe_pass:
				return _pick_pass_action(safe_pass, false)
		return {"action": "dribble", "target": _dribble_target(ctx, Vector3(my_pos.x * 0.85, 0.8, my_pos.z + atk_dir * 6.0)), "pass_target": null, "speed_mode": "dribble"}

	# Con posesión del equipo: abrir salida en tercio propio, vigilancia ofensiva en mediocampo
	if ctx["team_has_ball"]:
		var home: Vector3 = ctx["tactical_home"]
		if ball_zone in ["own_box", "defensive_third"]:
			var spread_x: float = clamp(ai.home_position.x * 1.32, -18.5, 18.5)
			home.x = spread_x
		return {"action": "support", "target": home, "pass_target": null, "speed_mode": "move"}

	return _evaluate_defensive_without_ball("CB", ai, ctx)

# -------------------------------------------------------------------------
# 3. LATERAL / CARRILERO (LB / RB / LWB / RWB)
# -------------------------------------------------------------------------
static func _tree_fb(ai, ctx: Dictionary) -> Dictionary:
	var my_pos: Vector3 = ctx["my_pos"]
	var ball_pos: Vector3 = ctx["ball_pos"]
	var atk_dir: float = ctx["attack_dir_z"]
	var opp_goal_z: float = -52.5 if atk_dir < 0.0 else 52.5
	var my_zone: String = ctx.get("my_zone", classify_zone(my_pos, atk_dir))
	var ball_zone: String = ctx.get("ball_zone", classify_zone(ball_pos, atk_dir))

	if ai.has_ball:
		if my_zone == "own_box":
			return _evaluate_common_own_box_with_ball(my_pos, atk_dir, ctx)

		var nearest_opp: float = ctx.get("nearest_opp_dist", 99.0)
		var safe_pass = ctx.get("best_safe_pass", null)
		var mid_pass = ctx.get("best_mid_pass", null)
		var fwd_pass = ctx.get("best_forward_pass", null)
		var switch_pass = ctx.get("best_switch_pass", null)
		var box_target = ctx.get("best_box_target", null)

		# En área rival o tres cuartos: centrar al área, pase atrás o disparo si entra con ángulo
		if my_zone == "opp_box":
			if ctx.get("has_clear_shot", false) and abs(my_pos.x) <= 13.0 and ctx["decision_ready"]:
				return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
			if box_target and ctx["decision_ready"]:
				var use_lob: bool = abs(my_pos.x) > 13.5
				return _pick_pass_action(box_target, use_lob)
			if mid_pass and ctx["decision_ready"]:
				return _pick_pass_action(mid_pass, false)

		if my_zone == "attacking_third":
			var dist_to_opp_line: float = abs(my_pos.z - opp_goal_z)
			if dist_to_opp_line < 24.0 or nearest_opp < 4.2:
				if box_target and ctx["decision_ready"]:
					return _pick_pass_action(box_target, abs(my_pos.x) > 12.0)
				if mid_pass and ctx["decision_ready"]:
					return _pick_pass_action(mid_pass, false)
				if safe_pass and nearest_opp < 3.5:
					return _pick_pass_action(safe_pass, false)
			var flank_atk_x: float = (1.0 if my_pos.x >= 0.0 else -1.0) * 26.5
			return {"action": "dribble", "target": _dribble_target(ctx, Vector3(flank_atk_x, 0.8, my_pos.z + atk_dir * 9.0)), "pass_target": null, "speed_mode": "dribble"}

		# En tercio defensivo: progresar por línea o salir con pase limpio si presionan
		if my_zone == "defensive_third":
			if ctx.get("is_heavy_pressure", false):
				if safe_pass:
					return _pick_pass_action(safe_pass, false)
				if mid_pass:
					return _pick_pass_action(mid_pass, false)
				return {"action": "clear", "target": _make_safe_clear_target(my_pos, atk_dir), "pass_target": null, "speed_mode": "dribble"}
			if (nearest_opp < 4.5 or _can_attempt_non_urgent_pass(ctx, 0.35)):
				if fwd_pass:
					return _pick_pass_action(fwd_pass, false)
				if mid_pass and nearest_opp < 4.5:
					return _pick_pass_action(mid_pass, false)
			var flank_def_x: float = (1.0 if my_pos.x >= 0.0 else -1.0) * 26.0
			return {"action": "dribble", "target": _dribble_target(ctx, Vector3(flank_def_x, 0.8, my_pos.z + atk_dir * 9.0)), "pass_target": null, "speed_mode": "dribble"}

		# En mediocampo: subir por la banda, combinar con extremo/interior o cambiar orientación
		if nearest_opp < 4.2:
			if fwd_pass:
				return _pick_pass_action(fwd_pass, false)
			if mid_pass:
				return _pick_pass_action(mid_pass, false)
			if switch_pass:
				return _pick_pass_action(switch_pass, true)
			if safe_pass:
				return _pick_pass_action(safe_pass, false)
		elif _can_attempt_non_urgent_pass(ctx, 0.38):
			if fwd_pass:
				return _pick_pass_action(fwd_pass, false)
		var flank_x: float = (1.0 if my_pos.x >= 0.0 else -1.0) * 26.5 if abs(my_pos.x) > 4.0 else 25.0
		return {"action": "dribble", "target": _dribble_target(ctx, Vector3(flank_x, 0.8, my_pos.z + atk_dir * 9.0)), "pass_target": null, "speed_mode": "dribble"}

	# Con posesión del equipo: apertura en salida, desdoblamiento (overlap) en banda del balón, balance en lado débil
	if ctx["team_has_ball"]:
		var my_side: float = -1.0 if ai.home_position.x < 0.0 else 1.0
		var same_flank: bool = (sign(ball_pos.x) == my_side) and abs(ball_pos.x) > 4.5
		if ball_zone in ["own_box", "defensive_third"]:
			var outlet_z: float = clamp(ball_pos.z + atk_dir * 9.5, -44.0, 44.0)
			return {"action": "support", "target": Vector3(my_side * 28.5, 0.8, outlet_z), "pass_target": null, "speed_mode": "move"}
		if same_flank:
			var raw_overlap_z: float = clamp(ball_pos.z + atk_dir * 10.5, -45.5, 45.5)
			var overlap_z: float = _clamp_onside_z(raw_overlap_z, ctx)
			var wide_x: float = clamp(my_side * 29.5, -31.8, 31.8)
			return {"action": "overlap", "target": Vector3(wide_x, 0.8, overlap_z), "pass_target": null, "speed_mode": "sprint"}
		# Lateral del lado débil: cierra ligeramente hacia adentro para vigilancia defensiva
		var rest_pos: Vector3 = ctx["tactical_home"]
		if ball_zone in ["attacking_third", "opp_box"]:
			rest_pos.x = clamp(my_side * 16.5, -24.0, 24.0)
		else:
			rest_pos = ctx.get("support_spot", rest_pos)
		return {"action": "support", "target": rest_pos, "pass_target": null, "speed_mode": "move"}

	return _evaluate_defensive_without_ball("FB", ai, ctx)

# -------------------------------------------------------------------------
# 4. PIVOTE DEFENSIVO (CDM / LDM / RDM)
# -------------------------------------------------------------------------
static func _tree_cdm(ai, ctx: Dictionary) -> Dictionary:
	var my_pos: Vector3 = ctx["my_pos"]
	var ball_pos: Vector3 = ctx["ball_pos"]
	var atk_dir: float = ctx["attack_dir_z"]
	var opp_goal_z: float = -52.5 if atk_dir < 0.0 else 52.5
	var my_zone: String = ctx.get("my_zone", classify_zone(my_pos, atk_dir))
	var ball_zone: String = ctx.get("ball_zone", classify_zone(ball_pos, atk_dir))

	if ai.has_ball:
		if my_zone == "own_box":
			return _evaluate_common_own_box_with_ball(my_pos, atk_dir, ctx)

		var nearest_opp: float = ctx.get("nearest_opp_dist", 99.0)
		var safe_pass = ctx.get("best_safe_pass", null)
		var mid_pass = ctx.get("best_mid_pass", null)
		var fwd_pass = ctx.get("best_forward_pass", null)
		var switch_pass = ctx.get("best_switch_pass", null)
		var box_target = ctx.get("best_box_target", null)
		var through_pass = ctx.get("best_through_pass", null)

		# Llegada a área o frontal: disparar si hay hueco claro o filtrar al área
		if my_zone in ["opp_box", "attacking_third"]:
			if ctx.get("has_clear_shot", false) and ctx.get("opp_goal_dist", 99.0) <= 19.5 and ctx["decision_ready"] and not _should_extra_pass_in_box(ctx):
				return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
			if through_pass and ctx["decision_ready"]:
				return _pick_pass_action(through_pass, false, true)
			if box_target and ctx["decision_ready"]:
				return _pick_pass_action(box_target, false)
			if switch_pass and ctx["decision_ready"]:
				return _pick_pass_action(switch_pass, true)
			if fwd_pass and ctx["decision_ready"]:
				return _pick_pass_action(fwd_pass, false)

		# Bajo presión: circular rápido o cambiar de banda
		if ctx.get("is_heavy_pressure", false) or nearest_opp < 3.8 or ctx.get("opp_in_front_dist", 99.0) < 4.5:
			if through_pass:
				return _pick_pass_action(through_pass, false, true)
			if fwd_pass:
				return _pick_pass_action(fwd_pass, false)
			if safe_pass:
				return _pick_pass_action(safe_pass, false)
			if mid_pass:
				return _pick_pass_action(mid_pass, false)
			if switch_pass:
				return _pick_pass_action(switch_pass, true)
			if my_zone == "defensive_third":
				return {"action": "clear", "target": _make_safe_clear_target(my_pos, atk_dir), "pass_target": null, "speed_mode": "dribble"}

		# Organizador: si tiene pasillo libre conduce, o lanza pase filtrado/progresivo/cambio
		if _can_attempt_non_urgent_pass(ctx, 0.25):
			if through_pass:
				return _pick_pass_action(through_pass, false, true)
			if not ctx.get("front_space_clear", false):
				if fwd_pass:
					return _pick_pass_action(fwd_pass, false)
				if switch_pass:
					return _pick_pass_action(switch_pass, true)
				if my_zone == "defensive_third" and mid_pass:
					return _pick_pass_action(mid_pass, false)

		var advance_target = Vector3(my_pos.x * 0.7, 0.8, my_pos.z + atk_dir * 7.5)
		return {"action": "dribble", "target": _dribble_target(ctx, advance_target), "pass_target": null, "speed_mode": "dribble"}

	# Con posesión del equipo: línea de pase limpia en salida, ancla de equilibrio en mediocampo/ataque
	if ctx["team_has_ball"]:
		var support_pos: Vector3 = ctx["tactical_home"]
		if ball_zone in ["own_box", "defensive_third"]:
			# Ofrecerse por delante/diagonal al central o portero, nunca meterse detrás del balón en el área
			support_pos.z = clamp(ball_pos.z + atk_dir * 8.0, -38.0, 38.0)
			support_pos.x = clamp(ai.home_position.x * 0.9 + ball_pos.x * 0.25, -16.0, 16.0)
		elif ball_zone in ["attacking_third", "opp_box"]:
			# Vigilar la frontal / rechaces y frenar contras
			support_pos.z = clamp(ball_pos.z - atk_dir * 13.5, -32.0, 32.0)
			support_pos.x = clamp(ai.home_position.x * 0.7 + ball_pos.x * 0.3, -15.0, 15.0)
		else:
			support_pos.z = clamp(ball_pos.z - atk_dir * 8.5, -36.0, 36.0)
		return {"action": "support", "target": support_pos, "pass_target": null, "speed_mode": "move"}

	return _evaluate_defensive_without_ball("CDM", ai, ctx)

# -------------------------------------------------------------------------
# 5. MEDIOCENTRO / INTERIOR (CM / LCM / RCM / LM / RM)
# -------------------------------------------------------------------------
static func _tree_cm(ai, ctx: Dictionary) -> Dictionary:
	var my_pos: Vector3 = ctx["my_pos"]
	var ball_pos: Vector3 = ctx["ball_pos"]
	var atk_dir: float = ctx["attack_dir_z"]
	var opp_goal_z: float = -52.5 if atk_dir < 0.0 else 52.5
	var my_zone: String = ctx.get("my_zone", classify_zone(my_pos, atk_dir))
	var ball_zone: String = ctx.get("ball_zone", classify_zone(ball_pos, atk_dir))

	if ai.has_ball:
		if my_zone == "own_box":
			return _evaluate_common_own_box_with_ball(my_pos, atk_dir, ctx)

		var nearest_opp: float = ctx.get("nearest_opp_dist", 99.0)
		var safe_pass = ctx.get("best_safe_pass", null)
		var mid_pass = ctx.get("best_mid_pass", null)
		var fwd_pass = ctx.get("best_forward_pass", null)
		var switch_pass = ctx.get("best_switch_pass", null)
		var box_target = ctx.get("best_box_target", null)
		var through_pass = ctx.get("best_through_pass", null)

		# Área rival: definir si hay ángulo o asistir a compañero mejor perfilado
		if my_zone == "opp_box":
			if _should_extra_pass_in_box(ctx) and ctx["decision_ready"]:
				return _pick_pass_action(box_target, false)
			if ctx.get("has_clear_shot", false) and ctx["decision_ready"]:
				return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
			if box_target and ctx["decision_ready"]:
				return _pick_pass_action(box_target, abs(my_pos.x) > 13.5)

		# Tercio ofensivo: remate desde frontal, pase filtrado al hueco o cambio a banda libre
		if my_zone == "attacking_third":
			if ctx.get("has_clear_shot", false) and ctx.get("opp_goal_dist", 99.0) <= 19.5 and ctx["decision_ready"] and not _should_extra_pass_in_box(ctx):
				return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
			if abs(my_pos.x) > 15.0 and box_target and ctx["decision_ready"]:
				return _pick_pass_action(box_target, true)
			if nearest_opp < 4.2 or ctx.get("opp_in_front_dist", 99.0) < 4.8 or _can_attempt_non_urgent_pass(ctx, 0.28):
				if through_pass:
					return _pick_pass_action(through_pass, false, true)
				if box_target:
					return _pick_pass_action(box_target, false)
				if not ctx.get("front_space_clear", false):
					if fwd_pass:
						return _pick_pass_action(fwd_pass, false)
					if switch_pass:
						return _pick_pass_action(switch_pass, true)
			return {"action": "dribble", "target": _dribble_target(ctx, Vector3(my_pos.x * 0.55, 0.8, opp_goal_z)), "pass_target": null, "speed_mode": "dribble"}

		# Tercio defensivo: escapar de presión con pase limpio o progresar
		if my_zone == "defensive_third":
			if ctx.get("is_heavy_pressure", false):
				if safe_pass:
					return _pick_pass_action(safe_pass, false)
				if mid_pass:
					return _pick_pass_action(mid_pass, false)
				return {"action": "clear", "target": _make_safe_clear_target(my_pos, atk_dir), "pass_target": null, "speed_mode": "dribble"}
			if nearest_opp < 4.2 or _can_attempt_non_urgent_pass(ctx, 0.28):
				if through_pass:
					return _pick_pass_action(through_pass, false, true)
				if fwd_pass and not ctx.get("front_space_clear", false):
					return _pick_pass_action(fwd_pass, false)
				if switch_pass and not ctx.get("front_space_clear", false):
					return _pick_pass_action(switch_pass, true)
				if mid_pass and nearest_opp < 4.2:
					return _pick_pass_action(mid_pass, false)
			return {"action": "dribble", "target": _dribble_target(ctx, Vector3(my_pos.x * 0.85, 0.8, my_pos.z + atk_dir * 8.5)), "pass_target": null, "speed_mode": "dribble"}

		# Mediocampo: conducir si hay pasillo abierto, filtrar al hueco o cambiar orientación si cierran paso
		if nearest_opp < 4.0 or ctx.get("opp_in_front_dist", 99.0) < 4.8:
			if through_pass:
				return _pick_pass_action(through_pass, false, true)
			if fwd_pass:
				return _pick_pass_action(fwd_pass, false)
			if switch_pass:
				return _pick_pass_action(switch_pass, true)
			if mid_pass:
				return _pick_pass_action(mid_pass, false)
			if safe_pass:
				return _pick_pass_action(safe_pass, false)
		elif _can_attempt_non_urgent_pass(ctx, 0.34):
			if through_pass:
				return _pick_pass_action(through_pass, false, true)
			if not ctx.get("front_space_clear", false):
				if fwd_pass:
					return _pick_pass_action(fwd_pass, false)
				if switch_pass and ctx.get("opp_in_front_dist", 99.0) < 6.0:
					return _pick_pass_action(switch_pass, true)

		return {"action": "dribble", "target": _dribble_target(ctx, Vector3(my_pos.x * 0.65, 0.8, opp_goal_z)), "pass_target": null, "speed_mode": "dribble"}

	# Con posesión del equipo: escalonamiento box-to-box según zona del balón
	if ctx["team_has_ball"]:
		var box_to_box: Vector3 = ctx["tactical_home"]
		var same_side: bool = (sign(ai.home_position.x) == sign(ball_pos.x)) and abs(ai.home_position.x) > 2.0
		if ball_zone in ["own_box", "defensive_third"]:
			# Interior del lado del balón baja a ofrecer apoyo; el otro estira mediocampo
			if same_side:
				box_to_box.z = clamp(ball_pos.z + atk_dir * 12.0, -36.0, 36.0)
			else:
				box_to_box.z = clamp(ball_pos.z + atk_dir * 19.0, -34.0, 34.0)
		elif ball_zone in ["attacking_third", "opp_box"]:
			# Llegada de segunda línea a la frontal del área (Zona 14) si está en el lado fuerte
			var target_z: float = opp_goal_z - atk_dir * (18.0 if same_side else 24.0)
			box_to_box.z = _clamp_onside_z(target_z, ctx)
		else:
			box_to_box = ctx.get("support_spot", box_to_box)
			box_to_box.z = _clamp_onside_z(clamp(box_to_box.z + atk_dir * 4.5, -40.0, 40.0), ctx)
		return {"action": "support", "target": box_to_box, "pass_target": null, "speed_mode": "move"}

	return _evaluate_defensive_without_ball("CM", ai, ctx)

# -------------------------------------------------------------------------
# 6. MEDIAPUNTA / ENGANCHE (CAM)
# -------------------------------------------------------------------------
static func _tree_cam(ai, ctx: Dictionary) -> Dictionary:
	var my_pos: Vector3 = ctx["my_pos"]
	var ball_pos: Vector3 = ctx["ball_pos"]
	var atk_dir: float = ctx["attack_dir_z"]
	var opp_goal_z: float = -52.5 if atk_dir < 0.0 else 52.5
	var my_zone: String = ctx.get("my_zone", classify_zone(my_pos, atk_dir))
	var ball_zone: String = ctx.get("ball_zone", classify_zone(ball_pos, atk_dir))

	if ai.has_ball:
		if my_zone == "own_box":
			return _evaluate_common_own_box_with_ball(my_pos, atk_dir, ctx)

		var nearest_opp: float = ctx.get("nearest_opp_dist", 99.0)
		var safe_pass = ctx.get("best_safe_pass", null)
		var mid_pass = ctx.get("best_mid_pass", null)
		var fwd_pass = ctx.get("best_forward_pass", null)
		var switch_pass = ctx.get("best_switch_pass", null)
		var box_target = ctx.get("best_box_target", null)
		var through_pass = ctx.get("best_through_pass", null)

		# Área rival: pase de la muerte si un compañero tiene mejor ángulo claro, si no disparar
		if my_zone == "opp_box":
			if _should_extra_pass_in_box(ctx) and ctx["decision_ready"]:
				return _pick_pass_action(box_target, false)
			if ctx.get("has_clear_shot", false) and ctx["decision_ready"]:
				return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
			if box_target and ctx["decision_ready"]:
				return _pick_pass_action(box_target, false)
			if ctx["decision_ready"] and abs(my_pos.x) <= 13.0:
				return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}

		# Tercio ofensivo: rematar desde Zona 14 o último pase filtrado al 9 / extremos
		if my_zone == "attacking_third":
			if ctx.get("has_clear_shot", false) and ctx.get("opp_goal_dist", 99.0) <= 20.5 and ctx["decision_ready"] and not _should_extra_pass_in_box(ctx):
				return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
			if nearest_opp < 4.0 or ctx.get("opp_in_front_dist", 99.0) < 4.8 or _can_attempt_non_urgent_pass(ctx, 0.25):
				if through_pass:
					return _pick_pass_action(through_pass, false, true)
				if box_target:
					return _pick_pass_action(box_target, false)
				if not ctx.get("front_space_clear", false):
					if fwd_pass:
						return _pick_pass_action(fwd_pass, false)
					if switch_pass:
						return _pick_pass_action(switch_pass, true)
			return {"action": "dribble", "target": _dribble_target(ctx, Vector3(0.0, 0.8, opp_goal_z)), "pass_target": null, "speed_mode": "dribble"}

		# Tercio defensivo o mediocampo: lanzar transición rápida al hueco o superar líneas conduciendo
		if nearest_opp < 3.8 or ctx.get("opp_in_front_dist", 99.0) < 4.6:
			if through_pass:
				return _pick_pass_action(through_pass, false, true)
			if fwd_pass:
				return _pick_pass_action(fwd_pass, false)
			if switch_pass:
				return _pick_pass_action(switch_pass, true)
			if mid_pass:
				return _pick_pass_action(mid_pass, false)
			if safe_pass:
				return _pick_pass_action(safe_pass, false)
		elif _can_attempt_non_urgent_pass(ctx, 0.30):
			if through_pass:
				return _pick_pass_action(through_pass, false, true)
			if fwd_pass and my_zone == "defensive_third":
				return _pick_pass_action(fwd_pass, false)
			if box_target:
				return _pick_pass_action(box_target, false)
			if switch_pass and ctx.get("opp_in_front_dist", 99.0) < 5.5:
				return _pick_pass_action(switch_pass, true)

		return {"action": "dribble", "target": _dribble_target(ctx, Vector3(0.0, 0.8, opp_goal_z)), "pass_target": null, "speed_mode": "dribble"}

	# Con posesión del equipo: ofrecerse entre líneas según la altura del balón
	if ctx["team_has_ball"]:
		var pocket_z: float
		var pocket_x: float
		if ball_zone in ["own_box", "defensive_third"]:
			# Bajar a conectar mediocampo con ataque
			pocket_z = _clamp_onside_z(clamp(ball_pos.z + atk_dir * 16.5, -30.0, 30.0), ctx)
			pocket_x = clamp(ball_pos.x * 0.25, -10.0, 10.0)
		elif ball_zone in ["attacking_third", "opp_box"]:
			# Ocupar Zona 14 / borde del área para rechace o pase atrás
			pocket_z = _clamp_onside_z(opp_goal_z - atk_dir * 16.5, ctx)
			pocket_x = clamp(-ball_pos.x * 0.30, -11.0, 11.0)
		else:
			var sup: Vector3 = ctx.get("support_spot", Vector3(clamp(-ball_pos.x * 0.35, -13.0, 13.0), 0.8, clamp(ball_pos.z + atk_dir * 9.5, -38.0, 38.0)))
			pocket_z = _clamp_onside_z(sup.z, ctx)
			pocket_x = sup.x
		return {"action": "support", "target": Vector3(pocket_x, 0.8, pocket_z), "pass_target": null, "speed_mode": "move"}

	return _evaluate_defensive_without_ball("CAM", ai, ctx)

# -------------------------------------------------------------------------
# 7. EXTREMO (LW / RW)
# -------------------------------------------------------------------------
static func _tree_wing(ai, ctx: Dictionary) -> Dictionary:
	var my_pos: Vector3 = ctx["my_pos"]
	var ball_pos: Vector3 = ctx["ball_pos"]
	var atk_dir: float = ctx["attack_dir_z"]
	var opp_goal_z: float = -52.5 if atk_dir < 0.0 else 52.5
	var my_zone: String = ctx.get("my_zone", classify_zone(my_pos, atk_dir))
	var ball_zone: String = ctx.get("ball_zone", classify_zone(ball_pos, atk_dir))
	var my_side: float = -1.0 if ai.tactical_slot == "LW" else 1.0

	if ai.has_ball:
		if my_zone == "own_box":
			return _evaluate_common_own_box_with_ball(my_pos, atk_dir, ctx)

		var nearest_opp: float = ctx.get("nearest_opp_dist", 99.0)
		var safe_pass = ctx.get("best_safe_pass", null)
		var mid_pass = ctx.get("best_mid_pass", null)
		var fwd_pass = ctx.get("best_forward_pass", null)
		var switch_pass = ctx.get("best_switch_pass", null)
		var box_target = ctx.get("best_box_target", null)

		# Área rival: pase de la muerte si un compañero está en mejor posición, o disparar al palo lejano
		if my_zone == "opp_box":
			if _should_extra_pass_in_box(ctx) and ctx["decision_ready"]:
				return _pick_pass_action(box_target, false)
			if ctx.get("has_clear_shot", false) and abs(my_pos.x) <= 13.5 and ctx["decision_ready"]:
				return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
			if box_target and ctx["decision_ready"]:
				return _pick_pass_action(box_target, abs(my_pos.x) > 13.5)
			if mid_pass and ctx["decision_ready"]:
				return _pick_pass_action(mid_pass, false)
			return {"action": "dribble", "target": _dribble_target(ctx, Vector3(0.0, 0.8, opp_goal_z)), "pass_target": null, "speed_mode": "dribble"}

		# Tercio ofensivo: encarar diagonalmente hacia área, centrar desde banda o descargar al interior
		if my_zone == "attacking_third":
			var dist_goal_z: float = abs(my_pos.z - opp_goal_z)
			if ctx.get("has_clear_shot", false) and dist_goal_z <= 18.0 and abs(my_pos.x) <= 12.5 and ctx["decision_ready"]:
				return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
			if dist_goal_z <= 22.0 and abs(my_pos.x) > 12.0:
				if box_target and (ctx["decision_ready"] and (dist_goal_z <= 16.0 or nearest_opp < 4.5)):
					return _pick_pass_action(box_target, true)
			if nearest_opp < 3.6:
				if box_target:
					return _pick_pass_action(box_target, abs(my_pos.x) > 13.0)
				if mid_pass:
					return _pick_pass_action(mid_pass, false)
				if switch_pass:
					return _pick_pass_action(switch_pass, true)
			var cut_x: float = my_side * 24.0 if dist_goal_z > 20.0 else my_side * 7.0
			return {"action": "dribble", "target": _dribble_target(ctx, Vector3(cut_x, 0.8, opp_goal_z)), "pass_target": null, "speed_mode": "dribble"}

		# Tercio defensivo o mediocampo: salir en velocidad por banda o soltar rápido si hay encerrona
		if nearest_opp < 3.6 or ctx.get("is_heavy_pressure", false):
			if fwd_pass:
				return _pick_pass_action(fwd_pass, false)
			if mid_pass:
				return _pick_pass_action(mid_pass, false)
			if safe_pass:
				return _pick_pass_action(safe_pass, false)
			if switch_pass:
				return _pick_pass_action(switch_pass, true)
		var lane_x: float = clamp(my_side * 25.0, -30.0, 30.0)
		return {"action": "dribble", "target": _dribble_target(ctx, Vector3(lane_x, 0.8, my_pos.z + atk_dir * 12.0)), "pass_target": null, "speed_mode": "dribble"}

	# Con posesión del equipo: amplitud en salida/mediocampo, y diagonal al segundo palo cuando el balón entra por la banda contraria
	if ctx["team_has_ball"]:
		var ball_on_other_flank: bool = (sign(ball_pos.x) == -my_side and abs(ball_pos.x) > 9.0)
		if ball_zone in ["own_box", "defensive_third"]:
			var build_z: float = _clamp_onside_z(clamp(ball_pos.z + atk_dir * 21.0, -32.0, 32.0), ctx)
			return {"action": "support", "target": Vector3(my_side * 26.5, 0.8, build_z), "pass_target": null, "speed_mode": "move"}

		if ball_zone in ["attacking_third", "opp_box"] and ball_on_other_flank:
			# Diagonal al segundo palo / área como rematador sorpresa (siempre en posición habilitada)
			var far_post_z: float = _clamp_onside_z(opp_goal_z - atk_dir * 11.5, ctx)
			var far_post_x: float = my_side * 9.5
			return {"action": "overlap", "target": Vector3(far_post_x, 0.8, far_post_z), "pass_target": null, "speed_mode": "sprint"}

		var wing_x: float = my_side * 27.5
		var run_z: float = _clamp_onside_z(clamp(ball_pos.z + atk_dir * 13.0, -45.5, 45.5), ctx)
		return {"action": "overlap", "target": Vector3(wing_x, 0.8, run_z), "pass_target": null, "speed_mode": "sprint"}

	return _evaluate_defensive_without_ball("WING", ai, ctx)

# -------------------------------------------------------------------------
# 8. DELANTERO CENTRO (ST / LST / RST)
# -------------------------------------------------------------------------
static func _tree_st(ai, ctx: Dictionary) -> Dictionary:
	var my_pos: Vector3 = ctx["my_pos"]
	var ball_pos: Vector3 = ctx["ball_pos"]
	var atk_dir: float = ctx["attack_dir_z"]
	var opp_goal_z: float = -52.5 if atk_dir < 0.0 else 52.5
	var my_zone: String = ctx.get("my_zone", classify_zone(my_pos, atk_dir))
	var ball_zone: String = ctx.get("ball_zone", classify_zone(ball_pos, atk_dir))

	if ai.has_ball:
		if my_zone == "own_box":
			return _evaluate_common_own_box_with_ball(my_pos, atk_dir, ctx)

		var nearest_opp: float = ctx.get("nearest_opp_dist", 99.0)
		var safe_pass = ctx.get("best_safe_pass", null)
		var mid_pass = ctx.get("best_mid_pass", null)
		var fwd_pass = ctx.get("best_forward_pass", null)
		var switch_pass = ctx.get("best_switch_pass", null)
		var box_target = ctx.get("best_box_target", null)

		# En área rival: pase de la muerte si otro compañero tiene remate claramente mejor, o remate letal
		if my_zone == "opp_box":
			if _should_extra_pass_in_box(ctx) and ctx["decision_ready"]:
				return _pick_pass_action(box_target, false)
			if ctx.get("has_clear_shot", false) and ctx["decision_ready"]:
				return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
			if (ctx.get("opp_in_front_dist", 99.0) < 2.8 or abs(my_pos.x) > 13.5) and box_target and ctx["decision_ready"]:
				return _pick_pass_action(box_target, false)
			if abs(my_pos.x) <= 14.0 and ctx["decision_ready"]:
				return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
			if mid_pass and ctx["decision_ready"]:
				return _pick_pass_action(mid_pass, false)

		# En tercio ofensivo: disparar en rango claro, descargar de espaldas si le enciman o encarar
		if my_zone == "attacking_third":
			if ctx.get("has_clear_shot", false) and ctx.get("opp_goal_dist", 99.0) <= 21.5 and ctx["decision_ready"]:
				return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
			if nearest_opp < 3.4 or ctx.get("is_heavy_pressure", false):
				if box_target:
					return _pick_pass_action(box_target, false)
				if fwd_pass:
					return _pick_pass_action(fwd_pass, false)
				if mid_pass:
					return _pick_pass_action(mid_pass, false)
				if switch_pass:
					return _pick_pass_action(switch_pass, true)
			return {"action": "dribble", "target": _dribble_target(ctx, Vector3(my_pos.x * 0.4, 0.8, opp_goal_z)), "pass_target": null, "speed_mode": "dribble"}

		# En mediocampo o tercio propio: lanzar contragolpe conduciendo o descargando a extremos
		if nearest_opp < 3.6:
			if fwd_pass:
				return _pick_pass_action(fwd_pass, false)
			if mid_pass:
				return _pick_pass_action(mid_pass, false)
			if switch_pass:
				return _pick_pass_action(switch_pass, true)
			if safe_pass:
				return _pick_pass_action(safe_pass, false)
		return {"action": "dribble", "target": _dribble_target(ctx, Vector3(my_pos.x * 0.5, 0.8, opp_goal_z)), "pass_target": null, "speed_mode": "dribble"}

	# Con posesión del equipo: fijar centrales en salida, atacar profundidad al borde del fuera de juego y rematar centros en área
	if ctx["team_has_ball"]:
		var target_x: float = ai.home_position.x * 0.75
		var target_z: float
		if ball_zone in ["own_box", "defensive_third"]:
			# Referencia alta cerca del círculo central / última línea para balón largo o descarga
			target_z = _clamp_onside_z(clamp(ball_pos.z + atk_dir * 26.0, -28.0, 28.0), ctx)
			target_x = clamp(target_x + ball_pos.x * 0.2, -12.0, 12.0)
			return {"action": "support", "target": Vector3(target_x, 0.8, target_z), "pass_target": null, "speed_mode": "move"}
		elif ball_zone in ["attacking_third", "opp_box"]:
			# Atacar primer palo / punto penal según el lado del balón (LST/RST se reparten palos)
			if abs(ball_pos.x) > 12.0:
				if ai.tactical_slot == "LST":
					target_x = -5.5
				elif ai.tactical_slot == "RST":
					target_x = 5.5
				else:
					target_x = clamp(sign(ball_pos.x) * 4.0, -7.0, 7.0)
			else:
				target_x = clamp(ai.home_position.x * 0.8 - ball_pos.x * 0.25, -11.0, 11.0)
			target_z = _clamp_onside_z(opp_goal_z - atk_dir * 10.5, ctx)
			return {"action": "support", "target": Vector3(target_x, 0.8, target_z), "pass_target": null, "speed_mode": "sprint"}
		else:
			var sup_st: Vector3 = ctx.get("support_spot", Vector3(clamp(ai.home_position.x * 0.75 - ball_pos.x * 0.15, -13.0, 13.0), 0.8, clamp(ball_pos.z + atk_dir * 14.0, -45.5, 45.5)))
			target_z = _clamp_onside_z(max(sup_st.z * atk_dir, (ball_pos.z + atk_dir * 8.0) * atk_dir) * atk_dir, ctx)
			target_x = clamp(sup_st.x, -14.0, 14.0)
			return {"action": "support", "target": Vector3(target_x, 0.8, target_z), "pass_target": null, "speed_mode": "sprint"}

	return _evaluate_defensive_without_ball("ST", ai, ctx)
