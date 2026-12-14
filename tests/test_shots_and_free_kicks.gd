extends SceneTree

func get_tree():
	return self

func _init():
	print("==================================================")
	print("[TEST] Tiros Potentes, Barrera 9.15m y Tiro Libre")
	print("==================================================")

	var player_script = load("res://scripts/Player.gd")
	var ai_script = load("res://scripts/FootballAI.gd")
	var ball_script = load("res://scripts/FootballBall.gd")
	var rules_script = load("res://scripts/MatchRules.gd")
	var hud_script = load("res://scripts/PitchHUD.gd")
	assert(player_script != null, "Player.gd debe cargar")
	assert(ai_script != null, "FootballAI.gd debe cargar")
	assert(ball_script != null, "FootballBall.gd debe cargar")
	assert(rules_script != null, "MatchRules.gd debe cargar")
	assert(hud_script != null, "PitchHUD.gd debe cargar")

	# --- 1. Tiros más potentes en juego normal ---
	var ball = RigidBody.new()
	ball.set_script(ball_script)
	root.add_child(ball)
	ball.global_transform.origin = Vector3(0.0, 0.25, -1.0)

	var player = KinematicBody.new()
	player.set_script(player_script)
	root.add_child(player)
	player.ball_ref = ball
	player.global_transform.origin = Vector3(0.0, 0.8, 0.0)
	player.facing_direction = Vector3(0.0, 0.0, -1.0)
	player.apply_rpg_stats(0, 0)
	player.is_ball_in_kick_area = true

	# Disparo sin carga (base ~22-24 m/s)
	player.shot_charge = 0.0
	player._execute_kick()
	var base_h_spd: float = Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()
	assert(base_h_spd >= 22.0 and base_h_spd <= 25.0, "Velocidad base de disparo debe estar entre 22-25 m/s (actual: %.2f)" % base_h_spd)
	assert(ball.linear_velocity.y >= 1.35 and ball.linear_velocity.y <= 4.25, "vy base controlado entre 1.4-4.2")
	assert(abs(player.kick_cooldown - 0.28) < 0.001, "kick_cooldown debe ser 0.28 tras disparo normal")
	assert(ball.angular_velocity.length() > 1.0, "El balón debe recibir efecto/rotación angular")

	# Disparo con carga completa + atributo Combate=25
	player.apply_rpg_stats(25, 0)
	player.kick_cooldown = 0.0
	ball.global_transform.origin = Vector3(0.0, 0.25, -1.0)
	player.shot_charge = 1.0
	player._execute_kick()
	var max_h_spd: float = Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()
	assert(max_h_spd >= 34.0 and max_h_spd <= 42.5, "Velocidad cargada + Combate debe estar en 34-42 m/s (actual: %.2f)" % max_h_spd)
	assert(ball.linear_velocity.y >= 1.4 and ball.linear_velocity.y <= 4.25, "vy cargado controlado entre 1.4-4.2")
	print("  -> Tiros normales potentes (base %.1f / max %.1f m/s, cd=0.28): OK" % [base_h_spd, max_h_spd])

	# --- 2. Barrera rival reglamentaria a 9.15m y subida de compañeros en tiro libre cercano ---
	var rules = Node.new()
	rules.set_script(rules_script)
	root.add_child(rules)
	rules.ball_ref = ball

	# Crear portero rival y 7 defensores rivales (uno expulsado para comprobar exclusión)
	var opp_gk = KinematicBody.new()
	opp_gk.set_script(ai_script)
	opp_gk.role = "goalkeeper"
	opp_gk.is_player_team = false
	opp_gk.tactical_slot = "GK"
	root.add_child(opp_gk)
	opp_gk.global_transform.origin = Vector3(0.0, 0.8, -50.2)

	var opp_nodes = []
	var opp_slots = ["LCB", "RCB", "LB", "RB", "CDM", "CM", "ST"]
	for i in range(opp_slots.size()):
		var o = KinematicBody.new()
		o.set_script(ai_script)
		o.role = "opponent"
		o.is_player_team = false
		o.tactical_slot = opp_slots[i]
		root.add_child(o)
		o.global_transform.origin = Vector3(-9.0 + float(i) * 3.0, 0.8, -32.0)
		o.home_position = o.global_transform.origin
		o.ball_ref = ball
		opp_nodes.append(o)
	# Expulsar al último rival para asegurar que no entra a la barrera
	opp_nodes[6].send_off()

	# Crear 7 compañeros aliados de campo
	var ally_nodes = []
	var ally_slots = ["ST", "CAM", "LW", "RW", "CM", "LCB", "LB"]
	for i in range(ally_slots.size()):
		var a = KinematicBody.new()
		a.set_script(ai_script)
		a.role = "teammate"
		a.is_player_team = true
		a.tactical_slot = ally_slots[i]
		root.add_child(a)
		a.global_transform.origin = Vector3(-12.0 + float(i) * 4.0, 0.8, -10.0)
		a.home_position = a.global_transform.origin
		a.ball_ref = ball
		ally_nodes.append(a)

	# Tiro libre cercano en zona de peligro (Z = -28.0 -> 24.5 m de portería Norte Z=-52.5)
	var fk_spot := Vector3(4.0, 0.25, -28.0)
	rules._trigger_set_piece("free_kick", 1, fk_spot, "TIRO LIBRE - PELIGRO")

	assert(rules.is_taking_free_kick == true, "is_taking_free_kick debe estar activo")
	assert(rules.active_restart_taker == player, "Ryu debe ser el cobrador del tiro libre aliado")
	assert(rules.free_kick_wall_nodes.size() >= 3 and rules.free_kick_wall_nodes.size() <= 5, "Barrera en zona de peligro debe tener 3-5 jugadores (actual: %d)" % rules.free_kick_wall_nodes.size())

	# Verificar distancia >= 9.15m y exclusión de GK/expulsados
	for w in rules.free_kick_wall_nodes:
		assert(w != opp_gk, "El portero nunca debe formar parte de la barrera")
		assert(w.is_sent_off == false, "Un jugador expulsado no debe formar parte de la barrera")
		var wd: float = Vector2(w.global_transform.origin.x - fk_spot.x, w.global_transform.origin.z - fk_spot.z).length()
		assert(wd >= 9.10, "Cada miembro de la barrera debe estar a >= 9.15 m del balón (actual: %.2f m)" % wd)

	# Verificar separación entre vecinos de la barrera (~0.72 m)
	if rules.free_kick_wall_nodes.size() >= 2:
		var p_a: Vector3 = rules.free_kick_wall_nodes[0].global_transform.origin
		var p_b: Vector3 = rules.free_kick_wall_nodes[1].global_transform.origin
		var sp_ab: float = Vector2(p_a.x - p_b.x, p_a.z - p_b.z).length()
		assert(sp_ab >= 0.65 and sp_ab <= 0.85, "Separación entre miembros de barrera debe ser ~0.72 m (actual: %.2f m)" % sp_ab)

	# Verificar que la IA de barrera no puede acercarse a < 9.15 m durante el tiro libre
	var w0 = rules.free_kick_wall_nodes[0]
	w0.global_transform.origin = fk_spot + Vector3(0.0, 0.55, -5.0)
	w0._process_set_piece_movement(0.016, rules)
	var wd_after: float = Vector2(w0.global_transform.origin.x - fk_spot.x, w0.global_transform.origin.z - fk_spot.z).length()
	assert(wd_after >= 9.10, "Barrera no puede invadir < 9.15 m durante tiro libre activo (actual: %.2f m)" % wd_after)
	print("  -> Barrera reglamentaria (%d jugadores a >= 9.15m): OK" % rules.free_kick_wall_nodes.size())

	# --- 3. Subida de compañeros al ataque y apoyos cortos ---
	var box_count: int = 0
	var short_sup_count: int = 0
	for a in ally_nodes:
		var ap: Vector3 = a.global_transform.origin
		if ap.z <= -35.8 and ap.z >= -45.6:
			box_count += 1
		var d_sup: float = Vector2(ap.x - fk_spot.x, ap.z - fk_spot.z).length()
		if d_sup >= 5.5 and d_sup <= 11.0:
			short_sup_count += 1
	assert(box_count >= 3, "Al menos 3 compañeros deben subir a frontal/área rival (-36..-45.5), actual: %d" % box_count)
	assert(short_sup_count >= 1, "Al menos 1-2 apoyos cercanos (6-10m) deben ofrecer pase corto, actual: %d" % short_sup_count)
	assert(rules.free_kick_attack_run_targets.size() >= 3, "Deben existir objetivos de ataque al segundo palo/penalti/rechace")
	print("  -> Subida de compañeros (%d en área, %d apoyos cortos): OK" % [box_count, short_sup_count])

	# --- 4. Tiro libre lejano (> 38m): barrera corta de 1-2 rivales ---
	var far_spot := Vector3(0.0, 0.25, 5.0) # 57.5m de portería Norte
	rules._trigger_set_piece("free_kick", 1, far_spot, "TIRO LIBRE LEJANO")
	assert(rules.free_kick_wall_nodes.size() >= 1 and rules.free_kick_wall_nodes.size() <= 2, "Tiro libre lejano debe poner barrera corta de 1-2 rivales (actual: %d)" % rules.free_kick_wall_nodes.size())
	print("  -> Barrera corta en tiro libre lejano (%d rivales): OK" % rules.free_kick_wall_nodes.size())

	# --- 5. Chute en tiro libre con potencia, elevación y efecto Magnus + salto de barrera ---
	rules._trigger_set_piece("free_kick", 1, fk_spot, "TIRO LIBRE DIRECTO")
	# Disparo elevado (Abajo) + curva a la derecha (Derecha) con 80% de carga
	var ok_fk: bool = rules.execute_player_free_kick("shoot", Vector3(0.0, 0.0, -1.0), 0.8, Vector2(1.0, 0.8), player.kick_power_mult)
	assert(ok_fk == true, "execute_player_free_kick('shoot') debe ejecutarse")
	assert(ball.linear_velocity.y >= 6.0, "Mantener Abajo debe elevar el disparo por encima de la barrera (vy=%.2f)" % ball.linear_velocity.y)
	assert(abs(ball.magnus_spin) > 2.0, "Mantener Derecha/Izquierda debe aplicar magnus_spin (actual: %.2f)" % ball.magnus_spin)
	assert(rules.free_kick_post_kick_timer > 1.0, "Debe activarse free_kick_post_kick_timer para atacar rechaces")

	# Comprobar salto breve de la barrera al patear
	var wall_jumper = rules.free_kick_wall_nodes[0]
	assert(wall_jumper._wall_jump_timer > 0.0, "La barrera debe iniciar salto breve al patearse el tiro libre")

	# Simular trayectoria aérea con efecto Magnus y caída al césped (Y=0.25)
	ball.global_transform.origin = Vector3(0.0, 2.5, -28.0)
	var vx_before: float = ball.linear_velocity.x
	for _s in range(15):
		ball.step_ball_physics(0.016, null)
	assert(ball.linear_velocity.x > vx_before + 0.8, "magnus_spin positivo debe curvar la trayectoria hacia +X")
	# Asegurar caída limpia al césped sin romper física
	ball.global_transform.origin = Vector3(0.0, 0.20, -40.0)
	ball.linear_velocity = Vector3(0.0, -0.5, -10.0)
	ball.step_ball_physics(0.016, null)
	assert(abs(ball.global_transform.origin.y - 0.25) < 0.001, "Balón debe asentarse limpiamente en Y=0.25")
	print("  -> Chute tiro libre (potencia, elevación, Magnus y salto barrera): OK")

	# Disparo tenso descendente (Arriba)
	rules._trigger_set_piece("free_kick", 1, fk_spot, "TIRO LIBRE TENSO")
	rules.execute_player_free_kick("shoot", Vector3(0.0, 0.0, -1.0), 0.9, Vector2(0.0, -0.9), 1.0)
	assert(ball.dip_force > 4.0, "Mantener Arriba debe aplicar efecto descendente (dip_force=%.2f)" % ball.dip_force)
	assert(ball.linear_velocity.y <= 4.1, "Disparo tenso (Arriba) debe mantener vy bajo")

	# Pase corto en tiro libre (Z)
	rules._trigger_set_piece("free_kick", 1, fk_spot, "TIRO LIBRE CORTO")
	var ok_short: bool = rules.execute_player_free_kick("short_pass", Vector3(0.0, 0.0, -1.0), 0.0, Vector2.ZERO, 1.0)
	assert(ok_short == true and ball.linear_velocity.length() >= 10.0, "Pase corto en tiro libre debe ejecutarse con precisión")
	print("  -> Disparo tenso descendente y pase corto en tiro libre: OK")

	# --- 6. Sensibilidad de centros/pases bombeados (tap rápido vs mantener pulsado) ---
	player.manual_aim_mode = true
	player.kick_cooldown = 0.0
	player.global_transform.origin = Vector3(-18.0, 0.8, -32.0)
	player.facing_direction = Vector3(0.85, 0.0, -0.52).normalized()
	ball.global_transform.origin = player.global_transform.origin + player.facing_direction * 0.9
	player.is_ball_in_kick_area = true
	player._execute_lob_pass(0.08)
	var tap_lob_spd: float = Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()
	var tap_lob_vy: float = ball.linear_velocity.y
	assert(abs(player.kick_cooldown - 0.28) < 0.001, "Centro debe dejar kick_cooldown = 0.28")

	player.kick_cooldown = 0.0
	ball.global_transform.origin = player.global_transform.origin + player.facing_direction * 0.9
	player._execute_lob_pass(0.95)
	var hold_lob_spd: float = Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()
	var hold_lob_vy: float = ball.linear_velocity.y
	assert(hold_lob_spd > tap_lob_spd + 5.0, "Mantener pulsado centro debe dar mayor potencia que tap (%.1f vs %.1f)" % [hold_lob_spd, tap_lob_spd])
	assert(hold_lob_vy > tap_lob_vy + 2.5, "Mantener pulsado centro debe elevar más que tap (%.1f vs %.1f)" % [hold_lob_vy, tap_lob_vy])
	print("  -> Sensibilidad de centros (tap %.1f/vy %.1f vs hold %.1f/vy %.1f): OK" % [tap_lob_spd, tap_lob_vy, hold_lob_spd, hold_lob_vy])

	# --- 7. Dinámica y colisiones del portero ---
	opp_gk.ball_ref = ball
	opp_gk.kick_cooldown = 0.0
	opp_gk._gk_reaction_timer = 0.0
	opp_gk.global_transform.origin = Vector3(5.0, 0.8, -53.0) # Fuera de zona
	ball.global_transform.origin = Vector3(0.0, 0.5, -52.8) # Ya cruzó línea de gol
	ball.linear_velocity = Vector3(0.0, 0.0, -15.0)
	opp_gk._process_goalkeeper(0.016, true)
	assert(abs(opp_gk.translation.x) <= 3.25, "Portero debe mantenerse dentro de los postes (|X| <= 3.25)")
	assert(opp_gk.translation.z >= -51.40 and opp_gk.translation.z <= -46.75, "Portero rival debe quedarse dentro del área chica")
	assert(ball.linear_velocity.z < -10.0, "Portero NO debe bloquear ni desviar un balón que ya cruzó la línea de gol")
	print("  -> Dinámica y límites seguros del portero: OK")

	# Limpieza
	player.free()
	ball.free()
	rules.free()
	opp_gk.free()
	for o in opp_nodes:
		o.free()
	for a in ally_nodes:
		a.free()

	print("==================================================")
	print("TODAS LAS PRUEBAS DE TIROS Y TIROS LIBRES OK.")
	print("==================================================")
	get_tree().quit(0)
