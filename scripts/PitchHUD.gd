extends CanvasLayer

const KitPalette = preload("res://scripts/KitPaletteManager.gd")

onready var clock_label: Label = get_node_or_null("HUDControl/ScorePanel/VBox/ClockLabel") as Label
onready var score_label: Label = get_node_or_null("HUDControl/ScorePanel/VBox/ScoreLabel") as Label
onready var tactic_label: Label = get_node_or_null("HUDControl/ScorePanel/VBox/TacticLabel") as Label
onready var pause_panel: PanelContainer = get_node_or_null("HUDControl/PausePanel") as PanelContainer
onready var goal_notice_label: Label = get_node_or_null("HUDControl/GoalNoticeLabel") as Label
onready var controls_hint: Label = get_node_or_null("HUDControl/ControlsHint")
onready var score_panel: PanelContainer = get_node_or_null("HUDControl/ScorePanel")
onready var fury_bar: ProgressBar = $HUDControl/ScorePanel/VBox/FuryContainer/FuryBar if has_node("HUDControl/ScorePanel/VBox/FuryContainer/FuryBar") else null
onready var fury_label: Label = $HUDControl/ScorePanel/VBox/FuryContainer/FuryLabel if has_node("HUDControl/ScorePanel/VBox/FuryContainer/FuryLabel") else null
onready var fury_notice_label: Label = $HUDControl/FuryNoticeLabel if has_node("HUDControl/FuryNoticeLabel") else null

var mechanics = null
var match_finished: bool = false

# Reloj de partido: 3 minutos reales (180 segundos) = 90 minutos de partido (1s real = 30s de partido)
const MATCH_DURATION_REAL: float = 180.0
var real_elapsed_time: float = 0.0
var half_time_formation_changed: bool = false
var late_game_formation_changed: bool = false

# Sistema de Tácticas PPSSPP (SELECT)
var tactic_index: int = 0
const TACTIC_NAMES = ["Equilibrado", "Ofensivo", "Defensivo"]

# Detección de flancos para botones de interfaz
var prev_btn_start: bool = false
var prev_btn_select: bool = false

var flash_rect: ColorRect = null
var card_panel: PanelContainer = null
var card_label: Label = null
var laliga_row: HBoxContainer = null
var laliga_clock_lbl: Label = null
var laliga_can_goals_lbl: Label = null
var laliga_riv_goals_lbl: Label = null
var goal_slide_panel: PanelContainer = null
var goal_slide_label: Label = null
var card_slide_panel: PanelContainer = null
var card_slide_label: Label = null
var _goal_tween = null
var _card_tween = null
var player_card_panel: PanelContainer = null
var card_name_lbl: Label = null
var stamina_bar: ProgressBar = null
var stamina_val_lbl: Label = null
var card_fury_bar: ProgressBar = null
var card_fury_lbl: Label = null
var shot_bar: ProgressBar = null
var shot_val_lbl: Label = null
var shot_title_lbl: Label = null

# --- Modo Entrenamiento (pitch_mode == "TRAINING") ---
var is_training_mode: bool = false
var training_stage: int = 1
var training_stage_timer: float = 45.0
var training_passes: int = 0
var training_goals: int = 0
var training_dribbles: int = 0
var _training_beaten_opponents: Dictionary = {}
var _training_notice_timer: float = 0.0

func _ready() -> void:
	add_to_group("pitch_hud")
	pause_mode = Node.PAUSE_MODE_PROCESS
	var gs = get_node_or_null("/root/GameSettings")
	is_training_mode = (gs != null and "pitch_mode" in gs and gs.pitch_mode == "TRAINING")
	if controls_hint:
		controls_hint.visible = false
	_ensure_cinematic_nodes()
	_build_laliga_scoreboard()
	_resolve_mechanics()

	# Conectar con las porterías para capturar goles
	var rival_goal = get_node_or_null("../RivalGoalArea")
	var player_goal = get_node_or_null("../PlayerGoalArea")
	if rival_goal and not rival_goal.is_connected("goal_scored", self, "_on_goal_scored"):
		rival_goal.connect("goal_scored", self, "_on_goal_scored")
	if player_goal and not player_goal.is_connected("goal_scored", self, "_on_goal_scored"):
		player_goal.connect("goal_scored", self, "_on_goal_scored")

	if goal_notice_label:
		goal_notice_label.visible = false
	if pause_panel:
		pause_panel.visible = false
		_ensure_pause_config_button()

	var so = get_node_or_null("/root/SettingsOverlay")
	if so and so.has_signal("settings_closed") and not so.is_connected("settings_closed", self, "_update_controls_hint"):
		so.connect("settings_closed", self, "_update_controls_hint")
	var gs_hud = get_node_or_null("/root/GameSettings")
	if gs_hud and gs_hud.has_signal("input_device_changed") and not gs_hud.is_connected("input_device_changed", self, "_on_input_device_changed"):
		gs_hud.connect("input_device_changed", self, "_on_input_device_changed")

	_update_tactic_display()
	_update_clock_and_hud()
	_update_controls_hint()

	var players = get_tree().get_nodes_in_group("player")
	for p in players:
		if p.has_signal("fury_changed") and not p.is_connected("fury_changed", self, "_on_player_fury_changed"):
			p.connect("fury_changed", self, "_on_player_fury_changed")
		if is_training_mode and p.has_signal("training_pass_executed") and not p.is_connected("training_pass_executed", self, "_on_training_pass_executed"):
			p.connect("training_pass_executed", self, "_on_training_pass_executed")
		if "fury" in p:
			_on_player_fury_changed(p.fury, p.max_fury if "max_fury" in p else 100.0)

	if is_training_mode:
		call_deferred("_start_training_stage", 1)

func _on_input_device_changed(_dev: String) -> void:
	_update_controls_hint()
	_update_pause_controls_text()

func _build_laliga_scoreboard() -> void:
	if not score_panel:
		return
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.12, 0.90)
	sb.border_width_left = 4
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(1.0, 0.25, 0.28, 0.95)
	sb.corner_radius_top_left = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	score_panel.add_stylebox_override("panel", sb)
	_sync_scoreboard_offset()

	var vbox = score_panel.get_node_or_null("VBox")
	if not vbox:
		return
	var body_font = preload("res://scenes/fonts/BodyGamesFont.tres")
	var title_font = preload("res://scenes/fonts/MenuSubtitleFont.tres")

	if not laliga_row:
		laliga_row = HBoxContainer.new()
		laliga_row.name = "LaLigaRow"
		laliga_row.add_constant_override("separation", 6)
		laliga_row.alignment = BoxContainer.ALIGN_CENTER
		vbox.add_child(laliga_row)
		vbox.move_child(laliga_row, 0)

		var clk_box = PanelContainer.new()
		var clk_sb = StyleBoxFlat.new()
		clk_sb.bg_color = Color(0.88, 0.18, 0.24, 0.95)
		clk_sb.corner_radius_top_left = 4
		clk_sb.corner_radius_bottom_right = 4
		clk_sb.content_margin_left = 6.0
		clk_sb.content_margin_right = 6.0
		clk_sb.content_margin_top = 2.0
		clk_sb.content_margin_bottom = 2.0
		clk_box.add_stylebox_override("panel", clk_sb)
		laliga_row.add_child(clk_box)

		laliga_clock_lbl = Label.new()
		laliga_clock_lbl.text = "00:00"
		laliga_clock_lbl.add_font_override("font", body_font)
		laliga_clock_lbl.add_color_override("font_color", Color(1, 1, 1, 1))
		clk_box.add_child(laliga_clock_lbl)

		var can_bar = ColorRect.new()
		can_bar.rect_min_size = Vector2(4, 22)
		can_bar.color = Color(0.0, 0.831373, 1.0, 1.0)
		laliga_row.add_child(can_bar)

		var can_tag = Label.new()
		can_tag.text = "CAN"
		can_tag.add_font_override("font", body_font)
		can_tag.add_color_override("font_color", Color(0.75, 0.93, 1.0, 1.0))
		laliga_row.add_child(can_tag)

		var can_box = PanelContainer.new()
		var goal_sb = StyleBoxFlat.new()
		goal_sb.bg_color = Color(0.12, 0.16, 0.24, 0.98)
		goal_sb.border_width_bottom = 2
		goal_sb.border_color = Color(1.0, 0.82, 0.35, 0.85)
		goal_sb.corner_radius_top_left = 4
		goal_sb.corner_radius_bottom_right = 4
		goal_sb.content_margin_left = 8.0
		goal_sb.content_margin_right = 8.0
		can_box.add_stylebox_override("panel", goal_sb)
		laliga_row.add_child(can_box)

		laliga_can_goals_lbl = Label.new()
		laliga_can_goals_lbl.text = "0"
		laliga_can_goals_lbl.add_font_override("font", title_font)
		laliga_can_goals_lbl.add_color_override("font_color", Color(1, 1, 1, 1))
		can_box.add_child(laliga_can_goals_lbl)

		var dash = Label.new()
		dash.text = "-"
		dash.add_font_override("font", body_font)
		dash.add_color_override("font_color", Color(0.75, 0.8, 0.9, 1.0))
		laliga_row.add_child(dash)

		var riv_box = PanelContainer.new()
		riv_box.add_stylebox_override("panel", goal_sb.duplicate())
		laliga_row.add_child(riv_box)

		laliga_riv_goals_lbl = Label.new()
		laliga_riv_goals_lbl.text = "0"
		laliga_riv_goals_lbl.add_font_override("font", title_font)
		laliga_riv_goals_lbl.add_color_override("font_color", Color(1, 1, 1, 1))
		riv_box.add_child(laliga_riv_goals_lbl)

		var riv_tag = Label.new()
		riv_tag.text = "RIV"
		riv_tag.add_font_override("font", body_font)
		riv_tag.add_color_override("font_color", Color(1.0, 0.72, 0.76, 1.0))
		laliga_row.add_child(riv_tag)

		var riv_bar = ColorRect.new()
		riv_bar.rect_min_size = Vector2(4, 22)
		riv_bar.color = Color(1.0, 0.164706, 0.235294, 1.0)
		laliga_row.add_child(riv_bar)

	if clock_label:
		clock_label.visible = is_training_mode
	if score_label:
		score_label.visible = is_training_mode
	if laliga_row:
		laliga_row.visible = not is_training_mode
	if fury_bar and fury_bar.get_parent():
		fury_bar.get_parent().visible = false

	_build_tactic_prompt_row(vbox, body_font)
	_build_player_card_hud()

	var hud_ctrl = get_node_or_null("HUDControl")
	if hud_ctrl and not goal_slide_panel:
		goal_slide_panel = PanelContainer.new()
		goal_slide_panel.name = "LaLigaGoalBanner"
		goal_slide_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		goal_slide_panel.visible = false
		goal_slide_panel.margin_left = 18.0
		goal_slide_panel.margin_top = 138.0
		goal_slide_panel.margin_right = 312.0
		goal_slide_panel.margin_bottom = 176.0
		var gsb = StyleBoxFlat.new()
		gsb.bg_color = Color(0.06, 0.1, 0.18, 0.94)
		gsb.border_width_left = 5
		gsb.border_color = Color(0.0, 0.831373, 1.0, 1.0)
		gsb.corner_radius_top_left = 6
		gsb.corner_radius_bottom_right = 6
		gsb.content_margin_left = 12.0
		gsb.content_margin_right = 12.0
		goal_slide_panel.add_stylebox_override("panel", gsb)
		hud_ctrl.add_child(goal_slide_panel)

		goal_slide_label = Label.new()
		goal_slide_label.align = Label.ALIGN_CENTER
		goal_slide_label.valign = Label.VALIGN_CENTER
		goal_slide_label.add_font_override("font", title_font)
		goal_slide_label.add_color_override("font_color_shadow", Color(0, 0, 0, 0.9))
		goal_slide_label.add_constant_override("shadow_offset_x", 1)
		goal_slide_label.add_constant_override("shadow_offset_y", 2)
		goal_slide_panel.add_child(goal_slide_label)

	if hud_ctrl and not card_slide_panel:
		card_slide_panel = PanelContainer.new()
		card_slide_panel.name = "LaLigaCardSlide"
		card_slide_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_slide_panel.visible = false
		card_slide_panel.margin_left = 324.0
		card_slide_panel.margin_top = 48.0
		card_slide_panel.margin_right = 450.0
		card_slide_panel.margin_bottom = 82.0
		var csb = StyleBoxFlat.new()
		csb.bg_color = Color(0.08, 0.09, 0.13, 0.94)
		csb.border_width_left = 8
		csb.border_color = Color(1.0, 0.85, 0.1, 1.0)
		csb.corner_radius_top_left = 4
		csb.corner_radius_bottom_right = 4
		csb.content_margin_left = 8.0
		csb.content_margin_right = 8.0
		card_slide_panel.add_stylebox_override("panel", csb)
		hud_ctrl.add_child(card_slide_panel)

		card_slide_label = Label.new()
		card_slide_label.align = Label.ALIGN_CENTER
		card_slide_label.valign = Label.VALIGN_CENTER
		card_slide_label.add_font_override("font", body_font)
		card_slide_panel.add_child(card_slide_label)

var tactic_row_box: HBoxContainer = null
var tactic_icon_rect: TextureRect = null
var tactic_ui_lbl: Label = null
var fury_prompt_box: HBoxContainer = null
var fury_ic_l: TextureRect = null
var fury_ic_r: TextureRect = null
var _last_hud_dev_sig: String = ""

func _load_prompt_tex(fname: String) -> Texture:
	var path = "res://assets/textures/ui/prompts/" + fname
	if ResourceLoader.exists(path):
		return load(path) as Texture
	var img := Image.new()
	if img.load(path) == OK:
		var itex := ImageTexture.new()
		itex.create_from_image(img)
		return itex
	return null

func _build_tactic_prompt_row(vbox: Node, font_res: Font) -> void:
	if not vbox or tactic_row_box:
		return
	if tactic_label:
		tactic_label.visible = false
	tactic_row_box = HBoxContainer.new()
	tactic_row_box.name = "TacticPromptRow"
	tactic_row_box.add_constant_override("separation", 6)
	tactic_row_box.alignment = BoxContainer.ALIGN_CENTER
	tactic_row_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(tactic_row_box)

	tactic_icon_rect = TextureRect.new()
	tactic_icon_rect.rect_min_size = Vector2(20, 18)
	tactic_icon_rect.expand = true
	tactic_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tactic_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tactic_row_box.add_child(tactic_icon_rect)

	tactic_ui_lbl = Label.new()
	tactic_ui_lbl.add_font_override("font", font_res)
	tactic_ui_lbl.add_color_override("font_color", Color(0.88, 0.94, 1.0, 1.0))
	tactic_row_box.add_child(tactic_ui_lbl)

func _sync_hud_prompt_icons() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var use_pad: bool = (gs and gs.has_method("is_using_gamepad") and gs.is_using_gamepad())
	var is_ps: bool = (gs and gs.has_method("is_playstation_controller") and gs.is_playstation_controller(0))
	var sig: String = ("PS" if is_ps else "XB") if use_pad else "KB"
	if sig == _last_hud_dev_sig:
		return
	_last_hud_dev_sig = sig
	if tactic_icon_rect:
		var tf = ("playstation4_button_share.png" if is_ps else "xbox_button_view.png") if use_pad else "keyboard_tab.png"
		tactic_icon_rect.texture = _load_prompt_tex(tf)
	if fury_ic_l and fury_ic_r:
		if use_pad:
			fury_ic_l.texture = _load_prompt_tex("playstation_trigger_l1.png" if is_ps else "xbox_lb.png")
			fury_ic_r.texture = _load_prompt_tex("playstation_trigger_r1.png" if is_ps else "xbox_rb.png")
		else:
			fury_ic_l.texture = _load_prompt_tex("keyboard_q.png")
			fury_ic_r.texture = _load_prompt_tex("keyboard_w.png")

func _build_player_card_hud() -> void:
	var hud_ctrl = get_node_or_null("HUDControl")
	if not hud_ctrl or player_card_panel:
		return
	var body_font = preload("res://scenes/fonts/BodyGamesFont.tres")

	player_card_panel = PanelContainer.new()
	player_card_panel.name = "PlayerCardPanel"
	player_card_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player_card_panel.anchor_left = 1.0
	player_card_panel.anchor_top = 1.0
	player_card_panel.anchor_right = 1.0
	player_card_panel.anchor_bottom = 1.0
	player_card_panel.margin_left = -318.0
	player_card_panel.margin_top = -114.0
	player_card_panel.margin_right = -14.0
	player_card_panel.margin_bottom = -14.0

	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.12, 0.88)
	sb.border_width_left = 4
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.0, 0.831373, 1.0, 0.85)
	sb.corner_radius_top_left = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	player_card_panel.add_stylebox_override("panel", sb)
	hud_ctrl.add_child(player_card_panel)

	var vbox = VBoxContainer.new()
	vbox.add_constant_override("separation", 4)
	player_card_panel.add_child(vbox)

	card_name_lbl = Label.new()
	var _gs_init = get_node_or_null("/root/GameSettings")
	var _init_pname: String = _gs_init.get_display_player_name().to_upper() if (_gs_init and _gs_init.has_method("get_display_player_name")) else "RYU"
	card_name_lbl.text = "%s  |  ASISTIDO" % _init_pname
	card_name_lbl.add_font_override("font", body_font)
	card_name_lbl.add_color_override("font_color", Color(1.0, 0.82, 0.4, 1.0))
	vbox.add_child(card_name_lbl)

	var row_st = _make_hud_bar_row("ESTAMINA", Color(0.18, 0.82, 0.44, 1.0), body_font)
	stamina_bar = row_st["bar"]
	stamina_val_lbl = row_st["val"]
	vbox.add_child(row_st["row"])

	var row_fu = _make_hud_bar_row("FURIA", Color(1.0, 0.65, 0.12, 1.0), body_font)
	card_fury_bar = row_fu["bar"]
	card_fury_lbl = row_fu["val"]
	fury_prompt_box = HBoxContainer.new()
	fury_prompt_box.add_constant_override("separation", 2)
	fury_prompt_box.visible = false
	fury_ic_l = TextureRect.new()
	fury_ic_l.rect_min_size = Vector2(18, 14)
	fury_ic_l.expand = true
	fury_ic_l.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fury_ic_r = TextureRect.new()
	fury_ic_r.rect_min_size = Vector2(18, 14)
	fury_ic_r.expand = true
	fury_ic_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var plus_lbl = Label.new()
	plus_lbl.text = "+"
	plus_lbl.add_font_override("font", body_font)
	plus_lbl.add_color_override("font_color", Color(1.0, 0.85, 0.25, 1.0))
	fury_prompt_box.add_child(fury_ic_l)
	fury_prompt_box.add_child(plus_lbl)
	fury_prompt_box.add_child(fury_ic_r)
	row_fu["row"].add_child(fury_prompt_box)
	vbox.add_child(row_fu["row"])

	var row_sh = _make_hud_bar_row("TIRO", Color(0.0, 0.83, 1.0, 1.0), body_font)
	shot_bar = row_sh["bar"]
	shot_val_lbl = row_sh["val"]
	shot_title_lbl = row_sh["label"]
	vbox.add_child(row_sh["row"])

func _make_hud_bar_row(title_txt: String, fill_col: Color, font_res: Font) -> Dictionary:
	var hbox = HBoxContainer.new()
	hbox.add_constant_override("separation", 6)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var lbl = Label.new()
	lbl.text = title_txt
	lbl.rect_min_size = Vector2(72, 14)
	lbl.add_font_override("font", font_res)
	lbl.add_color_override("font_color", Color(0.84, 0.90, 0.97, 1.0))
	hbox.add_child(lbl)

	var pb = ProgressBar.new()
	pb.rect_min_size = Vector2(110, 12)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.value = 100.0
	pb.percent_visible = false
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg_sb = StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.10, 0.13, 0.20, 0.95)
	bg_sb.corner_radius_top_left = 3
	bg_sb.corner_radius_bottom_right = 3
	var fg_sb = StyleBoxFlat.new()
	fg_sb.bg_color = fill_col
	fg_sb.corner_radius_top_left = 3
	fg_sb.corner_radius_bottom_right = 3
	pb.add_stylebox_override("bg", bg_sb)
	pb.add_stylebox_override("fg", fg_sb)
	hbox.add_child(pb)

	var val_lbl = Label.new()
	val_lbl.text = "100%"
	val_lbl.rect_min_size = Vector2(56, 14)
	val_lbl.align = Label.ALIGN_RIGHT
	val_lbl.add_font_override("font", font_res)
	val_lbl.add_color_override("font_color", Color(0.95, 0.97, 1.0, 1.0))
	hbox.add_child(val_lbl)

	return {"row": hbox, "bar": pb, "val": val_lbl, "label": lbl}

func _sync_scoreboard_offset() -> void:
	if not score_panel:
		return
	var stats_hud = get_node_or_null("/root/PlayerStatsHUD")
	var top_y: float = 48.0 if (stats_hud and stats_hud.visible) else 14.0
	score_panel.margin_top = top_y
	if card_slide_panel:
		card_slide_panel.margin_top = top_y + 72.0
		card_slide_panel.margin_bottom = top_y + 106.0
	if goal_notice_label:
		goal_notice_label.anchor_top = 0.0
		goal_notice_label.anchor_bottom = 0.0
		goal_notice_label.margin_top = top_y + 68.0
		goal_notice_label.margin_bottom = top_y + 114.0

func _ensure_cinematic_nodes() -> void:
	var hud_ctrl = get_node_or_null("HUDControl")
	if not hud_ctrl:
		return
	if not flash_rect:
		flash_rect = ColorRect.new()
		flash_rect.name = "FlashRect"
		flash_rect.anchor_right = 1.0
		flash_rect.anchor_bottom = 1.0
		flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
		flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_ctrl.add_child(flash_rect)

	if not card_panel:
		card_panel = PanelContainer.new()
		card_panel.name = "RefereeCardPanel"
		card_panel.anchor_left = 0.5
		card_panel.anchor_right = 0.5
		card_panel.margin_left = -260.0
		card_panel.margin_top = 80.0
		card_panel.margin_right = 260.0
		card_panel.margin_bottom = 135.0
		card_panel.visible = false

		card_label = Label.new()
		card_label.name = "RefereeCardLabel"
		card_label.align = Label.ALIGN_CENTER
		card_label.valign = Label.VALIGN_CENTER
		card_label.autowrap = true
		card_label.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
		card_label.add_color_override("font_color_shadow", Color(0, 0, 0, 0.85))
		card_label.add_constant_override("shadow_offset_x", 1)
		card_label.add_constant_override("shadow_offset_y", 2)
		card_panel.add_child(card_label)
		hud_ctrl.add_child(card_panel)

var _brawl_fx_layer: CanvasLayer = null
var _brawl_bar_top: ColorRect = null
var _brawl_bar_bottom: ColorRect = null
var _brawl_fade_bg: ColorRect = null
var _brawl_flash_rect: ColorRect = null
var _brawl_clash_fx: Control = null
var _brawl_left_box: VBoxContainer = null
var _brawl_right_box: VBoxContainer = null
var _brawl_left_name: Label = null
var _brawl_left_sub: Label = null
var _brawl_right_sub: Label = null
var _brawl_vs_lbl: Label = null
var _brawl_banner_panel: PanelContainer = null
var _brawl_curtain_lbl: Label = null

var _ko_panel: PanelContainer = null
var _ko_label: Label = null
var _ko_bar: ProgressBar = null
var _ko_max_time: float = 8.0

var _match_end_backdrop: ColorRect = null
var _match_end_panel: PanelContainer = null
var _match_end_continue_btn: Button = null

func _ensure_brawl_curtain() -> void:
	if _brawl_fx_layer and is_instance_valid(_brawl_fx_layer):
		return
	var host_parent = get_parent() if get_parent() else self
	_brawl_fx_layer = CanvasLayer.new()
	_brawl_fx_layer.name = "BrawlClashLayer"
	_brawl_fx_layer.layer = 65  # Por encima del BrawlOverlayLayer (20) para un corte con flash impecable
	_brawl_fx_layer.pause_mode = Node.PAUSE_MODE_PROCESS
	host_parent.add_child(_brawl_fx_layer)

	var root_ctrl := Control.new()
	root_ctrl.name = "BrawlClashRoot"
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.anchor_right = 1.0
	root_ctrl.anchor_bottom = 1.0
	root_ctrl.pause_mode = Node.PAUSE_MODE_PROCESS
	_brawl_fx_layer.add_child(root_ctrl)

	_brawl_fade_bg = ColorRect.new()
	_brawl_fade_bg.name = "BrawlFadeBg"
	_brawl_fade_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brawl_fade_bg.anchor_right = 1.0
	_brawl_fade_bg.anchor_bottom = 1.0
	_brawl_fade_bg.color = Color(0.02, 0.03, 0.07, 0.0)
	_brawl_fade_bg.visible = false
	root_ctrl.add_child(_brawl_fade_bg)

	var fx_script = load("res://scripts/BrawlClashFX.gd")
	_brawl_clash_fx = Control.new()
	if fx_script:
		_brawl_clash_fx.set_script(fx_script)
	_brawl_clash_fx.name = "BrawlClashFX"
	_brawl_clash_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brawl_clash_fx.anchor_right = 1.0
	_brawl_clash_fx.anchor_bottom = 1.0
	_brawl_clash_fx.pause_mode = Node.PAUSE_MODE_PROCESS
	_brawl_clash_fx.visible = false
	root_ctrl.add_child(_brawl_clash_fx)

	_brawl_bar_top = ColorRect.new()
	_brawl_bar_top.name = "BrawlLetterboxTop"
	_brawl_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brawl_bar_top.anchor_right = 1.0
	_brawl_bar_top.margin_top = 0.0
	_brawl_bar_top.margin_bottom = 0.0
	_brawl_bar_top.color = Color(0.02, 0.03, 0.07, 0.98)
	_brawl_bar_top.visible = false
	root_ctrl.add_child(_brawl_bar_top)

	_brawl_bar_bottom = ColorRect.new()
	_brawl_bar_bottom.name = "BrawlLetterboxBottom"
	_brawl_bar_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brawl_bar_bottom.anchor_top = 1.0
	_brawl_bar_bottom.anchor_right = 1.0
	_brawl_bar_bottom.anchor_bottom = 1.0
	_brawl_bar_bottom.margin_top = 0.0
	_brawl_bar_bottom.margin_bottom = 0.0
	_brawl_bar_bottom.color = Color(0.02, 0.03, 0.07, 0.98)
	_brawl_bar_bottom.visible = false
	root_ctrl.add_child(_brawl_bar_bottom)

	var title_font = preload("res://scenes/fonts/MenuTitleFont.tres")
	var body_font = preload("res://scenes/fonts/BodyGamesFont.tres")

	# Bloque izquierdo: RYU HAYAMA
	_brawl_left_box = VBoxContainer.new()
	_brawl_left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brawl_left_box.anchor_left = 0.0
	_brawl_left_box.anchor_right = 0.5
	_brawl_left_box.anchor_top = 0.5
	_brawl_left_box.anchor_bottom = 0.5
	_brawl_left_box.margin_top = -44.0
	_brawl_left_box.margin_bottom = 44.0
	_brawl_left_box.margin_left = 36.0
	_brawl_left_box.margin_right = -74.0
	_brawl_left_box.alignment = BoxContainer.ALIGN_CENTER
	_brawl_left_box.visible = false
	root_ctrl.add_child(_brawl_left_box)

	_brawl_left_name = Label.new()
	_brawl_left_name.text = "RYU"
	_brawl_left_name.align = Label.ALIGN_RIGHT
	_brawl_left_name.add_font_override("font", title_font)
	_brawl_left_name.add_color_override("font_color", Color(0.22, 0.88, 1.0, 1.0))
	_brawl_left_name.add_color_override("font_color_shadow", Color(0, 0, 0, 0.95))
	_brawl_left_name.add_constant_override("shadow_offset_x", 2)
	_brawl_left_name.add_constant_override("shadow_offset_y", 3)
	_brawl_left_box.add_child(_brawl_left_name)

	_brawl_left_sub = Label.new()
	_brawl_left_sub.text = "CANTERANO"
	_brawl_left_sub.align = Label.ALIGN_RIGHT
	_brawl_left_sub.add_font_override("font", body_font)
	_brawl_left_sub.add_color_override("font_color", Color(0.88, 0.96, 1.0, 0.92))
	_brawl_left_box.add_child(_brawl_left_sub)

	# Bloque derecho: RIVAL DE CANCHA
	_brawl_right_box = VBoxContainer.new()
	_brawl_right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brawl_right_box.anchor_left = 0.5
	_brawl_right_box.anchor_right = 1.0
	_brawl_right_box.anchor_top = 0.5
	_brawl_right_box.anchor_bottom = 0.5
	_brawl_right_box.margin_top = -44.0
	_brawl_right_box.margin_bottom = 44.0
	_brawl_right_box.margin_left = 74.0
	_brawl_right_box.margin_right = -36.0
	_brawl_right_box.alignment = BoxContainer.ALIGN_CENTER
	_brawl_right_box.visible = false
	root_ctrl.add_child(_brawl_right_box)

	var r_name := Label.new()
	r_name.text = "RIVAL DE CANCHA"
	r_name.align = Label.ALIGN_LEFT
	r_name.add_font_override("font", title_font)
	r_name.add_color_override("font_color", Color(1.0, 0.28, 0.40, 1.0))
	r_name.add_color_override("font_color_shadow", Color(0, 0, 0, 0.95))
	r_name.add_constant_override("shadow_offset_x", 2)
	r_name.add_constant_override("shadow_offset_y", 3)
	_brawl_right_box.add_child(r_name)

	_brawl_right_sub = Label.new()
	_brawl_right_sub.text = "DUELO 1 VS 1"
	_brawl_right_sub.align = Label.ALIGN_LEFT
	_brawl_right_sub.add_font_override("font", body_font)
	_brawl_right_sub.add_color_override("font_color", Color(1.0, 0.88, 0.90, 0.92))
	_brawl_right_box.add_child(_brawl_right_sub)

	# Emblema VS central con impacto de escala
	_brawl_vs_lbl = Label.new()
	_brawl_vs_lbl.name = "BrawlVSEmblem"
	_brawl_vs_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brawl_vs_lbl.text = "VS"
	_brawl_vs_lbl.align = Label.ALIGN_CENTER
	_brawl_vs_lbl.valign = Label.VALIGN_CENTER
	_brawl_vs_lbl.anchor_left = 0.5
	_brawl_vs_lbl.anchor_top = 0.5
	_brawl_vs_lbl.anchor_right = 0.5
	_brawl_vs_lbl.anchor_bottom = 0.5
	_brawl_vs_lbl.margin_left = -64.0
	_brawl_vs_lbl.margin_top = -40.0
	_brawl_vs_lbl.margin_right = 64.0
	_brawl_vs_lbl.margin_bottom = 40.0
	_brawl_vs_lbl.rect_pivot_offset = Vector2(64.0, 40.0)
	_brawl_vs_lbl.add_font_override("font", title_font)
	_brawl_vs_lbl.add_color_override("font_color", Color(1.0, 0.90, 0.28, 1.0))
	_brawl_vs_lbl.add_color_override("font_color_shadow", Color(0, 0, 0, 1.0))
	_brawl_vs_lbl.add_constant_override("shadow_offset_x", 3)
	_brawl_vs_lbl.add_constant_override("shadow_offset_y", 4)
	_brawl_vs_lbl.visible = false
	root_ctrl.add_child(_brawl_vs_lbl)

	# Flash dorado-blanco para el corte de impacto y la entrada a FightArena
	_brawl_flash_rect = ColorRect.new()
	_brawl_flash_rect.name = "BrawlFlashRect"
	_brawl_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brawl_flash_rect.anchor_right = 1.0
	_brawl_flash_rect.anchor_bottom = 1.0
	_brawl_flash_rect.color = Color(1.0, 0.96, 0.84, 0.0)
	_brawl_flash_rect.visible = false
	root_ctrl.add_child(_brawl_flash_rect)

func _hide_brawl_clash_nodes() -> void:
	for n in [_brawl_fade_bg, _brawl_bar_top, _brawl_bar_bottom, _brawl_clash_fx, _brawl_left_box, _brawl_right_box, _brawl_vs_lbl, _brawl_flash_rect]:
		if n and is_instance_valid(n):
			n.visible = false
	if _brawl_clash_fx and is_instance_valid(_brawl_clash_fx):
		_brawl_clash_fx.set_process(false)

func play_brawl_transition(banner_text: String = "¡CHISPA EN EL CÉSPED! ¡DUELO 1 VS 1!") -> void:
	_ensure_cinematic_nodes()
	_ensure_brawl_curtain()
	if goal_notice_label:
		goal_notice_label.text = banner_text
		goal_notice_label.visible = false
	if not is_inside_tree() or not _brawl_clash_fx:
		return

	var gs = get_node_or_null("/root/GameSettings")
	if _brawl_left_name:
		var disp_name: String = gs.get_display_player_name() if (gs and gs.has_method("get_display_player_name")) else (str(gs.player_name) if (gs and "player_name" in gs and str(gs.player_name).strip_edges() != "") else "Ryu")
		_brawl_left_name.text = disp_name.to_upper()
	if _brawl_left_sub and gs and "academy_name" in gs and str(gs.academy_name) != "":
		var acad: String = str(gs.academy_name).to_upper()
		_brawl_left_sub.text = gs.sanitize_font_text(acad) if gs.has_method("sanitize_font_text") else acad
	elif _brawl_left_sub:
		_brawl_left_sub.text = "CANTERANO"
	if _brawl_right_sub:
		_brawl_right_sub.text = "DUELO EN LA CANCHA"

	# Estado inicial del corte cinematográfico
	_brawl_fade_bg.visible = true
	_brawl_fade_bg.color = Color(0.02, 0.03, 0.07, 0.0)
	_brawl_bar_top.visible = true
	_brawl_bar_top.margin_bottom = 0.0
	_brawl_bar_bottom.visible = true
	_brawl_bar_bottom.margin_top = 0.0
	_brawl_clash_fx.visible = true
	_brawl_clash_fx.set_process(true)
	_brawl_clash_fx.set("speed_alpha", 0.0)
	_brawl_clash_fx.set("slash_alpha", 0.0)
	_brawl_clash_fx.set("ring_alpha", 0.0)
	_brawl_clash_fx.set("ring_radius", 24.0)
	_brawl_left_box.visible = true
	_brawl_left_box.modulate.a = 0.0
	_brawl_left_box.margin_left = -460.0
	_brawl_left_box.margin_right = -570.0
	_brawl_right_box.visible = true
	_brawl_right_box.modulate.a = 0.0
	_brawl_right_box.margin_left = 570.0
	_brawl_right_box.margin_right = 460.0
	_brawl_vs_lbl.visible = true
	_brawl_vs_lbl.modulate.a = 0.0
	_brawl_vs_lbl.rect_scale = Vector2(3.2, 3.2)
	_brawl_flash_rect.visible = true
	_brawl_flash_rect.color = Color(1.0, 0.96, 0.84, 0.72)

	var tw = get_tree().create_tween()
	tw.set_pause_mode(SceneTreeTween.TWEEN_PAUSE_PROCESS)

	# Fase 1 (0.00 - 0.22s): Flash inicial, barras de cine, speedlines y entrada explosiva de los nombres
	tw.set_parallel(true)
	tw.tween_property(_brawl_flash_rect, "color:a", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_brawl_fade_bg, "color:a", 0.62, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_brawl_bar_top, "margin_bottom", 62.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_brawl_bar_bottom, "margin_top", -62.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_brawl_clash_fx, "speed_alpha", 0.95, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_brawl_clash_fx, "slash_alpha", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_brawl_left_box, "margin_left", 36.0, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(_brawl_left_box, "margin_right", -82.0, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(_brawl_left_box, "modulate:a", 1.0, 0.14)
	tw.tween_property(_brawl_right_box, "margin_left", 82.0, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(_brawl_right_box, "margin_right", -36.0, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(_brawl_right_box, "modulate:a", 1.0, 0.14)

	# Golpe del emblema VS + onda expansiva dorada
	tw.tween_property(_brawl_vs_lbl, "modulate:a", 1.0, 0.10).set_delay(0.10)
	tw.tween_property(_brawl_vs_lbl, "rect_scale", Vector2(1.0, 1.0), 0.22).set_delay(0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_brawl_clash_fx, "ring_alpha", 0.95, 0.04).set_delay(0.14)
	tw.tween_property(_brawl_clash_fx, "ring_radius", 360.0, 0.36).set_delay(0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_brawl_clash_fx, "ring_alpha", 0.0, 0.32).set_delay(0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# Fase 2 (0.22 - 0.72s): Sostener tensión mientras la cámara hace zoom en la cancha
	tw.set_parallel(false)
	tw.tween_interval(0.46)

	# Fase 3 (0.72 - 0.92s): Flash brillante de corte justo cuando aparece FightArena (0.86s)
	tw.set_parallel(true)
	tw.tween_property(_brawl_flash_rect, "color:a", 0.92, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_brawl_vs_lbl, "rect_scale", Vector2(1.65, 1.65), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.set_parallel(false)

	# Fase 4 (0.92 - 1.22s): Ocultar franjas y desvanecer el flash revelando el estadio 3D del duelo
	tw.set_parallel(true)
	tw.tween_property(_brawl_clash_fx, "slash_alpha", 0.0, 0.06)
	tw.tween_property(_brawl_clash_fx, "speed_alpha", 0.0, 0.08)
	tw.tween_property(_brawl_left_box, "modulate:a", 0.0, 0.06)
	tw.tween_property(_brawl_right_box, "modulate:a", 0.0, 0.06)
	tw.tween_property(_brawl_vs_lbl, "modulate:a", 0.0, 0.06)
	tw.tween_property(_brawl_fade_bg, "color:a", 0.0, 0.10)
	tw.tween_property(_brawl_bar_top, "margin_bottom", 0.0, 0.12)
	tw.tween_property(_brawl_bar_bottom, "margin_top", 0.0, 0.12)
	tw.tween_property(_brawl_flash_rect, "color:a", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.set_parallel(false)
	tw.tween_callback(self, "_hide_brawl_clash_nodes")

func play_brawl_exit_transition() -> void:
	_ensure_brawl_curtain()
	if _brawl_fade_bg and is_inside_tree():
		_brawl_fade_bg.visible = true
		_brawl_fade_bg.color = Color(0.02, 0.04, 0.09, 0.72)
		var tw = get_tree().create_tween()
		tw.set_pause_mode(SceneTreeTween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_brawl_fade_bg, "color:a", 0.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_callback(_brawl_fade_bg, "hide")

func _ensure_ko_indicator() -> void:
	if _ko_panel and is_instance_valid(_ko_panel):
		return
	var hud_ctrl = get_node_or_null("HUDControl")
	if not hud_ctrl:
		return
	_ko_panel = PanelContainer.new()
	_ko_panel.name = "KOTimerPanel"
	_ko_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ko_panel.anchor_left = 0.5
	_ko_panel.anchor_right = 0.5
	_ko_panel.anchor_top = 0.0
	_ko_panel.anchor_bottom = 0.0
	_ko_panel.margin_left = -135.0
	_ko_panel.margin_top = 56.0
	_ko_panel.margin_right = 135.0
	_ko_panel.margin_bottom = 108.0
	var ksb := StyleBoxFlat.new()
	ksb.bg_color = Color(0.06, 0.08, 0.14, 0.90)
	ksb.border_color = Color(1.0, 0.22, 0.28, 0.95)
	ksb.border_width_left = 4
	ksb.border_width_right = 2
	ksb.border_width_top = 2
	ksb.border_width_bottom = 2
	ksb.corner_radius_top_left = 8
	ksb.corner_radius_bottom_right = 8
	ksb.content_margin_left = 12
	ksb.content_margin_right = 12
	ksb.content_margin_top = 6
	ksb.content_margin_bottom = 6
	_ko_panel.add_stylebox_override("panel", ksb)
	_ko_panel.visible = false
	hud_ctrl.add_child(_ko_panel)

	var vbox := VBoxContainer.new()
	vbox.add_constant_override("separation", 4)
	_ko_panel.add_child(vbox)

	_ko_label = Label.new()
	_ko_label.name = "KOTimerLabel"
	_ko_label.align = Label.ALIGN_CENTER
	_ko_label.text = "NOQUEADO  8.0s"
	_ko_label.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	_ko_label.add_color_override("font_color", Color(1.0, 0.36, 0.36, 1.0))
	_ko_label.add_color_override("font_color_shadow", Color(0, 0, 0, 0.9))
	_ko_label.add_constant_override("shadow_offset_x", 1)
	_ko_label.add_constant_override("shadow_offset_y", 2)
	vbox.add_child(_ko_label)

	_ko_bar = ProgressBar.new()
	_ko_bar.name = "KOTimerBar"
	_ko_bar.rect_min_size = Vector2(0, 10)
	_ko_bar.min_value = 0.0
	_ko_bar.max_value = 8.0
	_ko_bar.value = 0.0
	_ko_bar.percent_visible = false
	var kbg := StyleBoxFlat.new()
	kbg.bg_color = Color(0.12, 0.14, 0.20, 0.95)
	kbg.corner_radius_top_left = 3
	kbg.corner_radius_top_right = 3
	kbg.corner_radius_bottom_left = 3
	kbg.corner_radius_bottom_right = 3
	var kfg := StyleBoxFlat.new()
	kfg.bg_color = Color(1.0, 0.26, 0.30, 1.0)
	kfg.corner_radius_top_left = 3
	kfg.corner_radius_top_right = 3
	kfg.corner_radius_bottom_left = 3
	kfg.corner_radius_bottom_right = 3
	_ko_bar.add_stylebox_override("bg", kbg)
	_ko_bar.add_stylebox_override("fg", kfg)
	vbox.add_child(_ko_bar)

func _update_ko_indicator() -> void:
	if match_finished or is_training_mode:
		if _ko_panel and is_instance_valid(_ko_panel):
			_ko_panel.visible = false
		return
	var tree = get_tree()
	if not tree:
		return
	var players = tree.get_nodes_in_group("player")
	if players.size() == 0:
		return
	var p = players[0]
	if not is_instance_valid(p) or not ("stun_timer" in p):
		return
	var st: float = float(p.stun_timer)
	if st > 0.01:
		_ensure_ko_indicator()
		if st > _ko_max_time:
			_ko_max_time = st
		if _ko_panel and _ko_label and _ko_bar:
			_ko_panel.visible = true
			_ko_label.text = "NOQUEADO  %.1fs" % st
			_ko_bar.max_value = max(0.5, _ko_max_time)
			_ko_bar.value = st
	else:
		_ko_max_time = 8.0
		if _ko_panel and is_instance_valid(_ko_panel):
			_ko_panel.visible = false

func show_referee_card(card_type: String, msg: String) -> void:
	_ensure_cinematic_nodes()
	if card_slide_panel and card_slide_label:
		var csb = card_slide_panel.get_stylebox("panel")
		if card_type == "yellow":
			card_slide_label.text = "AMARILLA (-15 DISC)"
			card_slide_label.add_color_override("font_color", Color(1.0, 0.9, 0.2))
			if csb is StyleBoxFlat:
				csb.border_color = Color(1.0, 0.85, 0.1, 1.0)
		elif card_type == "none":
			card_slide_label.text = msg if msg != "" else "SIN TARJETA (NO VISTO)"
			card_slide_label.add_color_override("font_color", Color(0.55, 0.96, 0.72))
			if csb is StyleBoxFlat:
				csb.border_color = Color(0.28, 0.85, 0.52, 1.0)
		else:
			card_slide_label.text = "ROJA (EXPULSION)"
			card_slide_label.add_color_override("font_color", Color(1.0, 0.35, 0.35))
			if csb is StyleBoxFlat:
				csb.border_color = Color(1.0, 0.16, 0.22, 1.0)
		card_slide_panel.visible = true
		if is_inside_tree():
			if _card_tween and _card_tween.is_valid():
				_card_tween.kill()
			card_slide_panel.modulate.a = 0.0
			card_slide_panel.margin_left = -20.0
			card_slide_panel.margin_right = 260.0
			_card_tween = get_tree().create_tween()
			_card_tween.set_parallel(true)
			_card_tween.tween_property(card_slide_panel, "modulate:a", 1.0, 0.20)
			_card_tween.tween_property(card_slide_panel, "margin_left", 18.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_card_tween.tween_property(card_slide_panel, "margin_right", 290.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_card_tween.set_parallel(false)
			_card_tween.tween_interval(2.2)
			_card_tween.tween_property(card_slide_panel, "modulate:a", 0.0, 0.30)
			_card_tween.tween_callback(card_slide_panel, "hide")
	elif card_panel and card_label:
		card_panel.visible = true
		card_label.text = msg
		if card_type == "yellow":
			card_panel.self_modulate = Color(1.0, 0.9, 0.1, 0.95)
			card_label.modulate = Color(0.1, 0.1, 0.1)
		else:
			card_panel.self_modulate = Color(1.0, 0.15, 0.15, 0.95)
			card_label.modulate = Color(1.0, 1.0, 1.0)

func hide_referee_card() -> void:
	if card_panel:
		card_panel.visible = false
	if goal_notice_label:
		goal_notice_label.visible = false

var _notice_gen: int = 0

func _show_compact_notice(msg: String, col: Color, duration: float = 1.2) -> void:
	if not goal_notice_label:
		return
	_notice_gen += 1
	var my_gen = _notice_gen
	goal_notice_label.text = msg
	goal_notice_label.modulate = col
	goal_notice_label.visible = true
	if is_inside_tree() and get_tree():
		yield(get_tree().create_timer(duration, true), "timeout")
		if is_instance_valid(goal_notice_label) and _notice_gen == my_gen and not match_finished:
			goal_notice_label.visible = false

func show_duel_result(msg: String, is_player_win: bool = true) -> void:
	var col = Color(0.2, 1.0, 0.3) if is_player_win else Color(1.0, 0.3, 0.2)
	_show_compact_notice(msg, col, 2.6)

func _on_player_fury_changed(fury_val: float, max_val: float) -> void:
	if fury_bar:
		fury_bar.max_value = max_val
		fury_bar.value     = fury_val
	if fury_label:
		if fury_val >= 100.0:
			fury_label.text = "¡FURIA LISTA!"
			fury_label.modulate = Color(1.0, 0.35, 0.1)
		else:
			fury_label.text = "FURIA: %d%%" % int(fury_val)
			fury_label.modulate = Color(1.0, 1.0, 1.0)
	if card_fury_bar:
		card_fury_bar.max_value = max_val
		card_fury_bar.value = fury_val
	if card_fury_lbl:
		card_fury_lbl.visible = (fury_val < 100.0)
		if fury_val < 100.0:
			card_fury_lbl.text = "%d%%" % int(fury_val)
			card_fury_lbl.add_color_override("font_color", Color(0.95, 0.97, 1.0, 1.0))
	if fury_prompt_box:
		fury_prompt_box.visible = (fury_val >= 100.0)
	_sync_hud_prompt_icons()
	if player_card_panel:
		var psb = player_card_panel.get_stylebox("panel")
		if psb is StyleBoxFlat:
			if fury_val >= 100.0:
				var pulse = 0.5 + 0.5 * sin(OS.get_ticks_msec() * 0.008)
				psb.border_color = Color(1.0, 0.55 + 0.35 * pulse, 0.15, 1.0)
			else:
				psb.border_color = Color(0.0, 0.831373, 1.0, 0.85)
	if fury_notice_label:
		fury_notice_label.visible = false

func show_brawl_warning(msg: String = "ACERCA UN RIVAL PARA DUELO") -> void:
	_show_compact_notice(msg, Color(1.0, 0.4, 0.2), 1.3)

func _update_controls_hint() -> void:
	if controls_hint:
		var gs = get_node_or_null("/root/GameSettings")
		var scheme = gs.get_control_scheme() if (gs and gs.has_method("get_control_scheme")) else 0
		if scheme == 0:
			controls_hint.text = "FIFA: Cruz: Pase corto | O: Disparo | L+O: Tiro Especial | Δ: Pase al hueco | □: Centro | R: Sprint | L: Manual"
		else:
			controls_hint.text = "PES: Cruz: Pase corto | □: Disparo | L+□: Tiro Especial | Δ: Pase al hueco | O: Centro | R: Sprint | L: Manual"

func _process(delta: float) -> void:
	_sync_scoreboard_offset()
	_sync_hud_prompt_icons()
	# Actualización continua de tarjeta de jugador (Furia, Estamina, Potencia de Tiro)
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		var p = players[0]
		if "fury" in p:
			_on_player_fury_changed(p.fury, p.max_fury if "max_fury" in p else 100.0)
		_update_player_card_stats(p)

	# 1. Botón START / Options (Enter / Esc / P / JOY_BUTTON_9 / JOY_BUTTON_11): Pausar / Reanudar
	var so = get_node_or_null("/root/SettingsOverlay")
	var settings_open = (so and so.has_method("is_open") and so.is_open())
	var raw_start = Input.is_action_pressed("psp_start") or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_ESCAPE) or Input.is_key_pressed(KEY_P) or Input.is_joy_button_pressed(0, JOY_BUTTON_11) or Input.is_joy_button_pressed(0, JOY_BUTTON_9)
	if raw_start and not prev_btn_start and not settings_open:
		_toggle_pause()
	prev_btn_start = raw_start

	if get_tree().paused and not match_finished and not settings_open:
		if Input.is_action_just_pressed("ui_cancel"):
			_toggle_pause()

	# Si el juego está pausado o el partido terminó, no avanzar el cronómetro
	if get_tree().paused or match_finished:
		return

	if is_training_mode:
		_process_training(delta)
		return

	# 2. Botón SELECT: Alternar Táctica rápida
	var select_pressed = Input.is_action_just_pressed("psp_select") or Input.is_key_pressed(KEY_TAB) or Input.is_key_pressed(KEY_T) or (Input.is_joy_button_pressed(0, JOY_BUTTON_10) and not prev_btn_select)
	if select_pressed and not prev_btn_select:
		_cycle_tactic()
	prev_btn_select = Input.is_action_pressed("psp_select") or Input.is_key_pressed(KEY_TAB) or Input.is_key_pressed(KEY_T) or Input.is_joy_button_pressed(0, JOY_BUTTON_10)

	# 3. Avance del cronómetro de partido (detenido durante la cuenta regresiva inicial)
	var pre_kickoff_wait: bool = false
	var rules_nodes = get_tree().get_nodes_in_group("match_rules") if get_tree() else []
	if rules_nodes.size() > 0:
		var mr = rules_nodes[0]
		if "state" in mr and mr.state == 1 and "pending_restart_type" in mr and mr.pending_restart_type == "match_start":
			pre_kickoff_wait = true
	if not pre_kickoff_wait:
		real_elapsed_time += delta
	_update_clock_and_hud()
	_update_ko_indicator()
	_check_tactical_rotation()

	# 4. Comprobar si se han cumplido los 90:00 minutos de partido (180 segundos reales)
	if real_elapsed_time >= MATCH_DURATION_REAL:
		_finish_match_90_minutes()

func _check_tactical_rotation() -> void:
	if match_finished:
		return
	var match_sec_total = int(real_elapsed_time * 30.0)
	var match_min = int(match_sec_total / 60)

	var pitch_nodes = get_tree().get_nodes_in_group("football_pitch")
	var pitch_node = pitch_nodes[0] if pitch_nodes.size() > 0 else null
	if not pitch_node:
		return

	# Minuto 45:00 (descanso)
	if match_min >= 45 and not half_time_formation_changed:
		half_time_formation_changed = true
		var next_idx = (pitch_node.current_rival_formation_idx + 1) % pitch_node.rival_formations.size()
		var new_form = pitch_node.rival_formations[next_idx]
		pitch_node.set_rival_formation(new_form)
		show_tactical_notice("¡CAMBIO TÁCTICO RIVAL: %s!" % new_form)
		print("[PitchHUD] Descanso (45:00): Cambio táctico rival a ", new_form)

	# Minuto 70:00 (si va perdiendo)
	elif match_min >= 70 and not late_game_formation_changed:
		var p_score = get_player_score()
		var opp_score = get_opponent_score()
		if opp_score < p_score:
			late_game_formation_changed = true
			var current_f = pitch_node.current_rival_formation
			var new_form = "4-3-3" if current_f != "4-3-3" else "5-2-3"
			pitch_node.set_rival_formation(new_form)
			show_tactical_notice("¡CAMBIO TÁCTICO RIVAL: %s!" % new_form)
			print("[PitchHUD] Minuto 70 (rival perdiendo): Cambio táctico rival a ", new_form)

func show_tactical_notice(msg: String) -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var clean_msg: String = gs.sanitize_font_text(msg) if (gs and gs.has_method("sanitize_font_text")) else msg
	_show_compact_notice(clean_msg, Color(1.0, 0.85, 0.25), 1.4)

var pause_resume_btn = null
var pause_controls_btn = null
var pause_options_btn = null
var pause_restart_btn = null
var pause_exit_btn = null
var pause_diagram_panel = null
var _unified_pause = null
const DIAGRAM_BUILDER = preload("res://scripts/ControlsDiagramBuilder.gd")
const PAUSE_BUILDER = preload("res://scripts/PauseMenuBuilder.gd")

func _update_player_card_stats(p: Node) -> void:
	if not p or not is_instance_valid(p):
		return
	if card_name_lbl:
		var gs = get_node_or_null("/root/GameSettings")
		var pname = gs.sanitize_font_text(gs.player_name) if (gs and gs.player_name != "") else "RYU"
		var mode_s = "MANUAL" if ("manual_aim_mode" in p and p.manual_aim_mode) else "ASISTIDO"
		card_name_lbl.text = "%s  |  %s" % [pname.to_upper(), mode_s]
	if stamina_bar and p.has_method("get_stamina"):
		var st = float(p.get_stamina())
		var mst = float(p.get_max_stamina()) if p.has_method("get_max_stamina") else 100.0
		stamina_bar.max_value = mst
		stamina_bar.value = st
		var fg = stamina_bar.get_stylebox("fg")
		if fg is StyleBoxFlat:
			var exh = ("is_exhausted" in p and p.is_exhausted)
			if exh:
				fg.bg_color = Color(1.0, 0.22, 0.25, 1.0)
			elif st < mst * 0.35:
				fg.bg_color = Color(1.0, 0.78, 0.22, 1.0)
			else:
				fg.bg_color = Color(0.18, 0.82, 0.44, 1.0)
		if stamina_val_lbl:
			stamina_val_lbl.text = "AGOT" if ("is_exhausted" in p and p.is_exhausted) else ("%d%%" % int(round((st / max(mst, 1.0)) * 100.0)))
	if shot_bar and p.has_method("get_shot_charge"):
		var charge_type: String = "none"
		var display_ch: float = 0.0
		if p.has_method("get_active_charge_info"):
			var cinfo: Dictionary = p.get_active_charge_info()
			charge_type = str(cinfo.get("type", "none"))
			display_ch = float(cinfo.get("charge", 0.0))
		else:
			var ch = float(p.get_shot_charge())
			var lch = float(p.get_lob_charge()) if p.has_method("get_lob_charge") else 0.0
			if ch > 0.01:
				charge_type = "shot"
				display_ch = ch
			elif lch > 0.01:
				charge_type = "lob"
				display_ch = lch
		shot_bar.max_value = 100.0
		shot_bar.value = clamp(display_ch * 100.0, 0.0, 100.0)
		if shot_title_lbl:
			match charge_type:
				"pass":
					shot_title_lbl.text = "PASE"
				"through":
					shot_title_lbl.text = "HUECO"
				"lob":
					shot_title_lbl.text = "CENTRO"
				_:
					shot_title_lbl.text = "TIRO"
		var sfg = shot_bar.get_stylebox("fg")
		if sfg is StyleBoxFlat:
			if charge_type == "pass":
				sfg.bg_color = Color(0.15, 0.88, 1.0, 1.0).linear_interpolate(Color(0.20, 0.98, 0.72, 1.0), display_ch)
			elif charge_type == "through":
				sfg.bg_color = Color(0.25, 0.95, 0.60, 1.0).linear_interpolate(Color(0.75, 1.0, 0.28, 1.0), display_ch)
			elif charge_type == "lob":
				sfg.bg_color = Color(0.25, 0.92, 0.78, 1.0).linear_interpolate(Color(1.0, 0.84, 0.24, 1.0), display_ch)
			elif display_ch >= 0.78:
				sfg.bg_color = Color(1.0, 0.22, 0.28, 1.0)
			elif display_ch >= 0.40:
				sfg.bg_color = Color(1.0, 0.78, 0.24, 1.0)
			else:
				sfg.bg_color = Color(0.0, 0.83, 1.0, 1.0)
		var in_fk_charge: bool = false
		var r_nodes = get_tree().get_nodes_in_group("match_rules") if get_tree() else []
		if r_nodes.size() > 0:
			var mr_hud = r_nodes[0]
			if "is_taking_free_kick" in mr_hud and mr_hud.is_taking_free_kick and "pending_restart_team" in mr_hud and mr_hud.pending_restart_team == 1:
				in_fk_charge = true
		if shot_val_lbl:
			if display_ch > 0.01 or in_fk_charge:
				shot_val_lbl.text = "%d%%" % int(round(display_ch * 100.0))
			else:
				shot_val_lbl.text = "--"

func _ensure_pause_config_button() -> void:
	if _unified_pause:
		_update_pause_controls_text()
		return
	if pause_panel:
		pause_panel.visible = false
	_unified_pause = PAUSE_BUILDER.new()
	_unified_pause.build(
		self,
		"FOOTBALL",
		"Reiniciar Partido",
		"_on_pause_resume_pressed",
		"_on_pause_controls_pressed",
		"_on_pause_restart_pressed",
		"_on_pause_exit_pressed"
	)
	pause_panel = _unified_pause.panel
	pause_resume_btn = _unified_pause.resume_btn
	pause_controls_btn = _unified_pause.scheme_btn
	pause_restart_btn = _unified_pause.restart_btn
	pause_exit_btn = _unified_pause.exit_btn
	pause_diagram_panel = _unified_pause.diagram_panel
	_update_pause_controls_text()

func _update_pause_controls_text() -> void:
	if _unified_pause:
		_unified_pause.refresh_controls_view()

func _on_pause_resume_pressed() -> void:
	if get_tree().paused:
		_toggle_pause()

func _on_pause_controls_pressed() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("toggle_control_scheme"):
		gs.toggle_control_scheme()
	_update_pause_controls_text()
	_update_controls_hint()

func _on_pause_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_pause_exit_pressed() -> void:
	get_tree().paused = false
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("transition_to_scene"):
		gs.transition_to_scene("res://scenes/MainGame.tscn", Color(0.0, 0.83, 1.0, 1.0))
	else:
		get_tree().change_scene("res://scenes/MainGame.tscn")

func _on_pause_config_pressed() -> void:
	var so = get_node_or_null("/root/SettingsOverlay")
	if so and so.has_method("open_menu"):
		so.open_menu()

func _toggle_pause() -> void:
	if match_finished:
		return
	var new_pause = !get_tree().paused
	get_tree().paused = new_pause
	_ensure_pause_config_button()
	if _unified_pause:
		_unified_pause.set_open(new_pause)
	print("[PitchHUD] START presionado -> Partida ", "PAUSADA" if new_pause else "REANUDADA")

func _cycle_tactic() -> void:
	tactic_index = (tactic_index + 1) % 3
	if mechanics and mechanics.has_method("set_team_tactic"):
		mechanics.set_team_tactic(tactic_index)
	_update_tactic_display()
	print("[PitchHUD] SELECT: Táctica alternada a -> ", TACTIC_NAMES[tactic_index])

func _update_tactic_display() -> void:
	var txt = "TACTICA: %s" % TACTIC_NAMES[tactic_index].to_upper()
	if tactic_label:
		tactic_label.text = txt
	if tactic_ui_lbl:
		tactic_ui_lbl.text = txt
	_sync_hud_prompt_icons()

func _update_clock_and_hud() -> void:
	# Cálculo de reloj: 1s real = 30s de partido
	var clamped_real = min(MATCH_DURATION_REAL, real_elapsed_time)
	var match_sec_total = int(clamped_real * 30.0)
	var match_min = int(match_sec_total / 60)
	var match_sec = int(match_sec_total % 60)

	if clock_label:
		clock_label.text = "%02d:%02d" % [match_min, match_sec]
	if laliga_clock_lbl:
		laliga_clock_lbl.text = "%02d:%02d" % [match_min, match_sec]

	var p_score: int = 0
	var opp_score: int = 0
	if mechanics:
		p_score = mechanics.get_player_score()
		opp_score = mechanics.get_opponent_score()
	else:
		var rival_goal = get_node_or_null("../RivalGoalArea")
		var player_goal = get_node_or_null("../PlayerGoalArea")
		if rival_goal and "fallback_player_score" in rival_goal:
			p_score = rival_goal.fallback_player_score
		if player_goal and "fallback_opponent_score" in player_goal:
			opp_score = player_goal.fallback_opponent_score

	if score_label:
		score_label.text = "MARCADOR: JUGADOR  [ %d ]  -  [ %d ]  RIVAL" % [p_score, opp_score]
	if laliga_can_goals_lbl:
		laliga_can_goals_lbl.text = str(p_score)
	if laliga_riv_goals_lbl:
		laliga_riv_goals_lbl.text = str(opp_score)

func get_player_score() -> int:
	if mechanics and mechanics.has_method("get_player_score"):
		return mechanics.get_player_score()
	var rival_goal = get_node_or_null("../RivalGoalArea")
	if not rival_goal and get_tree() and get_tree().root:
		rival_goal = get_tree().root.find_node("RivalGoalArea", true, false)
	if rival_goal and "fallback_player_score" in rival_goal:
		return rival_goal.fallback_player_score
	return 0

func get_opponent_score() -> int:
	if mechanics and mechanics.has_method("get_opponent_score"):
		return mechanics.get_opponent_score()
	var player_goal = get_node_or_null("../PlayerGoalArea")
	if not player_goal and get_tree() and get_tree().root:
		player_goal = get_tree().root.find_node("PlayerGoalArea", true, false)
	if player_goal and "fallback_opponent_score" in player_goal:
		return player_goal.fallback_opponent_score
	return 0

func get_match_minute() -> int:
	var clamped_real = min(MATCH_DURATION_REAL, real_elapsed_time)
	return int((clamped_real * 30.0) / 60.0)

func show_foul_notice(msg: String = "FALTA (+30 FURIA)") -> void:
	_show_compact_notice(msg, Color(1.0, 0.85, 0.2), 1.1)

func _on_goal_scored(is_rival_goal: bool, _player_score: int, _opponent_score: int) -> void:
	if match_finished:
		return
	if is_training_mode:
		if is_rival_goal and training_stage == 2:
			advance_training_progress("goal", 1)
		return

	_update_clock_and_hud()
	_trigger_goal_celebrations(is_rival_goal)

	if goal_slide_panel and goal_slide_label and is_inside_tree():
		var gsb = goal_slide_panel.get_stylebox("panel")
		var team_col = Color(0.0, 0.831373, 1.0, 1.0) if is_rival_goal else Color(1.0, 0.164706, 0.235294, 1.0)
		goal_slide_label.text = "¡GOOOOL! CANTERANO" if is_rival_goal else "¡GOOOOL! RIVAL"
		goal_slide_label.add_color_override("font_color", team_col)
		if gsb is StyleBoxFlat:
			gsb.border_color = team_col
		goal_slide_panel.visible = true
		if _goal_tween and _goal_tween.is_valid():
			_goal_tween.kill()
		goal_slide_panel.modulate.a = 0.0
		goal_slide_panel.margin_left = -40.0
		_goal_tween = get_tree().create_tween()
		_goal_tween.set_parallel(true)
		_goal_tween.tween_property(goal_slide_panel, "modulate:a", 1.0, 0.22)
		_goal_tween.tween_property(goal_slide_panel, "margin_left", 18.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_goal_tween.set_parallel(false)
		_goal_tween.tween_interval(2.2)
		_goal_tween.tween_property(goal_slide_panel, "modulate:a", 0.0, 0.28)
		_goal_tween.tween_callback(goal_slide_panel, "hide")

	# El partido cronometrado continúa hasta los 90 minutos reglamentarios

func _trigger_goal_celebrations(is_rival_goal: bool) -> void:
	var tree = get_tree()
	if not tree:
		return
	var celebrants: Array = []
	if is_rival_goal:
		for p in tree.get_nodes_in_group("player"):
			celebrants.append(p)
		for m in tree.get_nodes_in_group("teammates"):
			celebrants.append(m)
	else:
		for o in tree.get_nodes_in_group("opponents"):
			celebrants.append(o)
	for actor in celebrants:
		if not actor or not is_instance_valid(actor):
			continue
		if "role" in actor and actor.role == "goalkeeper":
			continue
		if "is_sent_off" in actor and actor.is_sent_off:
			continue
		if "stun_timer" in actor and actor.stun_timer > 0.0:
			continue
		if actor.has_method("_trigger_pitch_action"):
			actor._trigger_pitch_action("futbol_celebrar", 1.85, 1.15)
		else:
			if "_pitch_action_timer" in actor:
				actor._pitch_action_timer = 1.85
			KitPalette.trigger_pitch_action(actor, "futbol_celebrar", 1.15)

func _finish_match_90_minutes() -> void:
	match_finished = true
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx"):
		am.play_sfx("whistle_end", false, 1.0, 1.0, 0.5)

	# 1. Detener el jugador y el balón
	var players = get_tree().get_nodes_in_group("player")
	for p in players:
		if not is_instance_valid(p) or p.is_queued_for_deletion():
			continue
		if "can_move" in p:
			p.can_move = false
		if p is KinematicBody:
			p.velocity = Vector3.ZERO

	var balls = get_tree().get_nodes_in_group("ball")
	for b in balls:
		if b is RigidBody:
			b.linear_velocity = Vector3.ZERO
			b.angular_velocity = Vector3.ZERO

	# 2. Evaluar quién tiene más goles (Victoria, Empate o Derrota)
	var p_score: int = 0
	var opp_score: int = 0
	if mechanics:
		p_score = mechanics.get_player_score()
		opp_score = mechanics.get_opponent_score()
	else:
		var rival_goal = get_node_or_null("../RivalGoalArea")
		var player_goal = get_node_or_null("../PlayerGoalArea")
		if rival_goal and "fallback_player_score" in rival_goal:
			p_score = rival_goal.fallback_player_score
		if player_goal and "fallback_opponent_score" in player_goal:
			opp_score = player_goal.fallback_opponent_score

	var result_title = ""
	var accent_col = Color(0.0, 0.83, 1.0, 1.0)
	var rewards_summary = ""
	if p_score > opp_score:
		result_title = "VICTORIA DEL CANTERANO"
		accent_col = Color(0.22, 0.94, 0.46, 1.0)
		rewards_summary = "+15 DISCIPLINA   |   +5 COMBATE   |   +$250"
	elif p_score == opp_score:
		result_title = "EMPATE AL FINAL DEL PARTIDO"
		accent_col = Color(1.0, 0.82, 0.22, 1.0)
		rewards_summary = "+5 DISCIPLINA   |   +$50"
	else:
		result_title = "DERROTA TRAS EL PITIDO FINAL"
		accent_col = Color(1.0, 0.24, 0.30, 1.0)
		rewards_summary = "+10 REPUTACION   |   +5 COMBATE   |   +$50"

	if goal_notice_label:
		goal_notice_label.visible = false
	if _ko_panel and is_instance_valid(_ko_panel):
		_ko_panel.visible = false

	# 3. Actualizar estadísticas en C++ (apply_match_result)
	if mechanics and mechanics.has_method("apply_match_result"):
		mechanics.apply_match_result(p_score, opp_score)

	if ClassDB.class_exists("GekitotsuStoryManager"):
		var sm = null
		if ClassDB.has_method("can_instantiate") and ClassDB.can_instantiate("GekitotsuStoryManager"):
			sm = ClassDB.instantiate("GekitotsuStoryManager")
		elif ClassDB.has_method("can_instance") and ClassDB.can_instance("GekitotsuStoryManager"):
			sm = ClassDB.instance("GekitotsuStoryManager")
		if sm and sm.has_method("apply_match_result"):
			sm.apply_match_result(p_score, opp_score)

	# Respaldo persistente en el árbol de Godot y en savegame.json
	var cur_stats = get_tree().root.get_meta("gtp_stats") if get_tree().root.has_meta("gtp_stats") else {
		"discipline": 0, "combat": 0, "money": 0, "reputation": 0, "day": 1, "matchday": 1, "league_wins": 0, "league_losses": 0
	}
	if p_score > opp_score:
		cur_stats["discipline"] = cur_stats.get("discipline", 0) + 15
		cur_stats["combat"] = cur_stats.get("combat", 0) + 5
		cur_stats["money"] = cur_stats.get("money", 0) + 250
		cur_stats["league_wins"] = cur_stats.get("league_wins", 0) + 1
	elif p_score == opp_score:
		cur_stats["discipline"] = cur_stats.get("discipline", 0) + 5
		cur_stats["money"] = cur_stats.get("money", 0) + 50
	else:
		cur_stats["reputation"] = cur_stats.get("reputation", 0) + 10
		cur_stats["combat"] = cur_stats.get("combat", 0) + 5
		cur_stats["money"] = cur_stats.get("money", 0) + 50
		cur_stats["league_losses"] = cur_stats.get("league_losses", 0) + 1

	cur_stats["matchday"] = cur_stats.get("matchday", 1) + 1
	cur_stats["day"] = cur_stats.get("day", 1) + 1
	get_tree().root.set_meta("gtp_stats", cur_stats)
	get_tree().root.set_meta("gtp_post_match_night", true)
	get_tree().root.set_meta("gtp_last_match_result", "%d - %d" % [p_score, opp_score])

	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("save_progress"):
		gs.save_progress(cur_stats)

	# Evaluar ramas tempranas y transiciones narrativas
	_evaluate_early_branches_after_match(cur_stats)

	print("[PitchHUD] Partido de 90 minutos concluido (%d - %d). Pausando y mostrando menú de resultado." % [p_score, opp_score])

	# 4. Pausar el partido y mostrar el menú interactivo de resultado final con botón Continuar
	if get_tree():
		get_tree().paused = true
	_show_match_end_menu(result_title, "CANTERANO   %d  -  %d   RIVAL" % [p_score, opp_score], rewards_summary, accent_col)

func _show_match_end_menu(title_txt: String, score_txt: String, rewards_txt: String, accent_col: Color) -> void:
	var hud_ctrl = get_node_or_null("HUDControl")
	if not hud_ctrl:
		return
	if _match_end_backdrop and is_instance_valid(_match_end_backdrop):
		_match_end_backdrop.queue_free()
	if _match_end_panel and is_instance_valid(_match_end_panel):
		_match_end_panel.queue_free()

	_match_end_backdrop = ColorRect.new()
	_match_end_backdrop.name = "MatchEndBackdrop"
	_match_end_backdrop.anchor_right = 1.0
	_match_end_backdrop.anchor_bottom = 1.0
	_match_end_backdrop.color = Color(0.02, 0.04, 0.09, 0.72)
	_match_end_backdrop.pause_mode = Node.PAUSE_MODE_PROCESS
	hud_ctrl.add_child(_match_end_backdrop)

	_match_end_panel = PanelContainer.new()
	_match_end_panel.name = "MatchEndPanel"
	_match_end_panel.anchor_left = 0.5
	_match_end_panel.anchor_top = 0.5
	_match_end_panel.anchor_right = 0.5
	_match_end_panel.anchor_bottom = 0.5
	_match_end_panel.margin_left = -280.0
	_match_end_panel.margin_top = -135.0
	_match_end_panel.margin_right = 280.0
	_match_end_panel.margin_bottom = 135.0
	_match_end_panel.pause_mode = Node.PAUSE_MODE_PROCESS
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.15, 0.96)
	sb.border_color = accent_col
	sb.border_width_left = 5
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.corner_radius_top_left = 12
	sb.corner_radius_bottom_right = 12
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	_match_end_panel.add_stylebox_override("panel", sb)
	hud_ctrl.add_child(_match_end_panel)

	var vbox := VBoxContainer.new()
	vbox.add_constant_override("separation", 14)
	vbox.alignment = BoxContainer.ALIGN_CENTER
	_match_end_panel.add_child(vbox)

	var lbl_tag := Label.new()
	lbl_tag.text = "FINAL DEL PARTIDO  //  90:00"
	lbl_tag.align = Label.ALIGN_CENTER
	lbl_tag.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	lbl_tag.add_color_override("font_color", Color(0.65, 0.78, 0.92, 0.9))
	vbox.add_child(lbl_tag)

	var lbl_title := Label.new()
	lbl_title.text = title_txt
	lbl_title.align = Label.ALIGN_CENTER
	lbl_title.add_font_override("font", preload("res://scenes/fonts/MenuTitleFont.tres"))
	lbl_title.add_color_override("font_color", accent_col)
	lbl_title.add_color_override("font_color_shadow", Color(0, 0, 0, 0.9))
	lbl_title.add_constant_override("shadow_offset_x", 2)
	lbl_title.add_constant_override("shadow_offset_y", 2)
	vbox.add_child(lbl_title)

	var lbl_score := Label.new()
	lbl_score.text = score_txt
	lbl_score.align = Label.ALIGN_CENTER
	lbl_score.add_font_override("font", preload("res://scenes/fonts/MenuTitleFont.tres"))
	lbl_score.add_color_override("font_color", Color(0.96, 0.98, 1.0, 1.0))
	vbox.add_child(lbl_score)

	var lbl_rew := Label.new()
	lbl_rew.text = rewards_txt
	lbl_rew.align = Label.ALIGN_CENTER
	lbl_rew.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	lbl_rew.add_color_override("font_color", Color(1.0, 0.86, 0.36, 1.0))
	vbox.add_child(lbl_rew)

	var spacer := Control.new()
	spacer.rect_min_size = Vector2(0, 4)
	vbox.add_child(spacer)

	var btn := Button.new()
	btn.name = "MatchEndContinueButton"
	btn.text = "CONTINUAR AL MENU"
	btn.rect_min_size = Vector2(260, 44)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pause_mode = Node.PAUSE_MODE_PROCESS
	btn.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	var btn_norm := StyleBoxFlat.new()
	btn_norm.bg_color = Color(0.09, 0.14, 0.24, 0.96)
	btn_norm.border_color = accent_col
	btn_norm.border_width_left = 4
	btn_norm.border_width_right = 2
	btn_norm.border_width_top = 2
	btn_norm.border_width_bottom = 2
	btn_norm.corner_radius_top_left = 8
	btn_norm.corner_radius_bottom_right = 8
	var btn_foc := btn_norm.duplicate()
	btn_foc.bg_color = Color(0.14, 0.24, 0.38, 1.0)
	btn_foc.border_color = Color(1.0, 0.85, 0.24, 1.0)
	btn.add_stylebox_override("normal", btn_norm)
	btn.add_stylebox_override("hover", btn_foc)
	btn.add_stylebox_override("focus", btn_foc)
	btn.add_stylebox_override("pressed", btn_foc)
	btn.add_color_override("font_color", Color(0.95, 0.98, 1.0, 1.0))
	btn.add_color_override("font_color_focus", Color(1.0, 0.90, 0.32, 1.0))
	btn.add_color_override("font_color_hover", Color(1.0, 0.90, 0.32, 1.0))
	btn.connect("pressed", self, "_on_match_end_continue_pressed")
	vbox.add_child(btn)
	_match_end_continue_btn = btn
	btn.call_deferred("grab_focus")

func _on_match_end_continue_pressed() -> void:
	if _match_end_continue_btn and is_instance_valid(_match_end_continue_btn):
		_match_end_continue_btn.disabled = true
	if get_tree():
		get_tree().paused = false
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("transition_to_scene"):
		gs.transition_to_scene("res://scenes/MainGame.tscn", Color(0.0, 0.83, 1.0, 1.0))
	elif get_tree():
		get_tree().change_scene("res://scenes/MainGame.tscn")

func finish_match_disqualification() -> void:
	match_finished = true

	var players = get_tree().get_nodes_in_group("player")
	for p in players:
		if not is_instance_valid(p) or p.is_queued_for_deletion():
			continue
		if "can_move" in p:
			p.can_move = false
		if p is KinematicBody:
			p.velocity = Vector3.ZERO

	var balls = get_tree().get_nodes_in_group("ball")
	for b in balls:
		if b is RigidBody:
			b.linear_velocity = Vector3.ZERO
			b.angular_velocity = Vector3.ZERO

	var cur_stats = get_tree().root.get_meta("gtp_stats") if get_tree().root.has_meta("gtp_stats") else {
		"discipline": 0, "combat": 0, "money": 0, "reputation": 0, "day": 1, "matchday": 1, "league_wins": 0, "league_losses": 0
	}
	cur_stats["discipline"] = max(0, cur_stats.get("discipline", 0) - 25)
	cur_stats["reputation"] = cur_stats.get("reputation", 0) + 15
	cur_stats["league_losses"] = cur_stats.get("league_losses", 0) + 1
	cur_stats["matchday"] = cur_stats.get("matchday", 1) + 1
	cur_stats["day"] = cur_stats.get("day", 1) + 1
	get_tree().root.set_meta("gtp_stats", cur_stats)
	get_tree().root.set_meta("gtp_post_match_night", true)
	get_tree().root.set_meta("gtp_last_match_result", "Descalificacion")

	# --- Incrementar tarjetas rojas acumuladas ---
	# Regla de carrera: 1 Roja = 1 Jornada de Suspensión; >= 2 Rojas (o disciplina <= 0) = EXPELLED_EARLY
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		gs.red_cards_total += 1
		if gs.red_cards_total == 1 and int(cur_stats.get("discipline", 0)) > 0:
			gs.suspended_next_match = true
			print("[PitchHUD] Tarjeta Roja #1: %s queda suspendido 1 jornada (suspended_next_match=true)." % gs.player_name)
		else:
			gs.suspended_next_match = false
		if gs.has_method("save_progress"):
			gs.save_progress(cur_stats)
		# Evaluar si corresponde final por expulsión temprana
		_evaluate_early_branches_after_match(cur_stats)
	else:
		print("[PitchHUD] Partido finalizado por descalificación / Tarjeta Roja.")

func _resolve_mechanics() -> void:
	var players = get_tree().get_nodes_in_group("player")
	for p in players:
		if "mechanics" in p and p.mechanics != null:
			mechanics = p.mechanics
			return
			
	var current_scene = get_tree().get_current_scene()
	if current_scene:
		var node = current_scene.find_node("FootballMechanics", true, false)
		if node:
			mechanics = node
			return


# --- Evaluación de Ramas Tempranas del Árbol Narrativo ---
func _evaluate_early_branches_after_match(cur_stats: Dictionary) -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if not gs:
		return

	# Si ya hay un final activo, no reevaluar
	if gs.story_phase == "ENDING":
		return

	var discipline = int(cur_stats.get("discipline", 0))
	var combat = int(cur_stats.get("combat", 0))
	var matchday = int(cur_stats.get("matchday", 1))

	# 1. Expulsión Temprana (J2-J7): disciplina <= 0 o red_cards_total >= 2
	if matchday >= 2 and (discipline <= 0 or gs.red_cards_total >= 2):
		gs.suspended_next_match = false
		gs.set_story_ending("ENDING", "EXPELLED_EARLY")
		print("[PitchHUD] *** FINAL TEMPRANO: EXPELLED_EARLY (disciplina=%d, rojas=%d) ***" % [discipline, gs.red_cards_total])
		return

	# 2. Oferta del Promotor J4: tras completar el 4.º partido (matchday ahora es 5) y combate >= 22
	if matchday == 5 and combat >= 22:
		gs.story_phase = "MID_J4_OFFER"
		gs.save_progress({})
		print("[PitchHUD] *** BIFURCACIÓN J4: MID_J4_OFFER (combate=%d) ***" % combat)
		return

	# 3. Emboscada J6: tras completar el 6.º partido (matchday ahora es 7) y disciplina < 10
	if matchday == 7 and discipline < 10:
		gs.story_phase = "AMBUSH_J6_BRAWL"
		gs.save_progress({})
		print("[PitchHUD] *** BIFURCACIÓN J6: AMBUSH_J6_BRAWL (disciplina=%d) ***" % discipline)
		return

	# 4. Fin de temporada: tras completar el 8.º partido (matchday ahora es 9)
	if matchday >= 9:
		gs.story_phase = "POST_J8_CHOICE"
		gs.save_progress({})
		print("[PitchHUD] *** BIFURCACIÓN J8: POST_J8_CHOICE ***")
		return

# --- Modo Entrenamientos de Fútbol (3 Ejercicios Estructurados) ---
func _find_football_pitch() -> Node:
	var tree = get_tree()
	if not tree:
		return null
	var pitches = tree.get_nodes_in_group("football_pitch")
	if pitches.size() > 0:
		return pitches[0]
	return get_parent()

func _show_training_banner(msg: String, col: Color, dur: float = 2.4) -> void:
	if goal_notice_label:
		goal_notice_label.text = msg
		goal_notice_label.modulate = col
		goal_notice_label.visible = true
		_training_notice_timer = dur

func _start_training_stage(stage: int) -> void:
	training_stage = stage
	training_stage_timer = 45.0
	_training_beaten_opponents.clear()
	var pitch = _find_football_pitch()
	if pitch and pitch.has_method("setup_training_stage"):
		pitch.setup_training_stage(stage)
	_update_training_hud()
	if stage == 1:
		_show_training_banner("EJERCICIO 1: PRECISIÓN DE PASES (Meta: 5 pases)\nApunta a un compañero y pulsa Z / S (mantén para pases largos)", Color(0.35, 0.9, 1.0), 3.2)
	elif stage == 2:
		_show_training_banner("EJERCICIO 2: DEFINICIÓN A PUERTA (Meta: 3 goles)\nCarga tu disparo con X / A frente al portero", Color(1.0, 0.85, 0.25), 3.0)
	elif stage == 3:
		_show_training_banner("EJERCICIO 3: REGATE Y DUELO FÍSICO (Meta: 2 defensores)\nEsprinta (W / R1) o haz autopase (doble W) para superar rivales", Color(0.35, 1.0, 0.65), 3.0)

func _process_training(delta: float) -> void:
	training_stage_timer -= delta
	if _training_notice_timer > 0.0:
		_training_notice_timer = max(0.0, _training_notice_timer - delta)
		if _training_notice_timer <= 0.0 and goal_notice_label and not match_finished:
			goal_notice_label.visible = false

	# Asegurar conexión con Player si se instanció después de PitchHUD
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		var p = players[0]
		if p.has_signal("training_pass_executed") and not p.is_connected("training_pass_executed", self, "_on_training_pass_executed"):
			p.connect("training_pass_executed", self, "_on_training_pass_executed")

		# En Ejercicio 3: detectar regate en sprint o autopase superando defensores activos sin perder el balón
		if training_stage == 3:
			var is_sp: bool = ("is_sprinting" in p and p.is_sprinting) or ("knock_on_boost_timer" in p and p.knock_on_boost_timer > 0.0)
			var has_ctrl: bool = ("is_dribbling" in p and p.is_dribbling) or ("is_ball_controlled" in p and p.is_ball_controlled) or ("knock_on_boost_timer" in p and p.knock_on_boost_timer > 0.0)
			if is_sp and has_ctrl:
				var p_pos: Vector3 = p.global_transform.origin
				for opp in get_tree().get_nodes_in_group("opponents"):
					if opp is Spatial and is_instance_valid(opp) and opp.visible:
						if "is_frozen_for_test" in opp and opp.is_frozen_for_test:
							continue
						var oid = opp.get_instance_id()
						if not _training_beaten_opponents.has(oid):
							var o_pos: Vector3 = opp.global_transform.origin
							var dist_xz: float = Vector2(p_pos.x - o_pos.x, p_pos.z - o_pos.z).length()
							if dist_xz <= 3.8 and p_pos.z <= o_pos.z + 0.35:
								_training_beaten_opponents[oid] = true
								advance_training_progress("dribble", 1)
								break

	if training_stage_timer <= 0.0 and not match_finished:
		if training_stage < 3:
			_start_training_stage(training_stage + 1)
		else:
			finish_training_session(training_dribbles >= 2)
		return

	_update_training_hud()

func _on_training_pass_executed(assisted: bool) -> void:
	if is_training_mode and training_stage == 1 and not match_finished:
		if assisted:
			advance_training_progress("pass", 1)
		else:
			_show_training_banner("¡Apunta hacia un compañero para que cuente el pase!", Color(1.0, 0.72, 0.25), 1.4)

func on_training_manual_pass_received() -> void:
	if is_training_mode and training_stage == 1 and not match_finished:
		advance_training_progress("pass", 1)

func advance_training_progress(kind: String, amount: int = 1) -> void:
	if not is_training_mode or match_finished:
		return
	if kind == "pass" and training_stage == 1:
		training_passes += amount
		_update_training_hud()
		if training_passes >= 5:
			_start_training_stage(2)
		else:
			_show_training_banner("¡BUEN PASE! [ %d / 5 ]" % min(5, training_passes), Color(0.25, 0.95, 1.0), 1.2)
	elif kind == "goal" and training_stage == 2:
		training_goals += amount
		_update_training_hud()
		if training_goals >= 3:
			_start_training_stage(3)
		else:
			_show_training_banner("¡GOLAZO! [ %d / 3 ]" % min(3, training_goals), Color(0.3, 1.0, 0.45), 1.4)
			var pitch = _find_football_pitch()
			if pitch and pitch.has_method("reset_training_rep"):
				pitch.reset_training_rep(2, training_goals)
	elif kind == "dribble" and training_stage == 3:
		training_dribbles += amount
		_update_training_hud()
		if training_dribbles >= 2:
			finish_training_session(true)
		else:
			_show_training_banner("¡DEFENSOR SUPERADO! [ %d / 2 ]" % min(2, training_dribbles), Color(0.35, 1.0, 0.65), 1.4)

func _update_training_hud() -> void:
	if clock_label:
		clock_label.text = "ENTRENAMIENTO %d/3 (%02ds)" % [training_stage, int(ceil(max(0.0, training_stage_timer)))]
	if score_label:
		if training_stage == 1:
			score_label.text = "EJERCICIO 1: PASES [ %d / 5 ]" % min(5, training_passes)
		elif training_stage == 2:
			score_label.text = "EJERCICIO 2: DEFINICIÓN [ %d / 3 ]" % min(3, training_goals)
		else:
			score_label.text = "EJERCICIO 3: REGATE FÍSICO [ %d / 2 ]" % min(2, training_dribbles)
	var drill_hint: String = ""
	if training_stage == 1:
		drill_hint = "Pasa a compañeros con Z / S (mantén para pase largo) | Q: Pedir"
	elif training_stage == 2:
		drill_hint = "Carga y remata a portería rival con X / A"
	else:
		drill_hint = "Conduce en Sprint (W / R1) o autopase y supera 2 defensores"
	if tactic_label:
		tactic_label.text = drill_hint
	if tactic_ui_lbl:
		tactic_ui_lbl.text = drill_hint

func finish_training_session(completed_physical: bool = false) -> void:
	if match_finished:
		return
	match_finished = true

	var disc_gain: int = 4
	var rep_gain: int = 2
	var comb_gain: int = 2 if (completed_physical or training_dribbles >= 2) else 0

	# Actualizar backend C++
	if ClassDB.class_exists("GekitotsuStoryManager"):
		var sm = null
		if ClassDB.has_method("can_instantiate") and ClassDB.can_instantiate("GekitotsuStoryManager"):
			sm = ClassDB.instantiate("GekitotsuStoryManager")
		elif ClassDB.has_method("can_instance") and ClassDB.can_instance("GekitotsuStoryManager"):
			sm = ClassDB.instance("GekitotsuStoryManager")
		if sm:
			if sm.has_method("add_sports_discipline"):
				sm.add_sports_discipline(disc_gain)
			if sm.has_method("add_street_reputation"):
				sm.add_street_reputation(rep_gain)
			if comb_gain > 0 and sm.has_method("add_combat_technique"):
				sm.add_combat_technique(comb_gain)

	# Actualizar metadatos y guardado sin avanzar jornada de liga ni tarjetas rojas
	var cur_stats = get_tree().root.get_meta("gtp_stats") if get_tree().root.has_meta("gtp_stats") else {
		"discipline": 0, "combat": 0, "money": 0, "reputation": 0, "day": 1, "matchday": 1, "league_wins": 0, "league_losses": 0
	}
	cur_stats["discipline"] = int(cur_stats.get("discipline", 0)) + disc_gain
	cur_stats["reputation"] = int(cur_stats.get("reputation", 0)) + rep_gain
	if comb_gain > 0:
		cur_stats["combat"] = int(cur_stats.get("combat", 0)) + comb_gain
	cur_stats["day_action_used_md"] = int(cur_stats.get("matchday", 1))
	get_tree().root.set_meta("gtp_stats", cur_stats)
	get_tree().root.set_meta("gtp_skip_league_beats", true)

	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		gs.pitch_mode = "MATCH"
		if gs.has_method("save_progress"):
			gs.save_progress(cur_stats)

	if goal_notice_label:
		goal_notice_label.text = "¡ENTRENAMIENTO COMPLETADO!\n+%d Disciplina | +%d Reputación%s" % [
			disc_gain, rep_gain, (" | +%d Combate" % comb_gain) if comb_gain > 0 else ""
		]
		goal_notice_label.modulate = Color(0.2, 1.0, 0.35)
		goal_notice_label.visible = true

	yield(get_tree().create_timer(2.2, true), "timeout")
	get_tree().paused = false
	get_tree().change_scene("res://scenes/MainGame.tscn")

# --- API de Consola Admin F12 ("Modo Director") ---

func admin_add_goal(is_player_team: bool) -> Dictionary:
	_resolve_mechanics()
	var rival_goal = get_node_or_null("../RivalGoalArea")
	var player_goal = get_node_or_null("../PlayerGoalArea")
	if is_player_team:
		if mechanics and mechanics.has_method("score_goal_player"):
			mechanics.score_goal_player()
		elif rival_goal and "fallback_player_score" in rival_goal:
			rival_goal.fallback_player_score += 1
			if player_goal and "fallback_player_score" in player_goal:
				player_goal.fallback_player_score = rival_goal.fallback_player_score
	else:
		if mechanics and mechanics.has_method("score_goal_opponent"):
			mechanics.score_goal_opponent()
		elif player_goal and "fallback_opponent_score" in player_goal:
			player_goal.fallback_opponent_score += 1
			if rival_goal and "fallback_opponent_score" in rival_goal:
				rival_goal.fallback_opponent_score = player_goal.fallback_opponent_score
	var p_score = get_player_score()
	var opp_score = get_opponent_score()
	if not match_finished:
		_on_goal_scored(is_player_team, p_score, opp_score)
	_update_clock_and_hud()
	return {"player": p_score, "opponent": opp_score}

func admin_set_match_minute(minute: int) -> int:
	real_elapsed_time = clamp(float(minute) * 2.0, 0.0, MATCH_DURATION_REAL)
	_update_clock_and_hud()
	return get_match_minute()

func admin_finish_match(outcome: String = "current") -> Dictionary:
	if outcome == "win":
		var guard_w = 0
		while get_player_score() <= get_opponent_score() and guard_w < 10:
			admin_add_goal(true)
			guard_w += 1
	elif outcome == "loss":
		var guard_l = 0
		while get_opponent_score() <= get_player_score() and guard_l < 10:
			admin_add_goal(false)
			guard_l += 1
	real_elapsed_time = MATCH_DURATION_REAL
	match_finished = false
	_finish_match_90_minutes()
	return {"player": get_player_score(), "opponent": get_opponent_score(), "finished": match_finished}
