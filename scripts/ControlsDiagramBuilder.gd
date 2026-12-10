extends Object

# Constructor de diagrama visual de controles (Mando PS4/PS5 + Teclado)
# para los menús de pausa de PitchHUD y FightArena.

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

static func _make_keycap(key_txt: String, action_txt: String, accent: Color) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_constant_override("separation", 6)
	var cap = PanelContainer.new()
	var sb = _make_box_style(Color(0.08, 0.11, 0.18, 0.96), accent, 4, 1)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	cap.add_stylebox_override("panel", sb)
	cap.rect_min_size = Vector2(72, 22)
	var kl = _make_lbl(key_txt, Color(1, 1, 1, 1), 11, Label.ALIGN_CENTER)
	cap.add_child(kl)
	row.add_child(cap)
	var al = _make_lbl("-> " + action_txt, Color(0.86, 0.92, 0.98, 1), 11, Label.ALIGN_LEFT)
	row.add_child(al)
	return row

static func build_diagram_panel(mode: String = "FOOTBALL", is_pes: bool = false) -> PanelContainer:
	var root_panel = PanelContainer.new()
	root_panel.name = "ControlsDiagramPanel"
	var root_sb = _make_box_style(Color(0.03, 0.05, 0.09, 0.92), Color(0.0, 0.831373, 1.0, 0.75), 10, 2)
	root_sb.content_margin_left = 12.0
	root_sb.content_margin_right = 12.0
	root_sb.content_margin_top = 8.0
	root_sb.content_margin_bottom = 8.0
	root_panel.add_stylebox_override("panel", root_sb)

	var main_vbox = VBoxContainer.new()
	main_vbox.name = "DiagramVBox"
	main_vbox.add_constant_override("separation", 8)
	root_panel.add_child(main_vbox)

	var header = _make_lbl("CONTROLES (MANDO PS4/PS5 Y TECLADO)", Color(1.0, 0.82, 0.4, 1.0), 15, Label.ALIGN_CENTER)
	main_vbox.add_child(header)

	var cols = HBoxContainer.new()
	cols.name = "Columns"
	cols.add_constant_override("separation", 16)
	cols.alignment = BoxContainer.ALIGN_CENTER
	main_vbox.add_child(cols)

	update_diagram_panel(root_panel, mode, is_pes)
	return root_panel

static func update_diagram_panel(root_panel: PanelContainer, mode: String = "FOOTBALL", is_pes: bool = false) -> void:
	if not root_panel:
		return
	var cols = root_panel.find_node("Columns", true, false)
	if not cols:
		return
	for c in cols.get_children():
		c.queue_free()

	# --- COLUMNA 1: MANDO PS4 / PS5 ---
	var pad_box = VBoxContainer.new()
	pad_box.add_constant_override("separation", 4)
	pad_box.add_child(_make_lbl("MANDO PS4 / PS5", Color(0.0, 0.831373, 1.0, 1.0), 13, Label.ALIGN_CENTER))

	var canvas = Control.new()
	canvas.rect_min_size = Vector2(360, 200)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad_box.add_child(canvas)

	# Silueta del mando
	var body = Panel.new()
	body.rect_position = Vector2(85, 58)
	body.rect_size = Vector2(190, 84)
	body.add_stylebox_override("panel", _make_box_style(Color(0.11, 0.14, 0.21, 0.98), Color(0.38, 0.52, 0.72, 0.9), 22, 2))
	canvas.add_child(body)

	var grip_l = Panel.new()
	grip_l.rect_position = Vector2(85, 114)
	grip_l.rect_size = Vector2(46, 56)
	grip_l.add_stylebox_override("panel", _make_box_style(Color(0.11, 0.14, 0.21, 0.98), Color(0.38, 0.52, 0.72, 0.9), 16, 2))
	canvas.add_child(grip_l)

	var grip_r = Panel.new()
	grip_r.rect_position = Vector2(229, 114)
	grip_r.rect_size = Vector2(46, 56)
	grip_r.add_stylebox_override("panel", _make_box_style(Color(0.11, 0.14, 0.21, 0.98), Color(0.38, 0.52, 0.72, 0.9), 16, 2))
	canvas.add_child(grip_r)

	# Touchpad + Share / Options
	var touchpad = Panel.new()
	touchpad.rect_position = Vector2(146, 66)
	touchpad.rect_size = Vector2(68, 32)
	touchpad.add_stylebox_override("panel", _make_box_style(Color(0.06, 0.08, 0.13, 1.0), Color(0.28, 0.36, 0.5, 0.9), 4, 1))
	canvas.add_child(touchpad)

	# L1 / R1
	var l1 = Panel.new()
	l1.rect_position = Vector2(98, 46)
	l1.rect_size = Vector2(42, 14)
	l1.add_stylebox_override("panel", _make_box_style(Color(0.18, 0.24, 0.34, 1.0), Color(0.0, 0.83, 1.0, 1.0), 4, 1))
	canvas.add_child(l1)
	var l1_txt = _make_lbl("L1", Color(1, 1, 1, 1), 10, Label.ALIGN_CENTER)
	l1_txt.rect_position = Vector2(98, 45)
	l1_txt.rect_size = Vector2(42, 14)
	canvas.add_child(l1_txt)

	var r1 = Panel.new()
	r1.rect_position = Vector2(220, 46)
	r1.rect_size = Vector2(42, 14)
	r1.add_stylebox_override("panel", _make_box_style(Color(0.18, 0.24, 0.34, 1.0), Color(1.0, 0.25, 0.32, 1.0), 4, 1))
	canvas.add_child(r1)
	var r1_txt = _make_lbl("R1", Color(1, 1, 1, 1), 10, Label.ALIGN_CENTER)
	r1_txt.rect_position = Vector2(220, 45)
	r1_txt.rect_size = Vector2(42, 14)
	canvas.add_child(r1_txt)

	# Cruceta + Stick Izq
	var dpad = Panel.new()
	dpad.rect_position = Vector2(102, 74)
	dpad.rect_size = Vector2(30, 30)
	dpad.add_stylebox_override("panel", _make_box_style(Color(0.05, 0.07, 0.1, 1.0), Color(0.45, 0.55, 0.7, 0.9), 4, 1))
	canvas.add_child(dpad)
	var l_stick = Panel.new()
	l_stick.rect_position = Vector2(138, 108)
	l_stick.rect_size = Vector2(24, 24)
	l_stick.add_stylebox_override("panel", _make_box_style(Color(0.05, 0.07, 0.1, 1.0), Color(0.0, 0.83, 1.0, 0.9), 12, 2))
	canvas.add_child(l_stick)

	# Botones frontales (Triángulo, Círculo, Cruz, Cuadrado)
	var btn_specs = [
		{"t": "Δ", "pos": Vector2(234, 68), "col": Color(0.25, 0.9, 0.45, 1.0)},
		{"t": "O", "pos": Vector2(250, 82), "col": Color(1.0, 0.28, 0.32, 1.0)},
		{"t": "X", "pos": Vector2(234, 96), "col": Color(0.28, 0.68, 1.0, 1.0)},
		{"t": "□", "pos": Vector2(218, 82), "col": Color(0.92, 0.42, 0.82, 1.0)}
	]
	for b in btn_specs:
		var bp = Panel.new()
		bp.rect_position = b["pos"]
		bp.rect_size = Vector2(15, 15)
		bp.add_stylebox_override("panel", _make_box_style(Color(0.05, 0.07, 0.1, 1.0), b["col"], 7, 1))
		canvas.add_child(bp)
		var bl = _make_lbl(b["t"], b["col"], 10, Label.ALIGN_CENTER)
		bl.rect_position = b["pos"] - Vector2(0, 1)
		bl.rect_size = Vector2(15, 15)
		canvas.add_child(bl)

	# Líneas y etiquetas señalando cada control
	canvas.add_child(_make_line(118, 22, 1, 24, Color(0.0, 0.83, 1.0, 0.8)))
	var l1_lbl = _make_lbl("L1: Control/Pedir" if mode == "FOOTBALL" else "L1: Guardia", Color(0.75, 0.93, 1.0, 1), 10)
	l1_lbl.rect_position = Vector2(4, 6)
	canvas.add_child(l1_lbl)

	canvas.add_child(_make_line(241, 22, 1, 24, Color(1.0, 0.35, 0.4, 0.8)))
	var r1_lbl = _make_lbl("R1: Sprint/2x Auto" if mode == "FOOTBALL" else "R1: Esquive", Color(1.0, 0.75, 0.78, 1), 10)
	r1_lbl.rect_position = Vector2(210, 6)
	canvas.add_child(r1_lbl)

	var l1r1_lbl = _make_lbl("L1+R1: Duelo (Furia 100%)", Color(1.0, 0.85, 0.25, 1.0), 10, Label.ALIGN_CENTER)
	l1r1_lbl.rect_position = Vector2(85, 24)
	l1r1_lbl.rect_size = Vector2(190, 16)
	canvas.add_child(l1r1_lbl)

	canvas.add_child(_make_line(62, 88, 40, 1, Color(0.6, 0.8, 1.0, 0.7)))
	var move_lbl = _make_lbl("Stick/Cruceta:\nMover", Color(0.9, 0.95, 1.0, 1), 10)
	move_lbl.rect_position = Vector2(2, 74)
	canvas.add_child(move_lbl)

	var sys_lbl = _make_lbl("Share: Tactica | Options: Pausa", Color(0.78, 0.84, 0.92, 1), 10, Label.ALIGN_CENTER)
	sys_lbl.rect_position = Vector2(40, 176)
	sys_lbl.rect_size = Vector2(280, 18)
	canvas.add_child(sys_lbl)

	var face_txt = ""
	if mode == "FIGHT":
		face_txt = "□: Combo | Δ: Fuerte | X: Patada\nL1+R1: Furia"
	elif is_pes:
		face_txt = "X: Pase | □: Tiro\nO: Centro | Δ: Hueco"
	else:
		face_txt = "X: Pase | O: Tiro\n□: Centro | Δ: Hueco"
	canvas.add_child(_make_line(266, 88, 20, 1, Color(1.0, 0.85, 0.4, 0.8)))
	var face_lbl = _make_lbl(face_txt, Color(1.0, 0.9, 0.55, 1), 10)
	face_lbl.rect_position = Vector2(268, 72)
	canvas.add_child(face_lbl)

	cols.add_child(pad_box)

	# --- COLUMNA 2: TECLADO ---
	var kb_box = VBoxContainer.new()
	kb_box.add_constant_override("separation", 4)
	kb_box.add_child(_make_lbl("TECLADO (SIN WASD)", Color(1.0, 0.82, 0.4, 1.0), 13, Label.ALIGN_CENTER))

	var keys = []
	if mode == "FIGHT":
		keys = [
			["Flechas", "Moverse / Saltar (Arriba)", Color(0.0, 0.83, 1.0, 0.9)],
			["A / Z", "Golpe Combo", Color(0.92, 0.42, 0.82, 0.9)],
			["X / S", "Golpe Fuerte", Color(0.25, 0.9, 0.45, 0.9)],
			["C", "Patada", Color(0.28, 0.68, 1.0, 0.9)],
			["A + X", "Ataque Furia", Color(1.0, 0.82, 0.3, 0.9)],
			["Q / W", "Guardia / Esquive", Color(1.0, 0.28, 0.32, 0.9)],
			["Enter/Esc", "Pausa / Opciones", Color(0.7, 0.8, 0.9, 0.9)]
		]
	else:
		var z_act = "Pase corto"
		var x_act = "Centro" if is_pes else "Disparo a puerta"
		var s_act = "Disparo a puerta" if is_pes else "Centro / Bombeado"
		keys = [
			["Flechas", "Mover jugador", Color(0.0, 0.83, 1.0, 0.9)],
			["Q", "Control / Pedir pase", Color(0.0, 0.83, 1.0, 0.9)],
			["W", "Sprint / 2x Autopase", Color(1.0, 0.28, 0.32, 0.9)],
			["Q + W", "Duelo en cancha (100%)", Color(1.0, 0.82, 0.3, 0.9)],
			["Z", z_act, Color(0.28, 0.68, 1.0, 0.9)],
			["X", x_act, Color(1.0, 0.28, 0.32, 0.9)],
			["S", s_act, Color(0.92, 0.42, 0.82, 0.9)],
			["A", "Pase al hueco", Color(0.25, 0.9, 0.45, 0.9)],
			["Espacio", "Tactica (Share)", Color(0.7, 0.8, 0.9, 0.9)],
			["Enter/Esc", "Pausa / Opciones", Color(0.7, 0.8, 0.9, 0.9)]
		]
	for k in keys:
		kb_box.add_child(_make_keycap(k[0], k[1], k[2]))

	cols.add_child(kb_box)
