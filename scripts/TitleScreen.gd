extends Control

onready var start_button = $CenterContainer/CardPanel/MarginContainer/VBoxContainer/StartButton
onready var continue_button = $CenterContainer/CardPanel/MarginContainer/VBoxContainer/ContinueButton
onready var admin_button = $CenterContainer/CardPanel/MarginContainer/VBoxContainer/AdminButton
onready var config_button = $ConfigButton if has_node("ConfigButton") else null
onready var bg_texture = $Background/TextureRect if has_node("Background/TextureRect") else null

var admin_overlay = null
var _btn_base_x: Dictionary = {}
var _bg_tween = null

func _ready() -> void:
	if start_button:
		start_button.connect("pressed", self, "_on_StartButton_pressed")
	if continue_button:
		continue_button.connect("pressed", self, "_on_ContinueButton_pressed")
	if admin_button:
		admin_button.visible = false
		admin_button.connect("pressed", self, "_on_AdminButton_pressed")
	if config_button:
		config_button.connect("pressed", self, "_on_ConfigButton_pressed")

	_connect_tekken_button_fx()
	_refresh_continue_state()
	_setup_admin_overlay()
	_setup_focus()

	var so = get_node_or_null("/root/SettingsOverlay")
	if so and so.has_signal("settings_closed") and not so.is_connected("settings_closed", self, "_setup_focus"):
		so.connect("settings_closed", self, "_setup_focus")

func _input(event) -> void:
	var so = get_node_or_null("/root/SettingsOverlay")
	if so and so.has_method("is_open") and so.is_open():
		return

	if admin_overlay and admin_overlay.visible:
		if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE):
			admin_overlay.visible = false
			get_tree().set_input_as_handled()
			_setup_focus()
		return

	var is_esc = (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_ESCAPE)
	var is_joy_start = (event is InputEventJoypadButton and event.pressed and (event.button_index == JOY_BUTTON_11 or event.button_index == JOY_BUTTON_9))
	if is_esc or is_joy_start:
		get_tree().set_input_as_handled()
		_on_ConfigButton_pressed()

func _refresh_continue_state() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var save_exists = gs.has_save() if (gs and gs.has_method("has_save")) else false
	if continue_button:
		continue_button.visible = save_exists
		continue_button.disabled = not save_exists

func _setup_admin_overlay() -> void:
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
	get_tree().change_scene("res://scenes/MainGame.tscn")

func _on_ContinueButton_pressed() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("load_progress"):
		gs.load_progress()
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

func _on_btn_mouse_entered(btn) -> void:
	if btn and btn.visible and not btn.disabled:
		btn.grab_focus()

func _on_btn_focus_entered(btn, idx: int) -> void:
	if not btn or not is_inside_tree():
		return
	var bid = btn.get_instance_id()
	if not _btn_base_x.has(bid):
		_btn_base_x[bid] = btn.rect_position.x
	var base_x: float = float(_btn_base_x[bid])
	var tw = get_tree().create_tween()
	tw.tween_property(btn, "rect_position:x", base_x + 14.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_animate_bg_camera_shift(idx)

func _on_btn_focus_exited(btn) -> void:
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
	var offset_x: float = clamp((float(idx) - 1.5) * -10.0, -18.0, 18.0)
	var zoom_scale: float = 1.06 + float(idx % 3) * 0.015
	if _bg_tween and _bg_tween.is_valid():
		_bg_tween.kill()
	_bg_tween = get_tree().create_tween().set_parallel(true)
	_bg_tween.tween_property(bg_texture, "rect_position:x", offset_x, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_bg_tween.tween_property(bg_texture, "rect_scale", Vector2(zoom_scale, zoom_scale), 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
