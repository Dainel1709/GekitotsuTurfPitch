extends SceneTree

# Test headless para validar Física 3D completa del balón (X, Y, Z) en Godot 3.6 (GLES2):
# 1. Eje Y desbloqueado, gravedad 2.2, BallShadow dinámica y rebote limpio.
# 2. Arco parabólico de pase bombeado y caída completa a Y = 0.25 sin levitar.
# 3. Corrección anti-levitación si se fuerza velocidad vertical cero a Y = 4.0 m.
# 4. Recuperación automática fuera de los límites del estadio (Y = 20.0 y Z = 50.0).
# 5. Interacción aérea en Player.gd (no teletransportar balones altos > 1.25 m).

func _initialize():
	print("==================================================")
	print("[TEST] Física 3D del Balón, Sombra, Anti-Levitación y Límites")
	print("==================================================")

	var pitch_scene = load("res://scenes/FootballPitch.tscn")
	assert(pitch_scene != null, "FootballPitch.tscn debe cargar")
	var pitch = pitch_scene.instance()
	root.add_child(pitch)

	var balls = get_nodes_in_group("ball")
	assert(balls.size() >= 1, "Debe existir FootballBall en grupo 'ball'")
	var ball = balls[0]

	# --------------------------------------------------------------------------
	# 1. Propiedades 3D y BallShadow
	# --------------------------------------------------------------------------
	print("\n--- 1. Verificando Eje Y desbloqueado, parámetros 3D y BallShadow ---")
	assert(ball.axis_lock_linear_y == false, "axis_lock_linear_y debe estar en false")
	assert(abs(ball.gravity_scale - 2.2) < 0.01, "gravity_scale debe ser 2.2")
	assert(abs(ball.linear_damp - 0.35) < 0.01, "linear_damp debe ser 0.35")
	assert(abs(ball.angular_damp - 1.2) < 0.01, "angular_damp debe ser 1.2")

	var shadow = ball.get_node_or_null("BallShadow")
	assert(shadow != null and shadow is MeshInstance, "Debe existir nodo hijo BallShadow")
	var s_mat = shadow.material_override if shadow.material_override else shadow.get_surface_material(0)
	assert(s_mat != null and s_mat.flags_transparent and s_mat.flags_unshaded, "BallShadow debe ser transparente y unshaded (GLES2)")
	print("  -> Eje Y libre, gravedad 2.2 y BallShadow GLES2: OK")

	# --------------------------------------------------------------------------
	# 2. Arco parabólico de pase bombeado y caída completa a Y = 0.25
	# --------------------------------------------------------------------------
	print("\n--- 2. Verificando arco parabólico y caída sin micro-rebotes ---")
	ball.global_transform.origin = Vector3(0.0, 0.26, 0.0)
	ball.linear_velocity = Vector3(0.0, 7.4, -10.0)
	var max_y: float = 0.0
	var dt: float = 1.0 / 60.0
	var g: float = 9.8 * ball.gravity_scale

	for _i in range(360): # 6 segundos simulados
		ball.linear_velocity.y -= g * dt
		ball.global_transform.origin += ball.linear_velocity * dt
		ball.step_ball_physics(dt)
		ball._update_shadow()
		if ball.global_transform.origin.y > max_y:
			max_y = ball.global_transform.origin.y

	assert(max_y > 1.3 and max_y <= 11.5, "El pase bombeado debe describir arco parabólico real (max_y=%.2f)" % max_y)
	assert(abs(ball.global_transform.origin.y - 0.25) <= 0.02, "El balón debe reposar en Y=0.25 tras caer (actual=%.3f)" % ball.global_transform.origin.y)
	assert(abs(ball.linear_velocity.y) < 0.05, "No debe quedar vibrando en Y tras detenerse")
	assert(abs(shadow.global_transform.origin.y - 0.02) < 0.01, "BallShadow debe permanecer en Y=0.02")
	print("  -> Arco parabólico (max_y=%.2fm) y reposo limpio en Y=0.25: OK" % max_y)

	# --------------------------------------------------------------------------
	# 3. Protección estricta anti-levitación a Y = 4.0 m con vy = 0
	# --------------------------------------------------------------------------
	print("\n--- 3. Verificando protección anti-levitación (Y=4.0m, vy=0) ---")
	ball.global_transform.origin = Vector3(0.0, 4.0, 0.0)
	ball.linear_velocity = Vector3.ZERO
	ball.step_ball_physics(dt)
	assert(ball.linear_velocity.y < -0.1, "Anti-levitación debe forzar caída inmediata cuando vy~0 a Y=4.0m")

	for _i in range(240):
		ball.linear_velocity.y -= g * dt
		ball.global_transform.origin += ball.linear_velocity * dt
		ball.step_ball_physics(dt)
	assert(abs(ball.global_transform.origin.y - 0.25) <= 0.02, "El balón debe caer hasta Y=0.25 (actual=%.3f)" % ball.global_transform.origin.y)
	print("  -> Anti-levitación verificada: OK")

	# --------------------------------------------------------------------------
	# 4. Recuperación automática fuera de los límites del estadio
	# --------------------------------------------------------------------------
	print("\n--- 4. Verificando recuperación automática fuera del estadio ---")
	ball._out_of_bounds_cooldown = 0.0
	ball.global_transform.origin = Vector3(0.0, 20.0, 0.0)
	ball.linear_velocity = Vector3(5.0, 10.0, 5.0)
	ball.step_ball_physics(dt)
	assert(ball.global_transform.origin.y <= 1.0, "Balón en Y=20.0 debe recuperarse al césped")
	assert(ball.linear_velocity.length() < 0.01, "Velocidad debe resetearse tras recuperación")

	ball._out_of_bounds_cooldown = 0.0
	ball.global_transform.origin = Vector3(0.0, 1.0, 50.0)
	ball.linear_velocity = Vector3(0.0, 0.0, 12.0)
	ball.step_ball_physics(dt)
	assert(abs(ball.global_transform.origin.z) <= 30.0, "Balón en Z=50.0 debe recuperarse dentro del campo")
	print("  -> Recuperación automática desde Y=20.0 y Z=50.0: OK")

	# --------------------------------------------------------------------------
	# 5. Interacción aérea en Player.gd (sin teletransporte al suelo)
	# --------------------------------------------------------------------------
	print("\n--- 5. Verificando interacción aérea en Player.gd ---")
	var players = get_nodes_in_group("player")
	assert(players.size() == 1, "Debe existir Ryu")
	var ryu = players[0]
	ryu._resolve_ball_reference()
	ryu.global_transform.origin = Vector3(0.0, 0.8, 0.0)
	ball.global_transform.origin = Vector3(0.0, 2.0, -0.5)
	ball.linear_velocity = Vector3(0.0, 0.0, 0.0)
	ryu._update_ball_dribble(dt, false, false)
	assert(ryu.is_dribbling == false, "No debe capturar en conducción un balón a Y=2.0m")
	assert(abs(ball.global_transform.origin.y - 2.0) < 0.01, "No debe teletransportar balón aéreo al suelo")

	ball.global_transform.origin = Vector3(0.0, 1.5, -0.5)
	assert(ryu._can_kick_ball() == true, "Debe poder rematar de cabeza/volea cuando Y <= 1.85m")
	print("  -> Conducción <=1.25m y remate aéreo <=1.85m: OK")

	print("\n==================================================")
	print("TODOS LOS TESTS DE FÍSICA 3D DEL BALÓN PASARON")
	print("==================================================")
	quit(0)
