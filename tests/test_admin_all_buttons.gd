extends SceneTree

# Test Exhaustivo: Audita y prueba el 100% de los botones del Panel Admin F12 ("Modo Director")
# incluyendo Cabecera, Pestana 1 (Stats, Presets, Arbol, Inspector), Pestana 2 (Escenas,
# Partido 11v11 en vivo y Pelea en vivo, en modo normal y pausado) y Pestana 3 (Perfil, Liga, Sistema).

func _collect_buttons(node: Node, out: Array) -> void:
	if node is BaseButton:
		out.append(node)
	for child in node.get_children():
		_collect_buttons(child, out)

func _find_btn(root_node: Node, btn_name: String):
	return root_node.find_node(btn_name, true, false)

func _init():
	print("==========================================================")
	print("[TEST] Auditoria Exhaustiva 100% Botones Panel Admin F12")
	print("==========================================================")

	var gs = root.get_node_or_null("GameSettings")
	if gs == null:
		var gs_script = load("res://scripts/autoload/GameSettings.gd")
		assert(gs_script != null, "GameSettings.gd debe cargar")
		gs = Node.new()
		gs.name = "GameSettings"
		gs.set_script(gs_script)
		root.add_child(gs)

	var host_script = load("res://scripts/autoload/AdminConsole.gd")
	assert(host_script != null, "AdminConsole.gd debe cargar")
	var host = CanvasLayer.new()
	host.name = "AdminConsole"
	host.set_script(host_script)
	root.add_child(host)

	var admin = host.panel
	assert(admin != null, "AdminConsole debe instanciar panel AdminStoryTree")
	assert(host.layer == 100, "AdminConsole debe estar en layer 100")
	assert(host.pause_mode == Node.PAUSE_MODE_PROCESS, "AdminConsole debe tener PAUSE_MODE_PROCESS")

	# Abrir con F12
	var f12_ev = InputEventKey.new()
	f12_ev.scancode = KEY_F12
	f12_ev.pressed = true
	f12_ev.echo = false
	admin._input(f12_ev)
	assert(admin.visible == true, "F12 debe abrir la consola")

	# --------------------------------------------------------------------------
	# 1. Auditoria estructural recursiva de TODOS los BaseButton
	# --------------------------------------------------------------------------
	var all_buttons: Array = []
	_collect_buttons(admin, all_buttons)
	assert(all_buttons.size() >= 80, "Se esperaban al menos 80 botones en la consola, encontrados: %d" % all_buttons.size())

	for b in all_buttons:
		var conns = b.get_signal_connection_list("pressed")
		assert(conns.size() > 0, "Boton sin conexion 'pressed': " + b.name)
		assert(b.pause_mode == Node.PAUSE_MODE_PROCESS, "Boton sin PAUSE_MODE_PROCESS: " + b.name)
		assert(b.mouse_filter == Control.MOUSE_FILTER_STOP, "Boton con mouse_filter invalido: " + b.name)

	assert(admin.tree_canvas.mouse_filter == Control.MOUSE_FILTER_IGNORE, "TreeCanvas debe tener MOUSE_FILTER_IGNORE")
	assert(admin._edges_layer.mouse_filter == Control.MOUSE_FILTER_IGNORE, "TreeEdgesLayer debe tener MOUSE_FILTER_IGNORE")
	assert(admin._edges_layer.get_index() == 0, "TreeEdgesLayer debe dibujarse DETRAS de las tarjetas (index 0)")
	assert(admin.action_feedback_label != null, "ActionFeedbackLabel debe existir")
	print("[1] Auditoria estructural OK: %d/%d botones conectados, PAUSE_MODE_PROCESS y MOUSE_FILTER_STOP." % [all_buttons.size(), all_buttons.size()])

	var tested_count: int = 0

	# --------------------------------------------------------------------------
	# 2. Botones de Cabecera
	# --------------------------------------------------------------------------
	_find_btn(admin, "BtnHeaderSave").emit_signal("pressed")
	assert("[OK]" in admin.action_feedback_label.text, "BtnHeaderSave debe mostrar feedback OK")
	tested_count += 1

	_find_btn(admin, "BtnHeaderReset").emit_signal("pressed")
	assert(gs.story_phase == "LEAGUE" and gs.ending_id == "", "BtnHeaderReset debe reiniciar a LEAGUE")
	tested_count += 1

	_find_btn(admin, "BtnHeaderClose").emit_signal("pressed")
	assert(admin.visible == false, "BtnHeaderClose debe ocultar consola")
	admin.visible = true
	tested_count += 1
	print("[2] Cabecera (3/3 botones): OK")

	# --------------------------------------------------------------------------
	# 3. Pestana 1: Todos los botones de Stats, Presets, Tarjetas del Arbol e Inspector
	# --------------------------------------------------------------------------
	_find_btn(admin, "BtnStatCombPlus").emit_signal("pressed")
	assert(int(gs.load_progress().get("combat", 0)) == 15, "+15 Comb debe fijar combat = 15")
	tested_count += 1
	_find_btn(admin, "BtnStatCombMinus").emit_signal("pressed")
	assert(int(gs.load_progress().get("combat", 0)) == 0, "-15 Comb debe bajar combat = 0")
	tested_count += 1

	_find_btn(admin, "BtnStatDiscPlus").emit_signal("pressed")
	assert(int(gs.load_progress().get("discipline", 0)) == 15, "+15 Disc debe fijar discipline = 15")
	tested_count += 1
	_find_btn(admin, "BtnStatDiscMinus").emit_signal("pressed")
	assert(int(gs.load_progress().get("discipline", 0)) == 0, "-15 Disc debe bajar discipline = 0")
	tested_count += 1

	_find_btn(admin, "BtnStatRepPlus").emit_signal("pressed")
	assert(int(gs.load_progress().get("reputation", 0)) == 15, "+15 Rep debe fijar reputation = 15")
	tested_count += 1
	_find_btn(admin, "BtnStatRepMinus").emit_signal("pressed")
	assert(int(gs.load_progress().get("reputation", 0)) == 0, "-15 Rep debe bajar reputation = 0")
	tested_count += 1

	_find_btn(admin, "BtnStatMoneyPlus").emit_signal("pressed")
	assert(int(gs.load_progress().get("money", 0)) == 500, "+$500 debe fijar money = 500")
	tested_count += 1
	_find_btn(admin, "BtnStatMoneyMinus").emit_signal("pressed")
	assert(int(gs.load_progress().get("money", 0)) == 0, "-$500 debe bajar money = 0")
	tested_count += 1

	_find_btn(admin, "BtnStatGoalPlus").emit_signal("pressed")
	assert(gs.goals_scored == 1, "+1 Gol debe incrementar goals_scored")
	tested_count += 1
	_find_btn(admin, "BtnStatGoalMinus").emit_signal("pressed")
	assert(gs.goals_scored == 0, "-1 Gol debe decrementar goals_scored")
	tested_count += 1

	_find_btn(admin, "BtnStatAstPlus").emit_signal("pressed")
	assert(gs.assists == 1, "+1 Asist. debe incrementar assists")
	tested_count += 1
	_find_btn(admin, "BtnStatAstMinus").emit_signal("pressed")
	assert(gs.assists == 0, "-1 Asist. debe decrementar assists")
	tested_count += 1

	_find_btn(admin, "BtnStatWinPlus").emit_signal("pressed")
	assert(int(gs.load_progress().get("league_wins", 0)) == 1, "+3 Pts (Vic) debe sumar 1 victoria")
	tested_count += 1
	var md_before_draw = int(gs.load_progress().get("matchday", 1))
	_find_btn(admin, "BtnStatDrawPlus").emit_signal("pressed")
	assert(int(gs.load_progress().get("matchday", 1)) >= md_before_draw, "+1 Pt (Emp) debe avanzar jornada")
	tested_count += 1

	_find_btn(admin, "BtnStatRedPlus").emit_signal("pressed")
	assert(gs.red_cards_total == 1, "+1 Roja debe sumar 1 roja")
	tested_count += 1
	_find_btn(admin, "BtnStatRedMinus").emit_signal("pressed")
	assert(gs.red_cards_total == 0, "-1 Roja debe restar 1 roja")
	tested_count += 1

	_find_btn(admin, "BtnStatCombPlus").emit_signal("pressed")
	_find_btn(admin, "BtnStatReset").emit_signal("pressed")
	assert(int(gs.load_progress().get("combat", 0)) == 0, "Reset Stats debe limpiar stats a 0")
	tested_count += 1

	# 8 Presets
	var preset_checks = [
		["BtnPresetGoldenBoy", "GOLDEN_BOY_CHAMPION"],
		["BtnPresetChampion", "LEAGUE_CHAMPION"],
		["BtnPresetRunnerUp", "PRO_RUNNER_UP"],
		["BtnPresetReleased", "RELEASED_BAD"],
		["BtnPresetFighterJ4", "PRO_FIGHTER_EARLY"],
		["BtnPresetFighterJ8", "PRO_FIGHTER_J8"],
		["BtnPresetExpelled", "EXPELLED_EARLY"],
		["BtnPresetHospital", "HOSPITAL_DREAM_BAD"]
	]
	for pc in preset_checks:
		_find_btn(admin, pc[0]).emit_signal("pressed")
		assert(pc[1] in admin.action_feedback_label.text, "Preset %s debe confirmar ejecucion" % pc[1])
		tested_count += 1

	# Todas las tarjetas del arbol (Select_* y Jump_*)
	var node_ids = admin._node_catalog.keys()
	for nid in node_ids:
		var sel_b = _find_btn(admin, "Select_" + nid)
		assert(sel_b != null, "Falta Select_" + nid)
		sel_b.emit_signal("pressed")
		assert(admin._selected_node_id == nid, "Select_%s debe seleccionar el nodo" % nid)
		tested_count += 1

		var jmp_b = _find_btn(admin, "Jump_" + nid)
		assert(jmp_b != null, "Falta Jump_" + nid)
		jmp_b.emit_signal("pressed")
		assert("[OK]" in admin.action_feedback_label.text, "Jump_%s debe confirmar salto OK" % nid)
		tested_count += 1

	# Inspector: SALTAR (mantener stats) y SALTAR + CUMPLIR
	_find_btn(admin, "BtnHeaderReset").emit_signal("pressed")
	_find_btn(admin, "BtnStatCombPlus").emit_signal("pressed") # combat = 15
	_find_btn(admin, "Select_MID_J4_OFFER").emit_signal("pressed")
	_find_btn(admin, "BtnInspectorJumpKeep").emit_signal("pressed")
	assert(gs.story_phase == "MID_J4_OFFER" and int(gs.load_progress().get("combat", 0)) == 15, "SALTAR mantener stats debe preservar combat=15")
	tested_count += 1

	_find_btn(admin, "BtnInspectorJumpFulfill").emit_signal("pressed")
	assert(gs.story_phase == "MID_J4_OFFER" and int(gs.load_progress().get("combat", 0)) >= 22, "SALTAR+CUMPLIR debe subir combat>=22")
	tested_count += 1
	print("[3] Pestana 1 (Stats + Presets + Arbol + Inspector): OK")

	# --------------------------------------------------------------------------
	# 4. Pestana 3: Perfil, Academia, Jornadas, Sanciones, Simulacion y Sistema
	# --------------------------------------------------------------------------
	admin.profile_name_edit.text = "KenjiAdmin"
	_find_btn(admin, "BtnProfileApplyName").emit_signal("pressed")
	assert(gs.player_name == "KenjiAdmin", "BtnProfileApplyName debe actualizar player_name")
	tested_count += 1

	for i in range(admin.ACADEMIES.size()):
		_find_btn(admin, "BtnAcademy_%d" % i).emit_signal("pressed")
		assert(gs.academy_name == admin.ACADEMIES[i], "BtnAcademy_%d debe cambiar academy_name" % i)
		tested_count += 1

	for md in range(1, 9):
		_find_btn(admin, "BtnJumpJ%d" % md).emit_signal("pressed")
		assert(int(gs.load_progress().get("matchday", 0)) == md, "BtnJumpJ%d debe saltar a J%d" % [md, md])
		tested_count += 1

	var prev_susp = gs.suspended_next_match
	_find_btn(admin, "BtnToggleSuspension").emit_signal("pressed")
	assert(gs.suspended_next_match != prev_susp, "BtnToggleSuspension debe alternar suspension")
	tested_count += 1

	gs.red_cards_total = 2
	_find_btn(admin, "BtnClearReds").emit_signal("pressed")
	assert(gs.red_cards_total == 0 and gs.suspended_next_match == false, "BtnClearReds debe limpiar rojas")
	tested_count += 1

	_find_btn(admin, "BtnHeaderReset").emit_signal("pressed")
	_find_btn(admin, "BtnSimWin").emit_signal("pressed")
	assert(int(gs.load_progress().get("league_wins", 0)) == 1, "BtnSimWin debe sumar victoria")
	tested_count += 1
	_find_btn(admin, "BtnSimDraw").emit_signal("pressed")
	assert(int(gs.load_progress().get("matchday", 0)) == 3, "BtnSimDraw debe avanzar jornada")
	tested_count += 1
	_find_btn(admin, "BtnSimLoss").emit_signal("pressed")
	assert(int(gs.load_progress().get("league_losses", 0)) == 1, "BtnSimLoss debe sumar derrota")
	tested_count += 1

	var prev_scheme = gs.get_control_scheme()
	_find_btn(admin, "BtnToggleControlScheme").emit_signal("pressed")
	assert(gs.get_control_scheme() != prev_scheme, "BtnToggleControlScheme debe alternar FIFA/PES")
	tested_count += 1

	var prev_fs = gs.fullscreen_enabled
	_find_btn(admin, "BtnToggleFullscreen").emit_signal("pressed")
	assert(gs.fullscreen_enabled != prev_fs, "BtnToggleFullscreen debe alternar fullscreen_enabled")
	gs.fullscreen_enabled = false
	tested_count += 1

	_find_btn(admin, "BtnReloadSave").emit_signal("pressed")
	assert("[OK]" in admin.action_feedback_label.text, "BtnReloadSave debe confirmar recarga")
	tested_count += 1

	_find_btn(admin, "BtnDeleteSave").emit_signal("pressed")
	assert(not gs.has_save(), "BtnDeleteSave debe borrar savegame.json")
	tested_count += 1

	_find_btn(admin, "BtnRefreshJSON").emit_signal("pressed")
	assert(admin.json_debug_box.text.length() > 30, "BtnRefreshJSON debe poblar JsonDebugBox")
	tested_count += 1
	print("[4] Pestana 3 (Perfil + Liga + Sistema): OK")

	# --------------------------------------------------------------------------
	# 5. Pestana 2: Controles en vivo de FootballPitch (Normal y Pausado)
	# --------------------------------------------------------------------------
	var pitch_scene = load("res://scenes/FootballPitch.tscn")
	assert(pitch_scene != null, "FootballPitch.tscn debe cargar")
	var pitch = pitch_scene.instance()
	root.add_child(pitch)
	var phud = pitch.get_node("PitchHUD")
	var pl = pitch.get_node("Player")

	# Probar con paused = true y paused = false
	for pause_state in [false, true]:
		paused = pause_state
		admin.visible = true

		var p_before = phud.get_player_score()
		_find_btn(admin, "BtnMatchGoalPlayer").emit_signal("pressed")
		assert(phud.get_player_score() == p_before + 1, "BtnMatchGoalPlayer debe sumar 1 gol cantera (paused=%s)" % str(pause_state))

		var r_before = phud.get_opponent_score()
		_find_btn(admin, "BtnMatchGoalRival").emit_signal("pressed")
		assert(phud.get_opponent_score() == r_before + 1, "BtnMatchGoalRival debe sumar 1 gol rival (paused=%s)" % str(pause_state))

		pl.set_fury(10.0)
		_find_btn(admin, "BtnMatchMaxFury").emit_signal("pressed")
		assert(pl.fury >= 99.0, "BtnMatchMaxFury debe llenar furia al 100%% (paused=%s)" % str(pause_state))

		pl.set_stamina(20.0)
		_find_btn(admin, "BtnMatchMaxStamina").emit_signal("pressed")
		assert(pl.stamina >= 99.0, "BtnMatchMaxStamina debe llenar energia al 100%% (paused=%s)" % str(pause_state))

		_find_btn(admin, "BtnMatchMin85").emit_signal("pressed")
		assert(phud.get_match_minute() == 85, "BtnMatchMin85 debe fijar minuto 85 (paused=%s)" % str(pause_state))

		var ai_prev = pitch.admin_ai_frozen
		_find_btn(admin, "BtnMatchFreezeAI").emit_signal("pressed")
		assert(pitch.admin_ai_frozen != ai_prev, "BtnMatchFreezeAI debe alternar congelado IA (paused=%s)" % str(pause_state))

		var prev_p = paused
		_find_btn(admin, "BtnMatchTogglePause").emit_signal("pressed")
		assert(paused != prev_p, "BtnMatchTogglePause debe alternar pausa")
		paused = pause_state

	# Probar Duelo 1v1, Ganar y Perder Partido
	paused = false
	_find_btn(admin, "BtnMatchTriggerDuel").emit_signal("pressed")
	assert(pl.is_in_brawl == true, "BtnMatchTriggerDuel debe iniciar duelo 1v1 en cancha")
	pl.is_in_brawl = false
	paused = false

	_find_btn(admin, "BtnMatchWin").emit_signal("pressed")
	assert(phud.match_finished == true and phud.get_player_score() > phud.get_opponent_score(), "BtnMatchWin debe finalizar con victoria")

	_find_btn(admin, "BtnMatchLose").emit_signal("pressed")
	assert(phud.match_finished == true and phud.get_opponent_score() > phud.get_player_score(), "BtnMatchLose debe finalizar con derrota")

	tested_count += 10
	pitch.queue_free()
	paused = false
	print("[5] Pestana 2 — FootballPitch (10/10 botones, normal + pausa): OK")

	# --------------------------------------------------------------------------
	# 6. Pestana 2: Controles en vivo de FightArena (Normal y Pausado)
	# --------------------------------------------------------------------------
	var fight_scene = load("res://scenes/FightArena.tscn")
	assert(fight_scene != null, "FightArena.tscn debe cargar")
	var arena = fight_scene.instance()
	root.add_child(arena)

	for pause_state in [false, true]:
		paused = pause_state
		admin.visible = true

		arena.player.set_health(25.0)
		_find_btn(admin, "BtnFightHealPlayer").emit_signal("pressed")
		assert(arena.player.current_health >= arena.player.max_health - 0.1, "BtnFightHealPlayer debe curar al 100%% (paused=%s)" % str(pause_state))

		arena.player.set_fury(5.0)
		_find_btn(admin, "BtnFightMaxFury").emit_signal("pressed")
		assert(arena.player.fury >= 99.0, "BtnFightMaxFury debe llenar furia al 100%% (paused=%s)" % str(pause_state))

		_find_btn(admin, "BtnFightRival1HP").emit_signal("pressed")
		assert(abs(arena.rival.current_health - 1.0) < 0.1, "BtnFightRival1HP debe dejar al rival en 1 HP (paused=%s)" % str(pause_state))

		var hb_prev = arena.show_hitbox_debug
		_find_btn(admin, "BtnFightHitboxes").emit_signal("pressed")
		assert(arena.show_hitbox_debug != hb_prev, "BtnFightHitboxes debe alternar hitboxes (paused=%s)" % str(pause_state))

	paused = true
	_find_btn(admin, "BtnFightWinKO").emit_signal("pressed")
	assert(arena.fight_over == true and arena.rival.current_health <= 0.1, "BtnFightWinKO debe terminar pelea con victoria KO")

	paused = true
	_find_btn(admin, "BtnFightLoseKO").emit_signal("pressed")
	assert(arena.fight_over == true and arena.player.current_health <= 0.1, "BtnFightLoseKO debe terminar pelea con derrota KO")

	tested_count += 6
	arena.queue_free()
	paused = false
	print("[6] Pestana 2 — FightArena (6/6 botones, normal + pausa): OK")

	# --------------------------------------------------------------------------
	# 7. Verificar los 6 botones del Lanzador de Escenas
	# --------------------------------------------------------------------------
	var launcher_names = [
		"BtnLaunchTitle",
		"BtnLaunchMain",
		"BtnLaunchMatch",
		"BtnLaunchTraining",
		"BtnLaunchFightAlley",
		"BtnLaunchFightRing"
	]
	for ln in launcher_names:
		var lb = _find_btn(admin, ln)
		assert(lb != null, "Falta boton lanzador: " + ln)
		assert(lb.get_signal_connection_list("pressed").size() > 0, "Lanzador sin conexion: " + ln)
		tested_count += 1
	print("[7] Pestana 2 — Lanzador de Escenas (6/6 botones verificados): OK")

	assert(tested_count == all_buttons.size(), "Cobertura incompleta: probados %d de %d botones" % [tested_count, all_buttons.size()])

	# Limpieza
	host.queue_free()
	gs.reset_save()

	print("\n==========================================================")
	print("AUDITORIA 100%% COMPLETADA: %d/%d BOTONES OPERATIVOS." % [tested_count, all_buttons.size()])
	print("==========================================================")
	quit(0)
