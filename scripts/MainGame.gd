extends Control

onready var prologue_video_player = get_node_or_null("PrologueVideoPlayer")
onready var header_card = $MarginContainer/VBoxContainer/HeaderCard
onready var story_card = $MarginContainer/VBoxContainer/HubSplitHBox/StoryCard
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
onready var scene_banner_label = get_node_or_null("MarginContainer/VBoxContainer/HubSplitHBox/StoryCard/StoryMargin/StoryVBox/SceneBannerLabel")
onready var act_banner_label = scene_banner_label
onready var description_label = get_node_or_null("MarginContainer/VBoxContainer/HubSplitHBox/StoryCard/StoryMargin/StoryVBox/DescriptionLabel")
onready var continue_beat_label = get_node_or_null("MarginContainer/VBoxContainer/HubSplitHBox/StoryCard/StoryMargin/StoryVBox/ContinueBeatLabel")
onready var transition_flash = get_node_or_null("TransitionFlash")
onready var decision_dim_overlay = get_node_or_null("DecisionDimOverlay")
onready var bg_texture = get_node_or_null("Background/BgTexture")
onready var sparks_red = get_node_or_null("Background/SparksRed")
onready var sparks_blue = get_node_or_null("Background/SparksBlue")

onready var left_command_col = get_node_or_null("MarginContainer/VBoxContainer/HubSplitHBox/LeftCommandCol")
onready var action_vbox = $MarginContainer/VBoxContainer/HubSplitHBox/LeftCommandCol/ActionVBox
onready var player_name_input = $MarginContainer/VBoxContainer/HubSplitHBox/LeftCommandCol/ActionVBox/PlayerNameInput
onready var choices_hbox = $MarginContainer/VBoxContainer/HubSplitHBox/LeftCommandCol/ActionVBox/ChoicesHBox
onready var left_button = $MarginContainer/VBoxContainer/HubSplitHBox/LeftCommandCol/ActionVBox/ChoicesHBox/LeftButton
onready var right_button = $MarginContainer/VBoxContainer/HubSplitHBox/LeftCommandCol/ActionVBox/ChoicesHBox/RightButton
onready var third_academy_button = $MarginContainer/VBoxContainer/HubSplitHBox/LeftCommandCol/ActionVBox/ChoicesHBox/ThirdAcademyButton

onready var bottom_bar = $MarginContainer/VBoxContainer/HubSplitHBox/LeftCommandCol/BottomBar
onready var match_button = $MarginContainer/VBoxContainer/HubSplitHBox/LeftCommandCol/BottomBar/MatchButton
onready var training_button = $MarginContainer/VBoxContainer/HubSplitHBox/LeftCommandCol/BottomBar/TrainingButton if has_node("MarginContainer/VBoxContainer/HubSplitHBox/LeftCommandCol/BottomBar/TrainingButton") else null
onready var fight_button = $MarginContainer/VBoxContainer/HubSplitHBox/LeftCommandCol/BottomBar/FightButton
onready var admin_button = $MarginContainer/VBoxContainer/HubSplitHBox/LeftCommandCol/BottomBar/AdminButton
onready var reset_button = $MarginContainer/VBoxContainer/HubSplitHBox/LeftCommandCol/BottomBar/ResetButton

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
var _bg_drift_time: float = 0.0
var _continue_prompt_row: HBoxContainer = null
var _continue_prompt_icon: TextureRect = null
var _hub_footer_bar: PanelContainer = null
var _action_group_label: Label = null
var _bottom_group_label: Label = null
var _speaker_header: HBoxContainer = null
var _speaker_badge: PanelContainer = null
var _speaker_portrait: TextureRect = null
var _speaker_name_lbl: Label = null
var _speaker_role_lbl: Label = null
var _dialogue_quote_sb: StyleBoxFlat = null
var _hub_footer_hbox: HBoxContainer = null
var _modal_tab_icons: Array = []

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
	_setup_dialogue_card()
	_setup_continue_prompt_row()
	_setup_action_group_headers()
	_setup_hub_footer_legend()
	_connect_tekken_button_fx()
	var gs_sig = get_node_or_null("/root/GameSettings")
	if gs_sig and gs_sig.has_signal("input_device_changed") and not gs_sig.is_connected("input_device_changed", self, "_on_input_device_changed"):
		gs_sig.connect("input_device_changed", self, "_on_input_device_changed")
	var so = get_node_or_null("/root/SettingsOverlay")
	if so:
		if so.has_signal("settings_closed") and not so.is_connected("settings_closed", self, "_setup_focus"):
			so.connect("settings_closed", self, "_setup_focus")
		if so.has_signal("hub_tab_requested") and not so.is_connected("hub_tab_requested", self, "_on_hub_tab_requested"):
			so.connect("hub_tab_requested", self, "_on_hub_tab_requested")
	update_ui()

func _process(delta: float) -> void:
	if bg_texture and bg_texture.visible:
		_bg_drift_time += delta
		var dx: float = sin(_bg_drift_time * 0.42) * 10.0
		var dy: float = cos(_bg_drift_time * 0.31) * 6.0
		var sc: float = 1.08 + sin(_bg_drift_time * 0.50) * 0.015
		bg_texture.rect_position = Vector2(-24.0 + dx, -16.0 + dy)
		bg_texture.rect_scale = Vector2(sc, sc)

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
		if event.is_action_pressed("psp_l") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_Q) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_4):
			get_tree().set_input_as_handled()
			_on_hub_tab_requested("CONFIG")
			return
		elif event.is_action_pressed("psp_r") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_W) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_5):
			get_tree().set_input_as_handled()
			_on_hub_tab_requested("RPG")
			return
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE):
			get_tree().set_input_as_handled()
			_close_shop_panel()
		return

	if rpg_panel and rpg_panel.visible:
		if event.is_action_pressed("psp_l") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_Q) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_4):
			get_tree().set_input_as_handled()
			_on_hub_tab_requested("SHOP")
			return
		elif event.is_action_pressed("psp_r") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_W) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_5):
			get_tree().set_input_as_handled()
			_on_hub_tab_requested("CONFIG")
			return
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE):
			get_tree().set_input_as_handled()
			_close_rpg_panel()
		return

	if title_confirm_panel and title_confirm_panel.visible:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE):
			get_tree().set_input_as_handled()
			_hide_title_confirm()
		return

	var is_esc = (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE)
	if event.is_action_pressed("ui_cancel") or is_esc:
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
		shop_button.visible = show_hub_tools and _beats_completed
		shop_button.text = "Menu [Tienda / RPG]"
		shop_button.focus_mode = Control.FOCUS_ALL if (show_hub_tools and _beats_completed) else Control.FOCUS_NONE
	if rpg_button:
		rpg_button.visible = false
	if config_button:
		config_button.visible = false

	# Limpiar iconos de cantera antes de despachar la fase actual
	_clear_choice_button_logos()
	_update_prologue_video_layer(current_phase == "PROLOGUE_HIT")
	_refresh_hub_footer_items()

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
		player_header_label.text = _clean("%s | J%d vs %s" % [pname, min(8, matchday), rival_name])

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
					left_button.text = "[CANTERA] Descansar (J%d)" % min(8, matchday)
				if right_button:
					right_button.visible = true
					right_button.text = "[CALLEJON] Pelea Nocturna"
				_show_bottom_bar(false, false, false, false, false, false)
				var score_note = (" (%s)" % _last_match_score_text) if _last_match_score_text != "" else ""
				_start_story_beats([
					{"banner": "NOCHE TRAS EL PARTIDO", "text": "Tras el pitido final%s, cae la noche sobre la ciudad. Descansas para llegar fresco a la siguiente jornada o sales a una pelea clandestina en el callejon?" % score_note}
				], true)
			else:
				var action_used: bool = (int(meta_stats.get("day_action_used_md", 0)) >= matchday)
				if left_button:
					left_button.visible = not action_used
					left_button.text = "[CANTERA] Entrenar en Campo"
				if right_button:
					right_button.visible = not action_used
					right_button.text = "[CALLEJON] Pelea Callejera"
				_show_bottom_bar(true, matchday <= 8, false, false, true, false)
				if gs and gs.suspended_next_match and matchday <= 8 and match_button:
					match_button.text = "Cumplir Suspension (J%d)" % min(8, matchday)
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
				left_button.text = "[CANTERA] Descansar (J%d)" % min(8, matchday)
			if right_button:
				right_button.visible = true
				right_button.text = "[CALLEJON] Pelea Nocturna"
			_show_bottom_bar(false, false, false, false, false, false)
			var score_note_fb = (" (%s)" % _last_match_score_text) if _last_match_score_text != "" else ""
			_start_story_beats([
				{"banner": "NOCHE TRAS EL PARTIDO", "text": "Tras el pitido final%s, cae la noche sobre la ciudad. Descansas para llegar fresco a la siguiente jornada o sales a una pelea clandestina en el callejon?" % score_note_fb}
			], true)
		else:
			var action_used_fb: bool = (int(meta_stats.get("day_action_used_md", 0)) >= matchday)
			if left_button:
				left_button.visible = not action_used_fb
				left_button.text = "[CANTERA] Entrenar en Campo"
			if right_button:
				right_button.visible = not action_used_fb
				right_button.text = "[CALLEJON] Pelea Callejera"
			_show_bottom_bar(true, matchday <= 8, false, false, true, false)
			if gs and gs.suspended_next_match and matchday <= 8 and match_button:
				match_button.text = "Cumplir Suspension (J%d)" % min(8, matchday)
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
		left_button.text = "Confirmar Nombre"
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
	if bg_texture:
		bg_texture.visible = not is_prologue
	if prologue_video_player:
		prologue_video_player.visible = is_prologue
		if is_prologue and not prologue_video_player.is_playing():
			prologue_video_player.play()
		elif not is_prologue and prologue_video_player.is_playing():
			prologue_video_player.stop()

	var card_alpha = 0.25 if is_prologue else 0.72
	var story_alpha = 0.36 if is_prologue else 0.76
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
		left_button.text = "Ir a las Pruebas"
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
	btn.rect_min_size = Vector2(330, 68)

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
		left_button.text = "[CANTERA] Seguir en el Club"
	if right_button:
		right_button.visible = true
		right_button.text = "[CALLEJON] Firmar en el Ring"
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
		left_button.text = "[CALLEJON] Enfrentar Emboscada"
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
		left_button.text = "[CANTERA] Veredicto de Liga"
	if right_button:
		right_button.visible = true
		right_button.text = "[CALLEJON] Pelea Final"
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
		left_button.text = "[CALLEJON] Combate Final!"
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
		bottom_bar.visible = show_bar and (show_match or show_reset)
	if match_button:
		match_button.visible = show_match
		if not ("Suspension" in match_button.text):
			match_button.text = "Partido de Liga"
		match_button.modulate = Color(1.06, 1.03, 0.92, 1.0) if show_match else Color.white
	if training_button:
		training_button.visible = false
		training_button.text = "Entrenamiento de Futbol"
	if fight_button:
		fight_button.visible = false
		fight_button.text = "Pelea Callejera"
	if admin_button:
		admin_button.visible = false
	if reset_button:
		reset_button.visible = show_reset
		reset_button.text = "Nueva Carrera"
	if config_button:
		config_button.text = "Config"
	_update_action_group_header_text()
	if _action_group_label:
		var any_choice: bool = _beats_completed and ((player_name_input != null and player_name_input.visible) or (left_button != null and left_button.visible) or (right_button != null and right_button.visible) or (third_academy_button != null and third_academy_button.visible))
		_action_group_label.visible = any_choice
	if _bottom_group_label:
		_bottom_group_label.visible = _beats_completed and (bottom_bar != null and bottom_bar.visible)
	_sync_left_command_col_visibility()

func _update_action_group_header_text() -> void:
	if not _action_group_label:
		return
	if _post_match_night_mode:
		_action_group_label.text = "NOCHE TRAS EL PARTIDO"
		return
	var gs = get_node_or_null("/root/GameSettings")
	var phase = gs.story_phase if gs else "LEAGUE"
	match phase:
		"CREATE_PLAYER":
			_action_group_label.text = "IDENTIDAD DEL CANTERANO"
		"PROLOGUE_HIT":
			_action_group_label.text = "PRIMER PASO"
		"SELECT_ACADEMY":
			_action_group_label.text = "ELIGE TU CANTERA"
		"MID_J4_OFFER", "AMBUSH_J6_BRAWL", "POST_J8_CHOICE", "FINAL_BRAWL":
			_action_group_label.text = "DECISION CRITICA"
		_:
			_action_group_label.text = "ENCUENTRO / DECISION DE JORNADA"

func _sync_shop_button_visibility() -> void:
	if not shop_button:
		return
	var gs = get_node_or_null("/root/GameSettings")
	var phase = gs.story_phase if gs else "LEAGUE"
	var show_tools = _beats_completed and not (phase in ["CREATE_PLAYER", "PROLOGUE_HIT", "SELECT_ACADEMY", "ENDING"])
	shop_button.visible = show_tools
	shop_button.focus_mode = Control.FOCUS_ALL if show_tools else Control.FOCUS_NONE

func _sync_left_command_col_visibility() -> void:
	_sync_shop_button_visibility()
	if not left_command_col:
		return
	var has_any := false
	for n in [player_name_input, left_button, right_button, third_academy_button, match_button, training_button, fight_button, reset_button]:
		if n and n.visible:
			has_any = true
			break
	left_command_col.visible = has_any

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

	if _post_match_night_mode:
		_finish_night_decision("Descansaste en la residencia de la cantera tras el partido. Amanece una nueva jornada con tu dia libre para entrenar en campo o jugar.")
		return
	_on_training_pressed()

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

	if _post_match_night_mode:
		_post_match_night_mode = false
		_on_fight_pressed()
		return
	_on_fight_pressed()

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

func _on_hub_tab_requested(target_tab: String) -> void:
	match target_tab:
		"SHOP":
			_open_shop_panel()
		"RPG":
			_open_rpg_panel()
		"CONFIG":
			_on_config_pressed()

func _on_config_pressed() -> void:
	_close_shop_panel()
	_close_rpg_panel()
	var so = get_node_or_null("/root/SettingsOverlay")
	if so and so.has_method("open_menu"):
		so.open_menu(true)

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

func _setup_focus(force_primary: bool = false) -> void:
	var vertical_btns = []
	for btn in [match_button, left_button, right_button, third_academy_button, training_button, fight_button, reset_button]:
		if btn and btn.visible:
			vertical_btns.append(btn)

	var top_menu_btn = shop_button if (shop_button and shop_button.visible and shop_button.focus_mode != Control.FOCUS_NONE) else null
	var nav_btns = []
	for b in vertical_btns:
		nav_btns.append(b)
	if top_menu_btn:
		nav_btns.append(top_menu_btn)

	var cnt = nav_btns.size()
	for i in range(cnt):
		var b = nav_btns[i]
		b.focus_neighbour_top = nav_btns[(i - 1 + cnt) % cnt].get_path()
		b.focus_neighbour_bottom = nav_btns[(i + 1) % cnt].get_path()
		b.focus_neighbour_left = b.get_path()
		b.focus_neighbour_right = top_menu_btn.get_path() if (top_menu_btn and b != top_menu_btn) else b.get_path()
	if top_menu_btn and vertical_btns.size() > 0:
		top_menu_btn.focus_neighbour_left = vertical_btns[0].get_path()
		top_menu_btn.focus_neighbour_bottom = vertical_btns[0].get_path()
		top_menu_btn.focus_neighbour_top = vertical_btns[vertical_btns.size() - 1].get_path()
		vertical_btns[0].focus_neighbour_top = top_menu_btn.get_path()
		vertical_btns[vertical_btns.size() - 1].focus_neighbour_bottom = top_menu_btn.get_path()

	if vertical_btns.size() > 0:
		if force_primary:
			vertical_btns[0].grab_focus()
			return
		var has_any_focus = false
		for btn in vertical_btns:
			if btn.has_focus():
				has_any_focus = true
				break
		if not has_any_focus:
			vertical_btns[0].grab_focus()
	elif top_menu_btn and not top_menu_btn.has_focus():
		top_menu_btn.grab_focus()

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
	scene_banner_label.modulate.a = 0.0
	_act_banner_tween = get_tree().create_tween()
	_act_banner_tween.tween_property(scene_banner_label, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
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
		_set_continue_prompt_visible(false)
		_set_decision_dim(false)
		_sync_left_command_col_visibility()
		return

	var act_key = _get_current_act_key()
	if act_key != _last_banner_act_key:
		_last_banner_act_key = act_key
		_trigger_act_banner(str(_story_beats[0].get("banner", "HISTORIA")))
	else:
		_hide_act_banner()

	if immediate_choices or _story_beats.size() <= 1:
		_beats_completed = true
		_set_continue_prompt_visible(false)
		_show_current_beat(false)
		_update_action_group_header_text()
		if _action_group_label:
			var any_ch_imm: bool = (player_name_input != null and player_name_input.visible) or (left_button != null and left_button.visible) or (right_button != null and right_button.visible) or (third_academy_button != null and third_academy_button.visible)
			_action_group_label.visible = any_ch_imm
		if _bottom_group_label:
			_bottom_group_label.visible = (bottom_bar != null and bottom_bar.visible)
		_sync_left_command_col_visibility()
		_cascade_show_decisions()
	else:
		_beats_completed = false
		_set_decision_dim(false)
		# Guardar visibilidad deseada de los botones de decisión y ocultarlos durante las viñetas
		_pending_bottom_bar_visible = bottom_bar.visible if bottom_bar else false
		if bottom_bar:
			bottom_bar.visible = false
		for b in [player_name_input, left_button, right_button, third_academy_button, match_button, training_button, fight_button, reset_button]:
			if b:
				_pending_visibility[b] = b.visible
				b.visible = false
		if _action_group_label:
			_action_group_label.visible = false
		if _bottom_group_label:
			_bottom_group_label.visible = false
		_sync_left_command_col_visibility()
		_set_continue_prompt_visible(true)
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
	_update_speaker_for_beat(str(beat.get("banner", "")))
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
		_set_continue_prompt_visible(false)
		if _blink_tween and _blink_tween.is_valid():
			_blink_tween.kill()
		if bottom_bar:
			bottom_bar.visible = _pending_bottom_bar_visible
		for b in _pending_visibility.keys():
			if b and is_instance_valid(b):
				b.visible = bool(_pending_visibility[b])
		_pending_visibility.clear()
		_update_action_group_header_text()
		if _action_group_label:
			var any_ch: bool = (player_name_input != null and player_name_input.visible) or (left_button != null and left_button.visible) or (right_button != null and right_button.visible) or (third_academy_button != null and third_academy_button.visible)
			_action_group_label.visible = any_ch
		if _bottom_group_label:
			_bottom_group_label.visible = (bottom_bar != null and bottom_bar.visible)
		_sync_left_command_col_visibility()
		_cascade_show_decisions()
		_setup_focus(true)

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
			b.modulate.a = 0.0
			var tw = get_tree().create_tween()
			tw.tween_interval(delay)
			tw.tween_property(b, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			delay += 0.06

func _on_input_device_changed(_dev: String) -> void:
	if _continue_prompt_row and _continue_prompt_row.visible and _continue_prompt_icon:
		_continue_prompt_icon.texture = _load_prompt_tex(_get_device_prompt_icon("accept"))
	for item in _modal_tab_icons:
		var tr = item.get("rect")
		if tr and is_instance_valid(tr):
			tr.texture = _load_prompt_tex(_get_device_prompt_icon(str(item.get("kind", "l1"))))
	_refresh_hub_footer_items()

func _setup_dialogue_card() -> void:
	if _speaker_header or not description_label:
		return
	var svbox = description_label.get_parent()
	if not svbox:
		return

	_speaker_header = HBoxContainer.new()
	_speaker_header.name = "SpeakerHeaderHBox"
	_speaker_header.add_constant_override("separation", 12)
	svbox.add_child(_speaker_header)
	svbox.move_child(_speaker_header, 0)

	var badge = PanelContainer.new()
	_speaker_badge = badge
	badge.rect_min_size = Vector2(54, 54)
	var bsb = StyleBoxFlat.new()
	bsb.bg_color = Color(0.08, 0.12, 0.20, 0.95)
	bsb.border_width_left = 3
	bsb.border_width_top = 1
	bsb.border_width_right = 1
	bsb.border_width_bottom = 2
	bsb.border_color = Color(0.0, 0.831, 1.0, 0.9)
	bsb.corner_radius_top_left = 10
	bsb.corner_radius_bottom_right = 10
	bsb.content_margin_left = 6.0
	bsb.content_margin_right = 6.0
	bsb.content_margin_top = 6.0
	bsb.content_margin_bottom = 6.0
	badge.add_stylebox_override("panel", bsb)
	_speaker_header.add_child(badge)

	_speaker_portrait = TextureRect.new()
	_speaker_portrait.expand = true
	_speaker_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.add_child(_speaker_portrait)

	var meta_col = VBoxContainer.new()
	meta_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_col.alignment = BoxContainer.ALIGN_CENTER
	meta_col.add_constant_override("separation", 2)
	_speaker_header.add_child(meta_col)

	_speaker_name_lbl = Label.new()
	_speaker_name_lbl.add_font_override("font", preload("res://scenes/fonts/MenuSubtitleFont.tres"))
	_speaker_name_lbl.add_color_override("font_color", Color(1.0, 0.82, 0.4, 1.0))
	_speaker_name_lbl.add_color_override("font_color_shadow", Color(0, 0, 0, 0.9))
	_speaker_name_lbl.add_constant_override("shadow_offset_x", 1)
	_speaker_name_lbl.add_constant_override("shadow_offset_y", 2)
	meta_col.add_child(_speaker_name_lbl)

	if scene_banner_label and scene_banner_label.get_parent() == svbox:
		svbox.remove_child(scene_banner_label)
		scene_banner_label.align = Label.ALIGN_LEFT
		meta_col.add_child(scene_banner_label)
		_speaker_role_lbl = scene_banner_label
	else:
		_speaker_role_lbl = Label.new()
		_speaker_role_lbl.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
		_speaker_role_lbl.add_color_override("font_color", Color(0.45, 0.90, 1.0, 1.0))
		meta_col.add_child(_speaker_role_lbl)

	var quote_panel = PanelContainer.new()
	quote_panel.name = "DialogueQuotePanel"
	quote_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quote_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dialogue_quote_sb = StyleBoxFlat.new()
	_dialogue_quote_sb.bg_color = Color(0.06, 0.09, 0.16, 0.82)
	_dialogue_quote_sb.border_width_left = 5
	_dialogue_quote_sb.border_color = Color(0.0, 0.831, 1.0, 0.95)
	_dialogue_quote_sb.corner_radius_top_left = 10
	_dialogue_quote_sb.corner_radius_bottom_right = 10
	_dialogue_quote_sb.content_margin_left = 18.0
	_dialogue_quote_sb.content_margin_right = 18.0
	_dialogue_quote_sb.content_margin_top = 14.0
	_dialogue_quote_sb.content_margin_bottom = 14.0
	quote_panel.add_stylebox_override("panel", _dialogue_quote_sb)

	var desc_idx = description_label.get_index()
	svbox.remove_child(description_label)
	description_label.align = Label.ALIGN_LEFT
	quote_panel.add_child(description_label)
	svbox.add_child(quote_panel)
	svbox.move_child(quote_panel, desc_idx)

func _update_speaker_for_beat(banner_txt: String) -> void:
	if not _speaker_name_lbl or not _speaker_role_lbl:
		return
	var gs = get_node_or_null("/root/GameSettings")
	var pname = gs.player_name if gs else "Ryu"
	var academy = gs.academy_name if gs else "Estudiantes de Merida"
	var b_up = banner_txt.to_upper()

	var speaker = "%s // PENSAMIENTO" % pname.to_upper()
	var role_txt = "VOZ INTERIOR"
	var accent = Color(0.0, 0.831, 1.0, 0.95)
	var logo = _load_academy_logo(academy)

	if "OJEADOR" in b_up or "BALONAZO" in b_up or "CREACION" in b_up or "ELECCION" in b_up:
		speaker = "OJEADOR DE CANTERA"
		role_txt = "PRIMER CONTACTO"
		accent = Color(1.0, 0.82, 0.35, 0.95)
	elif "PROMOTOR" in b_up or "RING" in b_up or "OFERTA" in b_up:
		speaker = "PROMOTOR CLANDESTINO"
		role_txt = "CIRCUITO UNDERGROUND"
		accent = Color(1.0, 0.24, 0.32, 0.95)
	elif "EMBOSCADA" in b_up or "CALLEJON" in b_up or "NOCHE" in b_up or "PELEA" in b_up:
		speaker = "RETADOR DEL CALLEJON"
		role_txt = "ASFALTO NOCTURNO"
		accent = Color(1.0, 0.24, 0.32, 0.95)
	elif "CANTERA" in b_up or "JORNADA" in b_up:
		speaker = "ENTRENADOR // %s" % academy.to_upper()
		role_txt = banner_txt if banner_txt != "" else "VESTUARIO"
		accent = Color(0.0, 0.831, 1.0, 0.95)
	elif "EPILOGO" in b_up or "FIN" in b_up:
		speaker = "CRONICA FINAL // %s" % pname.to_upper()
		role_txt = "RESUMEN DE TEMPORADA"
		accent = Color(1.0, 0.82, 0.35, 0.95)

	_speaker_name_lbl.text = _clean(speaker)
	_speaker_role_lbl.text = _clean(role_txt)
	_speaker_role_lbl.add_color_override("font_color", accent)
	if _dialogue_quote_sb:
		_dialogue_quote_sb.border_color = accent
	var phase_now = gs.story_phase if gs else "LEAGUE"
	var show_club_badge = not (phase_now in ["CREATE_PLAYER", "PROLOGUE_HIT", "SELECT_ACADEMY"]) and (logo != null)
	if _speaker_badge:
		_speaker_badge.visible = show_club_badge
	if _speaker_portrait:
		_speaker_portrait.texture = logo if show_club_badge else null

func _get_device_prompt_icon(kind: String) -> String:
	var gs = get_node_or_null("/root/GameSettings")
	var using_pad: bool = gs.is_using_gamepad() if (gs and gs.has_method("is_using_gamepad")) else false
	var is_ps: bool = gs.is_playstation_controller(0) if (gs and gs.has_method("is_playstation_controller")) else false
	match kind:
		"accept":
			return "playstation_button_color_cross.png" if (using_pad and is_ps) else ("xbox_button_color_a.png" if using_pad else "keyboard_z.png")
		"cancel":
			return "playstation_button_color_circle.png" if (using_pad and is_ps) else ("xbox_button_color_b.png" if using_pad else "keyboard_escape.png")
		"l1":
			return "playstation_trigger_l1.png" if (using_pad and is_ps) else ("xbox_lb.png" if using_pad else "keyboard_q.png")
		"r1":
			return "playstation_trigger_r1.png" if (using_pad and is_ps) else ("xbox_rb.png" if using_pad else "keyboard_w.png")
		"nav":
			return "playstation_stick_l.png" if (using_pad and is_ps) else ("xbox_stick_l.png" if using_pad else "keyboard_arrow_up.png")
		_:
			return "keyboard_z.png"

func _load_prompt_tex(fname: String):
	var path = "res://assets/textures/ui/prompts/" + fname
	if ResourceLoader.exists(path):
		return load(path)
	return null

func _setup_continue_prompt_row() -> void:
	if _continue_prompt_row or not continue_beat_label:
		return
	var parent = continue_beat_label.get_parent()
	if not parent:
		return
	_continue_prompt_row = HBoxContainer.new()
	_continue_prompt_row.name = "ContinuePromptRow"
	_continue_prompt_row.alignment = BoxContainer.ALIGN_CENTER
	_continue_prompt_row.add_constant_override("separation", 8)
	_continue_prompt_row.visible = false
	parent.add_child(_continue_prompt_row)

	_continue_prompt_icon = TextureRect.new()
	_continue_prompt_icon.rect_min_size = Vector2(22, 22)
	_continue_prompt_icon.expand = true
	_continue_prompt_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_continue_prompt_row.add_child(_continue_prompt_icon)

	parent.remove_child(continue_beat_label)
	continue_beat_label.text = "PULSA PARA CONTINUAR"
	continue_beat_label.visible = true
	_continue_prompt_row.add_child(continue_beat_label)

func _set_continue_prompt_visible(vis: bool) -> void:
	if _continue_prompt_row:
		_continue_prompt_row.visible = vis
		if vis and _continue_prompt_icon:
			_continue_prompt_icon.texture = _load_prompt_tex(_get_device_prompt_icon("accept"))
	if continue_beat_label:
		continue_beat_label.visible = vis

func _setup_action_group_headers() -> void:
	if _action_group_label or not action_vbox:
		return
	_action_group_label = Label.new()
	_action_group_label.name = "ActionGroupHeader"
	_action_group_label.text = "ENCUENTRO / DECISION DE JORNADA"
	_action_group_label.align = Label.ALIGN_CENTER
	_action_group_label.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	_action_group_label.add_color_override("font_color", Color(0.0, 0.831, 1.0, 0.92))
	action_vbox.add_child(_action_group_label)
	action_vbox.move_child(_action_group_label, 0)

	var main_vbox = bottom_bar.get_parent() if bottom_bar else null
	if main_vbox and not _bottom_group_label:
		_bottom_group_label = Label.new()
		_bottom_group_label.name = "BottomGroupHeader"
		_bottom_group_label.text = "ACCIONES DE CARRERA"
		_bottom_group_label.align = Label.ALIGN_CENTER
		_bottom_group_label.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
		_bottom_group_label.add_color_override("font_color", Color(1.0, 0.82, 0.4, 0.92))
		main_vbox.add_child(_bottom_group_label)
		main_vbox.move_child(_bottom_group_label, 0)
		main_vbox.move_child(bottom_bar, 1)

func _setup_hub_footer_legend() -> void:
	if _hub_footer_bar:
		return
	_hub_footer_bar = PanelContainer.new()
	_hub_footer_bar.name = "HubFooterLegend"
	_hub_footer_bar.anchor_left = 0.0
	_hub_footer_bar.anchor_top = 1.0
	_hub_footer_bar.anchor_right = 1.0
	_hub_footer_bar.anchor_bottom = 1.0
	_hub_footer_bar.margin_left = 42.0
	_hub_footer_bar.margin_top = -36.0
	_hub_footer_bar.margin_right = -42.0
	_hub_footer_bar.margin_bottom = -8.0
	_hub_footer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.11, 0.78)
	sb.border_color = Color(0.0, 0.831, 1.0, 0.45)
	sb.border_width_left = 3
	sb.corner_radius_top_left = 6
	sb.corner_radius_bottom_right = 6
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	_hub_footer_bar.add_stylebox_override("panel", sb)
	add_child(_hub_footer_bar)

	_hub_footer_hbox = HBoxContainer.new()
	_hub_footer_hbox.alignment = BoxContainer.ALIGN_CENTER
	_hub_footer_hbox.add_constant_override("separation", 18)
	_hub_footer_bar.add_child(_hub_footer_hbox)
	_refresh_hub_footer_items()

func _refresh_hub_footer_items() -> void:
	if not _hub_footer_hbox:
		return
	for ch in _hub_footer_hbox.get_children():
		ch.queue_free()
	_add_footer_chip(_hub_footer_hbox, _get_device_prompt_icon("nav"), "NAVEGAR")
	_add_footer_chip(_hub_footer_hbox, _get_device_prompt_icon("accept"), "CONFIRMAR")
	_add_footer_chip(_hub_footer_hbox, _get_device_prompt_icon("cancel"), "TITULO / VOLVER")

func _add_footer_chip(parent: HBoxContainer, icon_file: String, txt: String) -> void:
	var row = HBoxContainer.new()
	row.add_constant_override("separation", 5)
	var tex = _load_prompt_tex(icon_file)
	if tex:
		var tr = TextureRect.new()
		tr.rect_min_size = Vector2(18, 18)
		tr.expand = true
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = tex
		row.add_child(tr)
	var lb = Label.new()
	lb.text = txt
	lb.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	lb.add_color_override("font_color", Color(0.86, 0.92, 0.98))
	row.add_child(lb)
	parent.add_child(row)

func _start_continue_blink() -> void:
	var target = _continue_prompt_row if _continue_prompt_row else continue_beat_label
	if not target or not is_inside_tree():
		return
	if _blink_tween and _blink_tween.is_valid():
		_blink_tween.kill()
	target.modulate.a = 1.0
	_blink_tween = get_tree().create_tween().set_loops()
	_blink_tween.tween_property(target, "modulate:a", 0.25, 0.45)
	_blink_tween.tween_property(target, "modulate:a", 1.0, 0.45)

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
	for cb in [left_button, right_button, third_academy_button, match_button, reset_button]:
		if cb:
			cb.clip_text = true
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
var _hub_modal_backdrop: ColorRect = null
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

	if not _hub_modal_backdrop:
		_hub_modal_backdrop = ColorRect.new()
		_hub_modal_backdrop.name = "HubModalBackdrop"
		_hub_modal_backdrop.anchor_right = 1.0
		_hub_modal_backdrop.anchor_bottom = 1.0
		_hub_modal_backdrop.color = Color(0.02, 0.03, 0.06, 0.86)
		_hub_modal_backdrop.visible = false
		layer.add_child(_hub_modal_backdrop)

	var p = PanelContainer.new()
	p.name = panel_name
	p.theme = preload("res://scenes/fonts/MenuTheme.tres")
	p.anchor_left = 0.5
	p.anchor_top = 0.5
	p.anchor_right = 0.5
	p.anchor_bottom = 0.5
	p.margin_left = -w * 0.5
	p.margin_top = -h * 0.5 + 4.0
	p.margin_right = w * 0.5
	p.margin_bottom = h * 0.5 + 4.0
	p.rect_min_size = Vector2(w, h)
	p.visible = false

	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.071, 0.114, 0.96)
	sb.border_color = Color(0.0, 0.831, 1.0, 0.92)
	sb.border_width_left = 6
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 2
	sb.corner_radius_top_left = 14
	sb.corner_radius_top_right = 0
	sb.corner_radius_bottom_right = 14
	sb.corner_radius_bottom_left = 0
	sb.content_margin_left = 20.0
	sb.content_margin_right = 20.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	p.add_stylebox_override("panel", sb)
	layer.add_child(p)
	return p

func _add_modal_hub_tabs(vbox: VBoxContainer, active_id: String) -> void:
	var tabs = HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGN_CENTER
	tabs.add_constant_override("separation", 10)
	vbox.add_child(tabs)

	var l_icon = TextureRect.new()
	l_icon.rect_min_size = Vector2(22, 22)
	l_icon.expand = true
	l_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	l_icon.texture = _load_prompt_tex(_get_device_prompt_icon("l1"))
	tabs.add_child(l_icon)
	_modal_tab_icons.append({"rect": l_icon, "kind": "l1"})

	var defs = [
		{"id": "SHOP", "label": "Tienda"},
		{"id": "RPG", "label": "Personaje"},
		{"id": "CONFIG", "label": "Config"}
	]
	for d in defs:
		var b = Button.new()
		b.text = d["label"]
		b.rect_min_size = Vector2(138, 32)
		b.focus_mode = Control.FOCUS_NONE
		if d["id"] == active_id:
			b.disabled = true
			var act_sb = StyleBoxFlat.new()
			act_sb.bg_color = Color(0.18, 0.14, 0.05, 0.95)
			act_sb.border_color = Color(1.0, 0.82, 0.35, 1.0)
			act_sb.border_width_left = 4
			act_sb.border_width_top = 1
			act_sb.border_width_right = 1
			act_sb.border_width_bottom = 2
			act_sb.corner_radius_top_left = 10
			act_sb.corner_radius_bottom_right = 10
			b.add_stylebox_override("disabled", act_sb)
			b.add_color_override("font_color_disabled", Color(1.0, 0.88, 0.45, 1.0))
		else:
			b.connect("pressed", self, "_on_hub_tab_requested", [d["id"]])
		tabs.add_child(b)

	var r_icon = TextureRect.new()
	r_icon.rect_min_size = Vector2(22, 22)
	r_icon.expand = true
	r_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r_icon.texture = _load_prompt_tex(_get_device_prompt_icon("r1"))
	tabs.add_child(r_icon)
	_modal_tab_icons.append({"rect": r_icon, "kind": "r1"})

func _setup_shop_panel() -> void:
	if shop_panel:
		return
	shop_panel = _make_modal_panel("ShopPanel", 920.0, 532.0)
	var vbox = VBoxContainer.new()
	vbox.add_constant_override("separation", 8)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_panel.add_child(vbox)
	_add_modal_hub_tabs(vbox, "SHOP")

	var title = Label.new()
	title.text = "TIENDA DE MEJORAS"
	title.rect_min_size = Vector2(0, 26)
	title.align = Label.ALIGN_CENTER
	title.valign = Label.VALIGN_CENTER
	title.add_font_override("font", preload("res://scenes/fonts/MenuSubtitleFont.tres"))
	title.add_color_override("font_color", Color(1.0, 0.82, 0.4))
	vbox.add_child(title)

	var body_split = HBoxContainer.new()
	body_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_split.add_constant_override("separation", 16)
	vbox.add_child(body_split)

	var left_card = PanelContainer.new()
	left_card.rect_min_size = Vector2(246, 0)
	left_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lsb = StyleBoxFlat.new()
	lsb.bg_color = Color(0.07, 0.10, 0.17, 0.90)
	lsb.border_color = Color(1.0, 0.82, 0.4, 0.75)
	lsb.border_width_left = 4
	lsb.corner_radius_top_left = 10
	lsb.corner_radius_bottom_right = 10
	lsb.content_margin_left = 16.0
	lsb.content_margin_right = 16.0
	lsb.content_margin_top = 18.0
	lsb.content_margin_bottom = 18.0
	left_card.add_stylebox_override("panel", lsb)
	body_split.add_child(left_card)

	var left_v = VBoxContainer.new()
	left_v.alignment = BoxContainer.ALIGN_CENTER
	left_v.add_constant_override("separation", 14)
	left_card.add_child(left_v)

	var funds_hdr = Label.new()
	funds_hdr.text = "FONDOS DE CARRERA"
	funds_hdr.align = Label.ALIGN_CENTER
	funds_hdr.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	funds_hdr.add_color_override("font_color", Color(0.70, 0.82, 0.95))
	left_v.add_child(funds_hdr)

	shop_money_label = Label.new()
	shop_money_label.align = Label.ALIGN_CENTER
	shop_money_label.autowrap = true
	shop_money_label.add_font_override("font", preload("res://scenes/fonts/MenuSubtitleFont.tres"))
	shop_money_label.add_color_override("font_color", Color(0.30, 0.96, 0.56))
	left_v.add_child(shop_money_label)

	left_v.add_child(HSeparator.new())

	shop_status_label = Label.new()
	shop_status_label.align = Label.ALIGN_CENTER
	shop_status_label.autowrap = true
	shop_status_label.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	shop_status_label.add_color_override("font_color", Color(0.84, 0.90, 0.98))
	left_v.add_child(shop_status_label)

	var right_card = PanelContainer.new()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rsb = StyleBoxFlat.new()
	rsb.bg_color = Color(0.055, 0.082, 0.14, 0.90)
	rsb.border_color = Color(0.0, 0.831, 1.0, 0.72)
	rsb.border_width_left = 4
	rsb.corner_radius_top_left = 10
	rsb.corner_radius_bottom_right = 10
	rsb.content_margin_left = 18.0
	rsb.content_margin_right = 18.0
	rsb.content_margin_top = 14.0
	rsb.content_margin_bottom = 14.0
	right_card.add_stylebox_override("panel", rsb)
	body_split.add_child(right_card)

	var items_v = VBoxContainer.new()
	items_v.alignment = BoxContainer.ALIGN_CENTER
	items_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	items_v.add_constant_override("separation", 14)
	right_card.add_child(items_v)

	var dis_sb = StyleBoxFlat.new()
	dis_sb.bg_color = Color(0.08, 0.11, 0.18, 0.85)
	dis_sb.border_color = Color(0.32, 0.40, 0.54, 0.70)
	dis_sb.border_width_left = 3
	dis_sb.corner_radius_top_left = 10
	dis_sb.corner_radius_bottom_right = 10
	dis_sb.content_margin_left = 14.0
	dis_sb.content_margin_right = 14.0

	shop_item_buttons.clear()
	for i in range(SHOP_ITEMS.size()):
		var item = SHOP_ITEMS[i]
		var btn = Button.new()
		btn.name = "ShopItem%d" % i
		btn.rect_min_size = Vector2(0, 52)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.align = Button.ALIGN_LEFT
		btn.text = "%s  —  $%d" % [item["name"], int(item["cost"])]
		btn.add_stylebox_override("disabled", dis_sb)
		btn.add_color_override("font_color_disabled", Color(0.70, 0.76, 0.86, 0.90))
		btn.connect("pressed", self, "buy_shop_item", [i])
		items_v.add_child(btn)
		shop_item_buttons.append(btn)

	shop_close_btn = Button.new()
	shop_close_btn.name = "ShopCloseButton"
	shop_close_btn.text = "Cerrar"
	shop_close_btn.rect_min_size = Vector2(220, 36)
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
		shop_status_label.text = _clean("Invierte tus ganancias de partidos y peleas para potenciar tus atributos.")
	_refresh_shop_panel()
	if shop_panel:
		shop_panel.visible = true
	if _hub_modal_backdrop:
		_hub_modal_backdrop.visible = true
	if shop_close_btn:
		shop_close_btn.grab_focus()

func _close_shop_panel() -> void:
	if shop_panel:
		shop_panel.visible = false
	if _hub_modal_backdrop and (not rpg_panel or not rpg_panel.visible):
		_hub_modal_backdrop.visible = false
	_setup_focus()

func _refresh_shop_panel() -> void:
	var s = _get_persistent_stats()
	var money = int(s.get("money", 0))
	if shop_money_label:
		shop_money_label.text = _clean("$%d" % money)
	for i in range(shop_item_buttons.size()):
		var btn = shop_item_buttons[i]
		var cost = int(SHOP_ITEMS[i]["cost"])
		var affordable = money >= cost
		btn.disabled = not affordable
		btn.modulate = Color(1.0, 1.0, 1.0, 1.0)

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
	rpg_panel = _make_modal_panel("RpgSheetPanel", 920.0, 532.0)
	var vbox = VBoxContainer.new()
	vbox.add_constant_override("separation", 8)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rpg_panel.add_child(vbox)
	_add_modal_hub_tabs(vbox, "RPG")

	var title = Label.new()
	title.text = "FICHA DE PERSONAJE (RPG)"
	title.rect_min_size = Vector2(0, 26)
	title.align = Label.ALIGN_CENTER
	title.valign = Label.VALIGN_CENTER
	title.add_font_override("font", preload("res://scenes/fonts/MenuSubtitleFont.tres"))
	title.add_color_override("font_color", Color(0.0, 0.831373, 1.0))
	vbox.add_child(title)

	var body_split = HBoxContainer.new()
	body_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_split.add_constant_override("separation", 16)
	vbox.add_child(body_split)

	var left_card = PanelContainer.new()
	left_card.rect_min_size = Vector2(246, 0)
	left_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lsb = StyleBoxFlat.new()
	lsb.bg_color = Color(0.07, 0.10, 0.17, 0.90)
	lsb.border_color = Color(1.0, 0.82, 0.4, 0.75)
	lsb.border_width_left = 4
	lsb.corner_radius_top_left = 10
	lsb.corner_radius_bottom_right = 10
	lsb.content_margin_left = 16.0
	lsb.content_margin_right = 16.0
	lsb.content_margin_top = 18.0
	lsb.content_margin_bottom = 18.0
	left_card.add_stylebox_override("panel", lsb)
	body_split.add_child(left_card)

	var left_v = VBoxContainer.new()
	left_v.alignment = BoxContainer.ALIGN_CENTER
	left_v.add_constant_override("separation", 14)
	left_card.add_child(left_v)

	rpg_logo_rect = TextureRect.new()
	rpg_logo_rect.rect_min_size = Vector2(96, 96)
	rpg_logo_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rpg_logo_rect.expand = true
	rpg_logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left_v.add_child(rpg_logo_rect)

	rpg_title_label = Label.new()
	rpg_title_label.align = Label.ALIGN_CENTER
	rpg_title_label.autowrap = true
	rpg_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rpg_title_label.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	rpg_title_label.add_color_override("font_color", Color(1.0, 0.82, 0.4))
	left_v.add_child(rpg_title_label)

	var right_card = PanelContainer.new()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rsb = StyleBoxFlat.new()
	rsb.bg_color = Color(0.055, 0.082, 0.14, 0.90)
	rsb.border_color = Color(0.0, 0.831, 1.0, 0.72)
	rsb.border_width_left = 4
	rsb.corner_radius_top_left = 10
	rsb.corner_radius_bottom_right = 10
	rsb.content_margin_left = 24.0
	rsb.content_margin_right = 24.0
	rsb.content_margin_top = 18.0
	rsb.content_margin_bottom = 18.0
	right_card.add_stylebox_override("panel", rsb)
	body_split.add_child(right_card)

	var right_v = VBoxContainer.new()
	right_v.alignment = BoxContainer.ALIGN_CENTER
	right_v.add_constant_override("separation", 18)
	right_card.add_child(right_v)

	var stats_hdr = Label.new()
	stats_hdr.text = "ATRIBUTOS DEL CANTERANO"
	stats_hdr.add_font_override("font", preload("res://scenes/fonts/MenuSubtitleFont.tres"))
	stats_hdr.add_color_override("font_color", Color(0.0, 0.831, 1.0))
	right_v.add_child(stats_hdr)

	rpg_stats_label = Label.new()
	rpg_stats_label.align = Label.ALIGN_LEFT
	rpg_stats_label.autowrap = true
	rpg_stats_label.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	rpg_stats_label.add_color_override("font_color", Color(0.94, 0.96, 1.0))
	right_v.add_child(rpg_stats_label)

	var sep = HSeparator.new()
	right_v.add_child(sep)

	var league_hdr = Label.new()
	league_hdr.text = "RENDIMIENTO EN LIGA"
	league_hdr.add_font_override("font", preload("res://scenes/fonts/MenuSubtitleFont.tres"))
	league_hdr.add_color_override("font_color", Color(1.0, 0.82, 0.4))
	right_v.add_child(league_hdr)

	rpg_league_label = Label.new()
	rpg_league_label.align = Label.ALIGN_LEFT
	rpg_league_label.autowrap = true
	rpg_league_label.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	rpg_league_label.add_color_override("font_color", Color(0.45, 0.94, 0.72))
	right_v.add_child(rpg_league_label)

	rpg_close_btn = Button.new()
	rpg_close_btn.name = "RpgCloseButton"
	rpg_close_btn.text = "Cerrar"
	rpg_close_btn.rect_min_size = Vector2(220, 36)
	rpg_close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rpg_close_btn.connect("pressed", self, "_close_rpg_panel")
	vbox.add_child(rpg_close_btn)

func _open_rpg_panel() -> void:
	_close_shop_panel()
	_setup_rpg_panel()
	_refresh_rpg_panel()
	if rpg_panel:
		rpg_panel.visible = true
	if _hub_modal_backdrop:
		_hub_modal_backdrop.visible = true
	if rpg_close_btn:
		rpg_close_btn.grab_focus()

func _close_rpg_panel() -> void:
	if rpg_panel:
		rpg_panel.visible = false
	if _hub_modal_backdrop and (not shop_panel or not shop_panel.visible):
		_hub_modal_backdrop.visible = false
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
