extends SceneTree

# Test headless para validar:
# 1. Sensibilidad de carga al dar pases (corto y al hueco) igual que con el chute.
# 2. Selección inteligente de receptor asistido según carga (cercano vs lejano) y línea limpia.
# 3. Actualización de la barra HUD para PASE, HUECO, CENTRO y TIRO.
# 4. Mejoras de toma de decisiones tácticas de la IA (through_pass, pase de la muerte, pasillo libre y anti-ping-pong).

func _make_ai(ai_script, role_name: String, player_team: bool, slot_name: String, pos: Vector3, ball: RigidBody):
	var n = KinematicBody.new()
	n.set_script(ai_script)
	n.role = role_name
	n.is_player_team = player_team
	n.tactical_slot = slot_name
	root.add_child(n)
	n.global_transform.origin = pos
	n.home_position = pos
	n.ball_ref = ball
	return n

func _init():
	print("==================================================")
	print("[TEST] Sensibilidad de Pases y Toma de Decisiones")
	print("==================================================")

	var player_script = load("res://scripts/Player.gd")
	var ai_script = load("res://scripts/FootballAI.gd")
	var ball_script = load("res://scripts/FootballBall.gd")
	var hud_script = load("res://scripts/PitchHUD.gd")
	assert(player_script != null and ai_script != null and ball_script != null and hud_script != null, "Scripts base deben cargar")

	var ball = RigidBody.new()
	ball.set_script(ball_script)
	ball.add_to_group("ball")
	root.add_child(ball)

	var player = KinematicBody.new()
	player.set_script(player_script)
	root.add_child(player)
	player.ball_ref = ball
	player.global_transform.origin = Vector3(0.0, 0.8, 0.0)
	player.facing_direction = Vector3(0.0, 0.0, -1.0)
	player.velocity = Vector3.ZERO
	player.apply_rpg_stats(0, 0)

	# ------------------------------------------------------------------
	# 1. Sensibilidad de pase corto en modo manual (tap vs mantener)
	# ------------------------------------------------------------------
	print("\n--- 1. Sensibilidad de pase corto (tap vs mantener) ---")
	player.manual_aim_mode = true
	player.is_ball_in_kick_area = true
	ball.global_transform.origin = Vector3(0.0, 0.25, -0.8)
	player.kick_cooldown = 0.0
	player._execute_short_pass(0.05)
	var tap_short_spd: float = Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()

	ball.global_transform.origin = Vector3(0.0, 0.25, -0.8)
	player.kick_cooldown = 0.0
	player._execute_short_pass(0.95)
	var hold_short_spd: float = Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()
	assert(hold_short_spd > tap_short_spd + 7.0, "Mantener pase corto debe dar mucha más potencia que tap (%.1f vs %.1f)" % [hold_short_spd, tap_short_spd])
	print("  -> Pase corto manual: tap=%.1f m/s | hold=%.1f m/s OK" % [tap_short_spd, hold_short_spd])

	# ------------------------------------------------------------------
	# 2. Selección dinámica de compañero cercano vs lejano según carga
	# ------------------------------------------------------------------
	print("\n--- 2. Selección dinámica cercano vs lejano según carga ---")
	player.manual_aim_mode = false
	var mate_near = _make_ai(ai_script, "teammate", true, "CM", Vector3(0.5, 0.8, -8.5), ball)
	var mate_far = _make_ai(ai_script, "teammate", true, "ST", Vector3(0.5, 0.8, -26.5), ball)

	var cand_tap: Dictionary = player._find_assisted_teammate(Vector3(0.0, 0.0, -1.0), 0.05, "short")
	var cand_hold: Dictionary = player._find_assisted_teammate(Vector3(0.0, 0.0, -1.0), 0.95, "short")
	assert(cand_tap.get("node", null) == mate_near, "Tap corto debe elegir al compañero cercano (8.5m)")
	assert(cand_hold.get("node", null) == mate_far, "Mantener pulsado pase debe elegir al compañero lejano (26.5m)")

	ball.global_transform.origin = Vector3(0.0, 0.25, -0.8)
	player.kick_cooldown = 0.0
	player._execute_short_pass(0.05)
	var assisted_tap_spd: float = Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()

	ball.global_transform.origin = Vector3(0.0, 0.25, -0.8)
	player.kick_cooldown = 0.0
	player._execute_short_pass(0.95)
	var assisted_hold_spd: float = Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()
	assert(assisted_hold_spd > assisted_tap_spd + 5.0, "Pase asistido cargado al lejano debe ser más rápido (%.1f vs %.1f)" % [assisted_hold_spd, assisted_tap_spd])
	print("  -> Selector asistido: tap->cercano (%.1f m/s) | hold->lejano (%.1f m/s) OK" % [assisted_tap_spd, assisted_hold_spd])

	# ------------------------------------------------------------------
	# 3. Sensibilidad de pase al hueco (tap vs mantener)
	# ------------------------------------------------------------------
	print("\n--- 3. Sensibilidad de pase al hueco (tap vs mantener) ---")
	player.manual_aim_mode = true
	ball.global_transform.origin = Vector3(0.0, 0.25, -0.8)
	player.kick_cooldown = 0.0
	player._execute_through_pass(0.05)
	var tap_through_spd: float = Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()

	ball.global_transform.origin = Vector3(0.0, 0.25, -0.8)
	player.kick_cooldown = 0.0
	player._execute_through_pass(0.95)
	var hold_through_spd: float = Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()
	assert(hold_through_spd > tap_through_spd + 7.0, "Mantener pase al hueco debe dar más potencia que tap (%.1f vs %.1f)" % [hold_through_spd, tap_through_spd])
	print("  -> Pase al hueco: tap=%.1f m/s | hold=%.1f m/s OK" % [tap_through_spd, hold_through_spd])

	# ------------------------------------------------------------------
	# 4. Preferencia de línea limpia en pase asistido
	# ------------------------------------------------------------------
	print("\n--- 4. Preferencia por compañero con línea limpia ---")
	player.manual_aim_mode = false
	mate_near.global_transform.origin = Vector3(-3.0, 0.8, -11.0) # Izquierda (será tapado)
	mate_far.global_transform.origin = Vector3(3.0, 0.8, -11.0)   # Derecha (libre)
	var opp_blocker = _make_ai(ai_script, "opponent", false, "CDM", Vector3(-1.6, 0.8, -6.0), ball)

	var cand_open: Dictionary = player._find_assisted_teammate(Vector3(0.0, 0.0, -1.0), 0.15, "short")
	assert(cand_open.get("node", null) == mate_far, "Debe preferir al compañero con línea de pase despejada sobre el tapado")
	print("  -> Elección de línea limpia evitando rival interceptor: OK")

	# ------------------------------------------------------------------
	# 5. Barra de carga en PitchHUD para PASE / HUECO / CENTRO / TIRO
	# ------------------------------------------------------------------
	print("\n--- 5. Barra HUD dinámica para PASE / HUECO / CENTRO / TIRO ---")
	var hud = CanvasLayer.new()
	hud.set_script(hud_script)
	var hud_ctrl = Control.new()
	hud_ctrl.name = "HUDControl"
	hud.add_child(hud_ctrl)
	root.add_child(hud)
	var bar = ProgressBar.new()
	var lbl_val = Label.new()
	var lbl_title = Label.new()
	hud.shot_bar = bar
	hud.shot_val_lbl = lbl_val
	hud.shot_title_lbl = lbl_title

	player.is_charging_pass = true
	player.pass_charge = 0.60
	hud._process(0.016)
	assert(lbl_title.text == "PASE", "Título HUD debe ser PASE al cargar pase corto (actual: %s)" % lbl_title.text)
	assert(abs(bar.value - 60.0) < 0.5, "Barra HUD debe marcar 60%% al cargar pase")

	player.is_charging_pass = false
	player.pass_charge = 0.0
	player.is_charging_through = true
	player.through_charge = 0.80
	hud._process(0.016)
	assert(lbl_title.text == "HUECO", "Título HUD debe ser HUECO al cargar pase al hueco (actual: %s)" % lbl_title.text)
	assert(abs(bar.value - 80.0) < 0.5, "Barra HUD debe marcar 80%% al cargar pase al hueco")

	player.is_charging_through = false
	player.through_charge = 0.0
	player.is_charging_lob = true
	player.lob_charge = 0.50
	hud._process(0.016)
	assert(lbl_title.text == "CENTRO", "Título HUD debe ser CENTRO al cargar centro (actual: %s)" % lbl_title.text)

	player.is_charging_lob = false
	player.lob_charge = 0.0
	player.is_charging = true
	player.shot_charge = 0.90
	hud._process(0.016)
	assert(lbl_title.text == "TIRO", "Título HUD debe ser TIRO al cargar disparo (actual: %s)" % lbl_title.text)
	player.is_charging = false
	player.shot_charge = 0.0
	print("  -> Barra HUD dinámica (PASE / HUECO / CENTRO / TIRO): OK")

	# ------------------------------------------------------------------
	# 6. Toma de decisiones IA: Pase de la muerte (Extra Pass) en área rival
	# ------------------------------------------------------------------
	print("\n--- 6. IA: Pase de la muerte cuando compañero tiene mejor remate ---")
	var opp_gk = _make_ai(ai_script, "goalkeeper", false, "GK", Vector3(0.0, 0.8, -50.2), ball)
	var opp_cb = _make_ai(ai_script, "opponent", false, "LCB", Vector3(10.0, 0.8, -46.5), ball)
	opp_blocker.global_transform.origin = Vector3(-14.0, 0.8, -47.0)

	# Extremo en ángulo cerrado (X=13, Z=-43) con delantero libre en el punto penal (X=0, Z=-43)
	mate_near.tactical_slot = "RW"
	mate_near.global_transform.origin = Vector3(13.0, 0.8, -43.0)
	mate_near.has_ball = true
	mate_near.ball_hold_time = 0.5
	ball.global_transform.origin = Vector3(13.0, 0.25, -43.0)

	mate_far.tactical_slot = "ST"
	mate_far.global_transform.origin = Vector3(0.0, 0.8, -42.5)
	player.global_transform.origin = Vector3(-20.0, 0.8, 10.0) # Alejar a Ryu

	var dec_extra = mate_near.evaluate_tactical_decision(true)
	assert(dec_extra["action"] == "pass" and dec_extra["pass_target"] == mate_far, "RW en ángulo cerrado debe dar pase de la muerte al ST libre (actual: %s)" % dec_extra["action"])
	print("  -> Extra pass / pase de la muerte en área rival: OK")

	# ------------------------------------------------------------------
	# 7. IA: Pase filtrado al hueco (through_pass) en mediocampo/ataque
	# ------------------------------------------------------------------
	print("\n--- 7. IA: Pase filtrado al hueco (through_pass) ---")
	mate_near.tactical_slot = "CAM"
	mate_near.global_transform.origin = Vector3(0.0, 0.8, -8.0)
	mate_near.has_ball = true
	mate_near.ball_hold_time = 0.6
	ball.global_transform.origin = Vector3(0.0, 0.25, -8.0)

	# Delantero corriendo hacia adelante con espacio detrás de la defensa
	mate_far.tactical_slot = "ST"
	mate_far.global_transform.origin = Vector3(2.0, 0.8, -22.0)
	mate_far.velocity = Vector3(0.0, 0.0, -6.5)

	# Defensores rivales habilitando al delantero pero dejando espacio a su espalda
	opp_cb.global_transform.origin = Vector3(-8.0, 0.8, -24.0)
	opp_blocker.global_transform.origin = Vector3(12.0, 0.8, -24.0)

	var dec_through = mate_near.evaluate_tactical_decision(true)
	assert(dec_through["action"] == "through_pass" and dec_through["pass_target"] == mate_far, "CAM debe filtrar pase al hueco ('through_pass') al ST desmarcado (actual: %s)" % dec_through["action"])
	print("  -> Filtración de pase al hueco (through_pass): OK")

	# ------------------------------------------------------------------
	# 8. IA: Conducir en pasillo abierto vs pasar cuando cierran el paso + anti-ping-pong
	# ------------------------------------------------------------------
	print("\n--- 8. IA: Conducción en pasillo abierto y anti-ping-pong ---")
	var mate_side = _make_ai(ai_script, "teammate", true, "LCM", Vector3(-11.0, 0.8, 4.0), ball)
	var mate_alt = _make_ai(ai_script, "teammate", true, "RCM", Vector3(11.0, 0.8, 4.0), ball)

	mate_near.tactical_slot = "CM"
	mate_near.global_transform.origin = Vector3(0.0, 0.8, 5.0)
	mate_near.has_ball = true
	mate_near.ball_hold_time = 0.5
	ball.global_transform.origin = Vector3(0.0, 0.25, 5.0)

	# Alejar delanteros y rivales -> pasillo completamente despejado
	mate_far.global_transform.origin = Vector3(-28.0, 0.8, -38.0)
	mate_far.velocity = Vector3.ZERO
	opp_cb.global_transform.origin = Vector3(-18.0, 0.8, -28.0)
	opp_blocker.global_transform.origin = Vector3(18.0, 0.8, -28.0)

	var dec_carry = mate_near.evaluate_tactical_decision(true)
	assert(dec_carry["action"] == "dribble", "CM con pasillo frontal libre debe conducir ('dribble'), actual: %s" % dec_carry["action"])

	# Simular que mate_side fue el último en pasarle -> anti-ping-pong debe preferir a mate_alt sobre mate_side
	mate_near.on_incoming_pass(mate_side.get_instance_id())
	var opts_pp = mate_near._find_best_pass_options(-1.0, ball.global_transform.origin, -28.0, "middle_third")
	assert(opts_pp["safe"] == mate_alt, "Anti-ping-pong debe preferir circular hacia mate_alt en vez de devolver enseguida a mate_side")
	print("  -> Conducción en pasillo libre y anti-ping-pong: OK")

	# ------------------------------------------------------------------
	# 9. Portero: Achique 1v1 en área y respeto de límites
	# ------------------------------------------------------------------
	print("\n--- 9. Portero: Achique 1v1 y posicionamiento en bisectriz ---")
	opp_gk.global_transform.origin = Vector3(0.0, 0.8, -50.2)
	opp_gk.kick_cooldown = 0.0
	opp_gk._gk_reaction_timer = 0.0
	# Alejar defensas rivales detrás del atacante para simular mano a mano (1v1)
	opp_cb.global_transform.origin = Vector3(-18.0, 0.8, -28.0)
	opp_blocker.global_transform.origin = Vector3(18.0, 0.8, -28.0)
	# Atacante (player) entrando 1v1 al área rival por derecha
	player.global_transform.origin = Vector3(5.0, 0.8, -40.0)
	player.is_dribbling = true
	player.is_ball_controlled = true
	ball.global_transform.origin = Vector3(5.0, 0.25, -40.5)
	ball.linear_velocity = Vector3.ZERO
	opp_gk._process_goalkeeper(0.016, true)
	assert(opp_gk.target_velocity.z > 0.5, "En 1v1 el portero rival debe salir a achicar (+Z), actual vz=%.2f" % opp_gk.target_velocity.z)
	assert(opp_gk.target_velocity.x > 0.2, "El portero debe perfilarse hacia el palo/bisectriz del atacante (+X)")
	player.is_dribbling = false
	player.is_ball_controlled = false
	print("  -> Portero achique 1v1 y bisectriz geométrica: OK")

	# ------------------------------------------------------------------
	# 10. Portero: Desvío seguro hacia la banda con menos atacantes
	# ------------------------------------------------------------------
	print("\n--- 10. Portero: Desvío seguro lejos de atacantes ---")
	# Colocar atacantes aliados cargando el lado izquierdo del área rival
	player.global_transform.origin = Vector3(-6.0, 0.8, -44.0)
	mate_near.global_transform.origin = Vector3(-4.0, 0.8, -42.0)
	mate_far.global_transform.origin = Vector3(-8.0, 0.8, -40.0)
	mate_side.global_transform.origin = Vector3(0.0, 0.8, 10.0)
	mate_alt.global_transform.origin = Vector3(0.0, 0.8, 10.0)
	var parry_side: float = opp_gk._choose_safe_parry_side(Vector3(0.0, 0.5, -49.5), -52.5)
	assert(parry_side > 0.0, "Con atacantes en izquierda (-X), el portero debe desviar hacia derecha (+1.0), actual: %.1f" % parry_side)
	print("  -> Portero elige lado seguro para desvío: OK")

	# ------------------------------------------------------------------
	# 11. Portero: Distribución inteligente (corta limpia vs larga bajo presión)
	# ------------------------------------------------------------------
	print("\n--- 11. Portero: Distribución limpia (corta vs larga) ---")
	# Lateral rival libre a la derecha para salida corta limpia
	opp_cb.tactical_slot = "RB"
	opp_cb.global_transform.origin = Vector3(16.0, 0.8, -36.0)
	opp_blocker.tactical_slot = "ST"
	opp_blocker.global_transform.origin = Vector3(-18.0, 0.8, -12.0)
	# Alejar rivales del lateral para garantizar línea limpia
	player.global_transform.origin = Vector3(-16.0, 0.8, -32.0)
	mate_near.global_transform.origin = Vector3(-10.0, 0.8, -25.0)
	mate_far.global_transform.origin = Vector3(-5.0, 0.8, -18.0)

	var plan_short: Dictionary = opp_gk._find_gk_distribution_plan(Vector3(0.0, 0.4, -49.5), 1.0)
	assert(plan_short["node"] == opp_cb and plan_short["is_short"] == true, "Sin presión en banda, el portero debe elegir salida corta limpia al lateral libre")

	# Ahora presionar al lateral corto -> el portero debe cambiar a salida larga al delantero desmarcado
	player.global_transform.origin = Vector3(14.5, 0.8, -37.0)
	mate_near.global_transform.origin = Vector3(8.0, 0.8, -42.5)
	var plan_long: Dictionary = opp_gk._find_gk_distribution_plan(Vector3(0.0, 0.4, -49.5), 1.0)
	assert(plan_long["is_short"] == false, "Con salida corta presionada, el portero debe optar por distribución larga")
	print("  -> Portero alterna salida corta limpia vs larga bajo presión: OK")

	# Limpieza
	bar.free()
	lbl_val.free()
	lbl_title.free()
	hud.free()
	player.free()
	mate_near.free()
	mate_far.free()
	mate_side.free()
	mate_alt.free()
	opp_blocker.free()
	opp_cb.free()
	opp_gk.free()
	ball.free()

	print("\n==================================================")
	print("TODAS LAS PRUEBAS DE SENSIBILIDAD Y DECISIONES OK.")
	print("==================================================")
	quit(0)
