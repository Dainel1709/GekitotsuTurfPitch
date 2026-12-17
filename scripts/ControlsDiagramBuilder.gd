extends Object

# Constructor de diagrama visual adaptativo usando Kenney Input Prompts 1.5
# y silueta estilizada del mando segun dispositivo activo (Mando o Teclado).

const PROMPTS_DIR = "res://assets/textures/ui/prompts/"

static func _make_box_style(bg: Color, border: Color, radius: int = 6, bw: int = 1) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bw
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	return sb

static func _make_lbl(txt: String, col: Color, sz: int = 12, align_mode: int = Label.ALIGN_LEFT) -> Label:
	var l = Label.new()
	l.text = txt
	l.align = align_mode
	l.valign = Label.VALIGN_CENTER
	l.add_color_override("font_color", col)
	l.add_color_override("font_color_shadow", Color(0, 0, 0, 0.9))
	l.add_constant_override("shadow_offset_x", 1)
	l.add_constant_override("shadow_offset_y", 1)
	var f = DynamicFont.new()
	f.size = sz
	f.use_filter = true
	f.extra_spacing_char = 1
	var g = load("res://assets/fonts/Games.ttf")
	if g:
		f.font_data = g
	var r = load("res://assets/fonts/Russo_One.ttf")
	if r:
		f.add_fallback(r)
	l.add_font_override("font", f)
	return l

static func _make_line(x: float, y: float, w: float, h: float, col: Color) -> ColorRect:
	var line = ColorRect.new()
	line.rect_position = Vector2(x, y)
	line.rect_size = Vector2(w, h)
	line.color = col
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line

static func _make_dot(cx: float, cy: float, sz: float, col: Color) -> Panel:
	var dot = Panel.new()
	dot.rect_position = Vector2(cx - sz * 0.5, cy - sz * 0.5)
	dot.rect_size = Vector2(sz, sz)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_stylebox_override("panel", _make_box_style(col, Color(0.02, 0.04, 0.08, 0.9), int(sz / 2), 1))
	return dot

static func _make_icon(fname: String, sz: Vector2) -> TextureRect:
	var tr = TextureRect.new()
	tr.rect_min_size = sz
	tr.rect_size = sz
	tr.expand = true
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path = PROMPTS_DIR + fname
	if ResourceLoader.exists(path):
		tr.texture = load(path)
	else:
		var img := Image.new()
		if img.load(path) == OK:
			var tex := ImageTexture.new()
			tex.create_from_image(img)
			tr.texture = tex
	return tr

static func _place_icon_row(canvas: Control, x: float, y: float, fname: String, icon_sz: Vector2, txt: String, col: Color, icon_on_left: bool = true, row_w: float = 175.0) -> void:
	var hbox = HBoxContainer.new()
	hbox.rect_position = Vector2(x, y)
	hbox.rect_size = Vector2(row_w, max(icon_sz.y, 22))
	hbox.add_constant_override("separation", 6)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic = _make_icon(fname, icon_sz)
	var lb = _make_lbl(txt, col, 11, Label.ALIGN_LEFT if icon_on_left else Label.ALIGN_RIGHT)
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if icon_on_left:
		hbox.add_child(ic)
		hbox.add_child(lb)
	else:
		hbox.add_child(lb)
		hbox.add_child(ic)
	canvas.add_child(hbox)

static func _place_kb_key(canvas: Control, x: float, y: float, fname: String, key_sz: Vector2, label_txt: String, col: Color, below: bool = true) -> void:
	var ic = _make_icon(fname, key_sz)
	ic.rect_position = Vector2(x, y)
	canvas.add_child(ic)
	if label_txt != "":
		var lb = _make_lbl(label_txt, col, 10, Label.ALIGN_CENTER)
		lb.rect_size = Vector2(max(key_sz.x + 42, 84), 16)
		lb.rect_position = Vector2(x + key_sz.x * 0.5 - lb.rect_size.x * 0.5, (y + key_sz.y + 1) if below else (y - 16))
		canvas.add_child(lb)

static func _get_device_state(root_panel: Node) -> Dictionary:
	var gs = null
	if root_panel and root_panel.is_inside_tree() and root_panel.get_tree():
		gs = root_panel.get_tree().get_root().get_node_or_null("GameSettings")
	if gs == null:
		var ml = Engine.get_main_loop()
		if ml is SceneTree and ml.root:
			gs = ml.root.get_node_or_null("GameSettings")
	var using_pad = false
	var is_ps = false
	if gs:
		if gs.has_method("is_using_gamepad"):
			using_pad = gs.is_using_gamepad()
		if gs.has_method("is_playstation_controller"):
			is_ps = gs.is_playstation_controller(0)
	return {"gamepad": using_pad, "ps": is_ps}

static func build_diagram_panel(mode: String = "FOOTBALL", is_pes: bool = false) -> PanelContainer:
	var root_panel = PanelContainer.new()
	root_panel.name = "ControlsDiagramPanel"
	var root_sb = _make_box_style(Color(0.04, 0.06, 0.10, 0.92), Color(0.0, 0.831373, 1.0, 0.55), 8, 1)
	root_sb.border_width_left = 4
	root_sb.content_margin_left = 12.0
	root_sb.content_margin_right = 12.0
	root_sb.content_margin_top = 8.0
	root_sb.content_margin_bottom = 8.0
	root_panel.add_stylebox_override("panel", root_sb)

	var main_vbox = VBoxContainer.new()
	main_vbox.name = "DiagramVBox"
	main_vbox.add_constant_override("separation", 4)
	root_panel.add_child(main_vbox)

	var header = _make_lbl("CONTROLES", Color(1.0, 0.82, 0.4, 1.0), 14, Label.ALIGN_CENTER)
	header.name = "DiagramHeader"
	main_vbox.add_child(header)

	var body_holder = CenterContainer.new()
	body_holder.name = "Columns"
	body_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(body_holder)

	update_diagram_panel(root_panel, mode, is_pes)
	return root_panel

static func update_diagram_panel(root_panel: PanelContainer, mode: String = "FOOTBALL", is_pes: bool = false) -> void:
	if not root_panel:
		return
	var st = _get_device_state(root_panel)
	var use_pad: bool = st["gamepad"]
	var is_ps: bool = st["ps"]

	var header = root_panel.find_node("DiagramHeader", true, false)
	if header and header is Label:
		var dev_tag = ("MANDO PLAYSTATION" if is_ps else "MANDO XBOX") if use_pad else "TECLADO"
		if mode == "FIGHT":
			header.text = "CONTROLES PELEA // " + dev_tag
		else:
			var sch = "PES" if is_pes else "FIFA"
			header.text = "CONTROLES (%s) // %s" % [sch, dev_tag]

	var holder = root_panel.find_node("Columns", true, false)
	if not holder:
		return
	for c in holder.get_children():
		c.queue_free()

	var canvas = Control.new()
	canvas.rect_min_size = Vector2(588, 294)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(canvas)

	if use_pad:
		_draw_gamepad_diagram(canvas, mode, is_pes, is_ps)
	else:
		_draw_keyboard_diagram(canvas, mode, is_pes)

static func _draw_gamepad_diagram(canvas: Control, mode: String, is_pes: bool, is_ps: bool) -> void:
	# Silueta central limpia del mando (generada acorde al estilo cyan/asfalto)
	var sil = _make_icon("controller_silhouette.png", Vector2(268, 198))
	sil.rect_position = Vector2(152, 62)
	canvas.add_child(sil)

	var ic_lb = "playstation_trigger_l1.png" if is_ps else "xbox_lb.png"
	var ic_rb = "playstation_trigger_r1.png" if is_ps else "xbox_rb.png"
	var ic_stk = "playstation_stick_l.png" if is_ps else "xbox_stick_l.png"
	var ic_sh = "playstation4_button_share.png" if is_ps else "xbox_button_view.png"
	var ic_op = "playstation4_button_options.png" if is_ps else "xbox_button_menu.png"
	var ic_top = "playstation_button_color_triangle.png" if is_ps else "xbox_button_color_y.png"
	var ic_left = "playstation_button_color_square.png" if is_ps else "xbox_button_color_x.png"
	var ic_right = "playstation_button_color_circle.png" if is_ps else "xbox_button_color_b.png"
	var ic_bot = "playstation_button_color_cross.png" if is_ps else "xbox_button_color_a.png"

	# Superior centro: [LB] + [RB] Duelo / Furia
	var top_bar = HBoxContainer.new()
	top_bar.rect_position = Vector2(158, 6)
	top_bar.rect_size = Vector2(272, 26)
	top_bar.alignment = BoxContainer.ALIGN_CENTER
	top_bar.add_constant_override("separation", 4)
	top_bar.add_child(_make_icon(ic_lb, Vector2(26, 20)))
	top_bar.add_child(_make_lbl("+", Color(1, 0.84, 0.25, 1), 12, Label.ALIGN_CENTER))
	top_bar.add_child(_make_icon(ic_rb, Vector2(26, 20)))
	top_bar.add_child(_make_lbl("Duelo Furia 100%" if mode == "FOOTBALL" else "Ataque Furia", Color(1.0, 0.84, 0.25, 1.0), 11, Label.ALIGN_LEFT))
	canvas.add_child(top_bar)

	# Lado izquierdo: LB/L1 + Stick/Cruceta
	var lb_desc = "Pedir / Manual" if mode == "FOOTBALL" else "Guardia"
	_place_icon_row(canvas, 4, 46, ic_lb, Vector2(30, 22), lb_desc, Color(0.65, 0.92, 1.0, 1.0), false, 150.0)
	canvas.add_child(_make_line(156, 56, 56, 2, Color(0.0, 0.83, 1.0, 0.75)))
	canvas.add_child(_make_line(212, 56, 2, 22, Color(0.0, 0.83, 1.0, 0.75)))
	canvas.add_child(_make_dot(212, 78, 6, Color(0.0, 0.83, 1.0, 0.95)))

	var mv_txt = "Mover y Apuntar" if mode == "FOOTBALL" else "Mover / Saltar"
	_place_icon_row(canvas, 4, 157, ic_stk, Vector2(26, 26), mv_txt, Color(0.90, 0.95, 1.0, 1.0), false, 150.0)
	canvas.add_child(_make_line(156, 170, 88, 2, Color(0.85, 0.94, 1.0, 0.80)))
	canvas.add_child(_make_dot(244, 170, 7, Color(0.85, 0.94, 1.0, 0.95)))

	# Lado derecho superior: RB/R1
	var rb_desc = "Sprint / 2x Auto" if mode == "FOOTBALL" else "Esquive"
	_place_icon_row(canvas, 412, 46, ic_rb, Vector2(30, 22), rb_desc, Color(1.0, 0.72, 0.76, 1.0), true, 174.0)
	canvas.add_child(_make_line(362, 56, 46, 2, Color(1.0, 0.35, 0.4, 0.75)))
	canvas.add_child(_make_line(362, 56, 2, 22, Color(1.0, 0.35, 0.4, 0.75)))
	canvas.add_child(_make_dot(362, 78, 6, Color(1.0, 0.35, 0.4, 0.95)))

	# Lado derecho: 4 Botones Kenney con acciones claras y rutas L sin cruces
	var act_top = "Pase al hueco" if mode == "FOOTBALL" else "Golpe Fuerte"
	var act_left = ("Tiro (Mantener)" if is_pes else "Centro / Robo") if mode == "FOOTBALL" else "Combo Rapido"
	var act_right = ("Centro / Robo" if is_pes else "Tiro (Mantener)") if mode == "FOOTBALL" else "Esquive"
	var act_bot = "Pase / Robo" if mode == "FOOTBALL" else "Patada"

	var col_top = Color(0.28, 0.92, 0.50, 1.0)
	var col_right = Color(1.0, 0.38, 0.42, 1.0)
	var col_bot = Color(0.36, 0.76, 1.0, 1.0)
	var col_left = Color(0.94, 0.48, 0.84, 1.0)

	# 1. Top (Y / Triangulo) -> centro en (364, 110)
	canvas.add_child(_make_line(364, 110, 44, 2, col_top))
	canvas.add_child(_make_dot(364, 110, 6, col_top))
	_place_icon_row(canvas, 412, 98, ic_top, Vector2(24, 24), act_top, col_top, true, 174.0)

	# 2. Right (B / Circulo) -> centro en (386, 129)
	canvas.add_child(_make_line(386, 129, 2, 8, col_right))
	canvas.add_child(_make_line(386, 136, 22, 2, col_right))
	canvas.add_child(_make_dot(386, 129, 6, col_right))
	_place_icon_row(canvas, 412, 124, ic_right, Vector2(24, 24), act_right, col_right, true, 174.0)

	# 3. Bottom (A / Cruz) -> centro en (366, 148)
	canvas.add_child(_make_line(366, 148, 2, 17, col_bot))
	canvas.add_child(_make_line(366, 164, 42, 2, col_bot))
	canvas.add_child(_make_dot(366, 148, 6, col_bot))
	_place_icon_row(canvas, 412, 152, ic_bot, Vector2(24, 24), act_bot, col_bot, true, 174.0)

	# 4. Left (X / Cuadrado) -> centro en (346, 129)
	canvas.add_child(_make_line(346, 129, 2, 64, col_left))
	canvas.add_child(_make_line(346, 192, 62, 2, col_left))
	canvas.add_child(_make_dot(346, 129, 6, col_left))
	_place_icon_row(canvas, 412, 180, ic_left, Vector2(24, 24), act_left, col_left, true, 174.0)

	# Inferior centro: Tactica + Pausa
	var sys_bar = HBoxContainer.new()
	sys_bar.rect_position = Vector2(80, 260)
	sys_bar.rect_size = Vector2(428, 26)
	sys_bar.alignment = BoxContainer.ALIGN_CENTER
	sys_bar.add_constant_override("separation", 10)
	if mode == "FOOTBALL":
		sys_bar.add_child(_make_icon(ic_sh, Vector2(22, 22)))
		sys_bar.add_child(_make_lbl("Tactica", Color(0.84, 0.90, 0.98, 1.0), 11))
		sys_bar.add_child(_make_lbl("  |  ", Color(0.45, 0.55, 0.70, 1.0), 11))
	sys_bar.add_child(_make_icon(ic_op, Vector2(22, 22)))
	sys_bar.add_child(_make_lbl("Pausa", Color(0.84, 0.90, 0.98, 1.0), 11))
	canvas.add_child(sys_bar)

static func _draw_keyboard_diagram(canvas: Control, mode: String, is_pes: bool) -> void:
	# Teclas reales de Kenney Input Prompts
	var q_txt = "Pedir/Manual" if mode == "FOOTBALL" else "Guardia"
	var w_txt = "Sprint / 2x" if mode == "FOOTBALL" else "Esquive"
	_place_kb_key(canvas, 38, 32, "keyboard_q.png", Vector2(44, 44), q_txt, Color(0.35, 0.90, 1.0, 1.0), false)
	_place_kb_key(canvas, 148, 32, "keyboard_w.png", Vector2(44, 44), w_txt, Color(1.0, 0.40, 0.44, 1.0), false)

	var a_txt = ("Tiro" if is_pes else "Centro") if mode == "FOOTBALL" else "Combo"
	var s_txt = "Pase Hueco" if mode == "FOOTBALL" else "Fuerte"
	_place_kb_key(canvas, 56, 98, "keyboard_a.png", Vector2(44, 44), a_txt, Color(0.94, 0.48, 0.84, 1.0), true)
	_place_kb_key(canvas, 166, 98, "keyboard_s.png", Vector2(44, 44), s_txt, Color(0.28, 0.92, 0.50, 1.0), true)

	var z_txt = "Pase / Robo" if mode == "FOOTBALL" else "Combo"
	var x_txt = ("Centro" if is_pes else "Tiro (Carga)") if mode == "FOOTBALL" else "Fuerte"
	_place_kb_key(canvas, 76, 174, "keyboard_z.png", Vector2(44, 44), z_txt, Color(0.36, 0.76, 1.0, 1.0), true)
	_place_kb_key(canvas, 186, 174, "keyboard_x.png", Vector2(44, 44), x_txt, Color(1.0, 0.38, 0.42, 1.0), true)

	if mode == "FIGHT":
		_place_kb_key(canvas, 278, 174, "keyboard_c.png", Vector2(44, 44), "Patada", Color(0.36, 0.76, 1.0, 1.0), true)

	# Zona derecha: Tab, Enter/Esc y Cruceta de Flechas Kenney
	_place_kb_key(canvas, 358, 30, "keyboard_tab.png", Vector2(46, 44), "Tactica" if mode == "FOOTBALL" else "", Color(0.8, 0.88, 0.96, 1.0), false)
	_place_kb_key(canvas, 442, 30, "keyboard_enter.png", Vector2(46, 44), "Pausa", Color(1.0, 0.84, 0.35, 1.0), false)
	_place_kb_key(canvas, 494, 30, "keyboard_escape.png", Vector2(46, 44), "", Color(1.0, 0.84, 0.35, 1.0), false)

	_place_kb_key(canvas, 430, 108, "keyboard_arrow_up.png", Vector2(42, 42), "Saltar" if mode == "FIGHT" else "", Color(0.75, 0.90, 1.0, 1.0), false)
	_place_kb_key(canvas, 384, 152, "keyboard_arrow_left.png", Vector2(42, 42), "", Color(0.75, 0.90, 1.0, 1.0), true)
	_place_kb_key(canvas, 430, 152, "keyboard_arrow_down.png", Vector2(42, 42), "Mover y Apuntar", Color(0.84, 0.92, 1.0, 1.0), true)
	_place_kb_key(canvas, 476, 152, "keyboard_arrow_right.png", Vector2(42, 42), "", Color(0.75, 0.90, 1.0, 1.0), true)

	# Franja inferior: combinacion Furia / Tactica con iconos reales
	var tip_bar = HBoxContainer.new()
	tip_bar.rect_position = Vector2(40, 254)
	tip_bar.rect_size = Vector2(508, 28)
	tip_bar.alignment = BoxContainer.ALIGN_CENTER
	tip_bar.add_constant_override("separation", 5)
	if mode == "FOOTBALL":
		tip_bar.add_child(_make_icon("keyboard_q.png", Vector2(24, 24)))
		tip_bar.add_child(_make_lbl("+", Color(1, 0.84, 0.25, 1), 12))
		tip_bar.add_child(_make_icon("keyboard_w.png", Vector2(24, 24)))
		tip_bar.add_child(_make_lbl("Duelo (100%)", Color(1.0, 0.84, 0.25, 1.0), 11))
		tip_bar.add_child(_make_lbl("   |   ", Color(0.45, 0.55, 0.70, 1.0), 11))
		tip_bar.add_child(_make_icon("keyboard_space.png", Vector2(36, 24)))
		tip_bar.add_child(_make_lbl("Cambiar Tactica", Color(0.84, 0.90, 0.98, 1.0), 11))
	else:
		tip_bar.add_child(_make_icon("keyboard_q.png", Vector2(24, 24)))
		tip_bar.add_child(_make_lbl("+", Color(1, 0.84, 0.25, 1), 12))
		tip_bar.add_child(_make_icon("keyboard_w.png", Vector2(24, 24)))
		tip_bar.add_child(_make_lbl("Ataque Furia (100%)", Color(1.0, 0.84, 0.25, 1.0), 11))
	canvas.add_child(tip_bar)
