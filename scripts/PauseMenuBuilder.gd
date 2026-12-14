extends Node

# Menu de Pausa unificado con la misma arquitectura 2 columnas (Categorias | Contenido)
# y geometria 920x532 que SettingsMenu, compartido entre FootballPitch y FightArena.

const DIAGRAM_BUILDER = preload("res://scripts/ControlsDiagramBuilder.gd")

var mode: String = "FOOTBALL"
var owner_node = null

var canvas_layer: CanvasLayer = null
var dim_bg: ColorRect = null
var panel: PanelContainer = null

var resume_btn: Button = null
var cat_controls_btn: Button = null
var cat_audio_btn: Button = null
var cat_display_btn: Button = null
var restart_btn: Button = null
var exit_btn: Button = null

var controls_page: VBoxContainer = null
var scheme_btn: Button = null
var diagram_panel = null

var audio_page: VBoxContainer = null
var music_val_lbl: Label = null
var music_slider: HSlider = null
var sfx_val_lbl: Label = null
var sfx_slider: HSlider = null

var display_page: VBoxContainer = null
var fullscreen_check: CheckButton = null

var _active_category: String = "CONTROLS"
var _settings_dirty: bool = false

func build(parent_node: Node, p_mode: String, restart_text: String, resume_cb: String, controls_cb: String, restart_cb: String, exit_cb: String) -> void:
	owner_node = parent_node
	mode = p_mode
	pause_mode = Node.PAUSE_MODE_PROCESS
	name = "UnifiedPauseController"
	parent_node.add_child(self)

	canvas_layer = CanvasLayer.new()
	canvas_layer.name = "UnifiedPauseLayer"
	canvas_layer.layer = 55
	canvas_layer.pause_mode = Node.PAUSE_MODE_PROCESS
	add_child(canvas_layer)

	dim_bg = ColorRect.new()
	dim_bg.name = "PauseDimBG"
	dim_bg.anchor_right = 1.0
	dim_bg.anchor_bottom = 1.0
	dim_bg.color = Color(0.02, 0.03, 0.06, 0.80)
	dim_bg.visible = false
	dim_bg.pause_mode = Node.PAUSE_MODE_PROCESS
	canvas_layer.add_child(dim_bg)

	panel = PanelContainer.new()
	panel.name = "UnifiedPausePanel"
	panel.pause_mode = Node.PAUSE_MODE_PROCESS
	panel.theme = preload("res://scenes/fonts/MenuTheme.tres")
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.margin_left = -460.0
	panel.margin_top = -262.0
	panel.margin_right = 460.0
	panel.margin_bottom = 270.0
	panel.rect_min_size = Vector2(920, 532)
	panel.visible = false

	var psb = StyleBoxFlat.new()
	psb.bg_color = Color(0.055, 0.071, 0.114, 0.96)
	psb.border_color = Color(0.0, 0.831, 1.0, 0.92)
	psb.border_width_left = 6
	psb.border_width_top = 1
	psb.border_width_right = 1
	psb.border_width_bottom = 2
	psb.corner_radius_top_left = 14
	psb.corner_radius_bottom_right = 14
	psb.content_margin_left = 20.0
	psb.content_margin_right = 20.0
	psb.content_margin_top = 12.0
	psb.content_margin_bottom = 12.0
	panel.add_stylebox_override("panel", psb)
	canvas_layer.add_child(panel)

	var root_v = VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_constant_override("separation", 10)
	panel.add_child(root_v)

	var title = Label.new()
	title.text = "PAUSA"
	title.rect_min_size = Vector2(0, 28)
	title.align = Label.ALIGN_CENTER
	title.valign = Label.VALIGN_CENTER
	title.add_font_override("font", preload("res://scenes/fonts/MenuSubtitleFont.tres"))
	title.add_color_override("font_color", Color(1.0, 0.82, 0.4, 1.0))
	title.add_color_override("font_color_shadow", Color(0, 0, 0, 0.9))
	title.add_constant_override("shadow_offset_x", 2)
	title.add_constant_override("shadow_offset_y", 2)
	root_v.add_child(title)

	var cols = HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_constant_override("separation", 14)
	root_v.add_child(cols)

	# --- Columna Izquierda: Acciones + Categorias ---
	var sidebar = VBoxContainer.new()
	sidebar.name = "LeftSidebar"
	sidebar.rect_min_size = Vector2(212, 0)
	sidebar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_constant_override("separation", 8)
	cols.add_child(sidebar)

	resume_btn = _make_sidebar_btn("PauseResumeButton", "Reanudar")
	resume_btn.connect("pressed", owner_node, resume_cb)
	resume_btn.connect("focus_entered", self, "select_category", ["CONTROLS"])
	sidebar.add_child(resume_btn)

	sidebar.add_child(HSeparator.new())

	cat_controls_btn = _make_sidebar_btn("PauseCatControlsBtn", "Controles")
	cat_controls_btn.connect("focus_entered", self, "select_category", ["CONTROLS"])
	cat_controls_btn.connect("pressed", self, "_focus_category_content", ["CONTROLS"])
	sidebar.add_child(cat_controls_btn)

	cat_audio_btn = _make_sidebar_btn("PauseCatAudioBtn", "Audio")
	cat_audio_btn.connect("focus_entered", self, "select_category", ["AUDIO"])
	cat_audio_btn.connect("pressed", self, "_focus_category_content", ["AUDIO"])
	sidebar.add_child(cat_audio_btn)

	cat_display_btn = _make_sidebar_btn("PauseCatDisplayBtn", "Pantalla")
	cat_display_btn.connect("focus_entered", self, "select_category", ["DISPLAY"])
	cat_display_btn.connect("pressed", self, "_focus_category_content", ["DISPLAY"])
	sidebar.add_child(cat_display_btn)

	var spacer = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_child(spacer)

	sidebar.add_child(HSeparator.new())

	restart_btn = _make_sidebar_btn("PauseRestartButton", "Reiniciar")
	restart_btn.connect("pressed", owner_node, restart_cb)
	sidebar.add_child(restart_btn)

	exit_btn = _make_sidebar_btn("PauseExitButton", "Salir al Menu")
	exit_btn.connect("pressed", owner_node, exit_cb)
	sidebar.add_child(exit_btn)

	# --- Columna Derecha: Panel de Contenido Dinamico ---
	var right_pane = PanelContainer.new()
	right_pane.name = "RightContentPane"
	right_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rsb = StyleBoxFlat.new()
	rsb.bg_color = Color(0.055, 0.082, 0.14, 0.90)
	rsb.border_color = Color(0.0, 0.831, 1.0, 0.72)
	rsb.border_width_left = 4
	rsb.corner_radius_top_left = 10
	rsb.corner_radius_bottom_right = 10
	rsb.content_margin_left = 12.0
	rsb.content_margin_right = 12.0
	rsb.content_margin_top = 10.0
	rsb.content_margin_bottom = 10.0
	right_pane.add_stylebox_override("panel", rsb)
	cols.add_child(right_pane)

	var pages = VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_pane.add_child(pages)

	# Pagina 1: Controles / Mando
	controls_page = VBoxContainer.new()
	controls_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	controls_page.alignment = BoxContainer.ALIGN_CENTER
	controls_page.add_constant_override("separation", 8)
	pages.add_child(controls_page)

	scheme_btn = Button.new()
	scheme_btn.name = "PauseControlsButton"
	scheme_btn.rect_min_size = Vector2(0, 36)
	scheme_btn.text = "Esquema: Clasico (FIFA)"
	scheme_btn.connect("pressed", owner_node, controls_cb)
	scheme_btn.connect("mouse_entered", self, "_on_hover", [scheme_btn])
	controls_page.add_child(scheme_btn)

	var gs = get_node_or_null("/root/GameSettings")
	var is_pes = (gs and gs.has_method("get_control_scheme") and gs.get_control_scheme() == 1)
	diagram_panel = DIAGRAM_BUILDER.build_diagram_panel(mode, is_pes)
	diagram_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diagram_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	controls_page.add_child(diagram_panel)

	# Pagina 2: Audio
	audio_page = VBoxContainer.new()
	audio_page.visible = false
	audio_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	audio_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	audio_page.alignment = BoxContainer.ALIGN_CENTER
	audio_page.add_constant_override("separation", 16)
	pages.add_child(audio_page)

	var ahdr = Label.new()
	ahdr.text = "AJUSTES DE AUDIO"
	ahdr.align = Label.ALIGN_CENTER
	ahdr.add_font_override("font", preload("res://scenes/fonts/MenuSubtitleFont.tres"))
	ahdr.add_color_override("font_color", Color(0.0, 0.831, 1.0, 1.0))
	audio_page.add_child(ahdr)

	var m_row = _make_slider_block("Volumen Musica")
	music_val_lbl = m_row["val_lbl"]
	music_slider = m_row["slider"]
	music_slider.connect("value_changed", self, "_on_music_changed")
	audio_page.add_child(m_row["hbox"])
	audio_page.add_child(music_slider)

	var s_row = _make_slider_block("Volumen Efectos (SFX)")
	sfx_val_lbl = s_row["val_lbl"]
	sfx_slider = s_row["slider"]
	sfx_slider.connect("value_changed", self, "_on_sfx_changed")
	audio_page.add_child(s_row["hbox"])
	audio_page.add_child(sfx_slider)

	# Pagina 3: Pantalla
	display_page = VBoxContainer.new()
	display_page.visible = false
	display_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	display_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	display_page.alignment = BoxContainer.ALIGN_CENTER
	display_page.add_constant_override("separation", 16)
	pages.add_child(display_page)

	var dhdr = Label.new()
	dhdr.text = "AJUSTES DE PANTALLA"
	dhdr.align = Label.ALIGN_CENTER
	dhdr.add_font_override("font", preload("res://scenes/fonts/MenuSubtitleFont.tres"))
	dhdr.add_color_override("font_color", Color(0.0, 0.831, 1.0, 1.0))
	display_page.add_child(dhdr)

	fullscreen_check = CheckButton.new()
	fullscreen_check.name = "PauseFullscreenCheck"
	fullscreen_check.rect_min_size = Vector2(0, 44)
	fullscreen_check.text = "Pantalla Completa (Activar / Desactivar)"
	fullscreen_check.connect("toggled", self, "_on_fullscreen_toggled")
	fullscreen_check.connect("mouse_entered", self, "_on_hover", [fullscreen_check])
	display_page.add_child(fullscreen_check)

	var ddesc = Label.new()
	ddesc.text = "Cambia entre modo ventana y pantalla completa en cualquier momento."
	ddesc.align = Label.ALIGN_CENTER
	ddesc.autowrap = true
	ddesc.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	ddesc.add_color_override("font_color", Color(0.72, 0.82, 0.92, 1.0))
	display_page.add_child(ddesc)

	_wire_focus()
	sync_from_settings()
	select_category("CONTROLS")
	var gs_dev = get_node_or_null("/root/GameSettings")
	if gs_dev and gs_dev.has_signal("input_device_changed") and not gs_dev.is_connected("input_device_changed", self, "_on_input_device_changed"):
		gs_dev.connect("input_device_changed", self, "_on_input_device_changed")

func _on_input_device_changed(_dev: String) -> void:
	if panel and panel.visible:
		refresh_controls_view()

func _make_sidebar_btn(bname: String, txt: String) -> Button:
	var b = Button.new()
	b.name = bname
	b.text = txt
	b.rect_min_size = Vector2(0, 40)
	b.align = Button.ALIGN_LEFT
	b.clip_text = true
	b.connect("mouse_entered", self, "_on_hover", [b])
	return b

func _make_slider_block(title_txt: String) -> Dictionary:
	var hbox = HBoxContainer.new()
	var title = Label.new()
	title.text = title_txt
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	hbox.add_child(title)

	var val_lbl = Label.new()
	val_lbl.text = "80%"
	val_lbl.rect_min_size = Vector2(64, 0)
	val_lbl.align = Label.ALIGN_RIGHT
	val_lbl.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	val_lbl.add_color_override("font_color", Color(0.35, 0.88, 1.0, 1.0))
	hbox.add_child(val_lbl)

	var slider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 5.0
	slider.value = 80.0
	return {"hbox": hbox, "val_lbl": val_lbl, "slider": slider}

func _wire_focus() -> void:
	var side = [resume_btn, cat_controls_btn, cat_audio_btn, cat_display_btn, restart_btn, exit_btn]
	for i in range(side.size()):
		side[i].focus_neighbour_top = side[(i - 1 + side.size()) % side.size()].get_path()
		side[i].focus_neighbour_bottom = side[(i + 1) % side.size()].get_path()

	resume_btn.focus_neighbour_right = scheme_btn.get_path()
	cat_controls_btn.focus_neighbour_right = scheme_btn.get_path()
	scheme_btn.focus_neighbour_left = cat_controls_btn.get_path()
	scheme_btn.focus_neighbour_top = resume_btn.get_path()
	scheme_btn.focus_neighbour_bottom = cat_audio_btn.get_path()

	cat_audio_btn.focus_neighbour_right = music_slider.get_path()
	music_slider.focus_neighbour_top = cat_audio_btn.get_path()
	music_slider.focus_neighbour_bottom = sfx_slider.get_path()
	sfx_slider.focus_neighbour_top = music_slider.get_path()
	sfx_slider.focus_neighbour_bottom = cat_display_btn.get_path()

	cat_display_btn.focus_neighbour_right = fullscreen_check.get_path()
	fullscreen_check.focus_neighbour_left = cat_display_btn.get_path()
	fullscreen_check.focus_neighbour_top = cat_display_btn.get_path()
	fullscreen_check.focus_neighbour_bottom = restart_btn.get_path()

func _on_hover(ctrl: Control) -> void:
	if ctrl and ctrl.visible and panel and panel.visible:
		ctrl.grab_focus()

func set_open(is_open: bool) -> void:
	if dim_bg:
		dim_bg.visible = is_open
	if panel:
		panel.visible = is_open
	if is_open:
		_settings_dirty = false
		sync_from_settings()
		select_category("CONTROLS")
		if resume_btn:
			resume_btn.grab_focus()
	elif _settings_dirty:
		_settings_dirty = false
		var gs = get_node_or_null("/root/GameSettings")
		if gs and gs.has_method("save_progress"):
			gs.save_progress({})

func select_category(cat_id: String) -> void:
	cat_id = cat_id.to_upper()
	_active_category = cat_id
	if controls_page:
		controls_page.visible = (cat_id == "CONTROLS")
	if audio_page:
		audio_page.visible = (cat_id == "AUDIO")
	if display_page:
		display_page.visible = (cat_id == "DISPLAY")

	var cat_map = {
		"CONTROLS": cat_controls_btn,
		"AUDIO": cat_audio_btn,
		"DISPLAY": cat_display_btn
	}
	for k in cat_map.keys():
		var b = cat_map[k]
		if b:
			b.modulate = Color(1.08, 0.96, 0.65, 1.0) if k == cat_id else Color(0.85, 0.90, 0.96, 0.92)
	if cat_id == "CONTROLS":
		refresh_controls_view()

func _focus_category_content(cat_id: String) -> void:
	select_category(cat_id)
	match cat_id:
		"CONTROLS":
			if scheme_btn:
				scheme_btn.grab_focus()
		"AUDIO":
			if music_slider:
				music_slider.grab_focus()
		"DISPLAY":
			if fullscreen_check:
				fullscreen_check.grab_focus()

func sync_from_settings() -> void:
	refresh_controls_view()
	var gs = get_node_or_null("/root/GameSettings")
	if not gs:
		return
	var m_pct = int(round(clamp(gs.music_volume, 0.0, 1.0) * 100.0))
	var s_pct = int(round(clamp(gs.sfx_volume, 0.0, 1.0) * 100.0))
	if music_slider:
		music_slider.value = m_pct
	if music_val_lbl:
		music_val_lbl.text = "%d%%" % m_pct
	if sfx_slider:
		sfx_slider.value = s_pct
	if sfx_val_lbl:
		sfx_val_lbl.text = "%d%%" % s_pct
	if fullscreen_check:
		fullscreen_check.pressed = bool(gs.fullscreen_enabled)

func refresh_controls_view() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var is_pes = (gs and gs.has_method("get_control_scheme") and gs.get_control_scheme() == 1)
	if scheme_btn:
		scheme_btn.text = "Esquema: Alternativo (PES)" if is_pes else "Esquema: Clasico (FIFA)"
	if diagram_panel:
		DIAGRAM_BUILDER.update_diagram_panel(diagram_panel, mode, is_pes)

func _on_music_changed(val: float) -> void:
	_settings_dirty = true
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		gs.music_volume = clamp(val / 100.0, 0.0, 1.0)
		if gs.has_method("apply_audio_and_display_settings"):
			gs.apply_audio_and_display_settings()
	if music_val_lbl:
		music_val_lbl.text = "%d%%" % int(round(val))

func _on_sfx_changed(val: float) -> void:
	_settings_dirty = true
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		gs.sfx_volume = clamp(val / 100.0, 0.0, 1.0)
		if gs.has_method("apply_audio_and_display_settings"):
			gs.apply_audio_and_display_settings()
	if sfx_val_lbl:
		sfx_val_lbl.text = "%d%%" % int(round(val))

func _on_fullscreen_toggled(button_pressed: bool) -> void:
	_settings_dirty = true
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		gs.fullscreen_enabled = button_pressed
		if gs.has_method("apply_audio_and_display_settings"):
			gs.apply_audio_and_display_settings()
