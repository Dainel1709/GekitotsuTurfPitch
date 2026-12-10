extends Reference

class_name TacticalDecisionTree

# Árboles de decisión tácticos por posición:
# GK, CB (LCB/RCB/CB), FB (LB/RB/LWB/RWB), CDM (LDM/RDM/CDM),
# CM (CM/LCM/RCM/LM/RM), CAM, WING (LW/RW), ST (ST/LST/RST).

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
	var atk_dir: float = ctx["attack_dir_z"] # -1 Aliado (Norte), +1 Rival (Sur)
	var own_goal_z: float = 52.5 if atk_dir < 0.0 else -52.5

	if ai.has_ball:
		# Si hay rival cerca (< 4.5m), despejar o pase seguro a CDM / FB
		if ctx["nearest_opp_dist"] < 4.5:
			var safe_mate = ctx.get("best_mid_pass", null)
			if safe_mate:
				return {"action": "pass", "target": safe_mate.global_transform.origin, "pass_target": safe_mate, "speed_mode": "dribble"}
			return {"action": "clear", "target": Vector3(my_pos.x * 0.5, 0.8, my_pos.z + atk_dir * 16.0), "pass_target": null, "speed_mode": "dribble"}
		# Conducción corta y salida limpia
		var outlet = ctx.get("best_forward_pass", null)
		if outlet and ctx["decision_ready"]:
			return {"action": "pass", "target": outlet.global_transform.origin, "pass_target": outlet, "speed_mode": "dribble"}
		return {"action": "dribble", "target": Vector3(my_pos.x, 0.8, my_pos.z + atk_dir * 6.0), "pass_target": null, "speed_mode": "dribble"}

	# Sin balón: si el balón entra en tercio defensivo propio y soy el más cercano, presionar
	var in_def_third: bool = abs(ball_pos.z - own_goal_z) < 32.0
	if (ctx["is_presser"] and in_def_third) or ctx["dist_to_ball"] <= 4.0:
		return {"action": "press", "target": ctx["chase_target"], "pass_target": null, "speed_mode": "sprint"}

	# Línea defensiva coordinada con el avance del balón (sin quedar clavada atrás)
	var home: Vector3 = ctx["tactical_home"]
	return {"action": "hold_line", "target": home, "pass_target": null, "speed_mode": "move"}

# -------------------------------------------------------------------------
# 3. LATERAL / CARRILERO (LB / RB / LWB / RWB)
# -------------------------------------------------------------------------
static func _tree_fb(ai, ctx: Dictionary) -> Dictionary:
	var my_pos: Vector3 = ctx["my_pos"]
	var ball_pos: Vector3 = ctx["ball_pos"]
	var atk_dir: float = ctx["attack_dir_z"]
	var opp_goal_z: float = -52.5 if atk_dir < 0.0 else 52.5

	if ai.has_ball:
		# Avanzar por la banda; si llega a tres cuartos o tiene presión, centrar al área
		var dist_to_opp_line = abs(my_pos.z - opp_goal_z)
		if dist_to_opp_line < 22.0 or (ctx["nearest_opp_dist"] < 4.0 and dist_to_opp_line < 32.0):
			var st_target = ctx.get("best_box_target", null)
			if st_target:
				return {"action": "lob_pass", "target": st_target.global_transform.origin, "pass_target": st_target, "speed_mode": "dribble"}
			var mid = ctx.get("best_mid_pass", null)
			if mid:
				return {"action": "pass", "target": mid.global_transform.origin, "pass_target": mid, "speed_mode": "dribble"}
		var flank_x: float = sign(my_pos.x) * 26.0 if abs(my_pos.x) > 4.0 else 25.0
		return {"action": "dribble", "target": Vector3(flank_x, 0.8, my_pos.z + atk_dir * 8.0), "pass_target": null, "speed_mode": "dribble"}

	if ctx["team_has_ball"]:
		# Desdoblamiento (overlap) si el balón está en su banda
		var same_flank: bool = (sign(ai.home_position.x) == sign(ball_pos.x)) and abs(ball_pos.x) > 5.0
		if same_flank:
			var overlap_z = clamp(ball_pos.z + atk_dir * 9.0, -45.0, 45.0)
			var wide_x = clamp(sign(ai.home_position.x) * 29.0, -31.8, 31.8)
			return {"action": "overlap", "target": Vector3(wide_x, 0.8, overlap_z), "pass_target": null, "speed_mode": "sprint"}
		return {"action": "support", "target": ctx["tactical_home"], "pass_target": null, "speed_mode": "move"}

	if ctx["is_presser"] or ctx["dist_to_ball"] <= 3.5:
		return {"action": "press", "target": ctx["chase_target"], "pass_target": null, "speed_mode": "sprint"}

	return {"action": "hold_line", "target": ctx["tactical_home"], "pass_target": null, "speed_mode": "move"}

# -------------------------------------------------------------------------
# 4. PIVOTE DEFENSIVO (CDM / LDM / RDM)
# -------------------------------------------------------------------------
static func _tree_cdm(ai, ctx: Dictionary) -> Dictionary:
	var my_pos: Vector3 = ctx["my_pos"]
	var atk_dir: float = ctx["attack_dir_z"]

	if ai.has_ball:
		# Priorizar pase a CAM, Extremos o Delantero (Ryu)
		var fwd = ctx.get("best_forward_pass", null)
		if fwd and ctx["decision_ready"]:
			return {"action": "pass", "target": fwd.global_transform.origin, "pass_target": fwd, "speed_mode": "dribble"}
		return {"action": "dribble", "target": Vector3(my_pos.x * 0.6, 0.8, my_pos.z + atk_dir * 7.0), "pass_target": null, "speed_mode": "dribble"}

	if ctx["team_has_ball"]:
		# Ofrecer apoyo de seguridad por detrás de la línea del balón
		var support_pos = ctx["tactical_home"]
		support_pos.z = clamp(ctx["ball_pos"].z - atk_dir * 8.5, -38.0, 38.0)
		return {"action": "support", "target": support_pos, "pass_target": null, "speed_mode": "move"}

	# Sin balón: proteger el carril central y presionar si es el más cercano
	if ctx["is_presser"] or ctx["dist_to_ball"] <= 4.0:
		return {"action": "press", "target": ctx["chase_target"], "pass_target": null, "speed_mode": "sprint"}

	var screen_pos = ctx["tactical_home"]
	screen_pos.x = clamp(ctx["ball_pos"].x * 0.40, -12.0, 12.0)
	return {"action": "hold_line", "target": screen_pos, "pass_target": null, "speed_mode": "move"}

# -------------------------------------------------------------------------
# 5. MEDIOCENTRO / INTERIOR (CM / LCM / RCM / LM / RM)
# -------------------------------------------------------------------------
static func _tree_cm(ai, ctx: Dictionary) -> Dictionary:
	var my_pos: Vector3 = ctx["my_pos"]
	var atk_dir: float = ctx["attack_dir_z"]
	var opp_goal_z: float = -52.5 if atk_dir < 0.0 else 52.5

	if ai.has_ball:
		if abs(my_pos.z - opp_goal_z) <= 18.0 and ctx["decision_ready"]:
			return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
		if ctx["nearest_opp_dist"] < 3.8 or ctx["decision_ready"]:
			var fwd = ctx.get("best_forward_pass", null)
			if fwd:
				return {"action": "pass", "target": fwd.global_transform.origin, "pass_target": fwd, "speed_mode": "dribble"}
		return {"action": "dribble", "target": Vector3(0.0, 0.8, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}

	if ctx["team_has_ball"]:
		var box_to_box = ctx["tactical_home"]
		box_to_box.z = clamp(box_to_box.z + atk_dir * 6.0, -40.0, 40.0)
		return {"action": "support", "target": box_to_box, "pass_target": null, "speed_mode": "move"}

	if ctx["is_presser"] or ctx["dist_to_ball"] <= 3.5:
		return {"action": "press", "target": ctx["chase_target"], "pass_target": null, "speed_mode": "sprint"}

	return {"action": "hold_line", "target": ctx["tactical_home"], "pass_target": null, "speed_mode": "move"}

# -------------------------------------------------------------------------
# 6. MEDIAPUNTA / ENGANCHE (CAM)
# -------------------------------------------------------------------------
static func _tree_cam(ai, ctx: Dictionary) -> Dictionary:
	var my_pos: Vector3 = ctx["my_pos"]
	var atk_dir: float = ctx["attack_dir_z"]
	var opp_goal_z: float = -52.5 if atk_dir < 0.0 else 52.5

	if ai.has_ball:
		if abs(my_pos.z - opp_goal_z) <= 18.5 and ctx["decision_ready"]:
			return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
		var st_target = ctx.get("best_box_target", null)
		if st_target and ctx["decision_ready"]:
			return {"action": "pass", "target": st_target.global_transform.origin, "pass_target": st_target, "speed_mode": "dribble"}
		return {"action": "dribble", "target": Vector3(0.0, 0.8, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}

	if ctx["team_has_ball"]:
		# Buscar bolsillo entre líneas detrás del delantero
		var pocket_z = clamp(ctx["ball_pos"].z + atk_dir * 8.0, -38.0, 38.0)
		var pocket_x = clamp(-ctx["ball_pos"].x * 0.35, -14.0, 14.0)
		return {"action": "support", "target": Vector3(pocket_x, 0.8, pocket_z), "pass_target": null, "speed_mode": "move"}

	if ctx["is_presser"] or ctx["dist_to_ball"] <= 3.5:
		return {"action": "press", "target": ctx["chase_target"], "pass_target": null, "speed_mode": "sprint"}

	return {"action": "hold_line", "target": ctx["tactical_home"], "pass_target": null, "speed_mode": "move"}

# -------------------------------------------------------------------------
# 7. EXTREMO (LW / RW)
# -------------------------------------------------------------------------
static func _tree_wing(ai, ctx: Dictionary) -> Dictionary:
	var my_pos: Vector3 = ctx["my_pos"]
	var atk_dir: float = ctx["attack_dir_z"]
	var opp_goal_z: float = -52.5 if atk_dir < 0.0 else 52.5

	if ai.has_ball:
		var dist_goal_z = abs(my_pos.z - opp_goal_z)
		if dist_goal_z <= 16.0 and abs(my_pos.x) <= 10.5 and ctx["decision_ready"]:
			return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
		if dist_goal_z <= 20.0 and abs(my_pos.x) > 10.5:
			var st_target = ctx.get("best_box_target", null)
			if st_target and ctx["decision_ready"]:
				return {"action": "lob_pass", "target": st_target.global_transform.origin, "pass_target": st_target, "speed_mode": "dribble"}
		# Desbordar por banda y luego cortar hacia el área
		var target_x: float = sign(my_pos.x) * 24.0 if dist_goal_z > 20.0 else 0.0
		return {"action": "dribble", "target": Vector3(target_x, 0.8, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}

	if ctx["team_has_ball"]:
		# Abrir el campo en todo el ancho (68m) y picar al espacio
		var wing_x: float = -28.0 if ai.tactical_slot == "LW" else 28.0
		var run_z: float = clamp(ctx["ball_pos"].z + atk_dir * 12.0, -45.0, 45.0)
		return {"action": "overlap", "target": Vector3(wing_x, 0.8, run_z), "pass_target": null, "speed_mode": "sprint"}

	if ctx["is_presser"] or ctx["dist_to_ball"] <= 3.5:
		return {"action": "press", "target": ctx["chase_target"], "pass_target": null, "speed_mode": "sprint"}

	return {"action": "hold_line", "target": ctx["tactical_home"], "pass_target": null, "speed_mode": "move"}

# -------------------------------------------------------------------------
# 8. DELANTERO CENTRO (ST / LST / RST)
# -------------------------------------------------------------------------
static func _tree_st(ai, ctx: Dictionary) -> Dictionary:
	var my_pos: Vector3 = ctx["my_pos"]
	var atk_dir: float = ctx["attack_dir_z"]
	var opp_goal_z: float = -52.5 if atk_dir < 0.0 else 52.5

	if ai.has_ball:
		if abs(my_pos.z - opp_goal_z) <= 20.0 and ctx["decision_ready"]:
			return {"action": "shoot", "target": Vector3(0.0, 0.5, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}
		if ctx["nearest_opp_dist"] < 2.6:
			var wing = ctx.get("best_forward_pass", null)
			if wing:
				return {"action": "pass", "target": wing.global_transform.origin, "pass_target": wing, "speed_mode": "dribble"}
		return {"action": "dribble", "target": Vector3(0.0, 0.8, opp_goal_z), "pass_target": null, "speed_mode": "dribble"}

	if ctx["team_has_ball"]:
		# Desmarque de ruptura en el área rival sin caer en fuera de juego
		var box_z: float = clamp(ctx["ball_pos"].z + atk_dir * 12.0, -45.0, 45.0)
		return {"action": "support", "target": Vector3(ai.home_position.x * 0.75, 0.8, box_z), "pass_target": null, "speed_mode": "sprint"}

	if ctx["is_presser"] or ctx["dist_to_ball"] <= 3.5:
		return {"action": "press", "target": ctx["chase_target"], "pass_target": null, "speed_mode": "sprint"}

	return {"action": "hold_line", "target": ctx["tactical_home"], "pass_target": null, "speed_mode": "move"}
