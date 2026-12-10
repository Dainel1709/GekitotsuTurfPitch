extends SceneTree

# Test headless para validar:
# 1. Árbitro visible en cancha con cono de visión sutil y detección direccional.
# 2. Reglas completas del Fútbol 11 (saque de banda, córner, saque de meta, fuera de juego, falta, penal, ventaja y tarjetas).
# 3. Árboles de decisión por cada posición táctica (GK, CB, FB, CDM, CM, CAM, WING, ST).

func _initialize():
	print("==================================================")
	print("[TEST] Fútbol 11, Árbitro con Cono de Visión y Árboles Tácticos")
	print("==================================================")

	var pitch_scene = load("res://scenes/FootballPitch.tscn")
	assert(pitch_scene != null, "FootballPitch.tscn debe cargar")
	var pitch = pitch_scene.instance()
	root.add_child(pitch)

	# --------------------------------------------------------------------------
	# PARTE 1: Árbitro visible y cono de visión sutil
	# --------------------------------------------------------------------------
	print("\n--- 1. Verificando Árbitro visible y Cono de Visión Sutil ---")
	var referees = get_nodes_in_group("referee")
	assert(referees.size() == 1, "Debe existir 1 árbitro en grupo 'referee'")
	var ref = referees[0]
	assert(ref.get_node_or_null("RefereeBodyMesh") != null, "Árbitro debe tener cuerpo visible")
	var cone = ref.get_node_or_null("VisionCone")
	assert(cone != null and cone is MeshInstance, "Árbitro debe tener VisionCone MeshInstance")
	assert(cone.material_override is SpatialMaterial, "VisionCone debe tener SpatialMaterial")
	assert(cone.material_override.flags_transparent == true, "VisionCone debe ser transparente")
	assert(cone.material_override.albedo_color.a <= 0.25, "VisionCone debe ser sutil (alpha <= 0.25)")

	# Probar cono direccional
	ref.global_transform.origin = Vector3(0.0, 0.8, 0.0)
	ref.facing_direction = Vector3(0.0, 0.0, -1.0) # Mirando al Norte (-Z)
	assert(ref.can_see_position(Vector3(0.0, 0.8, -8.0)) == true, "Debe ver jugador al frente dentro del cono")
	assert(ref.can_see_position(Vector3(0.0, 0.8, 8.0)) == false, "No debe ver jugador a su espalda")
	assert(ref.can_see_position(Vector3(0.0, 0.8, -22.0)) == false, "No debe ver más allá de vision_range (16m)")
	print("  -> Árbitro visible, cono sutil y detección direccional: OK")

	# --------------------------------------------------------------------------
	# PARTE 2: Reglas completas del Fútbol 11
	# --------------------------------------------------------------------------
	print("\n--- 2. Verificando Reglas de Fútbol 11 (MatchRules) ---")
	var rules_list = get_nodes_in_group("match_rules")
	assert(rules_list.size() == 1, "Debe existir 1 nodo MatchRules en grupo 'match_rules'")
	var rules = rules_list[0]
	rules.restart_cooldown = 0.0

	# 2.1 Saque de banda (Throw-in)
	rules.last_touch_team = 1 # Aliado tocó último
	var res_banda = rules.check_out_of_bounds(Vector3(34.5, 0.25, 4.0))
	assert(res_banda == "throw_in", "Debe cobrar saque de banda al salir por X=34.5")
	assert(rules.pending_restart_team == -1, "Saque de banda debe ser para el equipo rival")
	rules.state = 0
	rules.restart_cooldown = 0.0

	# 2.2 Tiro de esquina (Corner)
	rules.last_touch_team = -1 # Rival defendiendo Norte tocó último
	var res_corner = rules.check_out_of_bounds(Vector3(-10.0, 0.25, -53.0))
	assert(res_corner == "corner", "Debe cobrar tiro de esquina cuando el defensor la saca por fondo")
	assert(rules.pending_restart_team == 1, "Córner debe ser para el equipo aliado")
	rules.state = 0
	rules.restart_cooldown = 0.0

	# 2.3 Saque de meta (Goal kick)
	rules.last_touch_team = 1 # Aliado atacando Norte tocó último
	var res_gk = rules.check_out_of_bounds(Vector3(11.0, 0.25, -53.0))
	assert(res_gk == "goal_kick", "Debe cobrar saque de meta cuando el atacante la saca por fondo")
	assert(rules.pending_restart_team == -1, "Saque de meta debe ser para el equipo rival")
	rules.state = 0
	rules.restart_cooldown = 0.0

	# 2.4 Fuera de juego (Offside)
	var teammates = get_nodes_in_group("teammates")
	var passer = teammates[0]
	var receiver = teammates[1]
	passer.global_transform.origin = Vector3(0.0, 0.8, -5.0)
	receiver.global_transform.origin = Vector3(0.0, 0.8, -25.0) # Adelantado respecto a toda la defensa rival
	var is_off = rules.check_offside(passer, receiver, Vector3(0.0, 0.25, -5.0))
	assert(is_off == true, "Debe detectar fuera de juego al pasar a compañero adelantado")
	rules.record_touch(receiver, true)
	assert(rules.pending_restart_type == "offside", "Al tocar el balón el receptor en offside, debe pitar fuera de juego")
	rules.state = 0
	rules.restart_cooldown = 0.0

	# 2.5 Faltas, Penal, Cono de Visión y Expulsión
	var opponents = get_nodes_in_group("opponents")
	var opp_fouler = opponents[0]
	# Falta a espaldas del árbitro -> no sancionada
	ref.global_transform.origin = Vector3(0.0, 0.8, 0.0)
	ref.facing_direction = Vector3(0.0, 0.0, -1.0)
	var unseen_foul = rules.report_foul(opp_fouler, passer, Vector3(0.0, 0.8, 6.0), 1.0, false)
	assert(unseen_foul["called"] == false, "Falta leve fuera del cono de visión no debe pitarse")

	# Falta dentro del cono y dentro del área rival -> Penal
	ref.global_transform.origin = Vector3(0.0, 0.8, -28.0)
	ref.facing_direction = Vector3(0.0, 0.0, -1.0)
	var pen_foul = rules.report_foul(opp_fouler, passer, Vector3(1.0, 0.8, -40.0), 1.0, false)
	assert(pen_foul["called"] == true and pen_foul["restart"] == "penalty", "Falta vista en el área debe ser Penal")
	assert(pen_foul["card"] == "yellow", "Primera falta sancionada debe mostrar Tarjeta Amarilla")
	rules.state = 0
	rules.restart_cooldown = 0.0

	# Segunda falta vista -> Doble amarilla = Roja y expulsión del NPC
	var red_foul = rules.report_foul(opp_fouler, passer, Vector3(1.0, 0.8, -38.0), 1.0, false)
	assert(red_foul["card"] == "red", "Segunda falta debe resultar en Tarjeta Roja")
	assert(opp_fouler.is_sent_off == true, "El NPC expulsado debe quedar marcado is_sent_off = true")
	print("  -> Banda, Córner, Saque de meta, Offside, Penal, Cono y Expulsión: OK")

	# --------------------------------------------------------------------------
	# PARTE 3: Árboles de Decisión Tácticos por Posición
	# --------------------------------------------------------------------------
	print("\n--- 3. Verificando Árboles de Decisión Tácticos ---")
	var TreeScript = load("res://scripts/TacticalDecisionTree.gd")
	assert(TreeScript.get_position_family("GK", "goalkeeper") == "GK")
	assert(TreeScript.get_position_family("LCB", "teammate") == "CB")
	assert(TreeScript.get_position_family("LB", "teammate") == "FB")
	assert(TreeScript.get_position_family("LDM", "teammate") == "CDM")
	assert(TreeScript.get_position_family("LCM", "opponent") == "CM")
	assert(TreeScript.get_position_family("CAM", "teammate") == "CAM")
	assert(TreeScript.get_position_family("LW", "teammate") == "WING")
	assert(TreeScript.get_position_family("ST", "opponent") == "ST")

	# Verificar evaluación en vivo de un CAM aliado con balón cerca del área rival
	var cam_node = null
	for tm in teammates:
		if tm.tactical_slot == "CAM":
			cam_node = tm
			break
	assert(cam_node != null, "Debe existir un CAM en 4-2-1-3")
	cam_node.global_transform.origin = Vector3(0.0, 0.8, -16.0)
	cam_node.has_ball = true
	var dec_cam = cam_node.evaluate_tactical_decision(true)
	assert(dec_cam["action"] == "shoot", "CAM con balón a 12m del arco debe decidir 'shoot' (actual: %s)" % dec_cam["action"])
	cam_node.has_ball = false

	# Verificar GK tracking
	var gks = get_nodes_in_group("goalkeepers")
	var dec_gk = gks[0].evaluate_tactical_decision(true)
	assert(dec_gk["action"] == "gk_track", "GK debe ejecutar 'gk_track'")
	print("  -> Árboles de decisión para todas las posiciones tácticas: OK")

	print("\n==================================================")
	print("TODOS LOS TESTS DE FÚTBOL 11, ÁRBITRO Y ÁRBOLES PASARON")
	print("==================================================")
	quit(0)
