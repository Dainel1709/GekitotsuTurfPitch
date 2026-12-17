extends CanvasLayer

const DIAGRAM_BUILDER = preload("res://scripts/ControlsDiagramBuilder.gd")

signal settings_closed
signal hub_tab_requested(target_tab)

onready var modal_root = $ModalRoot
onready var main_vbox = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer
onready var cat_controls_btn = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ColumnsHBox/LeftSidebar/CatControlsBtn
onready var cat_audio_btn = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ColumnsHBox/LeftSidebar/CatAudioBtn
onready var cat_display_btn = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ColumnsHBox/LeftSidebar/CatDisplayBtn
onready var save_close_button = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/SaveCloseButton

onready var controls_page = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ColumnsHBox/RightContentPane/ContentPages/ControlsPage
onready var diagram_slot = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ColumnsHBox/RightContentPane/ContentPages/ControlsPage/DiagramSlot
onready var scheme_button = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ColumnsHBox/RightContentPane/ContentPages/ControlsPage/SchemeButton
onready var scheme_desc_label = get_node_or_null("ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ColumnsHBox/RightContentPane/ContentPages/ControlsPage/SchemeDescLabel")

onready var audio_page = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ColumnsHBox/RightContentPane/ContentPages/AudioPage
onready var music_value_label = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ColumnsHBox/RightContentPane/ContentPages/AudioPage/MusicHBox/MusicValueLabel
onready var music_slider = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ColumnsHBox/RightContentPane/ContentPages/AudioPage/MusicSlider
onready var sfx_value_label = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ColumnsHBox/RightContentPane/ContentPages/AudioPage/SfxHBox/SfxValueLabel
onready var sfx_slider = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ColumnsHBox/RightContentPane/ContentPages/AudioPage/SfxSlider

onready var display_page = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ColumnsHBox/RightContentPane/ContentPages/DisplayPage
onready var fullscreen_check = $ModalRoot/CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ColumnsHBox/RightContentPane/ContentPages/DisplayPage/FullscreenCheck

var _btn_base_x: Dictionary = {}
var _hub_mode: bool = false
var _hub_tabs_bar: HBoxContainer = null
var _tab_l_icon: TextureRect = null
var _tab_r_icon: TextureRect = null
var _diagram_panel = null
var _active_category: String = "CONTROLS"
var _graphics_btn: Button = null

func _ready() -> void:
	pause_mode = Node.PAUSE_MODE_PROCESS
	if modal_root:
		modal_root.visible = false

	if cat_controls_btn:
		cat_controls_btn.connect("focus_entered", self, "_select_category", ["CONTROLS"])
		cat_controls_btn.connect("pressed", self, "_focus_category_content", ["CONTROLS"])
	if cat_audio_btn:
		cat_audio_btn.connect("focus_entered", self, "_select_category", ["AUDIO"])
		cat_audio_btn.connect("pressed", self, "_focus_category_content", ["AUDIO"])
	if cat_display_btn:
		cat_display_btn.connect("focus_entered", self, "_select_category", ["DISPLAY"])
		cat_display_btn.connect("pressed", self, "_focus_category_content", ["DISPLAY"])

	if scheme_button:
		scheme_button.connect("pressed", self, "_on_scheme_pressed")
	if music_slider:
		music_slider.connect("value_changed", self, "_on_music_changed")
	if sfx_slider:
		sfx_slider.connect("value_changed", self, "_on_sfx_changed")
	if fullscreen_check:
		fullscreen_check.connect("toggled", self, "_on_fullscreen_toggled")
	if save_close_button:
		save_close_button.connect("pressed", self, "close_and_save")

	_setup_hub_tabs_bar()
	_setup_diagram_preview()
	_setup_graphics_quality_option()
	_setup_focus_neighbours()
	_connect_tekken_button_fx()
	_sync_ui_from_settings()
	_select_category("CONTROLS")

	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_signal("input_device_changed") and not gs.is_connected("input_device_changed", self, "_on_input_device_changed"):
		gs.connect("input_device_changed", self, "_on_input_device_changed")

func _on_input_device_changed(_dev: String) -> void:
	_refresh_hub_tab_icons()
	if is_open():
		_update_scheme_labels()

func _load_prompt_icon(kind: String):
	var gs = get_node_or_null("/root/GameSettings")
	var using_pad: bool = gs.is_using_gamepad() if (gs and gs.has_method("is_using_gamepad")) else false
	var is_ps: bool = gs.is_playstation_controller(0) if (gs and gs.has_method("is_playstation_controller")) else false
	var fname = "keyboard_q.png"
	if kind == "l1":
		fname = "playstation_trigger_l1.png" if (using_pad and is_ps) else ("xbox_lb.png" if using_pad else "keyboard_q.png")
	elif kind == "r1":
		fname = "playstation_trigger_r1.png" if (using_pad and is_ps) else ("xbox_rb.png" if using_pad else "keyboard_w.png")
	var path = "res://assets/textures/ui/prompts/" + fname
	return load(path) if ResourceLoader.exists(path) else null

func _setup_diagram_preview() -> void:
	if _diagram_panel or not diagram_slot:
		return
	var gs = get_node_or_null("/root/GameSettings")
	var is_pes = (gs and gs.has_method("get_control_scheme") and gs.get_control_scheme() == 1)
	_diagram_panel = DIAGRAM_BUILDER.build_diagram_panel("FOOTBALL", is_pes)
	diagram_slot.add_child(_diagram_panel)

func _setup_hub_tabs_bar() -> void:
	if _hub_tabs_bar or not main_vbox:
		return
	_hub_tabs_bar = HBoxContainer.new()
	_hub_tabs_bar.name = "HubTabsBar"
	_hub_tabs_bar.alignment = BoxContainer.ALIGN_CENTER
	_hub_tabs_bar.add_constant_override("separation", 10)
	_hub_tabs_bar.visible = false
	main_vbox.add_child(_hub_tabs_bar)
	main_vbox.move_child(_hub_tabs_bar, 0)

	_tab_l_icon = TextureRect.new()
	_tab_l_icon.rect_min_size = Vector2(22, 22)
	_tab_l_icon.expand = true
	_tab_l_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hub_tabs_bar.add_child(_tab_l_icon)

	var b_shop = Button.new()
	b_shop.text = "Tienda"
	b_shop.rect_min_size = Vector2(138, 32)
	b_shop.focus_mode = Control.FOCUS_NONE
	b_shop.connect("pressed", self, "_request_hub_tab", ["SHOP"])
	_hub_tabs_bar.add_child(b_shop)

	var b_rpg = Button.new()
	b_rpg.text = "Personaje"
	b_rpg.rect_min_size = Vector2(138, 32)
	b_rpg.focus_mode = Control.FOCUS_NONE
	b_rpg.connect("pressed", self, "_request_hub_tab", ["RPG"])
	_hub_tabs_bar.add_child(b_rpg)

	var b_cfg = Button.new()
	b_cfg.text = "Config"
	b_cfg.rect_min_size = Vector2(138, 32)
	b_cfg.disabled = true
	b_cfg.focus_mode = Control.FOCUS_NONE
	var cfg_sb = StyleBoxFlat.new()
	cfg_sb.bg_color = Color(0.18, 0.14, 0.05, 0.95)
	cfg_sb.border_color = Color(1.0, 0.82, 0.35, 1.0)
	cfg_sb.border_width_left = 4
	cfg_sb.border_width_top = 1
	cfg_sb.border_width_right = 1
	cfg_sb.border_width_bottom = 2
	cfg_sb.corner_radius_top_left = 10
	cfg_sb.corner_radius_bottom_right = 10
	b_cfg.add_stylebox_override("disabled", cfg_sb)
	b_cfg.add_color_override("font_color_disabled", Color(1.0, 0.88, 0.45, 1.0))
	_hub_tabs_bar.add_child(b_cfg)

	_tab_r_icon = TextureRect.new()
	_tab_r_icon.rect_min_size = Vector2(22, 22)
	_tab_r_icon.expand = true
	_tab_r_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hub_tabs_bar.add_child(_tab_r_icon)
	_refresh_hub_tab_icons()

func _refresh_hub_tab_icons() -> void:
	if _tab_l_icon:
		_tab_l_icon.texture = _load_prompt_icon("l1")
	if _tab_r_icon:
		_tab_r_icon.texture = _load_prompt_icon("r1")

func _select_category(cat_id: String) -> void:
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
			b.modulate = Color(1.08, 0.96, 0.65, 1.0) if k == cat_id else Color(0.85, 0.90, 0.96, 0.9)

	if cat_id == "CONTROLS":
		_update_scheme_labels()

func _focus_category_content(cat_id: String) -> void:
	cat_id = cat_id.to_upper()
	_select_category(cat_id)
	match cat_id:
		"CONTROLS":
			if scheme_button:
				scheme_button.grab_focus()
		"AUDIO":
			if music_slider:
				music_slider.grab_focus()
		"DISPLAY":
			if fullscreen_check:
				fullscreen_check.grab_focus()

func _request_hub_tab(target_tab: String) -> void:
	if modal_root:
		modal_root.visible = false
	_hub_mode = false
	if _hub_tabs_bar:
		_hub_tabs_bar.visible = false
	emit_signal("hub_tab_requested", target_tab)

func _input(event) -> void:
	if not is_open():
		return
	if _hub_mode:
		var prev_tab = event.is_action_pressed("psp_l") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_Q) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_4)
		var next_tab = event.is_action_pressed("psp_r") or (event is InputEventKey and event.pressed and not event.echo and event.scancode == KEY_W) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_5)
		if prev_tab:
			get_tree().set_input_as_handled()
			_request_hub_tab("RPG")
			return
		elif next_tab:
			get_tree().set_input_as_handled()
			_request_hub_tab("SHOP")
			return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("psp_start"):
		get_tree().set_input_as_handled()
		close_and_save()

func is_open() -> bool:
	return modal_root != null and modal_root.visible

func open_menu(hub_mode: bool = false) -> void:
	_hub_mode = hub_mode
	if _hub_tabs_bar:
		_hub_tabs_bar.visible = _hub_mode
	_refresh_hub_tab_icons()
	_sync_ui_from_settings()
	_select_category("CONTROLS")
	if modal_root:
		modal_root.visible = true
	if scheme_button:
		scheme_button.grab_focus()
	elif cat_controls_btn:
		cat_controls_btn.grab_focus()

func close_and_save() -> void:
	_hub_mode = false
	if _hub_tabs_bar:
		_hub_tabs_bar.visible = false
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		if gs.has_method("apply_audio_and_display_settings"):
			gs.apply_audio_and_display_settings()
		if gs.has_method("save_progress"):
			gs.save_progress({})
	if modal_root:
		modal_root.visible = false
	emit_signal("settings_closed")

func _sync_ui_from_settings() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if not gs:
		return

	_update_scheme_labels()

	var m_pct = int(round(clamp(gs.music_volume, 0.0, 1.0) * 100.0))
	var s_pct = int(round(clamp(gs.sfx_volume, 0.0, 1.0) * 100.0))

	if music_slider:
		music_slider.value = m_pct
	if music_value_label:
		music_value_label.text = "%d%%" % m_pct

	if sfx_slider:
		sfx_slider.value = s_pct
	if sfx_value_label:
		sfx_value_label.text = "%d%%" % s_pct

	if fullscreen_check:
		fullscreen_check.pressed = bool(gs.fullscreen_enabled)
	_update_graphics_label()

func _update_scheme_labels() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if not gs:
		return
	var is_pes = (gs.get_control_scheme() == gs.ControlScheme.PES_ALTERNATIVE)
	if scheme_button:
		scheme_button.text = "Esquema: Alternativo (PES)" if is_pes else "Esquema: Clasico (FIFA)"
	if scheme_desc_label:
		if is_pes:
			scheme_desc_label.text = "TIRO: CUADRADO  |  CENTRO: CIRCULO  |  PASE: CRUZ"
		else:
			scheme_desc_label.text = "TIRO: CIRCULO  |  CENTRO: CUADRADO  |  PASE: CRUZ"
	if _diagram_panel:
		DIAGRAM_BUILDER.update_diagram_panel(_diagram_panel, "FOOTBALL", is_pes)

func _on_scheme_pressed() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("toggle_control_scheme"):
		gs.toggle_control_scheme()
	_update_scheme_labels()

func _on_music_changed(val: float) -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		gs.music_volume = clamp(val / 100.0, 0.0, 1.0)
		if gs.has_method("apply_audio_and_display_settings"):
			gs.apply_audio_and_display_settings()
	if music_value_label:
		music_value_label.text = "%d%%" % int(round(val))

func _on_sfx_changed(val: float) -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		gs.sfx_volume = clamp(val / 100.0, 0.0, 1.0)
		if gs.has_method("apply_audio_and_display_settings"):
			gs.apply_audio_and_display_settings()
	if sfx_value_label:
		sfx_value_label.text = "%d%%" % int(round(val))

func _setup_graphics_quality_option() -> void:
	if not display_page or _graphics_btn:
		return
	var btn := Button.new()
	btn.name = "GraphicsQualityButton"
	btn.rect_min_size = Vector2(0, 44)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.connect("pressed", self, "_on_graphics_quality_pressed")
	display_page.add_child(btn)
	if fullscreen_check and fullscreen_check.get_parent() == display_page:
		display_page.move_child(btn, fullscreen_check.get_index() + 1)
	_graphics_btn = btn
	_update_graphics_label()

func _update_graphics_label() -> void:
	if not _graphics_btn:
		return
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("get_graphics_quality_label"):
		_graphics_btn.text = "Graficos: %s" % gs.get_graphics_quality_label()
	else:
		_graphics_btn.text = "Graficos: Auto"

func _on_graphics_quality_pressed() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs and gs.has_method("cycle_graphics_quality"):
		gs.cycle_graphics_quality()
	_update_graphics_label()

func _on_fullscreen_toggled(button_pressed: bool) -> void:
	var gs = get_node_or_null("/root/GameSettings")
	if gs:
		gs.fullscreen_enabled = button_pressed
		if gs.has_method("apply_audio_and_display_settings"):
			gs.apply_audio_and_display_settings()

func _setup_focus_neighbours() -> void:
	var sidebar = []
	for c in [cat_controls_btn, cat_audio_btn, cat_display_btn, save_close_button]:
		if c:
			sidebar.append(c)

	for i in range(sidebar.size()):
		var cur = sidebar[i]
		cur.focus_neighbour_top = sidebar[(i - 1 + sidebar.size()) % sidebar.size()].get_path()
		cur.focus_neighbour_bottom = sidebar[(i + 1) % sidebar.size()].get_path()

	if cat_controls_btn and scheme_button:
		cat_controls_btn.focus_neighbour_right = scheme_button.get_path()
		scheme_button.focus_neighbour_left = cat_controls_btn.get_path()
		scheme_button.focus_neighbour_top = cat_controls_btn.get_path()
		scheme_button.focus_neighbour_bottom = cat_audio_btn.get_path() if cat_audio_btn else cat_controls_btn.get_path()

	if cat_audio_btn and music_slider and sfx_slider:
		cat_audio_btn.focus_neighbour_right = music_slider.get_path()
		music_slider.focus_neighbour_top = cat_audio_btn.get_path()
		music_slider.focus_neighbour_bottom = sfx_slider.get_path()
		sfx_slider.focus_neighbour_top = music_slider.get_path()
		sfx_slider.focus_neighbour_bottom = cat_audio_btn.get_path()

	if cat_display_btn and fullscreen_check:
		cat_display_btn.focus_neighbour_right = fullscreen_check.get_path()
		fullscreen_check.focus_neighbour_left = cat_display_btn.get_path()
		fullscreen_check.focus_neighbour_top = cat_display_btn.get_path()
		if _graphics_btn:
			fullscreen_check.focus_neighbour_bottom = _graphics_btn.get_path()
			_graphics_btn.focus_neighbour_left = cat_display_btn.get_path()
			_graphics_btn.focus_neighbour_top = fullscreen_check.get_path()
			_graphics_btn.focus_neighbour_bottom = save_close_button.get_path() if save_close_button else cat_display_btn.get_path()
		else:
			fullscreen_check.focus_neighbour_bottom = save_close_button.get_path() if save_close_button else cat_display_btn.get_path()

func _connect_tekken_button_fx() -> void:
	for b in [cat_controls_btn, cat_audio_btn, cat_display_btn, save_close_button, scheme_button, fullscreen_check, _graphics_btn]:
		if not b:
			continue
		if not b.is_connected("mouse_entered", self, "_on_btn_mouse_entered"):
			b.connect("mouse_entered", self, "_on_btn_mouse_entered", [b])

func _on_btn_mouse_entered(btn) -> void:
	if btn and btn.visible and not btn.disabled:
		btn.grab_focus()
