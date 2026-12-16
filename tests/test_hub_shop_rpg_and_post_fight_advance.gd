extends SceneTree

# Test headless para validar:
# 1. Limpieza de textos invasivos y botones por fase en MainGame.
# 2. Avance directo a la siguiente jornada tras decidir pelear post-partido (y tras pelea callejera).
# 3. Compra en Tienda descontando dinero y actualizando estadisticas.
# 4. Apertura y actualizacion de la Ficha de Personaje (RPG).

func _init() -> void:
	print("==================================================")
	print("[TEST] Hub Limpio, Tienda, Ficha RPG y Avance Post-Pelea")
	print("==================================================")

	var gs = root.get_node_or_null("GameSettings")
	assert(gs != null, "GameSettings debe existir")
	gs.reset_save()

	# 1. Fase PROLOGUE_HIT: botones de tienda/RPG ocultos y textos invasivos ocultos
	gs.story_phase = "PROLOGUE_HIT"
	var main_scene = load("res://scenes/MainGame.tscn")
	assert(main_scene != null, "MainGame.tscn debe cargar")
	var main = main_scene.instance()
	root.add_child(main)

	assert(main.balance_label.visible == false, "BalanceLabel (Tendencia del Arbol) debe estar oculto")
	assert(main.balance_bar_row.visible == false, "BalanceBarRow (FUTBOL/CALLEJON) debe estar oculto")
	assert(main.league_label.visible == false, "LeagueLabel largo debe estar oculto")
	assert(main.shop_button.visible == false, "ShopButton (Menu unificado) debe ocultarse en prologo")
	assert(main.rpg_button.visible == false and main.config_button.visible == false, "RpgButton y ConfigButton deben permanecer ocultos en barra superior")
	print("  -> Limpieza de textos y botones en prologo: OK")

	# 2. Fase LEAGUE: Tienda y Ficha RPG visibles; retorno post-partido -> decision nocturna -> siguiente jornada
	gs.story_phase = "LEAGUE"
	gs.player_name = "RyuTest"
	gs.academy_name = "Estudiantes de Merida"
	root.set_meta("gtp_stats", {
		"discipline": 15, "combat": 10, "money": 200, "reputation": 10,
		"matchday": 2, "league_wins": 1, "league_losses": 0, "day": 2
	})
	main._post_match_night_mode = true
	main.update_ui()

	assert(main.shop_button.visible == true, "ShopButton (Menu unificado) debe ser visible en LEAGUE")
	assert(main.rpg_button.visible == false and main.config_button.visible == false, "Solo debe haber un boton unificado en la barra superior")
	assert(main.left_button.visible == true and "[CANTERA]" in main.left_button.text and "Descansar" in main.left_button.text, "Debe mostrarse opcion [CANTERA] Descansar nocturna")
	assert(main.right_button.visible == true and "[CALLEJON]" in main.right_button.text and "Pelea" in main.right_button.text, "Debe mostrarse opcion [CALLEJON] Pelea nocturna")
	assert(main.match_button.visible == false, "MatchButton no debe mostrarse durante decision nocturna post-partido")
	assert(main.training_button.visible == false and main.fight_button.visible == false, "Botones redundantes no deben mostrarse")

	# Elegir descansar post-partido -> amanece Jornada 2 con accion diurna disponible (Entrenar en Campo / Pelea Callejera)
	main._on_left_choice_pressed()
	assert(main._post_match_night_mode == false, "Modo nocturno debe cerrarse tras elegir descansar")
	assert(main._skip_next_league_beats == true or main.match_button.visible == true, "Debe preparar el avance directo a la siguiente jornada")
	main.update_ui()
	assert(main.match_button.visible == true and "Jornada 2" in main.match_button.text, "Debe quedar listo para jugar la Jornada 2")
	assert(main.left_button.visible == true and "Entrenar en Campo" in main.left_button.text, "Debe ofrecer Entrenar en Campo real en Jornada 2")
	assert(main.right_button.visible == true and "Pelea Callejera" in main.right_button.text, "Debe ofrecer Pelea Callejera real en Jornada 2")
	assert(main.training_button.visible == false and main.fight_button.visible == false, "No debe haber botones redundantes en BottomBar")

	# Completar pelea callejera real en Jornada 2 -> consume la accion de Jornada 2 y bloquea repetir decisiones
	var arena_scene_j2 = load("res://scenes/FightArena.tscn")
	assert(arena_scene_j2 != null, "FightArena.tscn debe cargar")
	var arena_j2 = arena_scene_j2.instance()
	arena_j2.is_pitch_brawl = false
	root.add_child(arena_j2)
	arena_j2.player_round_wins = 1
	arena_j2._finish_fight(true)
	arena_j2.queue_free()
	assert(int(root.get_meta("gtp_stats").get("day_action_used_md", 0)) == 2, "La accion de la Jornada 2 debe quedar consumida tras pelea real")
	main._skip_next_league_beats = true
	main.update_ui()
	assert(main.left_button.visible == false and main.right_button.visible == false, "No debe permitir repetir decisiones en la misma jornada")
	assert(main.match_button.visible == true, "Debe permanecer disponible el partido de Jornada 2")
	print("  -> Flujo nocturno post-partido, descanso y bloqueo tras pelea real: OK")

	# 3. Tienda: verificar botones affordable/disabled, comprar item 0 (-$100, +10 Disciplina)
	main._open_shop_panel()
	assert(main.shop_panel != null and main.shop_panel.visible == true, "ShopPanel debe abrirse")
	assert(main.shop_item_buttons[0].disabled == false, "Item de $100 debe estar habilitado con $200+")
	assert(main.shop_item_buttons[3].disabled == false or int(root.get_meta("gtp_stats")["money"]) < 280, "Estado disabled coherente con el dinero")
	var money_before: int = int(root.get_meta("gtp_stats")["money"])
	var disc_before: int = int(root.get_meta("gtp_stats")["discipline"])
	var bought: bool = main.buy_shop_item(0)
	assert(bought == true, "Compra del item 0 debe ser exitosa")
	var stats_after = root.get_meta("gtp_stats")
	assert(int(stats_after["money"]) == money_before - 100, "Dinero debe descontar $100")
	assert(int(stats_after["discipline"]) == disc_before + 10, "Disciplina debe subir +10")
	main._close_shop_panel()
	assert(main.shop_panel.visible == false, "ShopPanel debe cerrarse")
	print("  -> Tienda (compra, descuento de dinero y stats): OK")

	# 4. Ficha RPG: abrir, validar contenido y cerrar
	main._open_rpg_panel()
	assert(main.rpg_panel != null and main.rpg_panel.visible == true, "RpgSheetPanel debe abrirse")
	assert("RyuTest" in main.rpg_title_label.text and "Nivel" in main.rpg_title_label.text, "Ficha RPG debe mostrar nombre y nivel")
	assert("Disciplina:" in main.rpg_stats_label.text and ("$%d" % int(stats_after["money"])) in main.rpg_stats_label.text, "Ficha RPG debe mostrar stats y dinero actualizados")
	main._close_rpg_panel()
	assert(main.rpg_panel.visible == false, "RpgSheetPanel debe cerrarse")
	print("  -> Ficha de personaje RPG: OK")

	# 5. FightArena: verificar que pelea callejera en J8 NO salta jornada (solo partidos avanzan matchday)
	var arena_scene = load("res://scenes/FightArena.tscn")
	assert(arena_scene != null, "FightArena.tscn debe cargar")
	var arena = arena_scene.instance()
	arena.is_pitch_brawl = false
	gs.story_phase = "LEAGUE"
	var j8_stats = root.get_meta("gtp_stats")
	j8_stats["matchday"] = 8
	root.set_meta("gtp_stats", j8_stats)
	root.add_child(arena)
	arena.player_round_wins = 1
	arena._finish_fight(true)
	assert(int(root.get_meta("gtp_stats")["matchday"]) == 8, "Pelea callejera en LEAGUE NO debe avanzar matchday")
	assert(gs.story_phase == "LEAGUE", "Debe mantenerse en LEAGUE hasta jugar el partido de J8")
	arena.queue_free()
	print("  -> Pelea callejera en LEAGUE no salta jornadas: OK")

	main.queue_free()
	gs.reset_save()
	print("==================================================")
	print("TEST HUB, TIENDA, RPG Y AVANCE POST-PELEA: OK")
	print("==================================================")
	quit(0)
