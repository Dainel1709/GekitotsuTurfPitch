extends Control

onready var prologue_video_player = get_node_or_null("PrologueVideoPlayer")
onready var header_card = $MarginContainer/VBoxContainer/HeaderCard
onready var story_card = $MarginContainer/VBoxContainer/StoryCard
onready var player_header_label = $MarginContainer/VBoxContainer/HeaderCard/HeaderMargin/HeaderVBox/HeaderTopRow/PlayerHeaderLabel
onready var shop_button = get_node_or_null("MarginContainer/VBoxContainer/HeaderCard/HeaderMargin/HeaderVBox/HeaderTopRow/ShopButton")
onready var rpg_button = get_node_or_null("MarginContainer/VBoxContainer/HeaderCard/HeaderMargin/HeaderVBox/HeaderTopRow/RpgButton")
onready var config_button = $MarginContainer/VBoxContainer/HeaderCard/HeaderMargin/HeaderVBox/HeaderTopRow/ConfigButton
onready var stats_label = $MarginContainer/VBoxContainer/HeaderCard/HeaderMargin/HeaderVBox/StatsLabel
onready var league_label = $MarginContainer/VBoxContainer/HeaderCard/HeaderMargin/HeaderVBox/LeagueLabel
onready var balance_label = $MarginContainer/VBoxContainer/HeaderCard/HeaderMargin/HeaderVBox/BalanceLabel
onready var balance_bar_row = get_node_or_null("MarginContainer/VBoxContainer/HeaderCard/HeaderMargin/HeaderVBox/BalanceBarRow")
onready var balance_progress_bar = get_node_or_null("MarginContainer/VBoxContainer/HeaderCard/HeaderMargin/HeaderVBox/BalanceBarRow/BalanceProgressBar")
onready var badge_matchday_lbl = get_node_or_null("MarginContainer/VBoxContainer/HeaderCard/HeaderMargin/HeaderVBox/BadgesRow/BadgeMatchday/Label")
onready var badge_discipline_lbl = get_node_or_null("MarginContainer/VBoxContainer/HeaderCard/HeaderMargin/HeaderVBox/BadgesRow/BadgeDiscipline/Label")
onready var badge_combat_lbl = get_node_or_null("MarginContainer/VBoxContainer/HeaderCard/HeaderMargin/HeaderVBox/BadgesRow/BadgeCombat/Label")
onready var badge_reputation_lbl = get_node_or_null("MarginContainer/VBoxContainer/HeaderCard/HeaderMargin/HeaderVBox/BadgesRow/BadgeReputation/Label")
onready var badge_money_lbl = get_node_or_null("MarginContainer/VBoxContainer/HeaderCard/HeaderMargin/HeaderVBox/BadgesRow/BadgeMoney/Label")
onready var scene_banner_label = get_node_or_null("MarginContainer/VBoxContainer/StoryCard/StoryMargin/StoryVBox/SceneBannerLabel")
onready var act_banner_label = scene_banner_label
onready var description_label = get_node_or_null("MarginContainer/VBoxContainer/StoryCard/StoryMargin/StoryVBox/DescriptionLabel")
onready var continue_beat_label = get_node_or_null("MarginContainer/VBoxContainer/StoryCard/StoryMargin/StoryVBox/ContinueBeatLabel")
onready var transition_flash = get_node_or_null("TransitionFlash")
onready var decision_dim_overlay = get_node_or_null("DecisionDimOverlay")
onready var sparks_red = get_node_or_null("Background/SparksRed")
onready var sparks_blue = get_node_or_null("Background/SparksBlue")

onready var action_vbox = $MarginContainer/VBoxContainer/ActionVBox
onready var player_name_input = $MarginContainer/VBoxContainer/ActionVBox/PlayerNameInput
onready var choices_hbox = $MarginContainer/VBoxContainer/ActionVBox/ChoicesHBox
onready var left_button = $MarginContainer/VBoxContainer/ActionVBox/ChoicesHBox/LeftButton
onready var right_button = $MarginContainer/VBoxContainer/ActionVBox/ChoicesHBox/RightButton
onready var third_academy_button = $MarginContainer/VBoxContainer/ActionVBox/ChoicesHBox/ThirdAcademyButton

onready var bottom_bar = $MarginContainer/VBoxContainer/BottomBar
onready var match_button = $MarginContainer/VBoxContainer/BottomBar/MatchButton
onready var training_button = $MarginContainer/VBoxContainer/BottomBar/TrainingButton if has_node("MarginContainer/VBoxContainer/BottomBar/TrainingButton") else null
onready var fight_button = $MarginContainer/VBoxContainer/BottomBar/FightButton
onready var admin_button = $MarginContainer/VBoxContainer/BottomBar/AdminButton
onready var reset_button = $MarginContainer/VBoxContainer/BottomBar/ResetButton

var story_manager = null
var admin_panel = null

# --- Sistema de Viñetas Cinematográficas ---
var _story_beats: Array = []
var _beat_index: int = 0
var _beats_completed: bool = true
var _typewriter_tween = null
var _blink_tween = null
var _dim_tween = null
var _act_banner_tween = null
var _last_banner_act_key: String = ""
var _btn_base_x: Dictionary = {}
var _btn_base_y: Dictionary = {}
var _is_transitioning_scene: bool = false
var _pending_visibility: Dictionary = {}
var _pending_bottom_bar_visible: bool = false
var _post_match_night_mode: bool = false
var _skip_next_league_beats: bool = false
var _last_match_score_text: String = ""

func _clean(txt: String) -> String:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("sanitize_font_text"):
		return gs.sanitize_font_text(txt)
	return txt

const LEAGUE_RIVALS = [
	"Barrio Norte FC",
	"Deportivo Callejón",
	"Atlético San Cristóbal",
	"Real Chama",
	"Furia del Asfalto FC",
	"Titanes de Mérida",
	"Guerreros del Césped",
	"Club Deportivo Los Andes"
]

const ACADEMIES = [
	"Estudiantes de Mérida",
	"FC Barcelona Juvenil",
	"Real Madrid Castilla"
]

const ACADEMY_LOGOS = {
	"Estudiantes de Mérida": "res://assets/textures/logos/estudiantesdemerida.png",
	"FC Barcelona Juvenil": "res://assets/textures/logos/barcelona.png",
	"Real Madrid Castilla": "res://assets/textures/logos/realmadrid.png"
}

func _ready() -> void:
	if left_button:
		left_button.connect("pressed", self, "_on_left_choice_pressed")
	if right_button:
		right_button.connect("pressed", self, "_on_right_choice_pressed")
	if third_academy_button:
		third_academy_button.connect("pressed", self, "_on_third_academy_pressed")
	if match_button:
		match_button.connect("pressed", self, "_on_match_pressed")
	if training_button:
		training_button.connect("pressed", self, "_on_training_pressed")
	if fight_button:
		fight_button.connect("pressed", self, "_on_fight_pressed")
	if admin_button:
		admin_button.visible = false
		admin_button.connect("pressed", self, "_on_admin_pressed")
	if reset_button:
		reset_button.connect("pressed", self, "_on_reset_pressed")
	if config_button:
		config_button.connect("pressed", self, "_on_config_pressed")
	if shop_button:
		shop_button.connect("pressed", self, "_open_shop_panel")
	if rpg_button:
		rpg_button.connect("pressed", self, "_open_rpg_panel")
	if prologue_video_player:
		prologue_video_player.connect("finished", self, "_on_prologue_video_finished")
		config_button.text = "Config"

	_sync_from_save_file()
	if get_tree() and get_tree().root:
		if get_tree().root.has_meta("gtp_post_match_night"):
			_post_match_night_mode = bool(get_tree().root.get_meta("gtp_post_match_night"))
			get_tree().root.remove_meta("gtp_post_match_night")
		if get_tree().root.has_meta("gtp_last_match_result"):
			_last_match_score_text = str(get_tree().root.get_meta("gtp_last_match_result"))
			get_tree().root.remove_meta("gtp_last_match_result")
		if get_tree().root.has_meta("gtp_skip_league_beats"):
			_skip_next_league_beats = bool(get_tree().root.get_meta("gtp_skip_league_beats"))
			get_tree().root.remove_meta("gtp_skip_league_beats")
	_setup_story_manager()
	_setup_admin_panel()
	_setup_title_confirm_panel()
	_setup_shop_panel()
	_setup_rpg_panel()
	_connect_tekken_button_fx()
	var so = get_node_or_null("/root/SettingsOverlay")
	if so and so.has_signal("settings_closed") and not so.is_connected("settings_closed", self, "_setup_focus"):
		so.connect("settings_closed", self, "_setup_focus")
	update_ui()

func _exit_tree() -> void:
	for tw in [_typewriter_tween, _blink_tween, _dim_tween, _act_banner_tween]:
		if tw and tw.is_valid():
			tw.kill()
	_typewriter_tween = null
	_blink_tween = null
	_dim_tween = null
	_act_banner_tween = null

var title_confirm_panel = null
var title_confirm_no_btn = null
var title_confirm_yes_btn = null

func _setup_title_confirm_panel() -> void:
	if title_confirm_panel:
		return
	var layer = CanvasLayer.new()
	layer.name = "TitleConfirmLayer"
	layer.layer = 30
	add_child(layer)

	title_confirm_panel = PanelContainer.new()
	title_confirm_panel.name = "TitleConfirmPanel"
	title_confirm_panel.theme = preload("res://scenes/fonts/MenuTheme.tres")
	title_confirm_panel.anchor_left = 0.5
	title_confirm_panel.anchor_top = 0.5
	title_confirm_panel.anchor_right = 0.5
	title_confirm_panel.anchor_bottom = 0.5
	title_confirm_panel.margin_left = -210.0
	title_confirm_panel.margin_top = -80.0
	title_confirm_panel.margin_right = 210.0
	title_confirm_panel.margin_bottom = 80.0
	title_confirm_panel.visible = false
	layer.add_child(title_confirm_panel)

	var vbox = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGN_CENTER
	title_confirm_panel.add_child(vbox)

	var lbl = Label.new()
	lbl.text = "Volver a la Pantalla de Titulo?"
	lbl.align = Label.ALIGN_CENTER
	lbl.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	lbl.add_color_override("font_color_shadow", Color(0, 0, 0, 0.85))
	lbl.add_constant_override("shadow_offset_x", 1)
	lbl.add_constant_override("shadow_offset_y", 2)
	vbox.add_child(lbl)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGN_CENTER
	vbox.add_child(hbox)

	title_confirm_no_btn = Button.new()
	title_confirm_no_btn.name = "ConfirmNoButton"
	title_confirm_no_btn.text = "No"
	title_confirm_no_btn.rect_min_size = Vector2(110, 38)
	title_confirm_no_btn.connect("pressed", self, "_hide_title_confirm")
	hbox.add_child(title_confirm_no_btn)

	title_confirm_yes_btn = Button.new()
	title_confirm_yes_btn.name = "ConfirmYesButton"
	title_confirm_yes_btn.text = "Si"
	title_confirm_yes_btn.rect_min_size = Vector2(110, 38)
	title_confirm_yes_btn.connect("pressed", self, "_on_confirm_return_to_title")
	hbox.add_child(title_confirm_yes_btn)

	title_confirm_no_btn.focus_neighbour_right = title_confirm_yes_btn.get_path()
	title_confirm_no_btn.focus_neighbour_left = title_confirm_yes_btn.get_path()
	title_confirm_yes_btn.focus_neighbour_left = title_confirm_no_btn.get_path()
	title_confirm_yes_btn.focus_neighbour_right = title_confirm_no_btn.get_path()

func _show_title_confirm() -> void:
	_setup_title_confirm_panel()
	if title_confirm_panel:
		title_confirm_panel.visible = true
	if title_confirm_no_btn:
		title_confirm_no_btn.grab_focus()

func _hide_title_confirm() -> void:
	if title_confirm_panel:
		title_confirm_panel.visible = false
	_setup_focus()

func _on_confirm_return_to_title() -> void:
	get_tree().paused = false
	get_tree().change_scene("res://scenes/TitleScreen.tscn")

func _input(event) -> void:
	var so = get_node_or_null("/root/SettingsOverlay")
	if so and so.has_method("is_open") and so.is_open():
		return

	if event is InputEventMouseMotion and is_inside_tree():
		var vp_size = get_viewport_rect().size
		if vp_size.x > 0.0 and vp_size.y > 0.0:
			var nx = (event.position.x / vp_size.x - 0.5) * 2.0
			var ny = (event.position.y / vp_size.y - 0.5) * 2.0
			if sparks_red:
				sparks_red.position = Vector2(90.0 - nx * 14.0, 560.0 - ny * 8.0)
			if sparks_blue:
				sparks_blue.position = Vector2(930.0 - nx * 14.0, 560.0 - ny * 8.0)

	if admin_panel and admin_panel.visible:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE):
			admin_panel.visible = false
			get_tree().set_input_as_handled()
			_setup_focus()
		return

	if shop_panel and shop_panel.visible:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE):
			get_tree().set_input_as_handled()
			_close_shop_panel()
		return

	if rpg_panel and rpg_panel.visible:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE):
			get_tree().set_input_as_handled()
			_close_rpg_panel()
		return

	if title_confirm_panel and title_confirm_panel.visible:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE):
			get_tree().set_input_as_handled()
			_hide_title_confirm()
		return

	var is_joy_start = (event is InputEventJoypadButton and event.pressed and (event.button_index == JOY_BUTTON_11 or event.button_index == JOY_BUTTON_9))
	var is_esc = (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE)
	if is_joy_start:
		get_tree().set_input_as_handled()
		_on_config_pressed()
	elif event.is_action_pressed("ui_cancel") or is_esc:
		get_tree().set_input_as_handled()
		_show_title_confirm()
	elif not _beats_completed:
		var is_accept = event.is_action_pressed("ui_accept") or event.is_action_pressed("psp_cross") or (event is InputEventKey and event.pressed and not event.echo and (event.scancode == KEY_Z or event.scancode == KEY_ENTER))
		if is_accept:
			get_tree().set_input_as_handled()
			advance_story_beat()

func _setup_admin_panel() -> void:
	var admin_script = load("res://scripts/AdminStoryTree.gd")
	if admin_script:
		admin_panel = Control.new()
		admin_panel.set_script(admin_script)
		admin_panel.name = "AdminStoryPanel"
		admin_panel.visible = false
		add_child(admin_panel)

func _toggle_admin_panel() -> void:
	if admin_panel:
		admin_panel.visible = not admin_panel.visible
		if admin_panel.visible and admin_panel.has_method("refresh_tree"):
			admin_panel.refresh_tree()

func _setup_story_manager() -> void:
	if ClassDB.class_exists("GekitotsuStoryManager"):
		if ClassDB.has_method("can_instantiate") and ClassDB.can_instantiate("GekitotsuStoryManager"):
			story_manager = ClassDB.instantiate("GekitotsuStoryManager")
		elif ClassDB.has_method("can_instance") and ClassDB.can_instance("GekitotsuStoryManager"):
			story_manager = ClassDB.instance("GekitotsuStoryManager")
		if story_manager:
			add_child(story_manager)

func _sync_from_save_file() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var save_data = gs.load_progress() if (gs and gs.has_method("has_save") and gs.has_save() and gs.has_method("load_progress")) else {}
	var cur_stats = _get_persistent_stats()
	for k in ["discipline", "combat", "money", "reputation", "matchday", "day_action_used_md", "league_wins", "league_losses"]:
		if save_data.has(k):
			cur_stats[k] = save_data[k]
	get_tree().root.set_meta("gtp_stats", cur_stats)

func get_current_rival_name(matchday: int) -> String:
	var idx = int(max(0, matchday - 1)) % LEAGUE_RIVALS.size()
	return LEAGUE_RIVALS[idx]

func _reset_action_buttons_state() -> void:
	if player_name_input:
		player_name_input.visible = false
	for b in [left_button, right_button, third_academy_button, match_button, training_button, fight_button, reset_button]:
		if b:
			b.visible = false
	if bottom_bar:
		bottom_bar.visible = false

func update_ui() -> void:
	_reset_action_buttons_state()
	var gs = get_node_or_null("/root/GameSettings")
	var meta_stats = _get_persistent_stats()
	var matchday = int(meta_stats.get("matchday", 1))
	var wins = int(meta_stats.get("league_wins", 0))
	var losses = int(meta_stats.get("league_losses", 0))
	var draws = max(0, (matchday - 1) - wins - losses)
	var points = wins * 3 + draws
	var table_pos = 1 if points >= 19 else (2 if points >= 15 else 3)

	var current_phase = gs.story_phase if gs else "LEAGUE"
	var current_ending = gs.ending_id if gs else ""
	var pname = gs.player_name if gs else "Ryu"
	var academy = gs.academy_name if gs else "Estudiantes de Mérida"
	var goals = gs.goals_scored if gs else 0
	var assists = gs.assists if gs else 0
	var ga_total = goals + assists
	var red_cards = gs.red_cards_total if gs else 0

	var d_val = int(meta_stats.get("discipline", 0))
	var c_val = int(meta_stats.get("combat", 0))
	var r_val = int(meta_stats.get("reputation", 0))
	var m_val = int(meta_stats.get("money", 0))

	# Rebalancear árbol narrativo DeSiGNAR
	var branch_name = "Rama Doble Vida"
	var delta_val = 0
	var f_score = 0
	var s_score = 0
	var dyn_title = ""
	var dyn_prompt = ""

	if story_manager and story_manager.has_method("rebalance_story_tree"):
		story_manager.rebalance_story_tree(c_val, d_val, r_val, goals, assists, red_cards, matchday)
		branch_name = story_manager.get_active_branch_name()
		delta_val = int(story_manager.get_balance_delta())
		f_score = int(story_manager.get_football_score()) if story_manager.has_method("get_football_score") else 0
		s_score = int(story_manager.get_street_score()) if story_manager.has_method("get_street_score") else 0
		dyn_title = story_manager.get_dynamic_event_title() if story_manager.has_method("get_dynamic_event_title") else ""
		dyn_prompt = story_manager.get_dynamic_event_prompt() if story_manager.has_method("get_dynamic_event_prompt") else ""

	if gs and gs.has_method("rebalance_story_tree"):
		gs.rebalance_story_tree(c_val, d_val, r_val, goals, assists, red_cards, matchday)
		if not (story_manager and story_manager.has_method("rebalance_story_tree")):
			branch_name = gs.get_active_branch_name()
			delta_val = int(gs.get_balance_delta())
			f_score = int(gs.football_score)
			s_score = int(gs.street_score)
			dyn_title = gs.dynamic_event_title
			dyn_prompt = gs.dynamic_event_prompt

	# Actualizar Cabecera Superior
	if player_header_label:
		var club_text = "Sin club aun" if current_phase in ["CREATE_PLAYER", "PROLOGUE_HIT", "SELECT_ACADEMY"] else academy
		player_header_label.text = _clean("Canterano: %s - Club: %s" % [pname, club_text])

	if stats_label:
		stats_label.visible = false

	if badge_matchday_lbl:
		badge_matchday_lbl.text = "JORNADA %d/8" % min(8, matchday)
	if badge_discipline_lbl:
		badge_discipline_lbl.text = "DISCIPLINA: %d" % d_val
	if badge_combat_lbl:
		badge_combat_lbl.text = "COMBATE: %d" % c_val
	if badge_reputation_lbl:
		badge_reputation_lbl.text = "REPUTACION: %d" % r_val
	if badge_money_lbl:
		badge_money_lbl.text = "DINERO: $%d" % m_val

	if balance_progress_bar:
		balance_progress_bar.value = clamp(50.0 + float(delta_val) * 0.8, 5.0, 95.0)
	if balance_bar_row:
		balance_bar_row.visible = false
	if league_label:
		league_label.visible = false
	if balance_label:
		balance_label.text = "Tendencia del Árbol: %s (%+d)" % [branch_name, delta_val]
		balance_label.visible = false

	var show_hub_tools = not (current_phase in ["CREATE_PLAYER", "PROLOGUE_HIT", "SELECT_ACADEMY", "ENDING"])
	if shop_button:
		shop_button.visible = show_hub_tools
	if rpg_button:
		rpg_button.visible = show_hub_tools

	# Limpiar iconos de cantera antes de despachar la fase actual
	_clear_choice_button_logos()
	_update_prologue_video_layer(current_phase == "PROLOGUE_HIT")

	# Despacho por fase narrativa
	if current_phase == "ENDING" and current_ending != "":
		_show_ending_screen(gs, meta_stats)
		return
	if current_phase == "CREATE_PLAYER":
		_show_create_player_screen(gs)
		return
	if current_phase == "PROLOGUE_HIT":
		_show_prologue_hit_screen(gs)
		return
	if current_phase == "SELECT_ACADEMY":
		_show_select_academy_screen(gs)
		return
	if current_phase == "MID_J4_OFFER":
		_show_j4_offer_screen(gs, meta_stats)
		return
	if current_phase == "AMBUSH_J6_BRAWL":
		_show_ambush_j6_screen(gs, meta_stats)
		return
	if current_phase == "POST_J8_CHOICE":
		_show_post_j8_screen(gs, meta_stats)
		return
	if current_phase == "FINAL_BRAWL":
		_show_final_brawl_screen(gs, meta_stats)
		return

	# --- MODO NORMAL: LEAGUE ---
	var rival_name = get_current_rival_name(matchday)
	if player_header_label:
		player_header_label.text = _clean("%s (%s) - J%d vs %s" % [pname, academy, min(8, matchday), rival_name])

	if player_name_input:
		player_name_input.visible = false
	if third_academy_button:
		third_academy_button.visible = false

	if story_manager:
		var title = story_manager.get_current_title() if story_manager.has_method("get_current_title") else ""
		var prompt = story_manager.get_current_prompt() if story_manager.has_method("get_current_prompt") else ""
		var is_over = story_manager.is_career_over() if story_manager.has_method("is_career_over") else false

		if is_over:
			if left_button:
				left_button.visible = false
			if right_button:
				right_button.visible = false
			var ending = story_manager.get_ending_summary() if story_manager.has_method("get_ending_summary") else ""
			_show_bottom_bar(true, matchday <= 8, true, false, true, false)
			_start_story_beats([
				{"banner": "FIN DEL CAMINO", "text": "*** FIN DEL CAMINO! ***\n" + ending}
			], true)
		else:
			if _post_match_night_mode:
				if left_button:
					left_button.visible = true
					left_button.text = "[CANTERA] Quedarse a entrenar (+Disciplina)"
				if right_button:
					right_button.visible = true
					right_button.text = "[CALLEJON] Pelea clandestina (+Combate, +$)"
				_show_bottom_bar(false, false, false, false, false, false)
				var score_note = (" (%s)" % _last_match_score_text) if _last_match_score_text != "" else ""
				_start_story_beats([
					{"banner": "NOCHE TRAS EL PARTIDO", "text": "Tras el pitido final%s, cae la noche sobre la ciudad. Dedicas la noche a entrenar con disciplina o sales a ganar dinero y respeto en el callejon?" % score_note}
				], true)
			else:
				var action_used: bool = (int(meta_stats.get("day_action_used_md", 0)) >= matchday)
				if left_button:
					left_button.visible = not action_used
					left_button.text = "[CANTERA] Quedarse a entrenar (+Disciplina)"
				if right_button:
					right_button.visible = not action_used
					right_button.text = "[CALLEJON] Pelea clandestina (+Combate, +$)"
				_show_bottom_bar(true, matchday <= 8, true, false, true, false)
				if gs and gs.suspended_next_match and matchday <= 8 and match_button:
					match_button.text = "Cumplir Suspension (Simular J%d)" % min(8, matchday)
				elif match_button:
					match_button.text = "Jugar Partido (Jornada %d)" % min(8, matchday)

				var susp_note = "\n\n(SUSPENSION - 1 JORNADA DE SANCION) Cumple tu sancion antes del siguiente partido." if (gs and gs.suspended_next_match and matchday <= 8) else ""
				var skip_b = _skip_next_league_beats
				_skip_next_league_beats = false
				_start_story_beats([
					{"banner": "JORNADA %d // CANTERA DE DIA" % min(8, matchday), "text": "%s\n\n%s" % [title, prompt]},
					{"banner": "JORNADA %d // ENCRUCIJADA" % min(8, matchday), "text": "%s%s" % [dyn_prompt, susp_note]}
				], skip_b)
	else:
		if _post_match_night_mode:
			if left_button:
				left_button.visible = true
				left_button.text = "[CANTERA] Quedarse a entrenar (+15 Disciplina)"
			if right_button:
				right_button.visible = true
				right_button.text = "[CALLEJON] Pelea clandestina (+5 Combate, +$500)"
			_show_bottom_bar(false, false, false, false, false, false)
			var score_note_fb = (" (%s)" % _last_match_score_text) if _last_match_score_text != "" else ""
			_start_story_beats([
				{"banner": "NOCHE TRAS EL PARTIDO", "text": "Tras el pitido final%s, cae la noche sobre la ciudad. Dedicas la noche a entrenar con disciplina o sales a ganar dinero y respeto en el callejon?" % score_note_fb}
			], true)
		else:
			var action_used_fb: bool = (int(meta_stats.get("day_action_used_md", 0)) >= matchday)
			if left_button:
				left_button.visible = not action_used_fb
				left_button.text = "[CANTERA] Quedarse a entrenar (+15 Disciplina)"
			if right_button:
				right_button.visible = not action_used_fb
				right_button.text = "[CALLEJON] Pelea clandestina (+5 Combate, +$500)"
			_show_bottom_bar(true, matchday <= 8, true, false, true, false)
			if gs and gs.suspended_next_match and matchday <= 8 and match_button:
				match_button.text = "Cumplir Suspension (Simular J%d)" % min(8, matchday)
			elif match_button:
				match_button.text = "Jugar Partido (Jornada %d)" % min(8, matchday)

			var susp_txt = "\n\n(SUSPENSION - 1 JORNADA DE SANCION) Cumple tu sancion para continuar." if (gs and gs.suspended_next_match and matchday <= 8) else ""
			var skip_b_fb = _skip_next_league_beats
			_skip_next_league_beats = false
			_start_story_beats([
				{"banner": "JORNADA %d // CANTERA DE DIA" % min(8, matchday), "text": "%s\n\n%s" % [dyn_title, dyn_prompt]},
				{"banner": "JORNADA %d // NOCHE EN EL CALLEJON" % min(8, matchday), "text": "La Encrucijada de la Cantera: dedicas el dia a entrenar con disciplina o buscas dinero y combate en el callejon?%s" % susp_txt}
			], skip_b_fb)
	_setup_focus()

# --- Pantallas del Flujo Narrativo ---

func _show_create_player_screen(gs) -> void:
	if player_name_input:
		player_name_input.visible = true
		if gs and gs.player_name != "":
			player_name_input.text = gs.player_name
	if left_button:
		left_button.visible = true
		left_button.text = "Confirmar Nombre y Comenzar Prologo"
	if right_button:
		right_button.visible = false
	if third_academy_button:
		third_academy_button.visible = false
	_show_bottom_bar(true, false, false, false, true, false)
	_start_story_beats([
		{"banner": "ACTO I - CREACION DEL CANTERANO", "text": "Antes de que el balon cambie tu vida, escribe el nombre de tu personaje.\nTu historia se dividira durante 8 jornadas entre la disciplina del futbol y la ley del callejon."}
	], true)
	_setup_focus()

func _update_prologue_video_layer(is_prologue: bool) -> void:
	if prologue_video_player:
		prologue_video_player.visible = is_prologue
		if is_prologue and not prologue_video_player.is_playing():
			prologue_video_player.play()
		elif not is_prologue and prologue_video_player.is_playing():
			prologue_video_player.stop()

	var card_alpha = 0.12 if is_prologue else 0.16
	var story_alpha = 0.24 if is_prologue else 0.32
	if header_card:
		var hc_style = header_card.get_stylebox("panel")
		if hc_style is StyleBoxFlat:
			hc_style.bg_color.a = card_alpha
	if story_card:
		var sc_style = story_card.get_stylebox("panel")
		if sc_style is StyleBoxFlat:
			sc_style.bg_color.a = story_alpha

func _on_prologue_video_finished() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.story_phase == "PROLOGUE_HIT" and prologue_video_player:
		prologue_video_player.play()

func _show_prologue_hit_screen(gs) -> void:
	var pname = gs.player_name if gs else "Ryu"
	if player_name_input:
		player_name_input.visible = false
	if left_button:
		left_button.visible = true
		left_button.text = "Aceptar la invitacion e ir a las pruebas"
	if right_button:
		right_button.visible = false
	if third_academy_button:
		third_academy_button.visible = false
	_show_bottom_bar(true, false, false, false, true, false)
	_start_story_beats([
		{"banner": "ACTO I - EL BALONAZO", "text": "Mientras %s camina por el callejon nocturno, un balon perdido sale disparado desde una cancha cercana." % pname},
		{"banner": "ACTO I - EL OJEADOR DE CANTERA", "text": "Sin pensarlo, lo controlas con el pecho y lo devuelves de volea directo al angulo. Un ojeador juvenil queda impresionado y te invita a probarte en una cantera profesional."}
	], false)
	_setup_focus()

func _load_academy_logo(club_name: String):
	var path = ACADEMY_LOGOS.get(club_name, "")
	if path != "" and ResourceLoader.exists(path):
		return load(path)
	return null

func _set_choice_button_logo(btn, club_name: String) -> void:
	if not btn:
		return
	var tex = _load_academy_logo(club_name)
	btn.icon = tex
	btn.expand_icon = tex != null
	btn.rect_min_size = Vector2(220, 120)

func _clear_choice_button_logos() -> void:
	for btn in [left_button, right_button, third_academy_button]:
		if btn:
			btn.icon = null
			btn.expand_icon = false
			btn.rect_min_size = Vector2(0, 40)

func _show_select_academy_screen(gs) -> void:
	var pname = gs.player_name if gs else "Ryu"
	if player_name_input:
		player_name_input.visible = false
	if left_button:
		left_button.visible = true
		left_button.text = "1. %s" % ACADEMIES[0]
		_set_choice_button_logo(left_button, ACADEMIES[0])
	if right_button:
		right_button.visible = true
		right_button.text = "2. %s" % ACADEMIES[1]
		_set_choice_button_logo(right_button, ACADEMIES[1])
	if third_academy_button:
		third_academy_button.visible = true
		third_academy_button.text = "3. %s" % ACADEMIES[2]
		_set_choice_button_logo(third_academy_button, ACADEMIES[2])
	_show_bottom_bar(true, false, false, false, true, false)
	_start_story_beats([
		{"banner": "ACTO I - ELECCION DE CANTERA", "text": "Tres clubes han visto potencial en %s. Elige la academia donde disputaras las 8 jornadas de liga:\nEstudiantes (+15 Disciplina) | Barcelona (+15 Reputacion) | Real Madrid (+15 Combate)" % pname}
	], true)
	_setup_focus()

func _show_ending_screen(gs, meta_stats: Dictionary) -> void:
	var end_id = gs.ending_id if gs else ""
	var end_title = gs.get_ending_title(end_id) if gs and gs.has_method("get_ending_title") else "Final"
	var end_desc = gs.get_ending_description(end_id) if gs and gs.has_method("get_ending_description") else ""

	var goals = gs.goals_scored if gs else 0
	var assists = gs.assists if gs else 0
	var wins = int(meta_stats.get("league_wins", 0))
	var losses = int(meta_stats.get("league_losses", 0))
	var combat = int(meta_stats.get("combat", 0))
	var discipline = int(meta_stats.get("discipline", 0))
	var reputation = int(meta_stats.get("reputation", 0))
	var money = int(meta_stats.get("money", 0))
	var academy = gs.academy_name if gs else "Cantera"

	if league_label:
		league_label.text = "*** FIN DE LA HISTORIA (%s) ***" % end_id
	_show_bottom_bar(true, false, false, false, true, true)
	if reset_button:
		reset_button.text = "Iniciar Nueva Carrera"
	var end_summary_txt = "(%s)\n\n%s\n\n=== RESUMEN FINAL DE CARRERA ===\nClub: %s | Liga: %d V / %d D\nGoles: %d | Asistencias: %d | Combate: %d | Disciplina: %d | Reputacion: %d | Dinero: $%d" % [
		end_title, end_desc, academy, wins, losses, goals, assists, combat, discipline, reputation, money
	]
	_start_story_beats([
		{"banner": "EPILOGO - %s" % end_id, "text": end_summary_txt}
	], true)
	_setup_focus()

func _show_j4_offer_screen(gs, _meta_stats: Dictionary) -> void:
	var pname = gs.player_name if gs else "Ryu"
	if player_name_input:
		player_name_input.visible = false
	if left_button:
		left_button.visible = true
		left_button.text = "[CANTERA] Rechazar y seguir en el club"
	if right_button:
		right_button.visible = true
		right_button.text = "[CALLEJON] Firmar como peleador profesional"
	if third_academy_button:
		third_academy_button.visible = false
	_show_bottom_bar(true, false, false, false, true, false)
	_start_story_beats([
		{"banner": "JORNADA 4 // SOMBRAS DEL RING", "text": "Tras el pitido final del 4o partido, un promotor clandestino intercepta a %s en el tunel de salida." % pname},
		{"banner": "JORNADA 4 // OFERTA CLANDESTINA", "text": "\"Tienes dinamita en los punos. Deja el futbol hoy mismo y firma como peleador profesional.\""}
	], false)
	_setup_focus()

func _show_ambush_j6_screen(gs, _meta_stats: Dictionary) -> void:
	var pname = gs.player_name if gs else "Ryu"
	if player_name_input:
		player_name_input.visible = false
	if left_button:
		left_button.visible = true
		left_button.text = "[CALLEJON] Enfrentar la Emboscada Nocturna!"
	if right_button:
		right_button.visible = false
	if third_academy_button:
		third_academy_button.visible = false
	_show_bottom_bar(true, false, false, false, true, false)
	_start_story_beats([
		{"banner": "JORNADA 6 // SIN RESPALDO", "text": "De camino a casa tras el 6o partido, las farolas del callejon se apagan de golpe."},
		{"banner": "JORNADA 6 // EMBOSCADA NOCTURNA", "text": "%s es rodeado por pandilleros rivales. Tu baja disciplina te deja sin respaldo del club." % pname}
	], false)
	_setup_focus()

func _show_post_j8_screen(gs, meta_stats: Dictionary) -> void:
	var combat = int(meta_stats.get("combat", 0))
	var s_score = gs.street_score if gs else 0
	var f_score = gs.football_score if gs else 0
	var pname = gs.player_name if gs else "Ryu"
	var second_txt = ""
	if combat >= 25 or s_score > f_score:
		second_txt = "A la salida del estadio te retan a una última pelea (Combate: %d). Si ganas podrás vivir del ring profesional, o puedes ignorarlos y esperar el veredicto de la liga." % combat
	else:
		second_txt = "Un grupo te cierra el paso a la salida del vestuario. ¿Aceptas la pelea final o esperas el cierre oficial de la liga?"
	if player_name_input:
		player_name_input.visible = false
	if left_button:
		left_button.visible = true
		left_button.text = "[CANTERA] Ignorar pelea (Veredicto de Liga)"
	if right_button:
		right_button.visible = true
		right_button.text = "[CALLEJON] Aceptar la pelea final"
	if third_academy_button:
		third_academy_button.visible = false
	_show_bottom_bar(true, false, false, false, true, false)
	_start_story_beats([
		{"banner": "JORNADA 8 // CIERRE DE TEMPORADA", "text": "%s completa las 8 jornadas de liga. Todo el esfuerzo de la temporada converge esta noche." % pname},
		{"banner": "ENCRUCIJADA FINAL", "text": second_txt}
	], false)
	_setup_focus()

func _show_final_brawl_screen(_gs, _meta_stats: Dictionary) -> void:
	if player_name_input:
		player_name_input.visible = false
	if left_button:
		left_button.visible = true
		left_button.text = "[CALLEJON] PELEAR! (Combate Final)"
	if right_button:
		right_button.visible = false
	if third_academy_button:
		third_academy_button.visible = false
	_show_bottom_bar(true, false, false, false, true, false)
	_start_story_beats([
		{"banner": "LA PELEA DEFINITIVA", "text": "Tu destino esta en juego! Si caes derrotado aqui, las consecuencias seran irreversibles."}
	], false)
	_setup_focus()

func _show_bottom_bar(show_bar: bool, show_match: bool, show_fight: bool, _show_ctrl: bool, show_admin: bool, show_reset: bool) -> void:
	if bottom_bar:
		bottom_bar.visible = show_bar and (show_match or show_fight or show_reset)
	if match_button:
		match_button.visible = show_match
		match_button.text = "Partido de Liga"
	if training_button:
		training_button.visible = show_match
		training_button.text = "Entrenamiento de Futbol"
	if fight_button:
		fight_button.visible = show_fight
		fight_button.text = "Pelea Callejera"
	if admin_button:
		admin_button.visible = false
	if reset_button:
		reset_button.visible = show_reset
		reset_button.text = "Nueva Carrera"
	if config_button:
		config_button.text = "Config"

func _get_persistent_stats() -> Dictionary:
	if not get_tree().root.has_meta("gtp_stats"):
		get_tree().root.set_meta("gtp_stats", {
			"discipline": 0,
			"combat": 0,
			"money": 0,
			"reputation": 0,
			"matchday": 1,
			"league_wins": 0,
			"league_losses": 0,
			"day": 1
		})
	return get_tree().root.get_meta("gtp_stats")

func _save_current_state() -> void:
	var s = _get_persistent_stats()
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("save_progress"):
		gs.save_progress(s)

# --- Handlers de Botones ---

func _on_left_choice_pressed() -> void:
	_play_choice_confirmation_fx()
	var gs = get_node_or_null("/root/GameSettings")
	var current_phase = gs.story_phase if gs else "LEAGUE"

	if current_phase == "CREATE_PLAYER":
		if gs:
			var entered = player_name_input.text.strip_edges() if player_name_input else ""
			gs.player_name = entered if entered != "" else "Ryu"
			gs.story_phase = "PROLOGUE_HIT"
			gs.save_progress({})
		update_ui()
		return

	if current_phase == "PROLOGUE_HIT":
		if gs:
			gs.story_phase = "SELECT_ACADEMY"
			gs.save_progress({})
		update_ui()
		return

	if current_phase == "SELECT_ACADEMY":
		_select_academy(ACADEMIES[0])
		return

	if current_phase == "MID_J4_OFFER":
		gs.story_phase = "LEAGUE"
		gs.save_progress({})
		update_ui()
		return

	if current_phase == "AMBUSH_J6_BRAWL" or current_phase == "FINAL_BRAWL":
		_on_fight_pressed()
		return

	if current_phase == "POST_J8_CHOICE":
		var league_ending = gs.evaluate_j8_ending()
		gs.set_story_ending("ENDING", league_ending)
		update_ui()
		return

	if story_manager and story_manager.has_method("choose_discipline"):
		story_manager.choose_discipline()
	else:
		var s = _get_persistent_stats()
		s["discipline"] += 15
		s["money"] -= 5
		s["day"] += 1
		get_tree().root.set_meta("gtp_stats", s)
	var st_used_l = _get_persistent_stats()
	st_used_l["day_action_used_md"] = int(st_used_l.get("matchday", 1))
	get_tree().root.set_meta("gtp_stats", st_used_l)
	_save_current_state()
	if _post_match_night_mode:
		_finish_night_decision("Entrenaste en silencio bajo los focos de la cantera (+15 Disciplina). Amanece una nueva jornada lista para jugar.")
		return
	update_ui()

func _on_right_choice_pressed() -> void:
	_play_choice_confirmation_fx()
	var gs = get_node_or_null("/root/GameSettings")
	var current_phase = gs.story_phase if gs else "LEAGUE"

	if current_phase == "SELECT_ACADEMY":
		_select_academy(ACADEMIES[1])
		return

	if current_phase == "MID_J4_OFFER":
		gs.set_story_ending("ENDING", "PRO_FIGHTER_EARLY")
		update_ui()
		return

	if current_phase == "POST_J8_CHOICE":
		gs.story_phase = "FINAL_BRAWL"
		gs.save_progress({})
		update_ui()
		return

	if story_manager and story_manager.has_method("choose_street"):
		story_manager.choose_street()
	else:
		var s = _get_persistent_stats()
		s["reputation"] += 20
		s["money"] += 500
		s["combat"] += 5
		s["day"] += 1
		get_tree().root.set_meta("gtp_stats", s)
	var st_used_r = _get_persistent_stats()
	st_used_r["day_action_used_md"] = int(st_used_r.get("matchday", 1))
	get_tree().root.set_meta("gtp_stats", st_used_r)
	_save_current_state()
	if _post_match_night_mode:
		_finish_night_decision("Cerraste la noche imponiendo respeto en el callejon (+5 Combate, +20 Reputacion, +$500). Amanece una nueva jornada lista para jugar.")
		return
	update_ui()

func _finish_night_decision(summary_text: String) -> void:
	_post_match_night_mode = false
	_skip_next_league_beats = true
	if left_button:
		left_button.visible = false
	if right_button:
		right_button.visible = false
	_show_bottom_bar(false, false, false, false, false, false)
	if description_label:
		description_label.text = _clean(summary_text)
		description_label.percent_visible = 1.0
	if is_inside_tree() and get_tree():
		yield(get_tree().create_timer(1.0, true), "timeout")
	update_ui()

func _on_third_academy_pressed() -> void:
	_play_choice_confirmation_fx()
	_select_academy(ACADEMIES[2])

func _select_academy(club_name: String) -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var s = _get_persistent_stats()
	if club_name == ACADEMIES[0]:
		# Estudiantes de Mérida: +15 Disciplina
		s["discipline"] = int(s.get("discipline", 0)) + 15
		if story_manager and story_manager.has_method("add_sports_discipline"):
			story_manager.add_sports_discipline(15)
	elif club_name == ACADEMIES[1]:
		# FC Barcelona Juvenil: +15 Reputación
		s["reputation"] = int(s.get("reputation", 0)) + 15
		if story_manager and story_manager.has_method("add_street_reputation"):
			story_manager.add_street_reputation(15)
	elif club_name == ACADEMIES[2]:
		# Real Madrid Castilla: +15 Combate
		s["combat"] = int(s.get("combat", 0)) + 15
		if story_manager and story_manager.has_method("add_combat_technique"):
			story_manager.add_combat_technique(15)

	get_tree().root.set_meta("gtp_stats", s)
	if gs:
		gs.academy_name = club_name
		gs.story_phase = "LEAGUE"
		gs.save_progress(s)
	update_ui()

func _on_match_pressed() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		gs.pitch_mode = "MATCH"
	if gs and gs.suspended_next_match:
		var s = _get_persistent_stats()
		var missed_md = int(s.get("matchday", 1))
		s["matchday"] = missed_md + 1
		s["day"] = int(s.get("day", 1)) + 1
		get_tree().root.set_meta("gtp_stats", s)
		gs.suspended_next_match = false
		gs.save_progress(s)
		print("[MainGame] Suspensión cumplida en Jornada %d. Avanzando a Jornada %d." % [missed_md, s["matchday"]])
		update_ui()
		return
	_transition_to_scene("res://scenes/FootballPitch.tscn")

func _on_training_pressed() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		gs.pitch_mode = "TRAINING"
	_transition_to_scene("res://scenes/FootballPitch.tscn")

func _on_fight_pressed() -> void:
	_transition_to_scene("res://scenes/FightArena.tscn")

func _on_admin_pressed() -> void:
	_toggle_admin_panel()

func _on_config_pressed() -> void:
	var so = get_node_or_null("/root/SettingsOverlay")
	if so and so.has_method("open_menu"):
		so.open_menu()

func _on_reset_pressed() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		if gs.has_method("reset_save"):
			gs.reset_save()
		gs.story_phase = "CREATE_PLAYER"
		gs.ending_id = ""
		gs.save_progress({})
	get_tree().root.set_meta("gtp_stats", {
		"discipline": 0,
		"combat": 0,
		"money": 0,
		"reputation": 0,
		"matchday": 1,
		"league_wins": 0,
		"league_losses": 0,
		"day": 1
	})
	if story_manager:
		story_manager.queue_free()
		story_manager = null
		_setup_story_manager()
	update_ui()

func _setup_focus() -> void:
	var active_buttons = []
	for btn in [left_button, right_button, third_academy_button, match_button, training_button, fight_button, admin_button, reset_button, shop_button, rpg_button, config_button]:
		if btn and btn.visible:
			active_buttons.append(btn)

	var count = active_buttons.size()
	for i in range(count):
		var btn = active_buttons[i]
		btn.focus_neighbour_top = active_buttons[(i - 1 + count) % count].get_path()
		btn.focus_neighbour_bottom = active_buttons[(i + 1) % count].get_path()
		btn.focus_neighbour_left = active_buttons[(i - 1 + count) % count].get_path()
		btn.focus_neighbour_right = active_buttons[(i + 1) % count].get_path()

	if count > 0:
		var has_any_focus = false
		for btn in active_buttons:
			if btn.has_focus():
				has_any_focus = true
				break
		if not has_any_focus:
			active_buttons[0].grab_focus()

# --- Motor de Viñetas Cinematográficas y Efectos Tekken 8 ---

func _get_current_act_key() -> String:
	var gs = get_node_or_null("/root/GameSettings")
	if not gs:
		return "DEFAULT"
	var phase = str(gs.story_phase)
	if phase == "LEAGUE":
		var meta_stats = _get_persistent_stats()
		var md = int(meta_stats.get("matchday", 1))
		return "LEAGUE_%d" % md
	if phase == "ENDING":
		return "ENDING_%s" % str(gs.ending_id)
	return phase

func _hide_act_banner() -> void:
	if scene_banner_label:
		scene_banner_label.visible = false
		scene_banner_label.modulate.a = 0.0

func _trigger_act_banner(title_text: String) -> void:
	if not scene_banner_label:
		return
	if _act_banner_tween and _act_banner_tween.is_valid():
		_act_banner_tween.kill()
	scene_banner_label.text = _clean(title_text)
	scene_banner_label.visible = true
	if not is_inside_tree():
		scene_banner_label.modulate.a = 1.0
		return
	var base_y: float = scene_banner_label.rect_position.y
	scene_banner_label.modulate.a = 0.0
	scene_banner_label.rect_position.y = base_y + 12.0
	_act_banner_tween = get_tree().create_tween()
	_act_banner_tween.set_parallel(true)
	_act_banner_tween.tween_property(scene_banner_label, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_act_banner_tween.tween_property(scene_banner_label, "rect_position:y", base_y, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_act_banner_tween.set_parallel(false)
	_act_banner_tween.tween_interval(1.6)
	_act_banner_tween.tween_property(scene_banner_label, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_act_banner_tween.tween_callback(self, "_hide_act_banner")

func _start_story_beats(beats: Array, immediate_choices: bool = false) -> void:
	_story_beats = beats
	_beat_index = 0
	_pending_visibility.clear()

	if _story_beats.empty():
		_beats_completed = true
		_hide_act_banner()
		if continue_beat_label:
			continue_beat_label.visible = false
		_set_decision_dim(false)
		return

	var act_key = _get_current_act_key()
	if act_key != _last_banner_act_key:
		_last_banner_act_key = act_key
		_trigger_act_banner(str(_story_beats[0].get("banner", "HISTORIA")))
	else:
		_hide_act_banner()

	if immediate_choices or _story_beats.size() <= 1:
		_beats_completed = true
		if continue_beat_label:
			continue_beat_label.visible = false
		_show_current_beat(false)
		_cascade_show_decisions()
	else:
		_beats_completed = false
		_set_decision_dim(false)
		# Guardar visibilidad deseada de los botones de decisión y ocultarlos durante las viñetas
		_pending_bottom_bar_visible = bottom_bar.visible if bottom_bar else false
		if bottom_bar:
			bottom_bar.visible = false
		for b in [left_button, right_button, third_academy_button, match_button, training_button, fight_button, reset_button]:
			if b:
				_pending_visibility[b] = b.visible
				b.visible = false
		if continue_beat_label:
			continue_beat_label.visible = true
			_start_continue_blink()
		_show_current_beat(false)

func _show_current_beat(with_cut_flash: bool = true) -> void:
	if _beat_index < 0 or _beat_index >= _story_beats.size():
		return
	var beat = _story_beats[_beat_index]
	if _beat_index > 0:
		if _act_banner_tween and _act_banner_tween.is_valid():
			_act_banner_tween.kill()
		_hide_act_banner()
	if description_label:
		description_label.text = _clean(str(beat.get("text", "")))
		if is_inside_tree():
			if _typewriter_tween and _typewriter_tween.is_valid():
				_typewriter_tween.kill()
			description_label.percent_visible = 0.0
			_typewriter_tween = get_tree().create_tween()
			_typewriter_tween.tween_property(description_label, "percent_visible", 1.0, 0.45).set_trans(Tween.TRANS_LINEAR)
		else:
			description_label.percent_visible = 1.0

	if with_cut_flash and transition_flash and is_inside_tree():
		transition_flash.color = Color(0.02, 0.03, 0.06, 0.55)
		var ftw = get_tree().create_tween()
		ftw.tween_property(transition_flash, "color:a", 0.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func advance_story_beat() -> void:
	if _beats_completed:
		return
	# Si el texto aún se está escribiendo, completarlo al instante
	if description_label and description_label.percent_visible < 0.99:
		if _typewriter_tween and _typewriter_tween.is_valid():
			_typewriter_tween.kill()
		description_label.percent_visible = 1.0
		return

	if _beat_index < _story_beats.size() - 1:
		_beat_index += 1
		_show_current_beat(true)
	else:
		_beats_completed = true
		if continue_beat_label:
			continue_beat_label.visible = false
		if _blink_tween and _blink_tween.is_valid():
			_blink_tween.kill()
		if bottom_bar:
			bottom_bar.visible = _pending_bottom_bar_visible
		for b in _pending_visibility.keys():
			if b and is_instance_valid(b):
				b.visible = bool(_pending_visibility[b])
		_pending_visibility.clear()
		_cascade_show_decisions()
		_setup_focus()

func _set_decision_dim(active: bool) -> void:
	if not decision_dim_overlay:
		return
	var target_alpha: float = 0.42 if active else 0.0
	if not is_inside_tree():
		decision_dim_overlay.color = Color(0.02, 0.04, 0.08, target_alpha)
		return
	if _dim_tween and _dim_tween.is_valid():
		_dim_tween.kill()
	_dim_tween = get_tree().create_tween()
	_dim_tween.tween_property(decision_dim_overlay, "color", Color(0.02, 0.04, 0.08, target_alpha), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _play_choice_confirmation_fx() -> void:
	if not is_inside_tree():
		return
	if transition_flash:
		transition_flash.color = Color(1.0, 0.85, 0.4, 0.35)
		var ftw = get_tree().create_tween()
		ftw.tween_property(transition_flash, "color:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _cascade_show_decisions() -> void:
	if not is_inside_tree():
		return
	_set_decision_dim(true)
	var delay: float = 0.0
	for b in [left_button, right_button, third_academy_button, match_button, training_button, fight_button, reset_button]:
		if b and b.visible:
			var bid = b.get_instance_id()
			if not _btn_base_y.has(bid):
				_btn_base_y[bid] = b.rect_position.y
			var target_y: float = float(_btn_base_y[bid])
			b.modulate.a = 0.0
			b.rect_position.y = target_y + 18.0
			var tw = get_tree().create_tween().set_parallel(true)
			tw.tween_interval(delay)
			tw.tween_property(b, "modulate:a", 1.0, 0.20).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(b, "rect_position:y", target_y, 0.22).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			delay += 0.07

func _start_continue_blink() -> void:
	if not continue_beat_label or not is_inside_tree():
		return
	if _blink_tween and _blink_tween.is_valid():
		_blink_tween.kill()
	continue_beat_label.modulate.a = 1.0
	_blink_tween = get_tree().create_tween().set_loops()
	_blink_tween.tween_property(continue_beat_label, "modulate:a", 0.25, 0.45)
	_blink_tween.tween_property(continue_beat_label, "modulate:a", 1.0, 0.45)

func _transition_to_scene(scene_path: String) -> void:
	if _is_transitioning_scene:
		return
	_is_transitioning_scene = true
	if transition_flash and is_inside_tree():
		transition_flash.color = Color(1.0, 0.85, 0.4, 0.65)
		var tw = get_tree().create_tween()
		tw.tween_property(transition_flash, "color", Color(0.02, 0.03, 0.06, 1.0), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		yield(tw, "finished")
	if is_inside_tree():
		get_tree().change_scene(scene_path)

func _connect_tekken_button_fx() -> void:
	for b in [left_button, right_button, third_academy_button, match_button, training_button, fight_button, reset_button, shop_button, rpg_button, config_button]:
		if not b:
			continue
		if not b.is_connected("focus_entered", self, "_on_btn_focus_entered"):
			b.connect("focus_entered", self, "_on_btn_focus_entered", [b])
		if not b.is_connected("focus_exited", self, "_on_btn_focus_exited"):
			b.connect("focus_exited", self, "_on_btn_focus_exited", [b])
		if not b.is_connected("mouse_entered", self, "_on_btn_mouse_entered"):
			b.connect("mouse_entered", self, "_on_btn_mouse_entered", [b])
		if not b.is_connected("mouse_exited", self, "_on_btn_mouse_exited"):
			b.connect("mouse_exited", self, "_on_btn_mouse_exited", [b])

func _on_btn_mouse_entered(btn) -> void:
	if btn and btn.visible and not btn.disabled:
		btn.grab_focus()

func _on_btn_mouse_exited(btn) -> void:
	if not btn or not is_inside_tree():
		return
	if btn.has_focus():
		btn.release_focus()
	_reset_btn_fx(btn)

func _on_btn_focus_entered(btn) -> void:
	if not btn or not is_inside_tree():
		return
	# Sin desplazamiento horizontal en tarjetas horizontales para evitar solapamiento (ej. escudos)
	var tw = get_tree().create_tween()
	tw.tween_property(btn, "modulate", Color(1.08, 1.08, 1.08, 1.0), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_btn_focus_exited(btn) -> void:
	_reset_btn_fx(btn)

func _reset_btn_fx(btn) -> void:
	if not btn or not is_inside_tree():
		return
	var tw = get_tree().create_tween()
	tw.tween_property(btn, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# --- Tienda de Mejoras y Ficha de Personaje RPG ---

const SHOP_ITEMS = [
	{"name": "Guia Tactica (+10 Disciplina)", "cost": 100, "discipline": 10, "combat": 0, "reputation": 0},
	{"name": "Saco de Boxeo (+10 Combate)", "cost": 120, "discipline": 0, "combat": 10, "reputation": 0},
	{"name": "Botas de Elite (+10 Reputacion)", "cost": 150, "discipline": 0, "combat": 0, "reputation": 10},
	{"name": "Plan Integral (+8 Disciplina/Combate/Rep)", "cost": 280, "discipline": 8, "combat": 8, "reputation": 8}
]

var shop_panel = null
var shop_money_label = null
var shop_status_label = null
var shop_item_buttons: Array = []
var shop_close_btn = null

var rpg_panel = null
var rpg_logo_rect = null
var rpg_title_label = null
var rpg_stats_label = null
var rpg_league_label = null
var rpg_close_btn = null

func _make_modal_panel(panel_name: String, w: float, h: float) -> PanelContainer:
	var layer = get_node_or_null("HubModalLayer")
	if not layer:
		layer = CanvasLayer.new()
		layer.name = "HubModalLayer"
		layer.layer = 28
		add_child(layer)

	var p = PanelContainer.new()
	p.name = panel_name
	p.theme = preload("res://scenes/fonts/MenuTheme.tres")
	p.anchor_left = 0.5
	p.anchor_top = 0.5
	p.anchor_right = 0.5
	p.anchor_bottom = 0.5
	p.margin_left = -w * 0.5
	p.margin_top = -h * 0.5
	p.margin_right = w * 0.5
	p.margin_bottom = h * 0.5
	p.visible = false

	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.071, 0.114, 0.96)
	sb.border_color = Color(0.0, 0.831, 1.0, 0.92)
	sb.border_width_left = 7
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.corner_radius_top_left = 14
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_right = 14
	sb.corner_radius_bottom_left = 3
	sb.content_margin_left = 20.0
	sb.content_margin_right = 20.0
	sb.content_margin_top = 16.0
	sb.content_margin_bottom = 16.0
	p.add_stylebox_override("panel", sb)
	layer.add_child(p)
	return p

func _setup_shop_panel() -> void:
	if shop_panel:
		return
	shop_panel = _make_modal_panel("ShopPanel", 540.0, 380.0)
	var vbox = VBoxContainer.new()
	vbox.add_constant_override("separation", 10)
	vbox.alignment = BoxContainer.ALIGN_CENTER
	shop_panel.add_child(vbox)

	var title = Label.new()
	title.text = "TIENDA DE MEJORAS"
	title.align = Label.ALIGN_CENTER
	title.add_font_override("font", preload("res://scenes/fonts/MenuSubtitleFont.tres"))
	title.add_color_override("font_color", Color(1.0, 0.82, 0.4))
	vbox.add_child(title)

	shop_money_label = Label.new()
	shop_money_label.align = Label.ALIGN_CENTER
	shop_money_label.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	shop_money_label.add_color_override("font_color", Color(0.3, 0.95, 0.55))
	vbox.add_child(shop_money_label)

	shop_item_buttons.clear()
	for i in range(SHOP_ITEMS.size()):
		var item = SHOP_ITEMS[i]
		var btn = Button.new()
		btn.name = "ShopItem%d" % i
		btn.rect_min_size = Vector2(460, 38)
		btn.text = "%s - $%d" % [item["name"], int(item["cost"])]
		btn.connect("pressed", self, "buy_shop_item", [i])
		vbox.add_child(btn)
		shop_item_buttons.append(btn)

	shop_status_label = Label.new()
	shop_status_label.align = Label.ALIGN_CENTER
	shop_status_label.autowrap = true
	shop_status_label.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	shop_status_label.add_color_override("font_color", Color(0.85, 0.92, 1.0))
	vbox.add_child(shop_status_label)

	shop_close_btn = Button.new()
	shop_close_btn.name = "ShopCloseButton"
	shop_close_btn.text = "Cerrar"
	shop_close_btn.rect_min_size = Vector2(180, 36)
	shop_close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	shop_close_btn.connect("pressed", self, "_close_shop_panel")
	vbox.add_child(shop_close_btn)

	var nav = []
	for b in shop_item_buttons:
		nav.append(b)
	nav.append(shop_close_btn)
	for i in range(nav.size()):
		nav[i].focus_neighbour_top = nav[(i - 1 + nav.size()) % nav.size()].get_path()
		nav[i].focus_neighbour_bottom = nav[(i + 1) % nav.size()].get_path()

func _open_shop_panel() -> void:
	_close_rpg_panel()
	_setup_shop_panel()
	if shop_status_label:
		shop_status_label.text = ""
	_refresh_shop_panel()
	if shop_panel:
		shop_panel.visible = true
	if shop_close_btn:
		shop_close_btn.grab_focus()

func _close_shop_panel() -> void:
	if shop_panel:
		shop_panel.visible = false
	_setup_focus()

func _refresh_shop_panel() -> void:
	var s = _get_persistent_stats()
	var money = int(s.get("money", 0))
	if shop_money_label:
		shop_money_label.text = _clean("Dinero disponible: $%d" % money)
	for i in range(shop_item_buttons.size()):
		var btn = shop_item_buttons[i]
		var cost = int(SHOP_ITEMS[i]["cost"])
		var affordable = money >= cost
		btn.disabled = not affordable
		btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if affordable else Color(0.55, 0.58, 0.65, 0.75)

func buy_shop_item(idx: int) -> bool:
	if idx < 0 or idx >= SHOP_ITEMS.size():
		return false
	var item = SHOP_ITEMS[idx]
	var cost = int(item["cost"])
	var s = _get_persistent_stats()
	var money = int(s.get("money", 0))
	if money < cost:
		if shop_status_label:
			shop_status_label.text = _clean("Fondos insuficientes para %s." % item["name"])
		return false

	s["money"] = money - cost
	s["discipline"] = int(s.get("discipline", 0)) + int(item["discipline"])
	s["combat"] = int(s.get("combat", 0)) + int(item["combat"])
	s["reputation"] = int(s.get("reputation", 0)) + int(item["reputation"])
	get_tree().root.set_meta("gtp_stats", s)

	if story_manager:
		if int(item["discipline"]) > 0 and story_manager.has_method("add_sports_discipline"):
			story_manager.add_sports_discipline(int(item["discipline"]))
		if int(item["combat"]) > 0 and story_manager.has_method("add_combat_technique"):
			story_manager.add_combat_technique(int(item["combat"]))
		if int(item["reputation"]) > 0 and story_manager.has_method("add_street_reputation"):
			story_manager.add_street_reputation(int(item["reputation"]))

	_save_current_state()
	if shop_status_label:
		shop_status_label.text = _clean("Comprado: %s (-$%d)" % [item["name"], cost])
	_refresh_shop_panel()
	update_ui()
	return true

func _setup_rpg_panel() -> void:
	if rpg_panel:
		return
	rpg_panel = _make_modal_panel("RpgSheetPanel", 540.0, 390.0)
	var vbox = VBoxContainer.new()
	vbox.add_constant_override("separation", 10)
	vbox.alignment = BoxContainer.ALIGN_CENTER
	rpg_panel.add_child(vbox)

	var title = Label.new()
	title.text = "FICHA DE PERSONAJE (RPG)"
	title.align = Label.ALIGN_CENTER
	title.add_font_override("font", preload("res://scenes/fonts/MenuSubtitleFont.tres"))
	title.add_color_override("font_color", Color(0.0, 0.831373, 1.0))
	vbox.add_child(title)

	var top_hbox = HBoxContainer.new()
	top_hbox.alignment = BoxContainer.ALIGN_CENTER
	top_hbox.add_constant_override("separation", 14)
	vbox.add_child(top_hbox)

	rpg_logo_rect = TextureRect.new()
	rpg_logo_rect.rect_min_size = Vector2(64, 64)
	rpg_logo_rect.expand = true
	rpg_logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_hbox.add_child(rpg_logo_rect)

	rpg_title_label = Label.new()
	rpg_title_label.autowrap = true
	rpg_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rpg_title_label.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	rpg_title_label.add_color_override("font_color", Color(1.0, 0.82, 0.4))
	top_hbox.add_child(rpg_title_label)

	rpg_stats_label = Label.new()
	rpg_stats_label.align = Label.ALIGN_CENTER
	rpg_stats_label.autowrap = true
	rpg_stats_label.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	rpg_stats_label.add_color_override("font_color", Color(0.94, 0.96, 1.0))
	vbox.add_child(rpg_stats_label)

	rpg_league_label = Label.new()
	rpg_league_label.align = Label.ALIGN_CENTER
	rpg_league_label.autowrap = true
	rpg_league_label.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	rpg_league_label.add_color_override("font_color", Color(0.45, 0.92, 0.72))
	vbox.add_child(rpg_league_label)

	rpg_close_btn = Button.new()
	rpg_close_btn.name = "RpgCloseButton"
	rpg_close_btn.text = "Cerrar"
	rpg_close_btn.rect_min_size = Vector2(180, 36)
	rpg_close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rpg_close_btn.connect("pressed", self, "_close_rpg_panel")
	vbox.add_child(rpg_close_btn)

func _open_rpg_panel() -> void:
	_close_shop_panel()
	_setup_rpg_panel()
	_refresh_rpg_panel()
	if rpg_panel:
		rpg_panel.visible = true
	if rpg_close_btn:
		rpg_close_btn.grab_focus()

func _close_rpg_panel() -> void:
	if rpg_panel:
		rpg_panel.visible = false
	_setup_focus()

func _refresh_rpg_panel() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var s = _get_persistent_stats()
	var pname = gs.player_name if gs else "Ryu"
	var academy = gs.academy_name if gs else "Estudiantes de Merida"
	var matchday = int(s.get("matchday", 1))
	var d_val = int(s.get("discipline", 0))
	var c_val = int(s.get("combat", 0))
	var r_val = int(s.get("reputation", 0))
	var m_val = int(s.get("money", 0))
	var wins = int(s.get("league_wins", 0))
	var losses = int(s.get("league_losses", 0))
	var goals = gs.goals_scored if gs else 0
	var assists = gs.assists if gs else 0
	var level = 1 + int(max(0, d_val + c_val + r_val) / 30)

	if rpg_logo_rect:
		rpg_logo_rect.texture = _load_academy_logo(academy)
		rpg_logo_rect.visible = rpg_logo_rect.texture != null
	if rpg_title_label:
		rpg_title_label.text = _clean("%s | Nivel %d\nClub: %s | Jornada %d/8" % [pname, level, academy, min(8, matchday)])
	if rpg_stats_label:
		rpg_stats_label.text = _clean("Disciplina: %d  |  Combate: %d\nReputacion: %d  |  Dinero: $%d" % [d_val, c_val, r_val, m_val])
	if rpg_league_label:
		rpg_league_label.text = _clean("Liga: %d V - %d D | Goles: %d | Asist.: %d | G+A: %d" % [wins, losses, goals, assists, goals + assists])
