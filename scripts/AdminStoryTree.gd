extends Control

# ==============================================================================
# CONSOLA ADMIN F12 ("MODO DIRECTOR") — GEKITOTSU TURF PITCH
# Reconstruida desde cero para Godot 3.6 LTS (GLES2).
# Enfoque exclusivo: Futbol 11v11 (8 Jornadas) + Peleas Callejeras + Arbol DeSiGNAR.
# ==============================================================================

# Referencias publicas conservadas por compatibilidad con tests y escenas
var header_panel = null
var title_label = null
var info_label = null
var branch_legend_label = null
var scroll_container = null
var tree_canvas = null

# Controles de las 3 pestanas, inspector y barra de feedback
var tab_container = null
var inspector_title_lbl = null
var inspector_req_lbl = null
var inspector_status_lbl = null
var inspector_jump_keep_btn = null
var inspector_jump_fulfill_btn = null
var action_feedback_label = null

# Pestana 2 (Escenas / En vivo)
var live_scene_status_lbl = null
var ai_freeze_btn = null

# Pestana 3 (Perfil / Liga / Sistema)
var profile_name_edit = null
var profile_academy_lbl = null
var scheme_status_lbl = null
var suspension_toggle_btn = null
var json_debug_box = null

var _selected_node_id: String = "LEAGUE_J1"
var _node_catalog: Dictionary = {}
var _ui_font = null
var _small_font = null
var _title_font = null

# Paleta visual (GLES2 legible)
const BG_SOLID = Color(0.05, 0.07, 0.11, 1.0)
const PANEL_BG = Color(0.08, 0.11, 0.17, 0.98)
const SUBPANEL_BG = Color(0.06, 0.09, 0.14, 0.98)
const BORDER_ACCENT = Color(0.18, 0.62, 0.92, 0.85)
const BORDER_SUBTLE = Color(0.22, 0.28, 0.38, 0.90)

const COLOR_LEAGUE = Color(0.24, 0.80, 1.0, 1.0)
const COLOR_BRANCH = Color(1.0, 0.82, 0.24, 1.0)
const COLOR_ENDING_BAD = Color(1.0, 0.34, 0.28, 1.0)
const COLOR_ENDING_GOOD = Color(0.24, 0.94, 0.48, 1.0)
const COLOR_ENDING_ALT = Color(0.86, 0.50, 1.0, 1.0)
const COLOR_ENDING_SUPREME = Color(1.0, 0.92, 0.26, 1.0)

const COLOR_EDGE_GOLD = Color(1.0, 0.86, 0.22, 1.0)
const COLOR_EDGE_GREEN = Color(0.24, 0.96, 0.48, 1.0)
const COLOR_EDGE_DIM = Color(0.32, 0.36, 0.44, 0.52)

const ACADEMIES = [
	"Estudiantes de Merida",
	"FC Barcelona Juvenil",
	"Real Madrid Castilla"
]

class TreeEdgesLayer extends Control:
	var edges = [] # Array of Dictionaries: {from_rect, to_rect, side, active, highlight_color}

	func _draw() -> void:
		for edge in edges:
			var r_from = edge["from_rect"]
			var r_to = edge["to_rect"]
			var side = edge["side"]
			var is_active = edge["active"]
			var col = edge["highlight_color"] if is_active else Color(0.32, 0.36, 0.44, 0.52)
			var width = 4.0 if is_active else 1.5
			var glow_col = Color(col.r, col.g, col.b, 0.22)

			var start_pt = Vector2.ZERO
			var end_pt = Vector2.ZERO
			if side == "left":
				start_pt = Vector2(r_from.position.x + r_from.size.x * 0.5, r_from.position.y + r_from.size.y)
				end_pt = Vector2(r_to.position.x + r_to.size.x * 0.5, r_to.position.y)
				if is_active:
					draw_line(start_pt, end_pt, glow_col, 8.5, true)
				draw_line(start_pt, end_pt, col, width, true)
			else:
				start_pt = Vector2(r_from.position.x + r_from.size.x, r_from.position.y + r_from.size.y * 0.5)
				end_pt = Vector2(r_to.position.x, r_to.position.y + r_to.size.y * 0.5)
				var mid_x = start_pt.x + max(24.0, (end_pt.x - start_pt.x) * 0.5)
				var p1 = Vector2(mid_x, start_pt.y)
				var p2 = Vector2(mid_x, end_pt.y)
				if is_active:
					draw_line(start_pt, p1, glow_col, 8.5, true)
					draw_line(p1, p2, glow_col, 8.5, true)
					draw_line(p2, end_pt, glow_col, 8.5, true)
				draw_line(start_pt, p1, col, width, true)
				draw_line(p1, p2, col, width, true)
				draw_line(p2, end_pt, col, width, true)

			var dir = Vector2(0.0, 1.0) if side == "left" else Vector2(1.0, 0.0)
			var perp = Vector2(-dir.y, dir.x)
			var arrow_sz = 7.0 if is_active else 5.0
			var a1 = end_pt - dir * arrow_sz + perp * (arrow_sz * 0.6)
			var a2 = end_pt - dir * arrow_sz - perp * (arrow_sz * 0.6)
			draw_colored_polygon(PoolVector2Array([end_pt, a1, a2]), col)
			if is_active:
				draw_circle(start_pt, 3.8, col)

var _edges_layer = null

func _ready() -> void:
	visible = false
	pause_mode = Node.PAUSE_MODE_PROCESS
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_fonts()
	_build_ui()
	_enforce_input_ready(self)
	refresh_tree()

func _build_fonts() -> void:
	var russo = load("res://assets/fonts/Russo_One.ttf")
	var games = load("res://assets/fonts/Games.ttf")

	_title_font = DynamicFont.new()
	_title_font.size = 15
	_title_font.use_filter = true
	if russo:
		_title_font.font_data = russo
	elif games:
		_title_font.font_data = games

	_ui_font = DynamicFont.new()
	_ui_font.size = 12
	_ui_font.use_filter = true
	if russo:
		_ui_font.font_data = russo
	elif games:
		_ui_font.font_data = games

	_small_font = DynamicFont.new()
	_small_font.size = 11
	_small_font.use_filter = true
	if russo:
		_small_font.font_data = russo
	elif games:
		_small_font.font_data = games

func _make_box_style(bg_col: Color, border_col: Color, border_w: int = 1, radius: int = 5, pad_h: float = 8.0, pad_v: float = 5.0) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

func _style_button(btn: Button, accent: Color = Color(0.22, 0.56, 0.86, 0.95), compact: bool = false) -> void:
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.pause_mode = Node.PAUSE_MODE_PROCESS
	var pad_h = 7.0 if compact else 10.0
	var pad_v = 3.0 if compact else 5.0
	btn.add_font_override("font", _small_font if compact else _ui_font)
	btn.add_color_override("font_color", Color(0.95, 0.97, 1.0))
	btn.add_color_override("font_color_hover", Color(1.0, 1.0, 1.0))
	btn.add_color_override("font_color_pressed", Color(1.0, 0.96, 0.72))
	var normal_bg = Color(accent.r * 0.24, accent.g * 0.24, accent.b * 0.28, 0.96)
	var hover_bg = Color(accent.r * 0.38, accent.g * 0.38, accent.b * 0.44, 1.0)
	var press_bg = Color(accent.r * 0.52, accent.g * 0.52, accent.b * 0.58, 1.0)
	btn.add_stylebox_override("normal", _make_box_style(normal_bg, accent, 1, 4, pad_h, pad_v))
	btn.add_stylebox_override("hover", _make_box_style(hover_bg, Color(1.0, 1.0, 1.0, 0.95), 2, 4, pad_h, pad_v))
	btn.add_stylebox_override("pressed", _make_box_style(press_bg, COLOR_EDGE_GOLD, 2, 4, pad_h, pad_v))
	btn.add_stylebox_override("focus", _make_box_style(hover_bg, COLOR_EDGE_GOLD, 2, 4, pad_h, pad_v))

func _make_label(txt: String, col: Color = Color(0.92, 0.95, 1.0), font_res = null) -> Label:
	var lbl = Label.new()
	lbl.text = txt
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_color_override("font_color", col)
	if font_res != null:
		lbl.add_font_override("font", font_res)
	elif _ui_font != null:
		lbl.add_font_override("font", _ui_font)
	return lbl

func _enforce_input_ready(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	node.pause_mode = Node.PAUSE_MODE_PROCESS
	if node is BaseButton or node is LineEdit or node is OptionButton or node is TabContainer or node is TextEdit:
		node.mouse_filter = Control.MOUSE_FILTER_STOP
	elif node is ScrollContainer:
		node.mouse_filter = Control.MOUSE_FILTER_PASS
	elif node == self or node.name == "AdminBG":
		if node is Control:
			node.mouse_filter = Control.MOUSE_FILTER_STOP
	elif node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE

	for child in node.get_children():
		_enforce_input_ready(child)

func _set_feedback(msg: String, is_ok: bool = true) -> void:
	if action_feedback_label:
		var prefix = "[OK] " if is_ok else "[AVISO] "
		action_feedback_label.text = prefix + msg
		action_feedback_label.add_color_override("font_color", COLOR_ENDING_GOOD if is_ok else COLOR_ENDING_BAD)

func _build_ui() -> void:
	# 1. Fondo solido oscuro (direct child AdminBG para compatibilidad con tests)
	var bg = ColorRect.new()
	bg.name = "AdminBG"
	bg.anchor_left = 0.0
	bg.anchor_top = 0.0
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.color = BG_SOLID
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	# 2. Cabecera fija superior
	header_panel = PanelContainer.new()
	header_panel.name = "HeaderPanel"
	header_panel.anchor_left = 0.01
	header_panel.anchor_right = 0.99
	header_panel.anchor_top = 0.0
	header_panel.anchor_bottom = 0.0
	header_panel.margin_top = 6.0
	header_panel.margin_bottom = 78.0
	header_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_panel.add_stylebox_override("panel", _make_box_style(PANEL_BG, BORDER_ACCENT, 2, 6, 12.0, 6.0))
	add_child(header_panel)

	var header_vbox = VBoxContainer.new()
	header_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_vbox.add_constant_override("separation", 4)
	header_panel.add_child(header_vbox)

	# Fila 1 cabecera: Titulo + botones fijos
	var top_row = HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_constant_override("separation", 8)
	header_vbox.add_child(top_row)

	title_label = _make_label("CONSOLA ADMIN F12 - GEKITOTSU TURF PITCH (MODO DIRECTOR)", COLOR_EDGE_GOLD, _title_font)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.clip_text = true
	top_row.add_child(title_label)

	var save_btn = Button.new()
	save_btn.name = "BtnHeaderSave"
	save_btn.text = "Guardar"
	_style_button(save_btn, COLOR_ENDING_GOOD, true)
	save_btn.connect("pressed", self, "_on_action_pressed", ["save"])
	top_row.add_child(save_btn)

	var reset_btn = Button.new()
	reset_btn.name = "BtnHeaderReset"
	reset_btn.text = "Reiniciar Temp."
	_style_button(reset_btn, COLOR_ENDING_BAD, true)
	reset_btn.connect("pressed", self, "_on_action_pressed", ["reset"])
	top_row.add_child(reset_btn)

	var close_btn = Button.new()
	close_btn.name = "BtnHeaderClose"
	close_btn.text = "Cerrar (F12)"
	_style_button(close_btn, COLOR_LEAGUE, true)
	close_btn.connect("pressed", self, "_on_action_pressed", ["close"])
	top_row.add_child(close_btn)

	# Fila 2 cabecera: Resumen en una linea + leyenda de ramas
	var sub_row = HBoxContainer.new()
	sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_row.add_constant_override("separation", 12)
	header_vbox.add_child(sub_row)

	info_label = _make_label("Fase: LEAGUE | J1/8 | Pts: 0 | G+A: 0 | Final proyectado: -", Color(0.86, 0.94, 1.0), _small_font)
	info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_label.clip_text = true
	sub_row.add_child(info_label)

	branch_legend_label = _make_label("Hijos Izquierdos: Eje Principal (J1..J8 -> Golden Boy) | Hijos Derechos: Desvios y Finales DeSiGNAR", Color(0.68, 0.80, 0.94), _small_font)
	branch_legend_label.align = Label.ALIGN_RIGHT
	branch_legend_label.clip_text = true
	branch_legend_label.rect_min_size = Vector2(360, 0)
	sub_row.add_child(branch_legend_label)

	# 3. Contenedor de 3 Pestanas
	tab_container = TabContainer.new()
	tab_container.name = "AdminTabs"
	tab_container.anchor_left = 0.01
	tab_container.anchor_right = 0.99
	tab_container.anchor_top = 0.0
	tab_container.anchor_bottom = 1.0
	tab_container.margin_top = 84.0
	tab_container.margin_bottom = -38.0
	tab_container.tab_align = TabContainer.ALIGN_LEFT
	tab_container.add_font_override("font", _ui_font)
	tab_container.add_color_override("font_color_fg", COLOR_EDGE_GOLD)
	tab_container.add_color_override("font_color_bg", Color(0.70, 0.76, 0.86))
	tab_container.add_stylebox_override("panel", _make_box_style(PANEL_BG, BORDER_SUBTLE, 1, 6, 8.0, 8.0))
	tab_container.add_stylebox_override("tab_fg", _make_box_style(Color(0.12, 0.22, 0.36, 1.0), BORDER_ACCENT, 2, 4, 14.0, 5.0))
	tab_container.add_stylebox_override("tab_bg", _make_box_style(Color(0.06, 0.08, 0.13, 0.95), BORDER_SUBTLE, 1, 4, 12.0, 5.0))
	add_child(tab_container)

	_build_tab1_story_tree()
	_build_tab2_scenes_and_live()
	_build_tab3_profile_and_system()

	# 4. Barra inferior de confirmacion visible (ActionFeedbackLabel)
	var fb_panel = PanelContainer.new()
	fb_panel.name = "FeedbackPanel"
	fb_panel.anchor_left = 0.01
	fb_panel.anchor_right = 0.99
	fb_panel.anchor_top = 1.0
	fb_panel.anchor_bottom = 1.0
	fb_panel.margin_top = -34.0
	fb_panel.margin_bottom = -4.0
	fb_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fb_panel.add_stylebox_override("panel", _make_box_style(SUBPANEL_BG, BORDER_ACCENT, 1, 4, 10.0, 4.0))
	add_child(fb_panel)

	action_feedback_label = _make_label("[OK] Consola Admin F12 lista. Pulsa cualquier boton para ejecutar y sincronizar.", COLOR_ENDING_GOOD, _small_font)
	action_feedback_label.name = "ActionFeedbackLabel"
	action_feedback_label.clip_text = true
	fb_panel.add_child(action_feedback_label)

# ==============================================================================
# PESTANA 1 — ARBOL BINARIO DeSiGNAR, STATS Y PRESETS
# ==============================================================================

func _build_tab1_story_tree() -> void:
	var tab1 = Control.new()
	tab1.name = "1. Arbol DeSiGNAR & Stats"
	tab1.anchor_right = 1.0
	tab1.anchor_bottom = 1.0
	tab1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_container.add_child(tab1)

	# Panel superior de barras rapidas (Stats + Presets)
	var controls_panel = PanelContainer.new()
	controls_panel.name = "QuickBarsPanel"
	controls_panel.anchor_left = 0.0
	controls_panel.anchor_right = 1.0
	controls_panel.anchor_top = 0.0
	controls_panel.anchor_bottom = 0.0
	controls_panel.margin_top = 2.0
	controls_panel.margin_bottom = 120.0
	controls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_panel.add_stylebox_override("panel", _make_box_style(SUBPANEL_BG, BORDER_SUBTLE, 1, 5, 8.0, 5.0))
	tab1.add_child(controls_panel)

	var bars_vbox = VBoxContainer.new()
	bars_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars_vbox.add_constant_override("separation", 4)
	controls_panel.add_child(bars_vbox)

	# Fila A: Edicion rapida de stats (subir y bajar)
	var stat_row1 = HBoxContainer.new()
	stat_row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stat_row1.add_constant_override("separation", 4)
	bars_vbox.add_child(stat_row1)

	stat_row1.add_child(_make_label("STATS:", COLOR_LEAGUE, _small_font))
	var quick_stats_a = [
		["BtnStatCombPlus", "+15 Comb", "combat", 15, COLOR_ENDING_BAD],
		["BtnStatCombMinus", "-15 Comb", "combat", -15, COLOR_ENDING_BAD],
		["BtnStatDiscPlus", "+15 Disc", "discipline", 15, COLOR_LEAGUE],
		["BtnStatDiscMinus", "-15 Disc", "discipline", -15, COLOR_LEAGUE],
		["BtnStatRepPlus", "+15 Rep", "reputation", 15, COLOR_ENDING_ALT],
		["BtnStatRepMinus", "-15 Rep", "reputation", -15, COLOR_ENDING_ALT],
		["BtnStatMoneyPlus", "+$500", "money", 500, COLOR_EDGE_GOLD],
		["BtnStatMoneyMinus", "-$500", "money", -500, COLOR_EDGE_GOLD],
		["BtnStatReset", "Reset Stats", "reset_stats", 0, Color(0.65, 0.70, 0.78)]
	]
	for item in quick_stats_a:
		var b = Button.new()
		b.name = item[0]
		b.text = item[1]
		_style_button(b, item[4], true)
		b.connect("pressed", self, "adjust_stat_and_rebalance", [item[2], item[3]])
		stat_row1.add_child(b)

	# Fila B: Goles, Asistencias, Puntos de Liga y Tarjetas Rojas
	var stat_row2 = HBoxContainer.new()
	stat_row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stat_row2.add_constant_override("separation", 4)
	bars_vbox.add_child(stat_row2)

	stat_row2.add_child(_make_label("LIGA/G+A:", COLOR_ENDING_GOOD, _small_font))
	var quick_stats_b = [
		["BtnStatGoalPlus", "+1 Gol", "goals", 1, COLOR_ENDING_GOOD],
		["BtnStatGoalMinus", "-1 Gol", "goals", -1, COLOR_ENDING_GOOD],
		["BtnStatAstPlus", "+1 Asist.", "assists", 1, COLOR_ENDING_GOOD],
		["BtnStatAstMinus", "-1 Asist.", "assists", -1, COLOR_ENDING_GOOD],
		["BtnStatWinPlus", "+3 Pts (Vic)", "league_win", 1, COLOR_EDGE_GOLD],
		["BtnStatDrawPlus", "+1 Pt (Emp)", "league_draw", 1, COLOR_BRANCH],
		["BtnStatRedPlus", "+1 Roja", "red_cards", 1, COLOR_ENDING_BAD],
		["BtnStatRedMinus", "-1 Roja", "red_cards", -1, COLOR_ENDING_BAD]
	]
	for item in quick_stats_b:
		var b = Button.new()
		b.name = item[0]
		b.text = item[1]
		_style_button(b, item[4], true)
		b.connect("pressed", self, "adjust_stat_and_rebalance", [item[2], item[3]])
		stat_row2.add_child(b)

	# Fila C: Presets de 1 clic (Demo instantanea)
	var preset_row = HBoxContainer.new()
	preset_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preset_row.add_constant_override("separation", 4)
	bars_vbox.add_child(preset_row)

	preset_row.add_child(_make_label("PRESETS:", COLOR_EDGE_GOLD, _small_font))
	var presets = [
		["BtnPresetGoldenBoy", "Golden Boy", "GOLDEN_BOY_CHAMPION", COLOR_ENDING_SUPREME],
		["BtnPresetChampion", "Campeon Liga", "LEAGUE_CHAMPION", COLOR_ENDING_GOOD],
		["BtnPresetRunnerUp", "Subcampeon", "PRO_RUNNER_UP", COLOR_LEAGUE],
		["BtnPresetReleased", "Descartado", "RELEASED_BAD", COLOR_ENDING_BAD],
		["BtnPresetFighterJ4", "Peleador J4", "PRO_FIGHTER_EARLY", COLOR_ENDING_ALT],
		["BtnPresetFighterJ8", "Peleador J8", "PRO_FIGHTER_J8", COLOR_ENDING_ALT],
		["BtnPresetExpelled", "Expulsion", "EXPELLED_EARLY", COLOR_ENDING_BAD],
		["BtnPresetHospital", "Hospital", "HOSPITAL_DREAM_BAD", COLOR_ENDING_BAD]
	]
	for p in presets:
		var pb = Button.new()
		pb.name = p[0]
		pb.text = p[1]
		_style_button(pb, p[3], true)
		pb.connect("pressed", self, "apply_preset", [p[2]])
		preset_row.add_child(pb)

	# Lienzo visual del Arbol Binario (margin_top = 126 >= header_panel.margin_bottom = 78)
	scroll_container = ScrollContainer.new()
	scroll_container.name = "TreeScrollContainer"
	scroll_container.anchor_left = 0.0
	scroll_container.anchor_right = 1.0
	scroll_container.anchor_top = 0.0
	scroll_container.anchor_bottom = 1.0
	scroll_container.margin_top = 126.0
	scroll_container.margin_bottom = -80.0
	scroll_container.scroll_horizontal_enabled = true
	scroll_container.scroll_vertical_enabled = true
	scroll_container.mouse_filter = Control.MOUSE_FILTER_PASS
	tab1.add_child(scroll_container)

	tree_canvas = Control.new()
	tree_canvas.name = "TreeCanvas"
	tree_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll_container.add_child(tree_canvas)

	_edges_layer = TreeEdgesLayer.new()
	_edges_layer.name = "TreeEdgesLayer"
	_edges_layer.anchor_right = 1.0
	_edges_layer.anchor_bottom = 1.0
	_edges_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tree_canvas.add_child(_edges_layer)

	# Inspector inferior del nodo seleccionado
	var insp_panel = PanelContainer.new()
	insp_panel.name = "NodeInspectorPanel"
	insp_panel.anchor_left = 0.0
	insp_panel.anchor_right = 1.0
	insp_panel.anchor_top = 1.0
	insp_panel.anchor_bottom = 1.0
	insp_panel.margin_top = -74.0
	insp_panel.margin_bottom = -2.0
	insp_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	insp_panel.add_stylebox_override("panel", _make_box_style(SUBPANEL_BG, BORDER_ACCENT, 2, 5, 10.0, 6.0))
	tab1.add_child(insp_panel)

	var insp_hbox = HBoxContainer.new()
	insp_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	insp_hbox.add_constant_override("separation", 12)
	insp_panel.add_child(insp_hbox)

	var insp_left = VBoxContainer.new()
	insp_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	insp_left.add_constant_override("separation", 3)
	insp_hbox.add_child(insp_left)

	var insp_head = HBoxContainer.new()
	insp_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	insp_head.add_constant_override("separation", 10)
	insp_left.add_child(insp_head)

	inspector_title_lbl = _make_label("Nodo seleccionado: Jornada 1", COLOR_EDGE_GOLD, _ui_font)
	inspector_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector_title_lbl.clip_text = true
	insp_head.add_child(inspector_title_lbl)

	inspector_status_lbl = _make_label("[CUMPLIDO]", COLOR_ENDING_GOOD, _ui_font)
	insp_head.add_child(inspector_status_lbl)

	inspector_req_lbl = _make_label("Requisitos: Selecciona cualquier tarjeta del arbol para inspeccionar y saltar.", Color(0.84, 0.90, 0.98), _small_font)
	inspector_req_lbl.clip_text = true
	insp_left.add_child(inspector_req_lbl)

	var insp_btns = HBoxContainer.new()
	insp_btns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	insp_btns.add_constant_override("separation", 8)
	insp_hbox.add_child(insp_btns)

	inspector_jump_keep_btn = Button.new()
	inspector_jump_keep_btn.name = "BtnInspectorJumpKeep"
	inspector_jump_keep_btn.text = "SALTAR (mantener stats)"
	inspector_jump_keep_btn.rect_min_size = Vector2(180, 38)
	_style_button(inspector_jump_keep_btn, COLOR_LEAGUE, false)
	inspector_jump_keep_btn.connect("pressed", self, "_on_inspector_jump_keep")
	insp_btns.add_child(inspector_jump_keep_btn)

	inspector_jump_fulfill_btn = Button.new()
	inspector_jump_fulfill_btn.name = "BtnInspectorJumpFulfill"
	inspector_jump_fulfill_btn.text = "SALTAR + CUMPLIR"
	inspector_jump_fulfill_btn.rect_min_size = Vector2(165, 38)
	_style_button(inspector_jump_fulfill_btn, COLOR_ENDING_GOOD, false)
	inspector_jump_fulfill_btn.connect("pressed", self, "_on_inspector_jump_fulfill")
	insp_btns.add_child(inspector_jump_fulfill_btn)

# ==============================================================================
# PESTANA 2 — ESCENAS, PARTIDO 11v11 Y PELEA EN VIVO
# ==============================================================================

func _build_tab2_scenes_and_live() -> void:
	var tab2 = VBoxContainer.new()
	tab2.name = "2. Escenas, Partido & Pelea"
	tab2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab2.add_constant_override("separation", 8)
	tab_container.add_child(tab2)

	# Estado actual de la escena
	var status_panel = PanelContainer.new()
	status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_panel.add_stylebox_override("panel", _make_box_style(SUBPANEL_BG, BORDER_ACCENT, 1, 5, 10.0, 6.0))
	tab2.add_child(status_panel)

	live_scene_status_lbl = _make_label("Escena activa: - | Pausa: NO", COLOR_EDGE_GOLD, _ui_font)
	status_panel.add_child(live_scene_status_lbl)

	# Seccion A: Lanzador Directo de Escenas
	var launcher_panel = PanelContainer.new()
	launcher_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	launcher_panel.add_stylebox_override("panel", _make_box_style(SUBPANEL_BG, BORDER_SUBTLE, 1, 5, 10.0, 8.0))
	tab2.add_child(launcher_panel)

	var l_vbox = VBoxContainer.new()
	l_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l_vbox.add_constant_override("separation", 6)
	launcher_panel.add_child(l_vbox)
	l_vbox.add_child(_make_label("LANZADOR DIRECTO DE ESCENAS (1 CLIC)", COLOR_LEAGUE, _ui_font))

	var l_grid = GridContainer.new()
	l_grid.columns = 3
	l_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l_grid.add_constant_override("hseparation", 8)
	l_grid.add_constant_override("vseparation", 8)
	l_vbox.add_child(l_grid)

	var scene_btns = [
		["BtnLaunchTitle", "Pantalla de Titulo", "title", COLOR_LEAGUE],
		["BtnLaunchMain", "Hub Narrativo (MainGame)", "main", COLOR_ENDING_GOOD],
		["BtnLaunchMatch", "Partido Oficial 11v11", "match", COLOR_EDGE_GOLD],
		["BtnLaunchTraining", "Entrenamiento Futbol", "training", COLOR_LEAGUE],
		["BtnLaunchFightAlley", "Pelea Callejera (Callejon)", "fight_alley", COLOR_ENDING_BAD],
		["BtnLaunchFightRing", "Pelea Final (Ring)", "fight_ring", COLOR_ENDING_ALT]
	]
	for sb in scene_btns:
		var btn = Button.new()
		btn.name = sb[0]
		btn.text = sb[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.rect_min_size = Vector2(0, 36)
		_style_button(btn, sb[3], false)
		btn.connect("pressed", self, "_on_launch_scene_pressed", [sb[2]])
		l_grid.add_child(btn)

	# Seccion B: Controles en vivo de Partido 11v11
	var match_panel = PanelContainer.new()
	match_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match_panel.add_stylebox_override("panel", _make_box_style(SUBPANEL_BG, BORDER_SUBTLE, 1, 5, 10.0, 8.0))
	tab2.add_child(match_panel)

	var m_vbox = VBoxContainer.new()
	m_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m_vbox.add_constant_override("separation", 6)
	match_panel.add_child(m_vbox)
	m_vbox.add_child(_make_label("CONTROLES EN VIVO — PARTIDO 11v11 (FootballPitch)", COLOR_ENDING_GOOD, _ui_font))

	var m_grid = GridContainer.new()
	m_grid.columns = 5
	m_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m_grid.add_constant_override("hseparation", 6)
	m_grid.add_constant_override("vseparation", 6)
	m_vbox.add_child(m_grid)

	var match_actions = [
		["BtnMatchGoalPlayer", "+1 Gol Cantera", "pitch_goal_player", COLOR_ENDING_GOOD],
		["BtnMatchGoalRival", "+1 Gol Rival", "pitch_goal_rival", COLOR_ENDING_BAD],
		["BtnMatchMaxFury", "Furia 100%", "pitch_max_fury", COLOR_EDGE_GOLD],
		["BtnMatchMaxStamina", "Energia 100%", "pitch_max_stamina", COLOR_LEAGUE],
		["BtnMatchMin85", "Saltar Min 85", "pitch_min_85", COLOR_BRANCH],
		["BtnMatchFreezeAI", "Frenar / Activar IA", "pitch_toggle_ai", COLOR_LEAGUE],
		["BtnMatchTriggerDuel", "Lanzar Duelo 1v1", "pitch_trigger_duel", COLOR_ENDING_BAD],
		["BtnMatchWin", "Ganar Partido", "pitch_win", COLOR_ENDING_GOOD],
		["BtnMatchLose", "Perder Partido", "pitch_lose", COLOR_ENDING_BAD],
		["BtnMatchTogglePause", "Pausa / Reanudar", "toggle_pause", Color(0.70, 0.78, 0.90)]
	]
	for ma in match_actions:
		var btn = Button.new()
		btn.name = ma[0]
		btn.text = ma[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.rect_min_size = Vector2(0, 34)
		_style_button(btn, ma[3], true)
		btn.connect("pressed", self, "_on_live_action_pressed", [ma[2]])
		m_grid.add_child(btn)
		if ma[0] == "BtnMatchFreezeAI":
			ai_freeze_btn = btn

	# Seccion C: Controles en vivo de Pelea (FightArena)
	var fight_panel = PanelContainer.new()
	fight_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fight_panel.add_stylebox_override("panel", _make_box_style(SUBPANEL_BG, BORDER_SUBTLE, 1, 5, 10.0, 8.0))
	tab2.add_child(fight_panel)

	var f_vbox = VBoxContainer.new()
	f_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f_vbox.add_constant_override("separation", 6)
	fight_panel.add_child(f_vbox)
	f_vbox.add_child(_make_label("CONTROLES EN VIVO — PELEA CALLEJERA (FightArena)", COLOR_ENDING_BAD, _ui_font))

	var f_grid = GridContainer.new()
	f_grid.columns = 3
	f_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f_grid.add_constant_override("hseparation", 6)
	f_grid.add_constant_override("vseparation", 6)
	f_vbox.add_child(f_grid)

	var fight_actions = [
		["BtnFightHealPlayer", "Curar Ryu (100% HP)", "fight_heal_player", COLOR_ENDING_GOOD],
		["BtnFightMaxFury", "Furia 100%", "fight_max_fury", COLOR_EDGE_GOLD],
		["BtnFightRival1HP", "Rival a 1 HP", "fight_rival_1hp", COLOR_BRANCH],
		["BtnFightWinKO", "Ganar Pelea (KO)", "fight_ko_rival", COLOR_ENDING_ALT],
		["BtnFightLoseKO", "Perder Pelea (KO)", "fight_ko_player", COLOR_ENDING_BAD],
		["BtnFightHitboxes", "Toggle Hitboxes", "fight_hitboxes", COLOR_LEAGUE]
	]
	for fa in fight_actions:
		var btn = Button.new()
		btn.name = fa[0]
		btn.text = fa[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.rect_min_size = Vector2(0, 34)
		_style_button(btn, fa[3], true)
		btn.connect("pressed", self, "_on_live_action_pressed", [fa[2]])
		f_grid.add_child(btn)

# ==============================================================================
# PESTANA 3 — PERFIL, LIGA & SISTEMA
# ==============================================================================

func _build_tab3_profile_and_system() -> void:
	var tab3 = VBoxContainer.new()
	tab3.name = "3. Perfil, Liga & Sistema"
	tab3.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab3.add_constant_override("separation", 8)
	tab_container.add_child(tab3)

	# Perfil del Canterano
	var prof_panel = PanelContainer.new()
	prof_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prof_panel.add_stylebox_override("panel", _make_box_style(SUBPANEL_BG, BORDER_SUBTLE, 1, 5, 10.0, 6.0))
	tab3.add_child(prof_panel)

	var p_vbox = VBoxContainer.new()
	p_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_vbox.add_constant_override("separation", 6)
	prof_panel.add_child(p_vbox)
	p_vbox.add_child(_make_label("PERFIL DEL CANTERANO Y ACADEMIA", COLOR_LEAGUE, _ui_font))

	var name_row = HBoxContainer.new()
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_constant_override("separation", 8)
	p_vbox.add_child(name_row)

	name_row.add_child(_make_label("Nombre:", Color(0.86, 0.92, 1.0), _small_font))
	profile_name_edit = LineEdit.new()
	profile_name_edit.name = "ProfileNameEdit"
	profile_name_edit.rect_min_size = Vector2(220, 30)
	profile_name_edit.text = "Ryu"
	profile_name_edit.add_font_override("font", _ui_font)
	profile_name_edit.add_stylebox_override("normal", _make_box_style(Color(0.04, 0.06, 0.10, 1.0), BORDER_ACCENT, 1, 4, 8.0, 4.0))
	name_row.add_child(profile_name_edit)

	var apply_name_btn = Button.new()
	apply_name_btn.name = "BtnProfileApplyName"
	apply_name_btn.text = "Aplicar Nombre"
	_style_button(apply_name_btn, COLOR_ENDING_GOOD, true)
	apply_name_btn.connect("pressed", self, "_on_apply_player_name")
	name_row.add_child(apply_name_btn)

	profile_academy_lbl = _make_label("Academia actual: Estudiantes de Merida", COLOR_EDGE_GOLD, _small_font)
	profile_academy_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(profile_academy_lbl)

	var acad_row = HBoxContainer.new()
	acad_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	acad_row.add_constant_override("separation", 6)
	p_vbox.add_child(acad_row)
	acad_row.add_child(_make_label("Cambiar Club:", Color(0.86, 0.92, 1.0), _small_font))
	for i in range(ACADEMIES.size()):
		var acad = ACADEMIES[i]
		var ab = Button.new()
		ab.name = "BtnAcademy_%d" % i
		ab.text = acad
		_style_button(ab, COLOR_LEAGUE, true)
		ab.connect("pressed", self, "_on_set_academy", [acad])
		acad_row.add_child(ab)

	# Control de Temporada y Sanciones
	var league_panel = PanelContainer.new()
	league_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	league_panel.add_stylebox_override("panel", _make_box_style(SUBPANEL_BG, BORDER_SUBTLE, 1, 5, 10.0, 6.0))
	tab3.add_child(league_panel)

	var lg_vbox = VBoxContainer.new()
	lg_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lg_vbox.add_constant_override("separation", 6)
	league_panel.add_child(lg_vbox)
	lg_vbox.add_child(_make_label("TEMPORADA DE LIGA (8 JORNADAS) Y SANCIONES", COLOR_EDGE_GOLD, _ui_font))

	var md_row = HBoxContainer.new()
	md_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	md_row.add_constant_override("separation", 5)
	lg_vbox.add_child(md_row)
	md_row.add_child(_make_label("Ir a Jornada:", Color(0.86, 0.92, 1.0), _small_font))
	for md in range(1, 9):
		var mb = Button.new()
		mb.name = "BtnJumpJ%d" % md
		mb.text = "J%d" % md
		_style_button(mb, COLOR_LEAGUE, true)
		mb.connect("pressed", self, "_jump_to_target", ["LEAGUE_J%d" % md, false])
		md_row.add_child(mb)

	var sanc_row = HBoxContainer.new()
	sanc_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sanc_row.add_constant_override("separation", 6)
	lg_vbox.add_child(sanc_row)

	suspension_toggle_btn = Button.new()
	suspension_toggle_btn.name = "BtnToggleSuspension"
	suspension_toggle_btn.text = "Suspension: NO"
	_style_button(suspension_toggle_btn, COLOR_BRANCH, true)
	suspension_toggle_btn.connect("pressed", self, "_on_toggle_suspension")
	sanc_row.add_child(suspension_toggle_btn)

	var clear_reds_btn = Button.new()
	clear_reds_btn.name = "BtnClearReds"
	clear_reds_btn.text = "Limpiar Rojas"
	_style_button(clear_reds_btn, COLOR_ENDING_GOOD, true)
	clear_reds_btn.connect("pressed", self, "_on_clear_red_cards")
	sanc_row.add_child(clear_reds_btn)

	var sim_win_btn = Button.new()
	sim_win_btn.name = "BtnSimWin"
	sim_win_btn.text = "Simular Victoria (+3 Pts)"
	_style_button(sim_win_btn, COLOR_ENDING_GOOD, true)
	sim_win_btn.connect("pressed", self, "_on_simulate_matchday", ["win"])
	sanc_row.add_child(sim_win_btn)

	var sim_draw_btn = Button.new()
	sim_draw_btn.name = "BtnSimDraw"
	sim_draw_btn.text = "Simular Empate (+1 Pt)"
	_style_button(sim_draw_btn, COLOR_BRANCH, true)
	sim_draw_btn.connect("pressed", self, "_on_simulate_matchday", ["draw"])
	sanc_row.add_child(sim_draw_btn)

	var sim_loss_btn = Button.new()
	sim_loss_btn.name = "BtnSimLoss"
	sim_loss_btn.text = "Simular Derrota (0 Pts)"
	_style_button(sim_loss_btn, COLOR_ENDING_BAD, true)
	sim_loss_btn.connect("pressed", self, "_on_simulate_matchday", ["loss"])
	sanc_row.add_child(sim_loss_btn)

	# Controles, Guardado y Diagnostico JSON
	var sys_panel = PanelContainer.new()
	sys_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sys_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sys_panel.add_stylebox_override("panel", _make_box_style(SUBPANEL_BG, BORDER_SUBTLE, 1, 5, 10.0, 6.0))
	tab3.add_child(sys_panel)

	var sys_vbox = VBoxContainer.new()
	sys_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sys_vbox.add_constant_override("separation", 6)
	sys_panel.add_child(sys_vbox)

	var sys_row = HBoxContainer.new()
	sys_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sys_row.add_constant_override("separation", 6)
	sys_vbox.add_child(sys_row)

	var scheme_btn = Button.new()
	scheme_btn.name = "BtnToggleControlScheme"
	scheme_btn.text = "Alternar Controles (FIFA / PES)"
	_style_button(scheme_btn, COLOR_LEAGUE, true)
	scheme_btn.connect("pressed", self, "_on_toggle_control_scheme")
	sys_row.add_child(scheme_btn)

	var fs_btn = Button.new()
	fs_btn.name = "BtnToggleFullscreen"
	fs_btn.text = "Pantalla Completa"
	_style_button(fs_btn, COLOR_ENDING_ALT, true)
	fs_btn.connect("pressed", self, "_on_toggle_fullscreen")
	sys_row.add_child(fs_btn)

	var reload_btn = Button.new()
	reload_btn.name = "BtnReloadSave"
	reload_btn.text = "Recargar Guardado"
	_style_button(reload_btn, COLOR_ENDING_GOOD, true)
	reload_btn.connect("pressed", self, "_on_reload_save")
	sys_row.add_child(reload_btn)

	var del_btn = Button.new()
	del_btn.name = "BtnDeleteSave"
	del_btn.text = "Borrar Guardado"
	_style_button(del_btn, COLOR_ENDING_BAD, true)
	del_btn.connect("pressed", self, "_on_delete_save")
	sys_row.add_child(del_btn)

	var json_btn = Button.new()
	json_btn.name = "BtnRefreshJSON"
	json_btn.text = "Refrescar JSON"
	_style_button(json_btn, COLOR_EDGE_GOLD, true)
	json_btn.connect("pressed", self, "_on_refresh_json")
	sys_row.add_child(json_btn)

	scheme_status_lbl = _make_label("Esquema: Clasico (FIFA) | Flechas + Mando PS4/PS5 (Sin WASD)", Color(0.82, 0.90, 1.0), _small_font)
	sys_vbox.add_child(scheme_status_lbl)

	json_debug_box = TextEdit.new()
	json_debug_box.name = "JsonDebugBox"
	json_debug_box.readonly = true
	json_debug_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	json_debug_box.rect_min_size = Vector2(0, 96)
	json_debug_box.add_font_override("font", _small_font)
	json_debug_box.add_color_override("font_color", Color(0.76, 0.94, 0.84))
	json_debug_box.add_stylebox_override("normal", _make_box_style(Color(0.03, 0.05, 0.08, 1.0), BORDER_SUBTLE, 1, 4, 8.0, 6.0))
	sys_vbox.add_child(json_debug_box)

# ==============================================================================
# ENTRADA GLOBAL (F12 Y ESC / ui_cancel)
# ==============================================================================

func _input(event) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_F12:
		visible = not visible
		if visible:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			var p = get_parent()
			if p and p is CanvasLayer:
				p.layer = 100
				p.pause_mode = Node.PAUSE_MODE_PROCESS
			refresh_tree()
			_enforce_input_ready(self)
			_set_feedback("Consola Admin F12 abierta.", true)
		_notify_hud_visibility()
		if get_tree():
			get_tree().set_input_as_handled()
		return

	if visible:
		var is_cancel = event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE)
		if is_cancel:
			visible = false
			_notify_hud_visibility()
			if get_tree():
				get_tree().set_input_as_handled()

func _notify_hud_visibility() -> void:
	var hud = get_node_or_null("/root/PlayerStatsHUD")
	if hud and hud.has_method("refresh_stats"):
		hud.refresh_stats()

# ==============================================================================
# LOCALIZADORES DE ESCENA ACTIVA (JUEGO Y TESTS HEADLESS)
# ==============================================================================

func _find_active_pitch():
	var tree = get_tree()
	if not tree:
		return null
	if tree.current_scene and is_instance_valid(tree.current_scene):
		if tree.current_scene.is_in_group("football_pitch") or tree.current_scene.get_node_or_null("PitchHUD") != null:
			return tree.current_scene
	var pitches = tree.get_nodes_in_group("football_pitch")
	for p in pitches:
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			return p
	if tree.root:
		for ch in tree.root.get_children():
			if is_instance_valid(ch) and not ch.is_queued_for_deletion() and ch.get_node_or_null("PitchHUD") != null:
				return ch
	return null

func _find_active_fight_arena():
	var tree = get_tree()
	if not tree:
		return null
	if tree.current_scene and is_instance_valid(tree.current_scene):
		if tree.current_scene.has_method("admin_heal_player"):
			return tree.current_scene
	if tree.root:
		for ch in tree.root.get_children():
			if is_instance_valid(ch) and not ch.is_queued_for_deletion() and ch.has_method("admin_heal_player"):
				return ch
			if is_instance_valid(ch) and ch is CanvasLayer:
				for sub in ch.get_children():
					if is_instance_valid(sub) and sub.has_method("admin_heal_player"):
						return sub
	return null

# ==============================================================================
# LECTURA, NORMALIZACION Y SINCRONIZACION TOTAL DE ESTADO
# ==============================================================================

func _get_current_stats() -> Dictionary:
	var gs = get_node_or_null("/root/GameSettings")
	var saved = {}
	if gs:
		if gs.has_method("_read_save_dict"):
			saved = gs._read_save_dict()
		elif gs.has_method("load_progress"):
			saved = gs.load_progress()
	var tree = get_tree()
	var meta_stats = {}
	if tree and tree.root and tree.root.has_meta("gtp_stats"):
		var raw_meta = tree.root.get_meta("gtp_stats")
		if typeof(raw_meta) == TYPE_DICTIONARY:
			meta_stats = raw_meta.duplicate()

	return {
		"discipline": int(meta_stats.get("discipline", saved.get("discipline", 0))),
		"combat": int(meta_stats.get("combat", saved.get("combat", 0))),
		"money": int(meta_stats.get("money", saved.get("money", 0))),
		"reputation": int(meta_stats.get("reputation", saved.get("reputation", 0))),
		"matchday": int(meta_stats.get("matchday", saved.get("matchday", 1))),
		"league_wins": int(meta_stats.get("league_wins", saved.get("league_wins", 0))),
		"league_losses": int(meta_stats.get("league_losses", saved.get("league_losses", 0))),
		"day": int(meta_stats.get("day", saved.get("matchday", 1))),
		"day_action_used_md": int(meta_stats.get("day_action_used_md", saved.get("day_action_used_md", 0)))
	}

func _compute_league_points(stats: Dictionary) -> int:
	var wins = int(stats.get("league_wins", 0))
	var losses = int(stats.get("league_losses", 0))
	var md = int(stats.get("matchday", 1))
	var played = max(wins + losses, min(8, max(0, md - 1)))
	var draws = max(0, played - wins - losses)
	return wins * 3 + draws

func _sync_all_state(stats_override: Dictionary = {}) -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var tree = get_tree()
	var cur_stats = stats_override.duplicate() if not stats_override.empty() else _get_current_stats()

	if tree and tree.root:
		tree.root.set_meta("gtp_stats", cur_stats)

	if gs:
		if gs.has_method("save_progress"):
			gs.save_progress(cur_stats)
		if gs.has_method("rebalance_story_tree"):
			gs.rebalance_story_tree(
				int(cur_stats.get("combat", 0)),
				int(cur_stats.get("discipline", 0)),
				int(cur_stats.get("reputation", 0)),
				int(gs.goals_scored),
				int(gs.assists),
				int(gs.red_cards_total),
				int(cur_stats.get("matchday", 1))
			)

	var sm = _find_story_manager()
	if sm and gs and sm.has_method("rebalance_story_tree"):
		sm.rebalance_story_tree(
			int(cur_stats.get("combat", 0)),
			int(cur_stats.get("discipline", 0)),
			int(cur_stats.get("reputation", 0)),
			int(gs.goals_scored),
			int(gs.assists),
			int(gs.red_cards_total),
			int(cur_stats.get("matchday", 1))
		)

	var stats_hud = get_node_or_null("/root/PlayerStatsHUD")
	if stats_hud and stats_hud.has_method("refresh_stats"):
		stats_hud.refresh_stats()

	var cs = tree.current_scene if tree else null
	if cs and is_instance_valid(cs):
		if cs.has_method("update_ui"):
			cs.update_ui()
	var pitch = _find_active_pitch()
	if pitch and is_instance_valid(pitch):
		var phud = pitch.get_node_or_null("PitchHUD")
		if phud and phud.has_method("_update_clock_and_hud"):
			phud._update_clock_and_hud()
	var arena = _find_active_fight_arena()
	if arena and is_instance_valid(arena) and arena.has_method("_update_labels"):
		arena._update_labels()
	var parent = get_parent()
	if parent and parent != cs and parent.has_method("update_ui"):
		parent.update_ui()

	refresh_tree()

func _find_story_manager():
	var tree = get_tree()
	if tree and tree.current_scene and "story_manager" in tree.current_scene:
		var sm = tree.current_scene.story_manager
		if sm != null and is_instance_valid(sm):
			return sm
	var p = get_parent()
	if p and "story_manager" in p and p.story_manager != null and is_instance_valid(p.story_manager):
		return p.story_manager
	return null

# ==============================================================================
# DIBUJO DEL ARBOL BINARIO DeSiGNAR Y ACTUALIZACION DE LAS 3 PESTANAS
# ==============================================================================

func refresh_tree() -> void:
	if tree_canvas == null or _edges_layer == null:
		return

	var gs = get_node_or_null("/root/GameSettings")
	var stats = _get_current_stats()
	var phase = str(gs.story_phase) if gs else "LEAGUE"
	var end_id = str(gs.ending_id) if gs else ""
	var md = int(stats.get("matchday", 1))
	var disc = int(stats.get("discipline", 0))
	var comb = int(stats.get("combat", 0))
	var rep = int(stats.get("reputation", 0))
	var money = int(stats.get("money", 0))
	var wins = int(stats.get("league_wins", 0))
	var losses = int(stats.get("league_losses", 0))
	var goals = int(gs.goals_scored) if gs else 0
	var assists = int(gs.assists) if gs else 0
	var reds = int(gs.red_cards_total) if gs else 0
	var pts = _compute_league_points(stats)
	var total_ga = goals + assists

	if gs and gs.has_method("rebalance_story_tree"):
		gs.rebalance_story_tree(comb, disc, rep, goals, assists, reds, md)

	var f_score = int(gs.football_score) if gs else 0
	var s_score = int(gs.street_score) if gs else 0
	var delta_val = int(gs.balance_delta) if gs else 0
	var branch_id = str(gs.active_branch_id) if gs else "DUAL_LIFE"
	var branch_name = str(gs.active_branch_name) if gs else "Rama Doble Vida"
	var projected = gs.get_projected_ending(stats) if (gs and gs.has_method("get_projected_ending")) else "RELEASED_BAD"

	if info_label:
		var phase_txt = ("%s (%s)" % [phase, end_id]) if end_id != "" else phase
		info_label.text = "Fase: %s | J%d/8 | Pts: %d (%dV-%dD) | G+A: %d | Disc:%d Comb:%d Rep:%d $%d | F:%d vs C:%d (%+d) | Proyectado: %s" % [
			phase_txt, min(8, md), pts, wins, losses, total_ga, disc, comb, rep, money, f_score, s_score, delta_val, projected
		]

	# Limpiar solo tarjetas previas (mantener _edges_layer en indice 0 DETRAS de las tarjetas)
	for child in tree_canvas.get_children():
		if child != _edges_layer:
			tree_canvas.remove_child(child)
			child.queue_free()
	_edges_layer.edges.clear()
	_node_catalog.clear()

	var is_expelled_path = (projected == "EXPELLED_EARLY") or (md > 1 and (disc <= 0 or reds >= 2))
	var is_j4_offer_path = (not is_expelled_path) and ((branch_id == "STREET_BRAWLER" and comb >= 22) or projected == "PRO_FIGHTER_EARLY")
	var is_j6_ambush_path = (not is_expelled_path) and (not is_j4_offer_path) and ((disc < 10 and branch_id == "STREET_BRAWLER") or projected == "HOSPITAL_DREAM_BAD")
	var reaches_j8 = (not is_expelled_path) and (not is_j4_offer_path) and (not is_j6_ambush_path)
	var is_golden_path = reaches_j8 and (pts >= 19 and total_ga > 11) and projected == "GOLDEN_BOY_CHAMPION"
	var is_post_j8_right = reaches_j8 and (not is_golden_path)
	var is_final_brawl_path = is_post_j8_right and (branch_id == "STREET_BRAWLER" or projected == "PRO_FIGHTER_J8")

	var card_w = 274.0
	var card_h = 68.0
	var col_x0 = 28.0
	var col_x1 = col_x0 + card_w + 88.0
	var col_x2 = col_x1 + card_w + 88.0
	var row_step = 90.0
	var y_cur = 22.0

	# --- EJE PRINCIPAL (HIJOS IZQUIERDOS) ---
	var r_create = _add_tree_node("CREATE_PLAYER", "1. Crear Canterano", "Inicio: nombre del jugador", "CREATE_PLAYER", Vector2(col_x0, y_cur), Vector2(card_w, card_h), COLOR_LEAGUE, true, "Inicio de historia (sin requisitos)", true)
	y_cur += row_step
	var r_prologue = _add_tree_node("PROLOGUE_HIT", "2. Prologo: El Balonazo", "Control y volea en el callejon", "PROLOGUE_HIT", Vector2(col_x0, y_cur), Vector2(card_w, card_h), COLOR_LEAGUE, true, "Completar creacion de canterano", true)
	_add_edge(r_create, r_prologue, "left", true, COLOR_EDGE_GREEN)

	y_cur += row_step
	var r_academy = _add_tree_node("SELECT_ACADEMY", "3. Elegir Cantera", "Merida / Barcelona / Madrid", "SELECT_ACADEMY", Vector2(col_x0, y_cur), Vector2(card_w, card_h), COLOR_LEAGUE, true, "Completar prologo", true)
	_add_edge(r_prologue, r_academy, "left", true, COLOR_EDGE_GREEN)

	var prev_r = r_academy
	var j_rects = {}
	for j in range(1, 9):
		y_cur += row_step
		var nid = "LEAGUE_J%d" % j
		var j_active = true
		if j >= 3 and is_expelled_path:
			j_active = false
		elif j >= 5 and is_j4_offer_path:
			j_active = false
		elif j >= 7 and is_j6_ambush_path:
			j_active = false
		var req_txt = "Temporada regular - Jornada %d de 8 (Disc > 0, Rojas < 2)" % j
		var req_ok = (disc > 0 and reds < 2) or j == 1
		var jr = _add_tree_node(nid, "Jornada %d / 8" % j, "Partido 11v11 + Encrucijada", nid, Vector2(col_x0, y_cur), Vector2(card_w, card_h), COLOR_LEAGUE, j_active, req_txt, req_ok)
		_add_edge(prev_r, jr, "left", j_active, COLOR_EDGE_GREEN if branch_id == "ELITE_FOOTBALL" else COLOR_EDGE_GOLD)
		j_rects[j] = jr
		prev_r = jr

	y_cur += row_step + 8.0
	var gb_ok = (pts >= 19 and total_ga > 11)
	var r_golden = _add_tree_node("GOLDEN_BOY_CHAMPION", "FINAL SUPREMO: Golden Boy", "Pts >= 19 y G+A > 11 (Actual: %d pts, %d G+A)" % [pts, total_ga], "GOLDEN_BOY_CHAMPION", Vector2(col_x0, y_cur), Vector2(card_w, card_h), COLOR_ENDING_SUPREME, is_golden_path, "Requiere: Pts >= 19 Y (Goles + Asistencias) > 11", gb_ok)
	_add_edge(j_rects[8], r_golden, "left", is_golden_path, COLOR_EDGE_GREEN)

	# --- HIJOS DERECHOS (DESVIOS J2..J7) ---
	var exp_ok = (disc <= 0 or reds >= 2)
	var r_exp = _add_tree_node("EXPELLED_EARLY", "FINAL MALO: Expulsion", "Disc <= 0 o Rojas >= 2 (J2..J7)", "EXPELLED_EARLY", Vector2(col_x1, j_rects[2].position.y), Vector2(card_w, card_h), COLOR_ENDING_BAD, is_expelled_path, "Requiere: Disciplina <= 0 O Tarjetas Rojas >= 2", exp_ok)
	_add_edge(j_rects[2], r_exp, "right", is_expelled_path, COLOR_ENDING_BAD)

	var j4_ok = (comb >= 22)
	var r_j4_offer = _add_tree_node("MID_J4_OFFER", "Bifurcacion J4: Oferta Ring", "Promotor clandestino (Comb >= 22)", "MID_J4_OFFER", Vector2(col_x1, j_rects[4].position.y), Vector2(card_w, card_h), COLOR_BRANCH, is_j4_offer_path, "Requiere: Tras J4 (Jornada 5) y Combate >= 22", j4_ok)
	_add_edge(j_rects[4], r_j4_offer, "right", is_j4_offer_path, COLOR_EDGE_GOLD)

	var r_pro_early = _add_tree_node("PRO_FIGHTER_EARLY", "FINAL ALT: Peleador Pro (J4)", "Acepta contrato del ring en J4", "PRO_FIGHTER_EARLY", Vector2(col_x2, j_rects[4].position.y), Vector2(card_w, card_h), COLOR_ENDING_ALT, is_j4_offer_path, "Requiere: Aceptar oferta en MID_J4_OFFER (Comb >= 22)", j4_ok)
	_add_edge(r_j4_offer, r_pro_early, "right", is_j4_offer_path, COLOR_EDGE_GOLD)

	var j6_ok = (disc < 10)
	var r_j6_ambush = _add_tree_node("AMBUSH_J6_BRAWL", "Bifurcacion J6: Emboscada", "Pelea nocturna forzada (Disc < 10)", "AMBUSH_J6_BRAWL", Vector2(col_x1, j_rects[6].position.y), Vector2(card_w, card_h), COLOR_BRANCH, is_j6_ambush_path, "Requiere: Tras J6 (Jornada 7) y Disciplina < 10", j6_ok)
	_add_edge(j_rects[6], r_j6_ambush, "right", is_j6_ambush_path, COLOR_ENDING_BAD)

	var r_hosp_j6 = _add_tree_node("HOSPITAL_J6", "FINAL TRAGICO: Hospital (J6)", "Derrota en la emboscada nocturna", "HOSPITAL_DREAM_BAD", Vector2(col_x2, j_rects[6].position.y), Vector2(card_w, card_h), COLOR_ENDING_BAD, is_j6_ambush_path, "Requiere: Perder combate en AMBUSH_J6_BRAWL", j6_ok)
	_add_edge(r_j6_ambush, r_hosp_j6, "right", is_j6_ambush_path, COLOR_ENDING_BAD)

	# --- POST-J8 (DERECHA DE J8) ---
	var j8_base_y = j_rects[8].position.y
	var r_post_j8 = _add_tree_node("POST_J8_CHOICE", "Decision Final Post-J8", "Cierre de Liga o Pelea Final", "POST_J8_CHOICE", Vector2(col_x1, j8_base_y - 120.0), Vector2(card_w, card_h), COLOR_BRANCH, is_post_j8_right, "Requiere: Completar las 8 Jornadas de Liga", md >= 8)
	_add_edge(j_rects[8], r_post_j8, "right", is_post_j8_right, COLOR_EDGE_GOLD)

	var champ_ok = (pts >= 19)
	var r_champ = _add_tree_node("LEAGUE_CHAMPION", "FINAL BUENO: Campeon Liga", "1er lugar (Pts >= 19, G+A <= 11)", "LEAGUE_CHAMPION", Vector2(col_x2, j8_base_y - 210.0), Vector2(card_w, card_h), COLOR_ENDING_GOOD, projected == "LEAGUE_CHAMPION", "Requiere: Pts >= 19 (1er puesto) con G+A <= 11", champ_ok)
	_add_edge(r_post_j8, r_champ, "right", projected == "LEAGUE_CHAMPION", COLOR_EDGE_GREEN)

	var runner_ok = (pts >= 15 and pts <= 18)
	var r_runner = _add_tree_node("PRO_RUNNER_UP", "FINAL BUENO: Subcampeon", "2do lugar (15..18 Pts) y ascenso", "PRO_RUNNER_UP", Vector2(col_x2, j8_base_y - 120.0), Vector2(card_w, card_h), COLOR_ENDING_GOOD, projected == "PRO_RUNNER_UP", "Requiere: 15 a 18 Puntos al cierre de J8", runner_ok)
	_add_edge(r_post_j8, r_runner, "right", projected == "PRO_RUNNER_UP", COLOR_EDGE_GREEN)

	var rel_ok = (pts < 15)
	var r_rel = _add_tree_node("RELEASED_BAD", "FINAL MALO: Descartado", "3ro o inferior (< 15 Pts)", "RELEASED_BAD", Vector2(col_x2, j8_base_y - 30.0), Vector2(card_w, card_h), COLOR_ENDING_BAD, projected == "RELEASED_BAD", "Requiere: Menos de 15 Puntos al cierre de J8", rel_ok)
	_add_edge(r_post_j8, r_rel, "right", projected == "RELEASED_BAD", COLOR_ENDING_BAD)

	var fb_ok = (comb >= 25 or s_score > f_score)
	var r_fb = _add_tree_node("FINAL_BRAWL", "Pelea Final Clandestina (J8)", "Elegir callejon tras J8 (Comb>=25)", "FINAL_BRAWL", Vector2(col_x1, j8_base_y + 30.0), Vector2(card_w, card_h), COLOR_BRANCH, is_final_brawl_path, "Requiere: Elegir Pelea Final tras J8 (Comb >= 25 o C > F)", fb_ok)
	_add_edge(r_post_j8, r_fb, "left", is_final_brawl_path, COLOR_EDGE_GOLD)

	var r_pro_j8 = _add_tree_node("PRO_FIGHTER_J8", "FINAL ALT: Peleador Pro (J8)", "Gana la pelea final clandestina", "PRO_FIGHTER_J8", Vector2(col_x2, j8_base_y + 60.0), Vector2(card_w, card_h), COLOR_ENDING_ALT, projected == "PRO_FIGHTER_J8", "Requiere: Ganar FINAL_BRAWL (Comb >= 25 o C > F)", fb_ok)
	_add_edge(r_fb, r_pro_j8, "right", projected == "PRO_FIGHTER_J8", COLOR_EDGE_GOLD)

	var r_hosp_j8 = _add_tree_node("HOSPITAL_DREAM_BAD", "FINAL TRAGICO: Hospital (J8)", "Pierde la pelea final (sueno)", "HOSPITAL_DREAM_BAD", Vector2(col_x2, j8_base_y + 150.0), Vector2(card_w, card_h), COLOR_ENDING_BAD, projected == "HOSPITAL_DREAM_BAD" and not is_j6_ambush_path, "Requiere: Perder FINAL_BRAWL", not fb_ok)
	_add_edge(r_fb, r_hosp_j8, "right", projected == "HOSPITAL_DREAM_BAD" and not is_j6_ambush_path, COLOR_ENDING_BAD)

	var canvas_sz = Vector2(col_x2 + card_w + 48.0, max(y_cur + card_h + 100.0, j8_base_y + 240.0))
	tree_canvas.rect_min_size = canvas_sz
	_edges_layer.rect_min_size = canvas_sz
	_edges_layer.rect_size = canvas_sz
	tree_canvas.move_child(_edges_layer, 0)
	_edges_layer.update()

	if not _node_catalog.has(_selected_node_id):
		_selected_node_id = "LEAGUE_J%d" % clamp(md, 1, 8)
	_refresh_inspector()
	_refresh_tab2_and_tab3(stats, branch_name, projected)
	_enforce_input_ready(tree_canvas)

func _add_tree_node(node_id: String, title_txt: String, desc_txt: String, jump_target: String, pos: Vector2, size: Vector2, accent: Color, is_favored: bool, req_txt: String, req_met: bool) -> Rect2:
	var gs = get_node_or_null("/root/GameSettings")
	var phase = str(gs.story_phase) if gs else "LEAGUE"
	var end_id = str(gs.ending_id) if gs else ""
	var stats = _get_current_stats()
	var md = int(stats.get("matchday", 1))

	var is_current = false
	if jump_target == phase and end_id == "":
		is_current = true
	elif jump_target == end_id and phase == "ENDING":
		is_current = true
	elif phase == "LEAGUE" and jump_target == ("LEAGUE_J%d" % clamp(md, 1, 8)):
		is_current = true

	var is_selected = (_selected_node_id == node_id)

	_node_catalog[node_id] = {
		"id": node_id,
		"title": title_txt,
		"desc": desc_txt,
		"target": jump_target,
		"req": req_txt,
		"req_met": req_met,
		"accent": accent
	}

	var card = PanelContainer.new()
	card.name = "Node_" + node_id
	card.rect_position = pos
	card.rect_size = size
	card.rect_min_size = size
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.pause_mode = Node.PAUSE_MODE_PROCESS

	var bg_col = Color(0.08, 0.10, 0.15, 0.90)
	var border_col = Color(0.26, 0.30, 0.38, 0.85)
	var border_w = 1
	if is_selected:
		bg_col = Color(0.14, 0.22, 0.34, 1.0)
		border_col = COLOR_EDGE_GOLD
		border_w = 3
	elif is_current:
		bg_col = Color(0.14, 0.20, 0.28, 0.98)
		border_col = Color(1.0, 1.0, 1.0, 1.0)
		border_w = 2
	elif is_favored:
		bg_col = Color(0.10, 0.14, 0.21, 0.96)
		border_col = accent
		border_w = 2
	card.add_stylebox_override("panel", _make_box_style(bg_col, border_col, border_w, 6, 8.0, 6.0))

	var hbox = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_constant_override("separation", 6)
	card.add_child(hbox)

	var select_btn = Button.new()
	select_btn.name = "Select_" + node_id
	select_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	select_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	select_btn.flat = true
	select_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	select_btn.pause_mode = Node.PAUSE_MODE_PROCESS
	select_btn.connect("pressed", self, "_select_node", [node_id])
	hbox.add_child(select_btn)

	var text_vbox = VBoxContainer.new()
	text_vbox.anchor_right = 1.0
	text_vbox.anchor_bottom = 1.0
	text_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_vbox.add_constant_override("separation", 2)
	select_btn.add_child(text_vbox)

	var prefix = "> " if is_current else ""
	var title_col = Color(1.0, 1.0, 1.0) if (is_current or is_selected) else (accent if is_favored else Color(0.60, 0.64, 0.72))
	var lbl_t = _make_label(prefix + title_txt, title_col, _ui_font)
	lbl_t.clip_text = true
	text_vbox.add_child(lbl_t)

	var desc_col = Color(0.84, 0.90, 0.96) if (is_favored or is_selected or is_current) else Color(0.50, 0.54, 0.62)
	var lbl_d = _make_label(desc_txt, desc_col, _small_font)
	lbl_d.clip_text = true
	text_vbox.add_child(lbl_d)

	var jump_btn = Button.new()
	jump_btn.name = "Jump_" + node_id
	jump_btn.text = "SALTAR"
	jump_btn.rect_min_size = Vector2(72, 34)
	jump_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_button(jump_btn, accent, true)
	jump_btn.connect("pressed", self, "_on_jump_pressed", [jump_target])
	hbox.add_child(jump_btn)

	tree_canvas.add_child(card)
	return Rect2(pos, size)

func _add_edge(from_rect: Rect2, to_rect: Rect2, side: String, is_active: bool, highlight_color: Color) -> void:
	_edges_layer.edges.append({
		"from_rect": from_rect,
		"to_rect": to_rect,
		"side": side,
		"active": is_active,
		"highlight_color": highlight_color
	})

func _select_node(node_id: String) -> void:
	_selected_node_id = node_id
	refresh_tree()
	if _node_catalog.has(node_id):
		_set_feedback("Nodo seleccionado: %s" % str(_node_catalog[node_id]["title"]), true)

func _refresh_inspector() -> void:
	if not _node_catalog.has(_selected_node_id):
		return
	var info = _node_catalog[_selected_node_id]
	if inspector_title_lbl:
		inspector_title_lbl.text = "Nodo: %s  |  Destino: %s" % [info["title"], info["target"]]
	if inspector_req_lbl:
		inspector_req_lbl.text = str(info["req"])
	if inspector_status_lbl:
		var met = bool(info["req_met"])
		inspector_status_lbl.text = "[CUMPLIDO]" if met else "[PENDIENTE]"
		inspector_status_lbl.add_color_override("font_color", COLOR_ENDING_GOOD if met else COLOR_ENDING_BAD)

func _refresh_tab2_and_tab3(stats: Dictionary, branch_name: String, projected: String) -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var tree = get_tree()
	var cs = tree.current_scene if tree else null
	var pitch = _find_active_pitch()
	var arena = _find_active_fight_arena()

	if live_scene_status_lbl:
		var cname = str(cs.name) if (cs and is_instance_valid(cs)) else "Sin escena"
		var paused_txt = "SI" if (tree and tree.paused) else "NO"
		var extra = ""
		if pitch and is_instance_valid(pitch):
			var phud = pitch.get_node_or_null("PitchHUD")
			if phud and phud.has_method("get_player_score"):
				var ai_txt = "CONGELADA" if ("admin_ai_frozen" in pitch and pitch.admin_ai_frozen) else "ACTIVA"
				extra = " | Partido %d-%d | Min %d' | IA: %s" % [phud.get_player_score(), phud.get_opponent_score(), phud.get_match_minute(), ai_txt]
		elif arena and is_instance_valid(arena):
			var p_hp = int(arena.player.current_health) if ("player" in arena and arena.player != null and "current_health" in arena.player) else 0
			var r_hp = int(arena.rival.current_health) if ("rival" in arena and arena.rival != null and "current_health" in arena.rival) else 0
			extra = " | Pelea HP Ryu: %d vs Rival: %d" % [p_hp, r_hp]
		live_scene_status_lbl.text = "Escena activa: %s | Pausa: %s%s" % [cname, paused_txt, extra]

	if ai_freeze_btn and pitch and is_instance_valid(pitch) and "admin_ai_frozen" in pitch:
		ai_freeze_btn.text = "Activar IA" if pitch.admin_ai_frozen else "Frenar IA"

	if gs:
		if profile_name_edit and not profile_name_edit.has_focus():
			profile_name_edit.text = str(gs.player_name)
		if profile_academy_lbl:
			profile_academy_lbl.text = "Academia actual: %s" % str(gs.academy_name)
		if suspension_toggle_btn:
			suspension_toggle_btn.text = "Suspension: SI" if gs.suspended_next_match else "Suspension: NO"
		if scheme_status_lbl and gs.has_method("get_scheme_name"):
			scheme_status_lbl.text = "Esquema: %s | Flechas + Mando PS4/PS5 (Sin WASD)" % gs.get_scheme_name()

	if json_debug_box and gs:
		var snap = {
			"story_phase": gs.story_phase,
			"ending_id": gs.ending_id,
			"player_name": gs.player_name,
			"academy_name": gs.academy_name,
			"branch": branch_name,
			"projected_ending": projected,
			"football_score": gs.football_score,
			"street_score": gs.street_score,
			"balance_delta": gs.balance_delta,
			"goals_scored": gs.goals_scored,
			"assists": gs.assists,
			"red_cards_total": gs.red_cards_total,
			"suspended_next_match": gs.suspended_next_match,
			"stats": stats
		}
		json_debug_box.text = JSON.print(snap, "  ")

# ==============================================================================
# ACCIONES DE STATS, PRESETS Y SALTOS (API COMPATIBLE CON TESTS)
# ==============================================================================

func adjust_stat_and_rebalance(stat_key: String, delta_amount: int) -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if not gs:
		_set_feedback("GameSettings no disponible.", false)
		return
	var cur_stats = _get_current_stats()
	var msg = ""

	match stat_key:
		"combat":
			cur_stats["combat"] = max(0, int(cur_stats.get("combat", 0)) + delta_amount)
			msg = "Combate -> %d" % int(cur_stats["combat"])
		"discipline":
			cur_stats["discipline"] = max(0, int(cur_stats.get("discipline", 0)) + delta_amount)
			msg = "Disciplina -> %d" % int(cur_stats["discipline"])
		"reputation":
			cur_stats["reputation"] = max(0, int(cur_stats.get("reputation", 0)) + delta_amount)
			msg = "Reputacion -> %d" % int(cur_stats["reputation"])
		"money":
			cur_stats["money"] = max(0, int(cur_stats.get("money", 0)) + delta_amount)
			msg = "Dinero -> $%d" % int(cur_stats["money"])
		"goals":
			gs.goals_scored = max(0, int(gs.goals_scored) + delta_amount)
			msg = "Goles -> %d (G+A: %d)" % [gs.goals_scored, gs.goals_scored + gs.assists]
		"assists":
			gs.assists = max(0, int(gs.assists) + delta_amount)
			msg = "Asistencias -> %d (G+A: %d)" % [gs.assists, gs.goals_scored + gs.assists]
		"red_cards":
			gs.red_cards_total = max(0, int(gs.red_cards_total) + delta_amount)
			msg = "Tarjetas Rojas -> %d" % gs.red_cards_total
		"league_win":
			cur_stats["league_wins"] = min(8, int(cur_stats.get("league_wins", 0)) + max(1, delta_amount))
			cur_stats["matchday"] = min(9, max(int(cur_stats.get("matchday", 1)), int(cur_stats["league_wins"]) + int(cur_stats.get("league_losses", 0)) + 1))
			msg = "Victoria sumada -> %dV (%d Pts)" % [int(cur_stats["league_wins"]), _compute_league_points(cur_stats)]
		"league_draw":
			var w = int(cur_stats.get("league_wins", 0))
			var l = int(cur_stats.get("league_losses", 0))
			var md = int(cur_stats.get("matchday", 1))
			if w + l < 8:
				cur_stats["matchday"] = min(9, max(md + 1, w + l + 2))
			msg = "Empate sumado -> J%d (%d Pts)" % [min(8, int(cur_stats["matchday"])), _compute_league_points(cur_stats)]
		"reset_stats":
			cur_stats["discipline"] = 0
			cur_stats["combat"] = 0
			cur_stats["reputation"] = 0
			cur_stats["money"] = 0
			cur_stats["league_wins"] = 0
			cur_stats["league_losses"] = 0
			cur_stats["matchday"] = 1
			gs.goals_scored = 0
			gs.assists = 0
			gs.red_cards_total = 0
			gs.suspended_next_match = false
			msg = "Stats reiniciadas a 0."

	_sync_all_state(cur_stats)
	_set_feedback(msg, true)

func apply_preset(preset_id: String) -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if not gs:
		_set_feedback("GameSettings no disponible.", false)
		return
	var cur_stats = _get_current_stats()
	gs.red_cards_total = 0
	gs.suspended_next_match = false

	match preset_id:
		"GOLDEN_BOY_CHAMPION":
			gs.goals_scored = 10
			gs.assists = 5
			cur_stats["matchday"] = 9
			cur_stats["league_wins"] = 7
			cur_stats["league_losses"] = 1
			cur_stats["discipline"] = 55
			cur_stats["reputation"] = 35
			cur_stats["combat"] = 10
			cur_stats["money"] = 2000
		"LEAGUE_CHAMPION":
			gs.goals_scored = 5
			gs.assists = 3
			cur_stats["matchday"] = 9
			cur_stats["league_wins"] = 7
			cur_stats["league_losses"] = 1
			cur_stats["discipline"] = 40
			cur_stats["reputation"] = 25
			cur_stats["combat"] = 10
			cur_stats["money"] = 1500
		"PRO_RUNNER_UP":
			gs.goals_scored = 4
			gs.assists = 2
			cur_stats["matchday"] = 9
			cur_stats["league_wins"] = 5
			cur_stats["league_losses"] = 3
			cur_stats["discipline"] = 30
			cur_stats["reputation"] = 18
			cur_stats["combat"] = 12
			cur_stats["money"] = 1000
		"RELEASED_BAD":
			gs.goals_scored = 1
			gs.assists = 1
			cur_stats["matchday"] = 9
			cur_stats["league_wins"] = 2
			cur_stats["league_losses"] = 5
			cur_stats["discipline"] = 20
			cur_stats["reputation"] = 5
			cur_stats["combat"] = 10
			cur_stats["money"] = 200
		"PRO_FIGHTER_EARLY":
			gs.goals_scored = 1
			gs.assists = 0
			cur_stats["matchday"] = 5
			cur_stats["league_wins"] = 2
			cur_stats["league_losses"] = 2
			cur_stats["discipline"] = 15
			cur_stats["reputation"] = 10
			cur_stats["combat"] = 28
			cur_stats["money"] = 1200
		"PRO_FIGHTER_J8":
			gs.goals_scored = 2
			gs.assists = 1
			cur_stats["matchday"] = 9
			cur_stats["league_wins"] = 4
			cur_stats["league_losses"] = 3
			cur_stats["discipline"] = 15
			cur_stats["reputation"] = 15
			cur_stats["combat"] = 35
			cur_stats["money"] = 1800
		"EXPELLED_EARLY":
			gs.goals_scored = 0
			gs.assists = 0
			gs.red_cards_total = 2
			cur_stats["matchday"] = 3
			cur_stats["league_wins"] = 0
			cur_stats["league_losses"] = 2
			cur_stats["discipline"] = 0
			cur_stats["reputation"] = 0
			cur_stats["combat"] = 15
			cur_stats["money"] = 100
		"HOSPITAL_DREAM_BAD":
			gs.goals_scored = 1
			gs.assists = 0
			cur_stats["matchday"] = 7
			cur_stats["league_wins"] = 2
			cur_stats["league_losses"] = 4
			cur_stats["discipline"] = 5
			cur_stats["reputation"] = 5
			cur_stats["combat"] = 14
			cur_stats["money"] = 300

	_selected_node_id = preset_id if _node_catalog.has(preset_id) else _selected_node_id
	_sync_all_state(cur_stats)
	_set_feedback("Preset aplicado: %s (Pts: %d, G+A: %d)" % [preset_id, _compute_league_points(cur_stats), gs.goals_scored + gs.assists], true)

func _on_inspector_jump_keep() -> void:
	if _node_catalog.has(_selected_node_id):
		_jump_to_target(str(_node_catalog[_selected_node_id]["target"]), false)

func _on_inspector_jump_fulfill() -> void:
	if _node_catalog.has(_selected_node_id):
		_jump_to_target(str(_node_catalog[_selected_node_id]["target"]), true)

func _on_jump_pressed(target: String) -> void:
	_jump_to_target(target, true)

func _jump_to_target(target: String, fulfill_requirements: bool = true) -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if not gs:
		_set_feedback("GameSettings no disponible.", false)
		return

	var cur_stats = _get_current_stats()

	if target.begins_with("LEAGUE_J"):
		var md = int(target.replace("LEAGUE_J", ""))
		gs.story_phase = "LEAGUE"
		gs.ending_id = ""
		cur_stats["matchday"] = clamp(md, 1, 8)
		cur_stats["day"] = cur_stats["matchday"]
		if fulfill_requirements and int(cur_stats.get("discipline", 0)) <= 0 and md > 1:
			cur_stats["discipline"] = 20
	else:
		var is_ending = target in gs.VALID_ENDINGS
		if is_ending:
			if fulfill_requirements:
				match target:
					"EXPELLED_EARLY":
						cur_stats["matchday"] = 3
						cur_stats["discipline"] = 0
						cur_stats["combat"] = 10
						gs.red_cards_total = max(gs.red_cards_total, 2)
					"PRO_FIGHTER_EARLY":
						cur_stats["matchday"] = 5
						cur_stats["combat"] = max(int(cur_stats.get("combat", 0)), 22)
						cur_stats["discipline"] = 20
					"HOSPITAL_DREAM_BAD":
						cur_stats["matchday"] = 7
						cur_stats["discipline"] = 5
						cur_stats["combat"] = 15
					"PRO_FIGHTER_J8":
						cur_stats["matchday"] = 9
						cur_stats["combat"] = max(int(cur_stats.get("combat", 0)), 25)
						cur_stats["discipline"] = 15
						cur_stats["league_wins"] = 4
						cur_stats["league_losses"] = 2
					"GOLDEN_BOY_CHAMPION":
						gs.goals_scored = max(int(gs.goals_scored), 8)
						gs.assists = max(int(gs.assists), 5)
						cur_stats["matchday"] = 9
						cur_stats["discipline"] = 45
						cur_stats["combat"] = 10
						cur_stats["league_wins"] = 7
						cur_stats["league_losses"] = 1
					"LEAGUE_CHAMPION":
						cur_stats["matchday"] = 9
						cur_stats["discipline"] = 35
						cur_stats["combat"] = 10
						cur_stats["league_wins"] = 7
						cur_stats["league_losses"] = 1
					"PRO_RUNNER_UP":
						cur_stats["matchday"] = 9
						cur_stats["discipline"] = 30
						cur_stats["combat"] = 10
						cur_stats["league_wins"] = 5
						cur_stats["league_losses"] = 3
					"RELEASED_BAD":
						cur_stats["matchday"] = 9
						cur_stats["discipline"] = 20
						cur_stats["combat"] = 10
						cur_stats["league_wins"] = 2
						cur_stats["league_losses"] = 5
			gs.set_story_ending("ENDING", target)
		elif target in gs.VALID_PHASES:
			gs.story_phase = target
			gs.ending_id = ""
			if fulfill_requirements:
				match target:
					"MID_J4_OFFER":
						cur_stats["matchday"] = 5
						cur_stats["combat"] = max(int(cur_stats.get("combat", 0)), 22)
						cur_stats["discipline"] = 20
					"AMBUSH_J6_BRAWL":
						cur_stats["matchday"] = 7
						cur_stats["discipline"] = 5
						cur_stats["combat"] = 15
					"POST_J8_CHOICE":
						cur_stats["matchday"] = 9
						cur_stats["discipline"] = 30
						cur_stats["combat"] = 20
						cur_stats["league_wins"] = 5
					"FINAL_BRAWL":
						cur_stats["matchday"] = 9
						cur_stats["discipline"] = 30
						cur_stats["combat"] = max(int(cur_stats.get("combat", 0)), 25)
						cur_stats["league_wins"] = 5

	_sync_all_state(cur_stats)
	var mode_txt = "SALTAR+CUMPLIR" if fulfill_requirements else "SALTAR (stats intactas)"
	_set_feedback("%s -> %s (Fase: %s, Ending: %s)" % [mode_txt, target, gs.story_phase, gs.ending_id], true)

	var tree = get_tree()
	if tree and tree.current_scene and is_instance_valid(tree.current_scene):
		var cfile = str(tree.current_scene.filename)
		var cname = str(tree.current_scene.name)
		if cname != "MainGame" and not cfile.ends_with("MainGame.tscn"):
			tree.paused = false
			visible = false
			_notify_hud_visibility()
			tree.change_scene("res://scenes/MainGame.tscn")

func _on_action_pressed(action: String) -> void:
	match action:
		"close":
			visible = false
			_notify_hud_visibility()
			_set_feedback("Consola cerrada.", true)
		"save":
			_sync_all_state()
			_set_feedback("Progreso guardado en savegame.json.", true)
		"reset":
			var gs = get_node_or_null("/root/GameSettings")
			if gs and gs.has_method("reset_save"):
				gs.reset_save()
			var fresh = {
				"discipline": 0, "combat": 0, "money": 0, "reputation": 0,
				"matchday": 1, "league_wins": 0, "league_losses": 0, "day": 1,
				"day_action_used_md": 0
			}
			_sync_all_state(fresh)
			_set_feedback("Temporada reiniciada a Jornada 1.", true)

# ==============================================================================
# ACCIONES PESTANA 2 — LANZADOR DE ESCENAS Y CONTROLES EN VIVO
# ==============================================================================

func _on_launch_scene_pressed(target_key: String) -> void:
	var tree = get_tree()
	var gs = get_node_or_null("/root/GameSettings")
	if not tree:
		_set_feedback("SceneTree no disponible.", false)
		return
	tree.paused = false
	visible = false
	_notify_hud_visibility()

	var scene_path = ""
	match target_key:
		"title":
			scene_path = "res://scenes/TitleScreen.tscn"
		"main":
			scene_path = "res://scenes/MainGame.tscn"
		"match":
			if gs:
				gs.pitch_mode = "MATCH"
			scene_path = "res://scenes/FootballPitch.tscn"
		"training":
			if gs:
				gs.pitch_mode = "TRAINING"
			scene_path = "res://scenes/FootballPitch.tscn"
		"fight_alley":
			if tree.root:
				tree.root.set_meta("gtp_fight_stage", "callejon")
				tree.root.set_meta("gtp_fight_is_ring", false)
			scene_path = "res://scenes/FightArena.tscn"
		"fight_ring":
			if tree.root:
				tree.root.set_meta("gtp_fight_stage", "ring")
				tree.root.set_meta("gtp_fight_is_ring", true)
			scene_path = "res://scenes/FightArena.tscn"

	if scene_path != "":
		_set_feedback("Cargando escena: %s" % scene_path, true)
		tree.change_scene(scene_path)

func _on_live_action_pressed(action_key: String) -> void:
	var tree = get_tree()
	if not tree:
		_set_feedback("SceneTree no disponible.", false)
		return

	if action_key == "toggle_pause":
		tree.paused = not tree.paused
		_sync_all_state()
		_set_feedback("Pausa -> %s" % ("ACTIVADA" if tree.paused else "DESACTIVADA"), true)
		return

	# Controles de Partido 11v11 (FootballPitch)
	if action_key.begins_with("pitch_"):
		var pitch = _find_active_pitch()
		if not pitch:
			_set_feedback("Abre FootballPitch.tscn para usar controles de partido.", false)
			return
		var phud = pitch.get_node_or_null("PitchHUD")
		var pl = pitch.get_node_or_null("Player")
		match action_key:
			"pitch_goal_player":
				var sc = phud.admin_add_goal(true)
				_sync_all_state()
				_set_feedback("Gol Cantera! Marcador: %d - %d" % [sc["player"], sc["opponent"]], true)
			"pitch_goal_rival":
				var sc2 = phud.admin_add_goal(false)
				_sync_all_state()
				_set_feedback("Gol Rival! Marcador: %d - %d" % [sc2["player"], sc2["opponent"]], true)
			"pitch_max_fury":
				pl.set_fury(100.0)
				_sync_all_state()
				_set_feedback("Furia de Ryu al 100%% (%.0f)" % pl.fury, true)
			"pitch_max_stamina":
				pl.set_stamina(100.0)
				_sync_all_state()
				_set_feedback("Energia de Ryu al 100%% (%.0f)" % pl.stamina, true)
			"pitch_min_85":
				var m = phud.admin_set_match_minute(85)
				_sync_all_state()
				_set_feedback("Reloj adelantado al minuto %d'" % m, true)
			"pitch_toggle_ai":
				var frozen = pitch.admin_toggle_ai_frozen()
				_sync_all_state()
				_set_feedback("IA de cancha -> %s" % ("FRENADA" if frozen else "ACTIVA"), true)
			"pitch_trigger_duel":
				var started = pitch.admin_trigger_duel(true)
				_sync_all_state()
				_set_feedback("Duelo 1v1 en cancha -> %s" % ("INICIADO" if started else "NO DISPONIBLE"), started)
			"pitch_win":
				tree.paused = false
				visible = false
				_notify_hud_visibility()
				var res_w = phud.admin_finish_match("win")
				_sync_all_state()
				_set_feedback("Partido finalizado (VICTORIA %d - %d)" % [res_w["player"], res_w["opponent"]], true)
			"pitch_lose":
				tree.paused = false
				visible = false
				_notify_hud_visibility()
				var res_l = phud.admin_finish_match("loss")
				_sync_all_state()
				_set_feedback("Partido finalizado (DERROTA %d - %d)" % [res_l["player"], res_l["opponent"]], true)
		return

	# Controles de Pelea (FightArena)
	if action_key.begins_with("fight_"):
		var arena = _find_active_fight_arena()
		if not arena:
			_set_feedback("Abre FightArena.tscn para usar controles de pelea.", false)
			return
		match action_key:
			"fight_heal_player":
				var hp = arena.admin_heal_player()
				_sync_all_state()
				_set_feedback("Ryu curado a %.0f HP." % hp, true)
			"fight_max_fury":
				var f = arena.admin_set_player_fury(100.0)
				_sync_all_state()
				_set_feedback("Furia en pelea al %.0f%%." % f, true)
			"fight_rival_1hp":
				var rhp = arena.admin_set_rival_hp(1.0)
				_sync_all_state()
				_set_feedback("HP del Rival fijado a %.0f." % rhp, true)
			"fight_ko_rival":
				tree.paused = false
				visible = false
				_notify_hud_visibility()
				arena.admin_finish_fight(true)
				_sync_all_state()
				_set_feedback("Victoria por KO ejecutada.", true)
			"fight_ko_player":
				tree.paused = false
				visible = false
				_notify_hud_visibility()
				arena.admin_finish_fight(false)
				_sync_all_state()
				_set_feedback("Derrota por KO ejecutada.", true)
			"fight_hitboxes":
				var new_hb = not bool(arena.show_hitbox_debug)
				arena.set_hitbox_debug(new_hb)
				_sync_all_state()
				_set_feedback("Hitboxes Debug -> %s" % ("ON" if new_hb else "OFF"), true)

# ==============================================================================
# ACCIONES PESTANA 3 — PERFIL, LIGA Y SISTEMA
# ==============================================================================

func _on_apply_player_name() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and profile_name_edit:
		var clean_name = profile_name_edit.text.strip_edges()
		if clean_name == "":
			clean_name = "Ryu"
		gs.player_name = clean_name
		_sync_all_state()
		_set_feedback("Nombre actualizado a '%s'." % clean_name, true)

func _on_set_academy(acad_name: String) -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		gs.academy_name = acad_name
		_sync_all_state()
		_set_feedback("Academia actualizada a '%s'." % acad_name, true)

func _on_toggle_suspension() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		gs.suspended_next_match = not gs.suspended_next_match
		_sync_all_state()
		_set_feedback("Suspension proximo partido -> %s" % ("SI" if gs.suspended_next_match else "NO"), true)

func _on_clear_red_cards() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		gs.red_cards_total = 0
		gs.suspended_next_match = false
		_sync_all_state()
		_set_feedback("Tarjetas rojas y suspension limpiadas.", true)

func _on_simulate_matchday(result_type: String) -> void:
	var cur_stats = _get_current_stats()
	var md = int(cur_stats.get("matchday", 1))
	if result_type == "win":
		cur_stats["league_wins"] = min(8, int(cur_stats.get("league_wins", 0)) + 1)
		cur_stats["discipline"] = int(cur_stats.get("discipline", 0)) + 6
		cur_stats["reputation"] = int(cur_stats.get("reputation", 0)) + 4
	elif result_type == "draw":
		cur_stats["discipline"] = int(cur_stats.get("discipline", 0)) + 2
	elif result_type == "loss":
		cur_stats["league_losses"] = min(8, int(cur_stats.get("league_losses", 0)) + 1)
	cur_stats["matchday"] = min(9, md + 1)
	cur_stats["day"] = cur_stats["matchday"]
	_sync_all_state(cur_stats)
	_set_feedback("Jornada simulada (%s) -> J%d (%d Pts)" % [result_type.to_upper(), min(8, int(cur_stats["matchday"])), _compute_league_points(cur_stats)], true)

func _on_toggle_control_scheme() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("toggle_control_scheme"):
		gs.toggle_control_scheme()
		_sync_all_state()
		_set_feedback("Esquema de controles -> %s" % gs.get_scheme_name(), true)

func _on_toggle_fullscreen() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		gs.fullscreen_enabled = not gs.fullscreen_enabled
		if gs.has_method("apply_audio_and_display_settings"):
			gs.apply_audio_and_display_settings()
		_sync_all_state()
		_set_feedback("Pantalla completa -> %s" % ("ON" if gs.fullscreen_enabled else "OFF"), true)

func _on_reload_save() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("load_progress"):
		var data = gs.load_progress()
		if get_tree() and get_tree().root:
			get_tree().root.set_meta("gtp_stats", data)
		_sync_all_state(data)
		_set_feedback("Guardado recargado (Fase: %s, J%d)." % [gs.story_phase, int(data.get("matchday", 1))], true)

func _on_delete_save() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("reset_save"):
		gs.reset_save()
	var fresh = {
		"discipline": 0, "combat": 0, "money": 0, "reputation": 0,
		"matchday": 1, "league_wins": 0, "league_losses": 0, "day": 1,
		"day_action_used_md": 0
	}
	if get_tree() and get_tree().root:
		get_tree().root.set_meta("gtp_stats", fresh)
	refresh_tree()
	_set_feedback("Archivo savegame.json borrado y estado reseteado.", true)

func _on_refresh_json() -> void:
	_sync_all_state()
	_set_feedback("Diagnostico JSON actualizado (%d caracteres)." % (json_debug_box.text.length() if json_debug_box else 0), true)
