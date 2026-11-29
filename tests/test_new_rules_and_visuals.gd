extends SceneTree

# Test headless para validar las reglas añadidas:
# 1. Visión del árbitro (<= 18m & dot >= 0.35, o <= 2.5m) y no-tarjeta si no ve la jugada.
# 2. Saque de banda asignado a LB/RB sin fuera de juego.
# 3. Tácticas de compactación (X * 0.68) al defender, amplitud (X * 1.18) al atacar y defensa <= 24.2.
# 4. FightArena / Fighter: Visual.visible == false y modo pitch_brawl limpio.

func _init():
	print("==================================================")
	print("[TEST] Nuevas Reglas: Árbitro, Saques, Tácticas y FightArena 3D")
	print("==================================================")

	# 1. Referee vision
	var ref_script = load("res://scripts/Referee.gd")
	var ref = ref_script.new()
	root.add_child(ref)
	ref.global_transform.origin = Vector3(0.0, 0.8, 0.0)
	ref.facing_direction = Vector3(0.0, 0.0, -1.0)

	assert(ref.can_see_position(Vector3(0.0, 0.8, -10.0)) == true, "Debe ver al frente dentro de 18m")
	assert(ref.can_see_position(Vector3(0.0, 0.8, -19.0)) == false, "No debe ver > 18m")
	assert(ref.can_see_position(Vector3(0.0, 0.8, 2.0)) == true, "Debe ver <= 2.5m a su espalda")
	assert(ref.can_see_position(Vector3(0.0, 0.8, 5.0)) == false, "No debe ver a 5m a su espalda")
	print("  -> Referee.can_see_position (18m, dot>=0.35, <=2.5m): OK")

	# 2. MatchRules: out_of_vision & throw_in
	var pitch_scene = load("res://scenes/FootballPitch.tscn")
	var pitch = pitch_scene.instance()
	root.add_child(pitch)

	var rules_list = get_nodes_in_group("match_rules")
	var ref_list = get_nodes_in_group("referee")
	assert(rules_list.size() > 0 and ref_list.size() > 0, "FootballPitch debe tener MatchRules y Referee")
	var rules = rules_list[0]
	var pitch_ref = ref_list[0]
	pitch_ref.global_transform.origin = Vector3(0.0, 0.8, 0.0)
	pitch_ref.facing_direction = Vector3(0.0, 0.0, -1.0)

	var ryu = get_nodes_in_group("player")[0]
	var opp = get_nodes_in_group("opponents")[0]
	var res_blind = rules.report_foul(ryu, opp, Vector3(0.0, 0.8, 12.0), 1.5, true)
	assert(res_blind.get("called", true) == false and res_blind.get("reason", "") == "out_of_vision", "Si el árbitro no ve la jugada, no pita falta ni saca tarjeta")
	print("  -> MatchRules.report_foul sin visión arbitral: OK")

	# Throw-in LB / RB & no offside
	rules.pending_restart_spot = Vector3(-18.6, 0.25, 0.0)
	var lb_taker = rules._find_restart_taker(1, "throw_in")
	assert(lb_taker != null and lb_taker.tactical_slot in ["LB", "LWB"], "Saque de banda izquierdo aliado debe ser LB")
	rules.pending_restart_spot = Vector3(18.6, 0.25, 0.0)
	var rb_taker = rules._find_restart_taker(1, "throw_in")
	assert(rb_taker != null and rb_taker.tactical_slot in ["RB", "RWB"], "Saque de banda derecho aliado debe ser RB")
	rules.throw_in_no_offside_timer = 1.8
	assert(rules.check_offside(lb_taker, ryu, Vector3(-18.6, 0.25, 0.0)) == false, "Sin fuera de juego en saque de banda")
	print("  -> Saques de banda por LB/RB y sin fuera de juego: OK")

	# 3. FootballAI tactics & GK line rule
	var def_pos = lb_taker._get_tactical_home_pos(Vector3(0.0, 0.25, 0.0), false)
	var atk_pos = lb_taker._get_tactical_home_pos(Vector3(0.0, 0.25, 0.0), true)
	assert(abs(def_pos.x) < abs(atk_pos.x), "Defensa debe compactar anchura (X*0.68) vs ataque (X*1.18)")
	assert(def_pos.z <= 24.2 and atk_pos.z <= 24.2, "Ningún defensa aliado debe bajar más atrás que Z=24.2")
	print("  -> Tácticas de compactación/amplitud y límite Z=24.2: OK")

	# 4. FightArena & Fighter
	var arena_scene = load("res://scenes/FightArena.tscn")
	var arena = arena_scene.instance()
	arena.is_pitch_brawl = true
	root.add_child(arena)
	var p_fighter = arena.get_node("Player")
	assert(p_fighter.visual_root.visible == false, "Fighter Visual 2D debe permanecer oculto")
	var hint = arena.get_node("CanvasLayer/ControlsHint")
	assert(hint.margin_top == -24.0, "ControlsHint debe compactarse para no tapar luchadores")
	print("  -> FightArena pitch_brawl y Fighter Visual oculto: OK")

	print("==================================================")
	print("TODAS LAS NUEVAS REGLAS Y VISUALES VERIFICADOS OK")
	print("==================================================")
	quit()
