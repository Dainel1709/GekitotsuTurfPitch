extends SceneTree

# Test headless para validar la dinámica completa de ataque y defensa de la IA:
# 1. Clasificación de zonas y carriles del campo (own_box, defensive_third, middle_third, attacking_third, opp_box).
# 2. Decisiones CON balón según la zona (despeje/salida segura en área propia, progresión/cambio de banda en medio, centro en banda ofensiva, tiro/asistencia en área rival, sin pases a fuera de juego).
# 3. Dinámica SIN balón al ATACAR (continuidad durante pase en vuelo, desmarques habilitados/onside, diagonal al segundo palo del extremo lejano, apoyo de pivote en salida).
# 4. Dinámica SIN balón al DEFENDER (presión + cobertura escalonada goal-side, marcaje en zona defensiva, intercepción de pases, bloque compacto y referencia de contragolpe).

func _find_slot(nodes: Array, slot_name: String):
	for n in nodes:
		if "tactical_slot" in n and n.tactical_slot == slot_name:
			return n
	return null

func _reset_all(pitch: Node, ball: RigidBody) -> void:
	var ryu = get_nodes_in_group("player")[0]
	ryu.is_dribbling = false
	ryu.is_ball_controlled = false
	ryu.expecting_pass = false
	for grp in ["teammates", "opponents", "goalkeepers"]:
		for n in get_nodes_in_group(grp):
			if n.has_method("reset_position"):
				n.reset_position()
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO

func _init():
	print("==================================================")
	print("[TEST] Dinámica IA Ataque/Defensa con y sin Balón por Zona")
	print("==================================================")

	var TreeScript = load("res://scripts/TacticalDecisionTree.gd")
	assert(TreeScript != null, "TacticalDecisionTree.gd debe cargar")

	# --------------------------------------------------------------------------
	# PARTE 1: Clasificación de Zonas y Carriles
	# --------------------------------------------------------------------------
	print("\n--- 1. Verificando clasificación de zonas y carriles ---")
	# Aliado ataca hacia Norte (-Z, atk_dir = -1.0)
	assert(TreeScript.classify_zone(Vector3(0.0, 0.8, 42.0), -1.0) == "own_box", "Z=42 debe ser own_box para aliado")
	assert(TreeScript.classify_zone(Vector3(26.0, 0.8, 30.0), -1.0) == "defensive_third", "Z=30 banda debe ser defensive_third")
	assert(TreeScript.classify_zone(Vector3(0.0, 0.8, 0.0), -1.0) == "middle_third", "Z=0 debe ser middle_third")
	assert(TreeScript.classify_zone(Vector3(24.0, 0.8, -32.0), -1.0) == "attacking_third", "Z=-32 banda debe ser attacking_third")
	assert(TreeScript.classify_zone(Vector3(4.0, 0.8, -42.0), -1.0) == "opp_box", "Z=-42 centro debe ser opp_box")

	# Simetría para Rival (ataca hacia Sur +Z, atk_dir = +1.0)
	assert(TreeScript.classify_zone(Vector3(0.0, 0.8, -42.0), 1.0) == "own_box", "Z=-42 debe ser own_box para rival")
	assert(TreeScript.classify_zone(Vector3(0.0, 0.8, 42.0), 1.0) == "opp_box", "Z=+42 debe ser opp_box para rival")

	# Carriles
	assert(TreeScript.classify_lane(Vector3(-22.0, 0.8, 0.0)) == "left_wing")
	assert(TreeScript.classify_lane(Vector3(-11.0, 0.8, 0.0)) == "left_halfspace")
	assert(TreeScript.classify_lane(Vector3(0.0, 0.8, 0.0)) == "center")
	assert(TreeScript.classify_lane(Vector3(11.0, 0.8, 0.0)) == "right_halfspace")
	assert(TreeScript.classify_lane(Vector3(22.0, 0.8, 0.0)) == "right_wing")
	print("  -> Clasificación de zonas y carriles para ambos equipos: OK")

	# Instanciar escena completa
	var pitch_scene = load("res://scenes/FootballPitch.tscn")
	var pitch = pitch_scene.instance()
	root.add_child(pitch)

	var ball = pitch.get_node("FootballBall")
	var ryu = get_nodes_in_group("player")[0]
	var teammates = get_nodes_in_group("teammates")
	var opponents = get_nodes_in_group("opponents")

	var lcb = _find_slot(teammates, "LCB")
	var lb = _find_slot(teammates, "LB")
	var rb = _find_slot(teammates, "RB")
	var ldm = _find_slot(teammates, "LDM")
	var cam = _find_slot(teammates, "CAM")
	var lw = _find_slot(teammates, "LW")
	var rw = _find_slot(teammates, "RW")
	assert(lcb and lb and rb and ldm and cam and lw and rw, "Slots aliados 4-2-1-3 deben existir")

	# Mover porteros a posición real de juego para pruebas zonales
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)

	# --------------------------------------------------------------------------
	# PARTE 2: Decisiones CON BALÓN por Zona del Campo
	# --------------------------------------------------------------------------
	print("\n--- 2. Verificando decisiones CON balón según zona ---")

	# 2.1 Área propia bajo presión sin salida limpia -> DESPEJE seguro hacia banda
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	# Alejar todos los compañeros para forzar despeje
	for tm in teammates:
		tm.global_transform.origin = Vector3(0.0, 0.8, -35.0)
	ryu.global_transform.origin = Vector3(0.0, 0.8, -40.0)
	lcb.global_transform.origin = Vector3(-5.0, 0.8, 43.0)
	lcb.has_ball = true
	ball.global_transform.origin = Vector3(-5.0, 0.25, 42.5)
	opponents[0].global_transform.origin = Vector3(-5.0, 0.8, 40.5) # Presión directa a 2.5m
	var dec_own_box = lcb.evaluate_tactical_decision(true)
	assert(dec_own_box["action"] == "clear", "CB encerrado en own_box sin pase debe despejar ('clear'), actual: %s" % dec_own_box["action"])
	assert(dec_own_box["target"].x < lcb.global_transform.origin.x, "Despeje desde lado izquierdo debe ir hacia afuera (-X), no al centro")
	print("  -> own_box bajo presión sin apoyo -> clear hacia banda: OK")

	# 2.2 Lateral en tercio defensivo bajo presión intensa -> pase seguro o despeje (no regatear hacia el rival)
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	lb.global_transform.origin = Vector3(-24.0, 0.8, 28.0)
	lb.has_ball = true
	ball.global_transform.origin = Vector3(-24.0, 0.25, 27.5)
	ldm.global_transform.origin = Vector3(-14.0, 0.8, 20.0) # Apoyo libre
	opponents[0].global_transform.origin = Vector3(-23.0, 0.8, 26.2) # Presión intensa (<2.8m)
	opponents[1].global_transform.origin = Vector3(-22.0, 0.8, 29.0)
	var dec_fb_def = lb.evaluate_tactical_decision(true)
	assert(dec_fb_def["action"] in ["pass", "clear"], "LB en defensive_third bajo presión debe pasar o despejar, actual: %s" % dec_fb_def["action"])
	print("  -> defensive_third (LB) bajo presión -> %s: OK" % dec_fb_def["action"])

	# 2.3 Tercio ofensivo por banda (Extremo) con delantero en área -> CENTRO (lob_pass)
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	# Mantener defensas rivales detrás de Ryu para que Ryu esté habilitado
	opponents[1].global_transform.origin = Vector3(-4.0, 0.8, -46.0)
	opponents[2].global_transform.origin = Vector3(6.0, 0.8, -46.0)
	lw.global_transform.origin = Vector3(-24.0, 0.8, -39.0)
	lw.has_ball = true
	ball.global_transform.origin = Vector3(-24.0, 0.25, -39.2)
	ryu.global_transform.origin = Vector3(1.0, 0.8, -42.0) # Rematador habilitado en el área
	var dec_wing_cross = lw.evaluate_tactical_decision(true)
	assert(dec_wing_cross["action"] == "lob_pass", "LW en banda de tres cuartos con ST en área debe centrar ('lob_pass'), actual: %s" % dec_wing_cross["action"])
	print("  -> attacking_third banda (LW) con ST en área -> lob_pass (centro): OK")

	# 2.4 Área rival: CAM con tiro limpio -> SHOOT; y bloqueado con compañero libre -> PASS
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	cam.global_transform.origin = Vector3(0.0, 0.8, -41.0)
	cam.has_ball = true
	ball.global_transform.origin = Vector3(0.0, 0.25, -41.2)
	var dec_cam_shoot = cam.evaluate_tactical_decision(true)
	assert(dec_cam_shoot["action"] == "shoot", "CAM libre en opp_box debe disparar, actual: %s" % dec_cam_shoot["action"])

	# Ahora colocar un defensor rival bloqueando justo frente al CAM y a Ryu libre al costado (onside)
	opponents[1].global_transform.origin = Vector3(0.0, 0.8, -43.0) # Bloquea cono de tiro a 2m
	opponents[2].global_transform.origin = Vector3(8.0, 0.8, -45.0) # Habilita a Ryu
	ryu.global_transform.origin = Vector3(6.5, 0.8, -40.5) # Libre para pase de la muerte
	var dec_cam_square = cam.evaluate_tactical_decision(true)
	assert(dec_cam_square["action"] == "pass", "CAM bloqueado de frente con compañero libre en área debe dar pase ('pass'), actual: %s" % dec_cam_square["action"])
	print("  -> opp_box tiro limpio -> shoot | tiro bloqueado -> pass de la muerte: OK")

	# 2.5 Selección de pase NO debe pasar a compañero en fuera de juego
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	# Línea defensiva rival en Z = -20
	for i in range(opponents.size()):
		opponents[i].global_transform.origin = Vector3(-18.0 + i * 4.0, 0.8, -20.0)
	ldm.global_transform.origin = Vector3(0.0, 0.8, -5.0)
	ldm.has_ball = true
	ball.global_transform.origin = Vector3(0.0, 0.25, -5.0)
	# Ryu adelantado en fuera de juego claro (Z = -35 < -20)
	ryu.global_transform.origin = Vector3(0.0, 0.8, -35.0)
	var pass_opts = ldm._find_best_pass_options(-1.0, ball.global_transform.origin, -20.0, "middle_third")
	assert(pass_opts["forward"] != ryu and pass_opts["box"] != ryu, "La IA nunca debe elegir un objetivo en fuera de juego claro")
	print("  -> Filtro anti-offside en selección de pases: OK")

	# --------------------------------------------------------------------------
	# PARTE 3: Dinámica SIN BALÓN al ATACAR (Continuidad, Onside, Segundo Palo)
	# --------------------------------------------------------------------------
	print("\n--- 3. Verificando dinámica SIN balón al ATACAR ---")

	# 3.1 Continuidad durante pase en vuelo (carrier == null, expecting_pass == true)
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	ball.global_transform.origin = Vector3(16.0, 0.25, -24.0)
	ball.linear_velocity = Vector3(0.0, 0.0, -10.0)
	rw.expecting_pass = true
	rw.pass_receive_timer = 1.8
	var ctx_flight = lw._build_tactical_context(true)
	assert(ctx_flight["possession_phase"] == "team_attack" and ctx_flight["team_has_ball"] == true, "Durante pase en vuelo a compañero, el equipo debe seguir en fase 'team_attack'")
	print("  -> Continuidad ofensiva durante pase en vuelo (sin repliegue prematuro): OK")

	# 3.2 Diagonal al segundo palo del extremo del lado débil (balón en banda derecha ofensiva -> LW corta adentro)
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	for i in range(opponents.size()):
		opponents[i].global_transform.origin = Vector3(-16.0 + i * 3.5, 0.8, -32.0)
	rw.global_transform.origin = Vector3(24.0, 0.8, -30.0)
	rw.has_ball = true
	ball.global_transform.origin = Vector3(24.0, 0.25, -30.0)
	lw.global_transform.origin = Vector3(-24.0, 0.8, -22.0)
	var dec_lw_cut = lw.evaluate_tactical_decision(true)
	assert(dec_lw_cut["action"] == "overlap", "LW del lado débil debe atacar el área ('overlap'), actual: %s" % dec_lw_cut["action"])
	assert(abs(dec_lw_cut["target"].x) < 14.0, "LW del lado débil debe cortar hacia el segundo palo (|X| < 14), actual X=%.1f" % dec_lw_cut["target"].x)
	assert(dec_lw_cut["target"].z >= -31.5, "El desmarque del LW debe mantenerse habilitado respecto a la línea defensiva (-32), actual Z=%.1f" % dec_lw_cut["target"].z)
	print("  -> Diagonal al segundo palo del extremo débil y respeto de línea de offside: OK")

	# 3.3 Salida desde atrás: CDM se ofrece por delante del balón (no detrás hacia meta propia)
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	lcb.global_transform.origin = Vector3(-8.0, 0.8, 40.0)
	lcb.has_ball = true
	ball.global_transform.origin = Vector3(-8.0, 0.25, 40.0)
	var dec_cdm_build = ldm.evaluate_tactical_decision(true)
	assert(dec_cdm_build["action"] == "support", "CDM debe apoyar en salida")
	assert(dec_cdm_build["target"].z < ball.global_transform.origin.z, "CDM en salida debe ofrecerse por delante del balón (Z < 40), actual Z=%.1f" % dec_cdm_build["target"].z)
	print("  -> Apoyo del CDM por delante del balón en salida desde own_box: OK")

	# --------------------------------------------------------------------------
	# PARTE 4: Dinámica SIN BALÓN al DEFENDER (Presión + Cobertura + Intercepción + Contragolpe)
	# --------------------------------------------------------------------------
	print("\n--- 4. Verificando dinámica SIN balón al DEFENDER ---")

	# 4.1 Presión primaria (1er defensor) + Cobertura escalonada goal-side (2do defensor)
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	var rival_st = _find_slot(opponents, "LST")
	if not rival_st:
		rival_st = opponents[8]
	rival_st.global_transform.origin = Vector3(0.0, 0.8, 22.0)
	rival_st.has_ball = true
	ball.global_transform.origin = Vector3(0.0, 0.25, 22.0)

	# Posicionar a LDM como 1er defensor (a 5m) y a LCB como 2do defensor (a 9m) y alejar al resto
	for tm in teammates:
		tm.global_transform.origin = Vector3(26.0, 0.8, -10.0)
	ryu.global_transform.origin = Vector3(0.0, 0.8, -18.0)
	ldm.global_transform.origin = Vector3(0.0, 0.8, 27.0)
	lcb.global_transform.origin = Vector3(-2.0, 0.8, 31.0)

	var dec_first = ldm.evaluate_tactical_decision(true)
	var dec_second = lcb.evaluate_tactical_decision(true)
	assert(dec_first["action"] == "press", "El defensor más cercano debe presionar ('press'), actual: %s" % dec_first["action"])
	assert(dec_second["action"] == "cover", "El segundo defensor debe hacer cobertura escalonada ('cover'), actual: %s" % dec_second["action"])
	assert(dec_second["target"].z > rival_st.global_transform.origin.z, "La cobertura debe ubicarse goal-side (entre portador y portería propia Z > 22), actual Z=%.1f" % dec_second["target"].z)
	print("  -> Presión primaria (LDM) + Cobertura goal-side escalonada (LCB): OK")

	# 4.2 Intercepción de pase rival en vuelo
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	var rules = get_nodes_in_group("match_rules")[0]
	rules.last_touch_team = -1 # Rival acaba de pasar
	ball.global_transform.origin = Vector3(0.0, 0.25, 0.0)
	ball.linear_velocity = Vector3(0.0, 0.0, 14.0) # Pase rival hacia Sur (+Z)
	# Alejar otros aliados y colocar a LDM cerca de la trayectoria del pase
	for tm in teammates:
		tm.global_transform.origin = Vector3(-28.0, 0.8, 30.0)
	ryu.global_transform.origin = Vector3(-25.0, 0.8, -20.0)
	ldm.global_transform.origin = Vector3(2.0, 0.8, 7.0)
	opponents[0].expecting_pass = true
	var dec_intercept = ldm.evaluate_tactical_decision(true)
	assert(dec_intercept["action"] == "intercept", "Defensor en la línea de un pase rival debe interceptar ('intercept'), actual: %s" % dec_intercept["action"])
	print("  -> Intercepción activa de pase rival en trayectoria: OK")

	# 4.3 Contragolpe: delantero rival (o aliado) no baja hasta su propia área cuando su equipo defiende en own_box
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	# Aliado tiene el balón en el área rival (Z = -42 -> own_box para el rival)
	cam.global_transform.origin = Vector3(0.0, 0.8, -42.0)
	cam.has_ball = true
	ball.global_transform.origin = Vector3(0.0, 0.25, -42.0)
	# Asegurar que los defensas rivales están más cerca del balón que rival_st
	for i in range(4):
		opponents[i].global_transform.origin = Vector3(-6.0 + i * 4.0, 0.8, -40.0)
	rival_st.global_transform.origin = Vector3(0.0, 0.8, -10.0)
	var dec_st_counter = rival_st.evaluate_tactical_decision(true)
	assert(dec_st_counter["action"] == "hold_line", "Delantero rival debe mantener referencia de contraataque ('hold_line')")
	assert(dec_st_counter["target"].z > -15.0, "Delantero rival no debe meterse en su área propia (Z > -15), actual Z=%.1f" % dec_st_counter["target"].z)
	print("  -> Referencia de contragolpe para delanteros al defender en área propia: OK")

	# 4.4 Jugador expulsado NO bloquea el ranking de presión
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	ldm.send_off()
	ball.global_transform.origin = ldm.global_transform.origin + Vector3(0.2, -0.5, 0.0)
	for tm in teammates:
		if tm != ldm and tm != lb:
			tm.global_transform.origin = Vector3(25.0, 0.8, 35.0)
	ryu.global_transform.origin = Vector3(25.0, 0.8, 35.0)
	lb.global_transform.origin = ldm.global_transform.origin + Vector3(3.0, 0.0, 0.0)
	assert(lb._get_press_rank(ball.global_transform.origin) == 0, "Jugador expulsado no debe contar como más cercano al balón")
	print("  -> Exclusión de expulsados en ranking de presión: OK")

	# 4.5 Marcaje defensivo goal-side (action == "mark") cuando un rival entra en nuestra zona
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	var rcb = _find_slot(teammates, "RCB")
	var rdm = _find_slot(teammates, "RDM")
	# Portador rival en banda izquierda de nuestro tercio defensivo
	opponents[8].global_transform.origin = Vector3(-22.0, 0.8, 28.0)
	opponents[8].has_ball = true
	ball.global_transform.origin = Vector3(-22.0, 0.25, 28.0)
	# LB presiona, LDM cubre, y un atacante rival se desmarca en el centro del área cerca de RCB
	lb.global_transform.origin = Vector3(-21.0, 0.8, 31.0)
	ldm.global_transform.origin = Vector3(-16.0, 0.8, 32.0)
	lcb.global_transform.origin = Vector3(-9.0, 0.8, 36.0)
	rcb.global_transform.origin = Vector3(8.0, 0.8, 36.0)
	rdm.global_transform.origin = Vector3(12.0, 0.8, 22.0)
	opponents[9].global_transform.origin = Vector3(6.0, 0.8, 33.0) # Atacante peligroso cerca de RCB
	var dec_mark = rcb.evaluate_tactical_decision(true)
	assert(dec_mark["action"] == "mark", "Defensor no presionador con atacante peligroso cerca debe marcar ('mark'), actual: %s" % dec_mark["action"])
	assert(dec_mark["target"].z > opponents[9].global_transform.origin.z, "Marcaje debe quedar goal-side (Z > atacante)")
	print("  -> Marcaje defensivo goal-side sobre atacante peligroso: OK")

	# 4.6 Cambio de orientación (best_switch_pass) y regate evasivo (dribble_space_target)
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	ldm.global_transform.origin = Vector3(-14.0, 0.8, 2.0)
	ldm.has_ball = true
	ball.global_transform.origin = Vector3(-14.0, 0.25, 2.0)
	# Bloquear lado izquierdo con rivales y dejar a RW completamente abierto en derecha
	for tm in teammates:
		if tm != ldm and tm != rw:
			tm.global_transform.origin = Vector3(-28.0, 0.8, 36.0)
	ryu.global_transform.origin = Vector3(-28.0, 0.8, 36.0)
	rw.global_transform.origin = Vector3(22.0, 0.8, -6.0)
	opponents[0].global_transform.origin = Vector3(-13.5, 0.8, -1.5) # Justo delante de LDM
	for i in range(1, opponents.size()):
		opponents[i].global_transform.origin = Vector3(-20.0, 0.8, -18.0 - i)
	var ctx_switch = ldm._build_tactical_context(true)
	assert(ctx_switch["best_switch_pass"] == rw, "Debe detectar cambio de orientación hacia RW abierto en banda contraria")
	assert(abs(ctx_switch["dribble_space_target"].x - ldm.global_transform.origin.x) > 0.5, "El regate evasivo debe desviarse lateralmente del defensor frontal")
	print("  -> Cambio de orientación y desvío evasivo al conducir: OK")

	# 4.7 Simulación multi-frame de física (20 ticks) sin errores ni salidas de límites
	_reset_all(pitch, ball)
	for gk in get_nodes_in_group("goalkeepers"):
		gk.global_transform.origin = Vector3(0.0, 0.8, 50.2 if gk.is_player_team else -50.2)
	ball.global_transform.origin = Vector3(0.0, 0.25, 0.0)
	for _step in range(20):
		for grp in ["teammates", "opponents", "goalkeepers"]:
			for n in get_nodes_in_group(grp):
				n._physics_process(0.05)
	for grp in ["teammates", "opponents"]:
		for n in get_nodes_in_group(grp):
			var p = n.global_transform.origin
			assert(not is_nan(p.x) and not is_nan(p.z), "Posición IA no debe ser NaN tras simulación")
			assert(abs(p.x) <= 34.5 and abs(p.z) <= 53.0, "IA debe mantenerse dentro de los límites del campo")
	print("  -> Simulación multi-frame de los 22 actores sin errores ni desbordes: OK")

	print("\n==================================================")
	print("TODOS LOS TESTS DE DINÁMICA IA POR ZONAS PASARON OK")
	print("==================================================")
	quit(0)
