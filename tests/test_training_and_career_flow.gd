extends SceneTree

# Test integral: Flujo de Historia (bonos de cantera y pantalla Ending),
# Modo Entrenamiento de Fútbol (3 ejercicios y recompensas) e IA/Variedad de Pelea.

func _init() -> void:
	print("==================================================")
	print("[TEST] Flujo Historia, Entrenamientos e IA Pelea")
	print("==================================================")

	var gs = root.get_node_or_null("GameSettings")
	assert(gs != null, "GameSettings autoload debe existir")
	gs.reset_save()

	# --- 1. Verificar Bonos de Cantera y Pantalla Ending en MainGame ---
	var main_scene = load("res://scenes/MainGame.tscn")
	assert(main_scene != null, "Debe cargar MainGame.tscn")
	var main = main_scene.instance()
	root.add_child(main)

	assert(main.training_button != null, "MainGame debe tener TrainingButton")
	assert(main.training_button.text == "Entrenamiento de Futbol", "Texto de TrainingButton correcto")

	# Probar bono Estudiantes de Mérida (+15 Disciplina)
	root.set_meta("gtp_stats", {"discipline": 0, "combat": 0, "money": 0, "reputation": 0, "matchday": 1, "league_wins": 0, "league_losses": 0, "day": 1})
	main._select_academy("Estudiantes de Mérida")
	var s_merida = root.get_meta("gtp_stats")
	assert(int(s_merida["discipline"]) == 15, "Estudiantes de Mérida debe dar +15 Disciplina")

	# Probar bono FC Barcelona Juvenil (+15 Reputación)
	main._select_academy("FC Barcelona Juvenil")
	var s_barca = root.get_meta("gtp_stats")
	assert(int(s_barca["reputation"]) == 15, "FC Barcelona Juvenil debe dar +15 Reputación")

	# Probar bono Real Madrid Castilla (+15 Combate)
	main._select_academy("Real Madrid Castilla")
	var s_madrid = root.get_meta("gtp_stats")
	assert(int(s_madrid["combat"]) == 15, "Real Madrid Castilla debe dar +15 Combate")

	# Probar Pantalla Ending con resumen completo
	gs.goals_scored = 8
	gs.assists = 5
	gs.set_story_ending("ENDING", "GOLDEN_BOY_CHAMPION")
	main.update_ui()
	assert("RESUMEN FINAL DE CARRERA" in main.description_label.text, "Ending debe mostrar resumen de carrera")
	assert("Goles: 8" in main.description_label.text, "Ending debe mostrar goles")
	assert(main.reset_button.text == "Iniciar Nueva Carrera", "Botón debe decir Iniciar Nueva Carrera")
	print("  -> Flujo Historia, Bonos de Cantera y Ending: OK")

	main.queue_free()

	# --- 2. Verificar Modo Entrenamiento en FootballPitch + PitchHUD ---
	gs.reset_save()
	gs.pitch_mode = "TRAINING"
	root.set_meta("gtp_stats", {"discipline": 5, "combat": 5, "money": 100, "reputation": 5, "matchday": 2, "league_wins": 1, "league_losses": 0, "day": 2})

	var pitch_scene = load("res://scenes/FootballPitch.tscn")
	assert(pitch_scene != null, "Debe cargar FootballPitch.tscn")
	var pitch = pitch_scene.instance()
	root.add_child(pitch)

	assert(pitch.is_training_mode == true, "FootballPitch debe activar is_training_mode")
	var hud = pitch.get_node_or_null("PitchHUD")
	assert(hud != null and hud.is_training_mode == true, "PitchHUD debe activar is_training_mode")
	assert(hud.training_stage == 1, "Entrenamiento debe iniciar en Ejercicio 1")

	# Completar Ejercicio 1 (5 pases)
	hud.advance_training_progress("pass", 5)
	assert(hud.training_stage == 2, "Debe avanzar al Ejercicio 2 tras 5 pases")

	# Completar Ejercicio 2 (3 goles)
	hud.advance_training_progress("goal", 3)
	assert(hud.training_stage == 3, "Debe avanzar al Ejercicio 3 tras 3 goles")

	# Completar Ejercicio 3 (2 regates físicos)
	hud.advance_training_progress("dribble", 2)
	assert(hud.match_finished == true, "Entrenamiento debe finalizar tras Ejercicio 3")
	assert(gs.pitch_mode == "MATCH", "pitch_mode debe volver a MATCH tras finalizar entrenamiento")

	var post_train = root.get_meta("gtp_stats")
	assert(int(post_train["discipline"]) == 9, "Entrenamiento debe otorgar +4 Disciplina (5->9)")
	assert(int(post_train["reputation"]) == 7, "Entrenamiento debe otorgar +2 Reputación (5->7)")
	assert(int(post_train["combat"]) == 7, "Entrenamiento físico debe otorgar +2 Combate (5->7)")
	assert(int(post_train["matchday"]) == 2, "Entrenamiento NO debe avanzar jornada de liga")
	assert(int(post_train.get("day_action_used_md", 0)) == 2, "Entrenamiento completado debe consumir la acción de la jornada 2")
	print("  -> Modo Entrenamiento (3 ejercicios, recompensas y consumo de acción diaria): OK")

	pitch.queue_free()

	# --- 3. Verificar IA Reactiva y Variedad en FightArena ---
	gs.story_phase = "FINAL_BRAWL"
	var arena_scene = load("res://scenes/FightArena.tscn")
	assert(arena_scene != null, "Debe cargar FightArena.tscn")
	var arena = arena_scene.instance()
	root.add_child(arena)

	assert(arena.rival.fighter_name == "Campeón Clandestino (J8)", "FINAL_BRAWL debe escalar nombre del rival")
	assert(int(arena.rival.max_health) == 220, "FINAL_BRAWL debe escalar vida a 220 HP")
	assert(arena.rival.ai_aggression >= 1.55, "FINAL_BRAWL debe escalar agresividad de IA")

	# Probar animaciones de golpe recibido y reset_for_new_round()
	assert(arena.rival.ANIM_HIT_LIGHT == "recibirgolpemedioarriba", "Animacion hit ligero debe coincidir")
	assert(arena.rival.ANIM_HIT_KICK == "recibirgolpemedio", "Animacion hit patada debe coincidir")
	assert(arena.rival.ANIM_HIT_HEAVY == "recibirgolpecara", "Animacion hit fuerte debe coincidir")

	# Probar guardia reactiva tras 3 golpes seguidos
	arena.rival.is_blocking = false
	arena.rival.take_damage(5.0, 0.0, 0.0, 1)
	arena.rival.take_damage(5.0, 0.0, 0.0, 1)
	arena.rival.take_damage(5.0, 0.0, 0.0, 1)
	assert(arena.rival.ai_hits_taken_streak >= 3, "Rival IA debe contar racha de 3 golpes")
	arena.rival.hitstun_timer = 0.0
	arena.rival._process_ai(0.016)
	assert(arena.rival.is_blocking == true and arena.rival.ai_guard_timer > 0.0, "IA debe activar guardia reactiva tras 3 golpes")

	# Probar reinicio completo de round (reset_for_new_round)
	arena.rival.reset_for_new_round(Vector2(764.0, 475.0), -1)
	assert(arena.rival.current_health == arena.rival.max_health, "reset_for_new_round debe restaurar salud completa")
	assert(arena.rival.ai_hits_taken_streak == 0 and not arena.rival.is_blocking, "reset_for_new_round debe limpiar racha y guardia")

	# Probar esquive evasivo cuando jugador tiene Furia 100%
	arena.rival.ai_guard_timer = 0.0
	arena.rival.is_blocking = false
	arena.rival.ai_evade_cooldown = 0.0
	arena.rival.global_position.x = arena.player.global_position.x + 60.0
	arena.player.fury = 100.0
	arena.rival._process_ai(0.016)
	assert(arena.rival.ai_evade_cooldown > 0.0, "IA debe reaccionar con evasión ante Furia 100% en rango")
	print("  -> IA Reactiva, Animaciones de Golpe y Variedad de Rivales en FightArena: OK")

	arena.queue_free()

	# Verificar modo Ring de 2 rounds (pelea callejera impar)
	gs.story_phase = "LEAGUE"
	gs.street_fight_count = 1
	var ring_arena = arena_scene.instance()
	ring_arena.is_pitch_brawl = false
	root.add_child(ring_arena)
	assert(ring_arena.is_ring_fight == true and ring_arena.max_rounds == 3, "Pelea callejera debe activar 3 rounds (al mejor de 3)")
	assert(ring_arena.round_label != null, "Pelea en ring debe mostrar RoundLabel en HUD")
	ring_arena.queue_free()
	print("  -> Modo Ring 2 Rounds y RoundLabel HUD: OK")

	gs.reset_save()

	print("==================================================")
	print("TODAS LAS PRUEBAS DE HISTORIA, ENTRENAMIENTO E IA OK")
	print("==================================================")
	quit(0)
