extends SceneTree

# Test end-to-end del Modo Entrenamiento:
# Verifica que los contadores REALES (pases de Player, goles en RivalGoalArea, regates en sprint)
# y la configuración real de los 3 ejercicios en cancha funcionen sin atajos.

func _init() -> void:
	print("==================================================")
	print("[TEST] Entrenamientos Reales: Contadores y Ejercicios")
	print("==================================================")

	var gs = root.get_node_or_null("GameSettings")
	assert(gs != null, "GameSettings autoload debe existir")
	gs.reset_save()
	gs.pitch_mode = "TRAINING"
	root.set_meta("gtp_stats", {"discipline": 5, "combat": 5, "money": 100, "reputation": 5, "matchday": 2, "league_wins": 1, "league_losses": 0, "day": 2})

	var pitch_scene = load("res://scenes/FootballPitch.tscn")
	assert(pitch_scene != null, "Debe cargar FootballPitch.tscn")
	var pitch = pitch_scene.instance()
	root.add_child(pitch)

	var hud = pitch.get_node("PitchHUD")
	var player = pitch.get_node("Player")
	var ball = pitch.get_node("FootballBall")
	player.ball_ref = ball
	var rival_goal = pitch.get_node("RivalGoalArea")
	var rules = get_nodes_in_group("match_rules")[0]

	# Ejecutar _start_training_stage(1) (normalmente call_deferred desde _ready)
	hud._start_training_stage(1)
	assert(hud.is_training_mode == true, "HUD debe estar en modo entrenamiento")
	assert(hud.training_stage == 1, "Debe iniciar en Ejercicio 1")
	assert(player.is_connected("training_pass_executed", hud, "_on_training_pass_executed"), "Player.training_pass_executed DEBE estar conectado a PitchHUD")

	# ------------------------------------------------------------------
	# 1. Ejercicio 1: Rondo de 4 compañeros activos + contador real de pases
	# ------------------------------------------------------------------
	print("\n--- 1. Ejercicio 1: Rondo y contador real de pases ---")
	var active_mates: int = 0
	var active_opps: int = 0
	for t in get_nodes_in_group("teammates"):
		if t.visible:
			active_mates += 1
	for o in get_nodes_in_group("opponents"):
		if o.visible:
			active_opps += 1
	assert(active_mates == 4, "Ejercicio 1 debe tener exactamente 4 compañeros activos en rondo (actual: %d)" % active_mates)
	assert(active_opps == 1, "Ejercicio 1 debe tener 1 rival de sombra activo (actual: %d)" % active_opps)

	# Pase sin apuntar a nadie (hacia atrás en modo manual) NO debe sumar pase en Ejercicio 1
	player.manual_aim_mode = true
	player.facing_direction = Vector3(0.0, 0.0, 1.0)
	player.is_dribbling = true
	player.is_ball_controlled = true
	player.kick_cooldown = 0.0
	player._execute_short_pass(0.2)
	assert(hud.training_passes == 0, "Pase al vacío (no asistido) no debe sumar en el contador de pases")

	# 5 pases asistidos reales a compañeros -> debe incrementar 1..5 y avanzar automáticamente al Ejercicio 2
	player.manual_aim_mode = false
	for i in range(5):
		player.global_transform.origin = Vector3(0.0, 0.8, 0.0)
		player.facing_direction = Vector3(-0.7, 0.0, -0.7).normalized() if (i % 2 == 0) else Vector3(0.7, 0.0, -0.7).normalized()
		ball.global_transform.origin = player.global_transform.origin + player.facing_direction * 0.8
		ball.linear_velocity = Vector3.ZERO
		player.is_dribbling = true
		player.is_ball_controlled = true
		player.kick_cooldown = 0.0
		player._execute_short_pass(0.25 if i < 3 else 0.85)
		assert(hud.training_passes == i + 1, "Contador de pases debe ser %d (actual: %d)" % [i + 1, hud.training_passes])

	assert(hud.training_stage == 2, "Al completar 5 pases reales debe avanzar al Ejercicio 2")
	print("  -> Ejercicio 1 (rondo 4+1, filtro anti-pase al vacío y 5/5 pases reales): OK")

	# ------------------------------------------------------------------
	# 2. Ejercicio 2: Definición a puerta + contador real de goles sin pausa de saque
	# ------------------------------------------------------------------
	print("\n--- 2. Ejercicio 2: Definición a puerta y contador real de goles ---")
	assert(player.global_transform.origin.z < -25.0, "En Ejercicio 2 Ryu debe iniciar cerca del área rival (Z=%.1f)" % player.global_transform.origin.z)
	assert(rules.state == 0, "No debe haber pausa arbitral (STOPPAGE) al iniciar Ejercicio 2")

	# Verificar que fuera de banda en entrenamiento NO dispara stoppage sino que reinicia el balón
	var oob_res: String = rules.check_out_of_bounds(Vector3(40.0, 0.25, -35.0))
	assert(oob_res == "" and rules.state == 0, "Balón fuera en entrenamiento no debe pausar con saque de banda")
	assert(ball.global_transform.origin.z < -25.0, "Balón fuera en entrenamiento debe recolocarse para el siguiente tiro")

	# Anotar 3 goles reales disparando _process_goal en RivalGoalArea
	for g in range(3):
		rival_goal._process_goal(ball)
		assert(hud.training_goals == g + 1, "Contador de goles debe ser %d (actual: %d)" % [g + 1, hud.training_goals])
		assert(rules.state == 0, "Gol en entrenamiento NO debe activar pausa de saque de centro")

	assert(hud.training_stage == 3, "Al anotar 3 goles reales debe avanzar al Ejercicio 3")
	print("  -> Ejercicio 2 (posición de tiro, sin stoppages y 3/3 goles reales): OK")

	# ------------------------------------------------------------------
	# 3. Ejercicio 3: Regate físico con is_sprinting real en Player
	# ------------------------------------------------------------------
	print("\n--- 3. Ejercicio 3: Regate físico en sprint superando 2 defensores ---")
	assert("is_sprinting" in player, "Player debe exponer propiedad is_sprinting")
	var active_defs: Array = []
	for o in get_nodes_in_group("opponents"):
		if o.visible:
			active_defs.append(o)
	assert(active_defs.size() == 3, "Ejercicio 3 debe activar 3 defensores escalonados (actual: %d)" % active_defs.size())

	# Superar al defensor 1 y al defensor 2 en sprint con balón controlado
	player.is_sprinting = true
	player.is_dribbling = true
	player.is_ball_controlled = true
	player.global_transform.origin = active_defs[0].global_transform.origin + Vector3(1.5, 0.0, -0.5)
	hud._process_training(0.016)
	assert(hud.training_dribbles == 1, "Superar 1er defensor en sprint debe sumar 1 (actual: %d)" % hud.training_dribbles)

	player.global_transform.origin = active_defs[1].global_transform.origin + Vector3(1.5, 0.0, -0.5)
	hud._process_training(0.016)
	assert(hud.training_dribbles == 2, "Superar 2do defensor en sprint debe sumar 2 (actual: %d)" % hud.training_dribbles)
	assert(hud.match_finished == true, "Al superar 2 defensores debe finalizar el entrenamiento con éxito")
	assert(gs.pitch_mode == "MATCH", "pitch_mode debe restaurarse a MATCH")
	print("  -> Ejercicio 3 (is_sprinting real, 2/2 defensores superados y cierre): OK")

	gs.reset_save()
	pitch.queue_free()
	print("\n==================================================")
	print("TODAS LAS PRUEBAS END-TO-END DE ENTRENAMIENTO OK.")
	print("==================================================")
	quit(0)
