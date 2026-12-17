extends CanvasLayer

# Barra superior compacta (altura <= 44 px) visible únicamente durante la temporada activa.

const BAR_HEIGHT: float = 38.0
const ACTIVE_SEASON_PHASES = [
	"LEAGUE",
	"MID_J4_OFFER",
	"AMBUSH_J6_BRAWL",
	"POST_J8_CHOICE",
	"FINAL_BRAWL"
]

var bar_panel: PanelContainer = null
var name_label: Label = null
var club_label: Label = null
var matchday_label: Label = null
var disc_label: Label = null
var combat_label: Label = null
var rep_label: Label = null
var money_label: Label = null
var balance_bar: ProgressBar = null

var _refresh_accum: float = 0.0
var _compact_font: DynamicFont = null

func _ready() -> void:
	layer = 95
	pause_mode = Node.PAUSE_MODE_PROCESS
	_build_compact_font()
	_build_ui()
	refresh_stats()

func _build_compact_font() -> void:
	_compact_font = DynamicFont.new()
	_compact_font.size = 13
	_compact_font.use_filter = true
	_compact_font.extra_spacing_char = 1
	_compact_font.extra_spacing_space = 2
	var games_data = load("res://assets/fonts/Games.ttf")
	if games_data:
		_compact_font.font_data = games_data
	var russo_data = load("res://assets/fonts/Russo_One.ttf")
	if russo_data:
		_compact_font.add_fallback(russo_data)

func _build_ui() -> void:
	bar_panel = PanelContainer.new()
	bar_panel.name = "TopStatsBar"
	bar_panel.anchor_left = 0.0
	bar_panel.anchor_top = 0.0
	bar_panel.anchor_right = 1.0
	bar_panel.anchor_bottom = 0.0
	bar_panel.margin_bottom = BAR_HEIGHT
	bar_panel.rect_min_size = Vector2(0, BAR_HEIGHT)
	bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.05, 0.09, 0.48)
	style.border_width_bottom = 1
	style.border_color = Color(0.0, 0.831373, 1.0, 0.38)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	bar_panel.add_stylebox_override("panel", style)
	add_child(bar_panel)

	var hbox = HBoxContainer.new()
	hbox.name = "StatsHBox"
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_constant_override("separation", 12)
	hbox.alignment = BoxContainer.ALIGN_CENTER
	bar_panel.add_child(hbox)

	name_label = _make_stat_label(Color(1.0, 0.819608, 0.4, 1.0))
	club_label = _make_stat_label(Color(0.0, 0.831373, 1.0, 1.0))
	matchday_label = _make_stat_label(Color(0.92, 0.95, 1.0, 1.0))
	disc_label = _make_stat_label(Color(0.35, 0.92, 1.0, 1.0))
	combat_label = _make_stat_label(Color(1.0, 0.35, 0.4, 1.0))
	rep_label = _make_stat_label(Color(0.88, 0.92, 0.98, 1.0))
	money_label = _make_stat_label(Color(1.0, 0.819608, 0.4, 1.0))

	for lbl in [name_label, club_label, matchday_label, disc_label, combat_label, rep_label, money_label]:
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(lbl)

	# Mini-barra Futbol vs Callejon
	var mini_box = HBoxContainer.new()
	mini_box.name = "MiniBalanceBox"
	mini_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_box.add_constant_override("separation", 5)
	mini_box.alignment = BoxContainer.ALIGN_CENTER
	hbox.add_child(mini_box)

	var fut_lbl = _make_stat_label(Color(0.0, 0.831373, 1.0, 1.0))
	fut_lbl.text = "FUT"
	mini_box.add_child(fut_lbl)

	balance_bar = ProgressBar.new()
	balance_bar.name = "MiniBalanceBar"
	balance_bar.rect_min_size = Vector2(78, 10)
	balance_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	balance_bar.min_value = 0.0
	balance_bar.max_value = 100.0
	balance_bar.value = 50.0
	balance_bar.percent_visible = false
	balance_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var fg = StyleBoxFlat.new()
	fg.bg_color = Color(0.0, 0.831373, 1.0, 0.92)
	fg.corner_radius_top_left = 3
	fg.corner_radius_bottom_right = 3
	var bg = StyleBoxFlat.new()
	bg.bg_color = Color(1.0, 0.164706, 0.235294, 0.85)
	bg.corner_radius_top_left = 3
	bg.corner_radius_bottom_right = 3
	balance_bar.add_stylebox_override("fg", fg)
	balance_bar.add_stylebox_override("bg", bg)
	mini_box.add_child(balance_bar)

	var cal_lbl = _make_stat_label(Color(1.0, 0.25, 0.32, 1.0))
	cal_lbl.text = "CAL"
	mini_box.add_child(cal_lbl)

func _make_stat_label(col: Color) -> Label:
	var lbl = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.align = Label.ALIGN_CENTER
	lbl.valign = Label.VALIGN_CENTER
	lbl.add_color_override("font_color", col)
	lbl.add_color_override("font_color_shadow", Color(0, 0, 0, 0.92))
	lbl.add_constant_override("shadow_offset_x", 1)
	lbl.add_constant_override("shadow_offset_y", 2)
	if _compact_font:
		lbl.add_font_override("font", _compact_font)
	return lbl

func _process(delta: float) -> void:
	_refresh_accum += delta
	if _refresh_accum >= 0.2:
		_refresh_accum = 0.0
		refresh_stats()

func _is_hud_visible_for_context(gs) -> bool:
	var admin_host = get_node_or_null("/root/AdminConsole")
	if admin_host and admin_host.get("panel") != null and is_instance_valid(admin_host.panel) and admin_host.panel.visible:
		return false
	var tree = get_tree()
	if tree:
		var cs = tree.current_scene
		if cs:
			var cname = str(cs.name)
			var cfile = str(cs.filename)
			if cname == "TitleScreen" or cname == "AdminStoryTree" or cfile.ends_with("TitleScreen.tscn") or cfile.ends_with("AdminStoryTree.tscn"):
				return false
			var admin_overlay = cs.get_node_or_null("AdminOverlay")
			if admin_overlay and admin_overlay.visible:
				return false
			var admin_tree = cs.get_node_or_null("AdminStoryTree")
			if admin_tree and admin_tree.visible:
				return false
			var admin_panel_prop = cs.get("admin_panel")
			if admin_panel_prop and is_instance_valid(admin_panel_prop) and admin_panel_prop.visible:
				return false
			var admin_overlay_prop = cs.get("admin_overlay")
			if admin_overlay_prop and is_instance_valid(admin_overlay_prop) and admin_overlay_prop.visible:
				return false
	var phase = str(gs.story_phase) if (gs and "story_phase" in gs) else ""
	return phase in ACTIVE_SEASON_PHASES

func refresh_stats() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var cine_hide: bool = get_tree() and get_tree().root and get_tree().root.has_meta("gtp_cinematic_active")
	var should_show = (not cine_hide) and _is_hud_visible_for_context(gs)
	visible = should_show
	if bar_panel:
		bar_panel.visible = should_show
	if not should_show:
		return
	var snap: Dictionary = gs.get_stats_snapshot() if (gs and gs.has_method("get_stats_snapshot")) else {}
	var pname = str(snap.get("player_name", "Ryu"))
	var club = str(snap.get("academy_name", "Sin club"))
	var md = int(min(8, int(snap.get("matchday", 1))))
	var disc = int(snap.get("discipline", 0))
	var comb = int(snap.get("combat", 0))
	var rep = int(snap.get("reputation", 0))
	var money = int(snap.get("money", 0))
	var delta_val = int(snap.get("balance_delta", 0))

	if name_label:
		name_label.text = _clean("Canterano: %s" % pname)
	if club_label:
		club_label.text = _clean("Club: %s" % club)
	if matchday_label:
		matchday_label.text = "J%d/8" % md
	if disc_label:
		disc_label.text = "Disc:%d" % disc
	if combat_label:
		combat_label.text = "Comb:%d" % comb
	if rep_label:
		rep_label.text = "Rep:%d" % rep
	if money_label:
		money_label.text = "$%d" % money
	if balance_bar:
		balance_bar.value = clamp(50.0 + float(delta_val) * 0.8, 5.0, 95.0)

func _clean(txt: String) -> String:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("sanitize_font_text"):
		return gs.sanitize_font_text(txt)
	return txt
