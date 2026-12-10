extends CanvasLayer

onready var clock_label: Label = $HUDControl/ScorePanel/VBox/ClockLabel
onready var score_label: Label = $HUDControl/ScorePanel/VBox/ScoreLabel
onready var tactic_label: Label = $HUDControl/ScorePanel/VBox/TacticLabel
onready var pause_panel: PanelContainer = $HUDControl/PausePanel
onready var goal_notice_label: Label = $HUDControl/GoalNoticeLabel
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

# --- Modo Entrenamiento (pitch_mode == "TRAINING") ---
var is_training_mode: bool = false
var training_stage: int = 1
var training_stage_timer: float = 30.0
var training_passes: int = 0
var training_goals: int = 0
var training_dribbles: int = 0
var _training_beaten_opponents: Dictionary = {}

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
		_start_training_stage(1)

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

func _sync_scoreboard_offset() -> void:
	if not score_panel:
		return
	var stats_hud = get_node_or_null("/root/PlayerStatsHUD")
	var top_y: float = 48.0 if (stats_hud and stats_hud.visible) else 14.0
	score_panel.margin_top = top_y
	if card_slide_panel:
		card_slide_panel.margin_top = top_y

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

var _brawl_slash_left: ColorRect = null
var _brawl_slash_right: ColorRect = null
var _brawl_curtain_lbl: Label = null

func _ensure_brawl_curtain() -> void:
	var hud_ctrl = get_node_or_null("HUDControl")
	if not hud_ctrl:
		return
	if not _brawl_slash_left:
		_brawl_slash_left = ColorRect.new()
		_brawl_slash_left.name = "BrawlSlashLeft"
		_brawl_slash_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_brawl_slash_left.color = Color(0.0, 0.83, 1.0, 0.0)
		_brawl_slash_left.anchor_right = 0.55
		_brawl_slash_left.anchor_bottom = 1.0
		_brawl_slash_left.rect_rotation = -6.0
		_brawl_slash_left.visible = false
		hud_ctrl.add_child(_brawl_slash_left)
	if not _brawl_slash_right:
		_brawl_slash_right = ColorRect.new()
		_brawl_slash_right.name = "BrawlSlashRight"
		_brawl_slash_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_brawl_slash_right.color = Color(1.0, 0.16, 0.24, 0.0)
		_brawl_slash_right.anchor_left = 0.45
		_brawl_slash_right.anchor_right = 1.0
		_brawl_slash_right.anchor_bottom = 1.0
		_brawl_slash_right.rect_rotation = -6.0
		_brawl_slash_right.visible = false
		hud_ctrl.add_child(_brawl_slash_right)
	if not _brawl_curtain_lbl:
		_brawl_curtain_lbl = Label.new()
		_brawl_curtain_lbl.name = "BrawlCurtainLabel"
		_brawl_curtain_lbl.anchor_left = 0.5
		_brawl_curtain_lbl.anchor_top = 0.5
		_brawl_curtain_lbl.anchor_right = 0.5
		_brawl_curtain_lbl.anchor_bottom = 0.5
		_brawl_curtain_lbl.margin_left = -320.0
		_brawl_curtain_lbl.margin_top = -30.0
		_brawl_curtain_lbl.margin_right = 320.0
		_brawl_curtain_lbl.margin_bottom = 30.0
		_brawl_curtain_lbl.align = Label.ALIGN_CENTER
		_brawl_curtain_lbl.valign = Label.VALIGN_CENTER
		_brawl_curtain_lbl.text = "¡DUELO EN EL CÉSPED!"
		_brawl_curtain_lbl.add_font_override("font", preload("res://scenes/fonts/MenuTitleFont.tres"))
		_brawl_curtain_lbl.add_color_override("font_color", Color(1.0, 0.85, 0.2, 1.0))
		_brawl_curtain_lbl.add_color_override("font_color_shadow", Color(0, 0, 0, 0.95))
		_brawl_curtain_lbl.add_constant_override("shadow_offset_x", 2)
		_brawl_curtain_lbl.add_constant_override("shadow_offset_y", 3)
		_brawl_curtain_lbl.visible = false
		hud_ctrl.add_child(_brawl_curtain_lbl)

func play_brawl_transition(banner_text: String = "¡CHISPA EN EL CÉSPED! ¡DUELO 1 VS 1!") -> void:
	_ensure_cinematic_nodes()
	_ensure_brawl_curtain()
	if flash_rect:
		flash_rect.color = Color(1.0, 1.0, 0.9, 0.75)
		flash_rect.visible = true
	if goal_notice_label:
		goal_notice_label.text = banner_text
		goal_notice_label.modulate = Color(1.0, 0.85, 0.1)
		goal_notice_label.visible = true
	if _brawl_slash_left and _brawl_slash_right and _brawl_curtain_lbl and is_inside_tree():
		_brawl_slash_left.visible = true
		_brawl_slash_right.visible = true
		_brawl_curtain_lbl.visible = true
		_brawl_slash_left.color.a = 0.65
		_brawl_slash_right.color.a = 0.65
		_brawl_curtain_lbl.modulate.a = 1.0
		var tw = get_tree().create_tween()
		tw.set_parallel(true)
		tw.tween_property(_brawl_slash_left, "color:a", 0.0, 0.35)
		tw.tween_property(_brawl_slash_right, "color:a", 0.0, 0.35)
		tw.tween_property(_brawl_curtain_lbl, "modulate:a", 0.0, 0.40)
		tw.set_parallel(false)
		tw.tween_callback(_brawl_slash_left, "hide")
		tw.tween_callback(_brawl_slash_right, "hide")
		tw.tween_callback(_brawl_curtain_lbl, "hide")
	yield(get_tree().create_timer(0.18, true), "timeout")
	if flash_rect:
		flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)

func play_brawl_exit_transition() -> void:
	_ensure_brawl_curtain()
	if _brawl_slash_left and _brawl_slash_right and is_inside_tree():
		_brawl_slash_left.visible = true
		_brawl_slash_right.visible = true
		_brawl_slash_left.color.a = 0.45
		_brawl_slash_right.color.a = 0.45
		var tw = get_tree().create_tween()
		tw.set_parallel(true)
		tw.tween_property(_brawl_slash_left, "color:a", 0.0, 0.30)
		tw.tween_property(_brawl_slash_right, "color:a", 0.0, 0.30)
		tw.set_parallel(false)
		tw.tween_callback(_brawl_slash_left, "hide")
		tw.tween_callback(_brawl_slash_right, "hide")

func show_referee_card(card_type: String, msg: String) -> void:
	_ensure_cinematic_nodes()
	if card_slide_panel and card_slide_label:
		var csb = card_slide_panel.get_stylebox("panel")
		if card_type == "yellow":
			card_slide_label.text = "AMARILLA"
			card_slide_label.add_color_override("font_color", Color(1.0, 0.9, 0.2))
			if csb is StyleBoxFlat:
				csb.border_color = Color(1.0, 0.85, 0.1, 1.0)
		else:
			card_slide_label.text = "ROJA"
			card_slide_label.add_color_override("font_color", Color(1.0, 0.35, 0.35))
			if csb is StyleBoxFlat:
				csb.border_color = Color(1.0, 0.16, 0.22, 1.0)
		card_slide_panel.visible = true
		if is_inside_tree():
			if _card_tween and _card_tween.is_valid():
				_card_tween.kill()
			card_slide_panel.modulate.a = 0.0
			card_slide_panel.margin_left = 304.0
			_card_tween = get_tree().create_tween()
			_card_tween.set_parallel(true)
			_card_tween.tween_property(card_slide_panel, "modulate:a", 1.0, 0.20)
			_card_tween.tween_property(card_slide_panel, "margin_left", 324.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_card_tween.set_parallel(false)
			_card_tween.tween_interval(1.6)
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

func show_duel_result(msg: String, is_player_win: bool = true) -> void:
	if goal_notice_label:
		goal_notice_label.text = msg
		if is_player_win:
			goal_notice_label.modulate = Color(0.2, 1.0, 0.3)
		else:
			goal_notice_label.modulate = Color(1.0, 0.3, 0.2)
		goal_notice_label.visible = true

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
	if fury_notice_label:
		fury_notice_label.visible = (fury_val >= 100.0 and not match_finished)
		if fury_val >= 100.0:
			fury_notice_label.text = "¡FURIA 100%! Q+W (L1+R1): Duelo | Q+Tiro: Especial"
			fury_notice_label.modulate = Color(1.0, 0.85, 0.1)

func show_brawl_warning(msg: String = "¡ACÉRCATE A UN RIVAL PARA INICIAR DUELO!") -> void:
	if goal_notice_label:
		goal_notice_label.text = msg
		goal_notice_label.modulate = Color(1.0, 0.35, 0.15)
		goal_notice_label.visible = true
		yield(get_tree().create_timer(1.8, true), "timeout")
		if not match_finished and goal_notice_label.text == msg:
			goal_notice_label.visible = false
	elif fury_notice_label:
		var orig = fury_notice_label.text
		fury_notice_label.text = msg
		fury_notice_label.visible = true
		yield(get_tree().create_timer(1.8, true), "timeout")
		if fury_notice_label.text == msg:
			fury_notice_label.text = orig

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
	# Actualización continua de barra y texto de Furia en cada frame
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		var p = players[0]
		if "fury" in p:
			_on_player_fury_changed(p.fury, p.max_fury if "max_fury" in p else 100.0)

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

	# 3. Avance del cronómetro de partido
	real_elapsed_time += delta
	_update_clock_and_hud()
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
	if goal_notice_label:
		goal_notice_label.text = clean_msg
		goal_notice_label.modulate = Color(1.0, 0.85, 0.25)
		goal_notice_label.visible = true
		yield(get_tree().create_timer(2.2, true), "timeout")
		if goal_notice_label and goal_notice_label.text == clean_msg and not match_finished:
			goal_notice_label.visible = false

var pause_resume_btn = null
var pause_controls_btn = null
var pause_restart_btn = null
var pause_exit_btn = null
var pause_diagram_panel = null
const DIAGRAM_BUILDER = preload("res://scripts/ControlsDiagramBuilder.gd")

func _ensure_pause_config_button() -> void:
	if not pause_panel:
		return
	if pause_panel.has_meta("pause_menu_built"):
		_update_pause_controls_text()
		return
	pause_panel.set_meta("pause_menu_built", true)
	pause_panel.theme = preload("res://scenes/fonts/MenuTheme.tres")

	var target_container = pause_panel.get_node_or_null("VBox")
	if not target_container:
		target_container = pause_panel.get_node_or_null("VBoxContainer")
	if not target_container:
		for child in pause_panel.get_children():
			if child is VBoxContainer:
				target_container = child
				break
	if not target_container:
		target_container = VBoxContainer.new()
		target_container.name = "VBox"
		pause_panel.add_child(target_container)

	pause_resume_btn = Button.new()
	pause_resume_btn.name = "PauseResumeButton"
	pause_resume_btn.text = "Reanudar"
	pause_resume_btn.rect_min_size = Vector2(260, 36)
	pause_resume_btn.connect("pressed", self, "_on_pause_resume_pressed")
	target_container.add_child(pause_resume_btn)

	pause_controls_btn = Button.new()
	pause_controls_btn.name = "PauseControlsButton"
	pause_controls_btn.rect_min_size = Vector2(260, 36)
	pause_controls_btn.connect("pressed", self, "_on_pause_controls_pressed")
	target_container.add_child(pause_controls_btn)

	pause_restart_btn = Button.new()
	pause_restart_btn.name = "PauseRestartButton"
	pause_restart_btn.text = "Reiniciar Partido"
	pause_restart_btn.rect_min_size = Vector2(260, 36)
	pause_restart_btn.connect("pressed", self, "_on_pause_restart_pressed")
	target_container.add_child(pause_restart_btn)

	pause_exit_btn = Button.new()
	pause_exit_btn.name = "PauseExitButton"
	pause_exit_btn.text = "Salir al Menú Principal"
	pause_exit_btn.rect_min_size = Vector2(260, 36)
	pause_exit_btn.connect("pressed", self, "_on_pause_exit_pressed")
	target_container.add_child(pause_exit_btn)

	var btns = [pause_resume_btn, pause_controls_btn, pause_restart_btn, pause_exit_btn]
	for i in range(btns.size()):
		btns[i].focus_neighbour_top = btns[(i - 1 + btns.size()) % btns.size()].get_path()
		btns[i].focus_neighbour_bottom = btns[(i + 1) % btns.size()].get_path()

	var old_details = target_container.get_node_or_null("PauseDetails")
	if old_details:
		old_details.visible = false
	pause_panel.margin_left = -360.0
	pause_panel.margin_right = 360.0
	pause_panel.margin_top = -230.0
	pause_panel.margin_bottom = 230.0
	var gs = get_node_or_null("/root/GameSettings")
	var is_pes = (gs and gs.has_method("get_control_scheme") and gs.get_control_scheme() == 1)
	pause_diagram_panel = DIAGRAM_BUILDER.build_diagram_panel("FOOTBALL", is_pes)
	target_container.add_child(pause_diagram_panel)

	_update_pause_controls_text()

func _update_pause_controls_text() -> void:
	if not pause_controls_btn:
		return
	var gs = get_node_or_null("/root/GameSettings")
	var is_pes = (gs and gs.has_method("get_control_scheme") and gs.get_control_scheme() == 1)
	pause_controls_btn.text = "Controles: Alternativo (PES)" if is_pes else "Controles: Clásico (FIFA)"
	if pause_diagram_panel:
		DIAGRAM_BUILDER.update_diagram_panel(pause_diagram_panel, "FOOTBALL", is_pes)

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
	if pause_panel:
		_ensure_pause_config_button()
		pause_panel.visible = new_pause
		if new_pause:
			_update_pause_controls_text()
			if pause_resume_btn:
				pause_resume_btn.grab_focus()
	print("[PitchHUD] START presionado -> Partida ", "PAUSADA" if new_pause else "REANUDADA")

func _cycle_tactic() -> void:
	tactic_index = (tactic_index + 1) % 3
	if mechanics and mechanics.has_method("set_team_tactic"):
		mechanics.set_team_tactic(tactic_index)
	_update_tactic_display()
	print("[PitchHUD] SELECT: Táctica alternada a -> ", TACTIC_NAMES[tactic_index])

func _update_tactic_display() -> void:
	if not tactic_label:
		return
	var mode_text = "Asistido"
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0 and "manual_aim_mode" in players[0]:
		mode_text = "Manual" if players[0].manual_aim_mode else "Asistido"

	tactic_label.text = "Táctica: [ %s ] (SELECT) | Modo: [ %s ] (L)" % [TACTIC_NAMES[tactic_index], mode_text]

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

func show_foul_notice(msg: String = "¡FALTA RECIBIDA! +30 FURIA") -> void:
	if goal_notice_label:
		goal_notice_label.text = msg
		goal_notice_label.modulate = Color(1.0, 0.8, 0.1)
		goal_notice_label.visible = true
		yield(get_tree().create_timer(1.2, true), "timeout")
		if not match_finished and goal_notice_label.text == msg:
			goal_notice_label.visible = false

func _on_goal_scored(is_rival_goal: bool, _player_score: int, _opponent_score: int) -> void:
	if match_finished:
		return
	if is_training_mode:
		if is_rival_goal and training_stage == 2:
			advance_training_progress("goal", 1)
		return

	if is_rival_goal:
		goal_notice_label.text = "¡¡¡GOOOOLAZO DEL JUGADOR!!!"
		goal_notice_label.modulate = Color(0.2, 1.0, 0.3)
	else:
		goal_notice_label.text = "¡¡¡GOL DEL RIVAL EN CONTRA!!!"
		goal_notice_label.modulate = Color(1.0, 0.3, 0.2)

	goal_notice_label.visible = true
	_update_clock_and_hud()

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
		_goal_tween.tween_interval(1.6)
		_goal_tween.tween_property(goal_slide_panel, "modulate:a", 0.0, 0.28)
		_goal_tween.tween_callback(goal_slide_panel, "hide")

	# El partido cronometrado continúa hasta los 90 minutos reglamentarios
	yield(get_tree().create_timer(1.6), "timeout")
	if not match_finished:
		goal_notice_label.visible = false

func _finish_match_90_minutes() -> void:
	match_finished = true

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
	if p_score > opp_score:
		result_title = "¡VICTORIA DEL CANTERANO!"
		goal_notice_label.modulate = Color(0.2, 1.0, 0.3)
	elif p_score == opp_score:
		result_title = "¡EMPATE AL FINAL DE LOS 90 MINUTOS!"
		goal_notice_label.modulate = Color(1.0, 0.9, 0.2)
	else:
		result_title = "¡DERROTA TRAS EL PITIDO FINAL!"
		goal_notice_label.modulate = Color(1.0, 0.3, 0.2)

	goal_notice_label.text = "%s\nMarcador Final: %d - %d (90:00)\nActualizando estadísticas en C++ y regresando..." % [
		result_title, p_score, opp_score
	]
	goal_notice_label.visible = true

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

	print("[PitchHUD] Partido de 90 minutos concluido (%d - %d). Regresando a MainGame tras 2.5s..." % [p_score, opp_score])

	# Evaluar ramas tempranas y transiciones narrativas
	_evaluate_early_branches_after_match(cur_stats)

	# 4. Regreso a MainGame.tscn tras 2.5 segundos
	yield(get_tree().create_timer(2.5, true), "timeout")
	get_tree().paused = false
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

# --- Modo Entrenamientos de Fútbol (3 Ejercicios Rápidos) ---
func _start_training_stage(stage: int) -> void:
	training_stage = stage
	training_stage_timer = 30.0
	_training_beaten_opponents.clear()
	_update_training_hud()
	if goal_notice_label:
		if stage == 1:
			goal_notice_label.text = "EJERCICIO 1: PRECISIÓN DE PASES (Meta: 5 pases)"
		elif stage == 2:
			goal_notice_label.text = "EJERCICIO 2: DEFINICIÓN A PUERTA (Meta: 3 goles)"
		elif stage == 3:
			goal_notice_label.text = "EJERCICIO 3: REGATE Y DUELO FÍSICO (Meta: 2 defensores)"
		goal_notice_label.modulate = Color(0.35, 0.9, 1.0)
		goal_notice_label.visible = true

func _process_training(delta: float) -> void:
	training_stage_timer -= delta

	# En Ejercicio 3: detectar regate en sprint cerca de defensores sin perder el balón
	if training_stage == 3:
		var players = get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			var p = players[0]
			var is_sp = ("is_sprinting" in p and p.is_sprinting)
			var has_ctrl = ("is_dribbling" in p and p.is_dribbling) or ("is_ball_controlled" in p and p.is_ball_controlled)
			if is_sp and has_ctrl:
				for opp in get_tree().get_nodes_in_group("opponents"):
					if opp is Spatial:
						var oid = opp.get_instance_id()
						if not _training_beaten_opponents.has(oid):
							if p.global_transform.origin.distance_to(opp.global_transform.origin) <= 3.5:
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

func _on_training_pass_executed(_assisted: bool) -> void:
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
	elif kind == "goal" and training_stage == 2:
		training_goals += amount
		_update_training_hud()
		if training_goals >= 3:
			_start_training_stage(3)
	elif kind == "dribble" and training_stage == 3:
		training_dribbles += amount
		_update_training_hud()
		if training_dribbles >= 2:
			finish_training_session(true)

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
	if tactic_label:
		if training_stage == 1:
			tactic_label.text = "Pasa a compañeros con Z / S / Q"
		elif training_stage == 2:
			tactic_label.text = "Remata a portería con X / A"
		else:
			tactic_label.text = "Conduce en Sprint (W / R1) y supera 2 defensores"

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
	get_tree().root.set_meta("gtp_stats", cur_stats)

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
