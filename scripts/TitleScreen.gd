extends Control

onready var start_button = $MainLayout/ContentVBox/ButtonsVBox/StartButton
onready var continue_button = $MainLayout/ContentVBox/ButtonsVBox/ContinueButton
onready var admin_button = $MainLayout/ContentVBox/ButtonsVBox/AdminButton
onready var config_button = $MainLayout/ContentVBox/ButtonsVBox/ConfigButton if has_node("MainLayout/ContentVBox/ButtonsVBox/ConfigButton") else ($ConfigButton if has_node("ConfigButton") else null)
onready var bg_texture = $Background/TextureRect if has_node("Background/TextureRect") else null

var admin_overlay = null
var _btn_base_x: Dictionary = {}
var _bg_tween = null
var _bg_base_pos: Vector2 = Vector2(-24.0, -16.0)
var _bg_focus_offset: Vector2 = Vector2.ZERO
var _bg_mouse_offset: Vector2 = Vector2.ZERO
var _bg_cur_offset: Vector2 = Vector2.ZERO
var _bg_target_scale: float = 1.04
var _bg_drift_time: float = 0.0
var _footer_legend: HBoxContainer = null
var quit_confirm_panel = null
var quit_confirm_no_btn = null
var quit_confirm_yes_btn = null

func _ready() -> void:
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_music"):
		am.play_music("menu")
	if start_button:
		start_button.connect("pressed", self, "_on_StartButton_pressed")
	if continue_button:
		continue_button.connect("pressed", self, "_on_ContinueButton_pressed")
	if admin_button:
		admin_button.visible = false
		admin_button.connect("pressed", self, "_on_AdminButton_pressed")
	if config_button:
		config_button.connect("pressed", self, "_on_ConfigButton_pressed")

	if bg_texture:
		_bg_base_pos = bg_texture.rect_position

	_connect_tekken_button_fx()
	_refresh_continue_state()
	_setup_admin_overlay()
	_setup_quit_confirm_panel()
	_setup_footer_legend()
	_setup_focus()

	var so = get_node_or_null("/root/SettingsOverlay")
	if so and so.has_signal("settings_closed") and not so.is_connected("settings_closed", self, "_setup_focus"):
		so.connect("settings_closed", self, "_setup_focus")
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_signal("input_device_changed") and not gs.is_connected("input_device_changed", self, "_on_input_device_changed"):
		gs.connect("input_device_changed", self, "_on_input_device_changed")

func _on_input_device_changed(_dev: String) -> void:
	_refresh_footer_legend_items()

func _process(delta: float) -> void:
	if bg_texture:
		_bg_drift_time += delta
		var drift := Vector2(sin(_bg_drift_time * 0.35) * 4.5, cos(_bg_drift_time * 0.28) * 3.0)
		var target_off := _bg_focus_offset + _bg_mouse_offset + drift
		_bg_cur_offset = _bg_cur_offset.linear_interpolate(target_off, clamp(delta * 5.0, 0.0, 1.0))
		bg_texture.rect_position = _bg_base_pos + _bg_cur_offset
		bg_texture.rect_scale = Vector2(_bg_target_scale, _bg_target_scale)

func _setup_footer_legend() -> void:
	if _footer_legend:
		return
	var gs = get_node_or_null("/root/GameSettings")
	var using_pad: bool = gs.is_using_gamepad() if (gs and gs.has_method("is_using_gamepad")) else false
	var is_ps: bool = gs.is_playstation_controller(0) if (gs and gs.has_method("is_playstation_controller")) else false

	var bar = PanelContainer.new()
	bar.name = "FooterLegendBar"
	bar.anchor_left = 0.0
	bar.anchor_top = 1.0
	bar.anchor_right = 1.0
	bar.anchor_bottom = 1.0
	bar.margin_left = 56.0
	bar.margin_top = -46.0
	bar.margin_right = -56.0
	bar.margin_bottom = -12.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.11, 0.78)
	sb.border_color = Color(0.0, 0.831, 1.0, 0.45)
	sb.border_width_left = 3
	sb.corner_radius_top_left = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	bar.add_stylebox_override("panel", sb)
	add_child(bar)

	_footer_legend = HBoxContainer.new()
	_footer_legend.alignment = BoxContainer.ALIGN_BEGIN
	_footer_legend.add_constant_override("separation", 20)
	bar.add_child(_footer_legend)
	_refresh_footer_legend_items()

func _refresh_footer_legend_items() -> void:
	if not _footer_legend:
		return
	for ch in _footer_legend.get_children():
		ch.queue_free()
	var gs = get_node_or_null("/root/GameSettings")
	var using_pad: bool = gs.is_using_gamepad() if (gs and gs.has_method("is_using_gamepad")) else false
	var is_ps: bool = gs.is_playstation_controller(0) if (gs and gs.has_method("is_playstation_controller")) else false

	var accept_ic = "playstation_button_color_cross.png" if (using_pad and is_ps) else ("xbox_button_color_a.png" if using_pad else "keyboard_z.png")
	var cancel_ic = "playstation_button_color_circle.png" if (using_pad and is_ps) else ("xbox_button_color_b.png" if using_pad else "keyboard_escape.png")
	var nav_ic = "playstation_stick_l.png" if (using_pad and is_ps) else ("xbox_stick_l.png" if using_pad else "keyboard_arrow_up.png")

	_add_prompt_chip(_footer_legend, nav_ic, "NAVEGAR")
	_add_prompt_chip(_footer_legend, accept_ic, "SELECCIONAR")
	_add_prompt_chip(_footer_legend, cancel_ic, "SALIR")

func _add_prompt_chip(parent: HBoxContainer, icon_file: String, label_txt: String) -> void:
	var row = HBoxContainer.new()
	row.add_constant_override("separation", 6)
	var path = "res://assets/textures/ui/prompts/" + icon_file
	if ResourceLoader.exists(path):
		var tr = TextureRect.new()
		tr.rect_min_size = Vector2(20, 20)
		tr.expand = true
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = load(path)
		row.add_child(tr)
	var lbl = Label.new()
	lbl.text = label_txt
	lbl.add_font_override("font", preload("res://scenes/fonts/BodyGamesFont.tres"))
	lbl.add_color_override("font_color", Color(0.88, 0.93, 0.98))
	row.add_child(lbl)
	parent.add_child(row)

func _input(event) -> void:
	var so = get_node_or_null("/root/SettingsOverlay")
	if so and so.has_method("is_open") and so.is_open():
		return

	if event is InputEventMouseMotion and bg_texture:
		var vp_size = get_viewport_rect().size
		if vp_size.x > 0.0 and vp_size.y > 0.0:
			var nx = (event.position.x / vp_size.x - 0.5) * 2.0
			var ny = (event.position.y / vp_size.y - 0.5) * 2.0
			_bg_mouse_offset = Vector2(-nx * 5.0, -ny * 3.5)

	if quit_confirm_panel and quit_confirm_panel.visible:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE):
			get_tree().set_input_as_handled()
			_hide_quit_confirm()
		return

	if admin_overlay and admin_overlay.visible:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE):
			admin_overlay.visible = false
			get_tree().set_input_as_handled()
			_setup_focus()
		return

	var is_esc = (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE)
	var is_joy_start = (event is InputEventJoypadButton and event.pressed and (event.button_index == JOY_BUTTON_11 or event.button_index == JOY_BUTTON_9))
	if is_joy_start:
		get_tree().set_input_as_handled()
		_on_ConfigButton_pressed()
	elif event.is_action_pressed("ui_cancel") or is_esc:
		get_tree().set_input_as_handled()
		_show_quit_confirm()

func _setup_quit_confirm_panel() -> void:
	if quit_confirm_panel:
		return
	var layer = CanvasLayer.new()
	layer.name = "QuitConfirmLayer"
	layer.layer = 40
	add_child(layer)

	quit_confirm_panel = PanelContainer.new()
	quit_confirm_panel.name = "QuitConfirmPanel"
	quit_confirm_panel.theme = preload("res://scenes/fonts/MenuTheme.tres")
	quit_confirm_panel.anchor_left = 0.5
	quit_confirm_panel.anchor_top = 0.5
	quit_confirm_panel.anchor_right = 0.5
	quit_confirm_panel.anchor_bottom = 0.5
	quit_confirm_panel.margin_left = -225.0
	quit_confirm_panel.margin_top = -88.0
	quit_confirm_panel.margin_right = 225.0
	quit_confirm_panel.margin_bottom = 88.0
	quit_confirm_panel.visible = false
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.071, 0.114, 0.96)
	sb.border_color = Color(0.0, 0.831, 1.0, 0.92)
	sb.border_width_left = 6
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 2
	sb.corner_radius_top_left = 14
	sb.corner_radius_bottom_right = 14
	sb.content_margin_left = 20.0
	sb.content_margin_right = 20.0
	sb.content_margin_top = 16.0
	sb.content_margin_bottom = 16.0
	quit_confirm_panel.add_stylebox_override("panel", sb)
	layer.add_child(quit_confirm_panel)

	var vbox = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGN_CENTER
	vbox.add_constant_override("separation", 18)
	quit_confirm_panel.add_child(vbox)

	var lbl = Label.new()
	lbl.text = "Cerrar Gekitotsu Turf Pitch?"
	lbl.align = Label.ALIGN_CENTER
	lbl.add_font_override("font", preload("res://scenes/fonts/MenuSubtitleFont.tres"))
	lbl.add_color_override("font_color", Color(1.0, 0.82, 0.4, 1.0))
	lbl.add_color_override("font_color_shadow", Color(0, 0, 0, 0.9))
	lbl.add_constant_override("shadow_offset_x", 1)
	lbl.add_constant_override("shadow_offset_y", 2)
	vbox.add_child(lbl)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGN_CENTER
	hbox.add_constant_override("separation", 18)
	vbox.add_child(hbox)

	quit_confirm_no_btn = Button.new()
	quit_confirm_no_btn.name = "QuitNoButton"
	quit_confirm_no_btn.text = "No"
	quit_confirm_no_btn.rect_min_size = Vector2(120, 38)
	quit_confirm_no_btn.connect("pressed", self, "_hide_quit_confirm")
	hbox.add_child(quit_confirm_no_btn)

	quit_confirm_yes_btn = Button.new()
	quit_confirm_yes_btn.name = "QuitYesButton"
	quit_confirm_yes_btn.text = "Si, Salir"
	quit_confirm_yes_btn.rect_min_size = Vector2(120, 38)
	quit_confirm_yes_btn.connect("pressed", self, "_on_confirm_quit_game")
	hbox.add_child(quit_confirm_yes_btn)

	quit_confirm_no_btn.focus_neighbour_right = quit_confirm_yes_btn.get_path()
	quit_confirm_no_btn.focus_neighbour_left = quit_confirm_yes_btn.get_path()
	quit_confirm_yes_btn.focus_neighbour_left = quit_confirm_no_btn.get_path()
	quit_confirm_yes_btn.focus_neighbour_right = quit_confirm_no_btn.get_path()

func _show_quit_confirm() -> void:
	_setup_quit_confirm_panel()
	if quit_confirm_panel:
		quit_confirm_panel.visible = true
	if quit_confirm_no_btn:
		quit_confirm_no_btn.grab_focus()

func _hide_quit_confirm() -> void:
	if quit_confirm_panel:
		quit_confirm_panel.visible = false
	_setup_focus()

func _on_confirm_quit_game() -> void:
	get_tree().quit(0)

func _refresh_continue_state() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var save_exists = gs.has_save() if (gs and gs.has_method("has_save")) else false
	if continue_button:
		continue_button.visible = save_exists
		continue_button.disabled = not save_exists

func _setup_admin_overlay() -> void:
	var host = get_node_or_null("/root/AdminConsole")
	if host and host.get("panel") != null and is_instance_valid(host.panel):
		admin_overlay = host.panel
		return
	var admin_script = load("res://scripts/AdminStoryTree.gd")
	if admin_script:
		admin_overlay = Control.new()
		admin_overlay.set_script(admin_script)
		admin_overlay.name = "AdminOverlay"
		admin_overlay.visible = false
		add_child(admin_overlay)

func _toggle_admin_overlay() -> void:
	if admin_overlay:
		admin_overlay.visible = not admin_overlay.visible
		if admin_overlay.visible and admin_overlay.has_method("refresh_tree"):
			admin_overlay.refresh_tree()

func _on_StartButton_pressed() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		if gs.has_method("reset_save"):
			gs.reset_save()
		gs.story_phase = "CREATE_PLAYER"
		gs.ending_id = ""
		if gs.has_method("save_progress"):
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
	var gs_new = get_node_or_null("/root/GameSettings")
	if gs_new and gs_new.has_method("transition_to_scene"):
		gs_new.transition_to_scene("res://scenes/MainGame.tscn", Color(0.0, 0.83, 1.0, 1.0))
	else:
		get_tree().change_scene("res://scenes/MainGame.tscn")

func _on_ContinueButton_pressed() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("load_progress"):
		gs.load_progress()
	if gs and gs.has_method("transition_to_scene"):
		gs.transition_to_scene("res://scenes/MainGame.tscn", Color(1.0, 0.78, 0.24, 1.0))
	else:
		get_tree().change_scene("res://scenes/MainGame.tscn")

func _on_AdminButton_pressed() -> void:
	_toggle_admin_overlay()

func _on_ConfigButton_pressed() -> void:
	var so = get_node_or_null("/root/SettingsOverlay")
	if so and so.has_method("open_menu"):
		so.open_menu()

func update_ui() -> void:
	_refresh_continue_state()

func _setup_focus() -> void:
	var btns = []
	if start_button and start_button.visible:
		btns.append(start_button)
	if continue_button and continue_button.visible and not continue_button.disabled:
		btns.append(continue_button)
	if admin_button and admin_button.visible:
		btns.append(admin_button)
	if config_button and config_button.visible:
		btns.append(config_button)

	var count = btns.size()
	for i in range(count):
		var b = btns[i]
		b.focus_neighbour_top = btns[(i - 1 + count) % count].get_path()
		b.focus_neighbour_bottom = btns[(i + 1) % count].get_path()

	if count > 0:
		btns[0].grab_focus()

func _connect_tekken_button_fx() -> void:
	var all_btns = [start_button, continue_button, admin_button, config_button]
	for i in range(all_btns.size()):
		var b = all_btns[i]
		if not b:
			continue
		if not b.is_connected("focus_entered", self, "_on_btn_focus_entered"):
			b.connect("focus_entered", self, "_on_btn_focus_entered", [b, i])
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
	if not btn.has_focus():
		_reset_btn_x(btn)

func _on_btn_focus_entered(btn, idx: int) -> void:
	if not btn or not is_inside_tree():
		return
	var bid = btn.get_instance_id()
	if not _btn_base_x.has(bid):
		_btn_base_x[bid] = btn.rect_position.x
	var base_x: float = float(_btn_base_x[bid])
	var tw = get_tree().create_tween()
	tw.tween_property(btn, "rect_position:x", base_x + 8.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_animate_bg_camera_shift(idx)

func _on_btn_focus_exited(btn) -> void:
	_reset_btn_x(btn)

func _reset_btn_x(btn) -> void:
	if not btn or not is_inside_tree():
		return
	var bid = btn.get_instance_id()
	if not _btn_base_x.has(bid):
		return
	var base_x: float = float(_btn_base_x[bid])
	var tw = get_tree().create_tween()
	tw.tween_property(btn, "rect_position:x", base_x, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _animate_bg_camera_shift(idx: int) -> void:
	if not bg_texture or not is_inside_tree():
		return
	_bg_focus_offset = Vector2(clamp((float(idx) - 1.0) * -2.5, -3.5, 3.5), float(idx % 2) * -1.5)

func _apply_bg_transform(_duration: float) -> void:
	pass
