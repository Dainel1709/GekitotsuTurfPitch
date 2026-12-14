extends SceneTree

# Test headless para validar navegación unificada de menús y botón Options / START:
# 1. Mapeo estándar de UI en GameSettings (ui_accept, ui_cancel, ui_up/down/left/right, psp_start).
# 2. TitleScreen: foco inicial, abrir/cerrar SettingsOverlay y AdminOverlay con Círculo/Esc.
# 3. MainGame: confirmar volver al título con Círculo/Esc (enfocado en 'No' por seguridad).
# 4. AdminStoryTree: cerrar con ui_cancel.
# 5. PitchHUD y FightArena: menú de pausa navegable con 4 opciones y cambio de controles en vivo.

func _has_key_event(action_name: String, scancode: int) -> bool:
	for ev in InputMap.get_action_list(action_name):
		if ev is InputEventKey and ev.scancode == scancode:
			return true
	return false

func _has_joy_btn(action_name: String, btn_idx: int) -> bool:
	for ev in InputMap.get_action_list(action_name):
		if ev is InputEventJoypadButton and ev.button_index == btn_idx:
			return true
	return false

func _initialize():
	print("==================================================")
	print("[TEST] Navegación Unificada de Menús y Botón Options / START")
	print("==================================================")

	# --------------------------------------------------------------------------
	# 1. Mapeo estándar UI en GameSettings (Teclado + PS4/PS5)
	# --------------------------------------------------------------------------
	print("\n--- 1. Verificando mapeos UI y PS4/PS5 en GameSettings ---")
	var gs = root.get_node_or_null("GameSettings")
	assert(gs != null, "Autoload GameSettings debe existir")
	gs.set_simulated_joy_name("DualSense Wireless Controller")

	assert(_has_key_event("ui_accept", KEY_Z) and _has_key_event("ui_accept", KEY_ENTER), "ui_accept debe tener Z y Enter")
	assert(_has_joy_btn("ui_accept", JOY_BUTTON_1), "ui_accept en PS5 debe ser Cruz (botón 1)")
	assert(_has_key_event("ui_cancel", KEY_X) and _has_key_event("ui_cancel", KEY_ESCAPE), "ui_cancel debe tener X y Escape")
	assert(_has_joy_btn("ui_cancel", JOY_BUTTON_2), "ui_cancel en PS5 debe ser Círculo (botón 2)")
	assert(_has_key_event("psp_start", KEY_ENTER), "psp_start debe tener Enter")
	assert(_has_joy_btn("psp_start", JOY_BUTTON_11) and _has_joy_btn("psp_start", JOY_BUTTON_9), "psp_start debe aceptar botones 9 y 11")
	assert(abs(InputMap.action_get_deadzone("ui_up") - 0.55) < 0.01, "Deadzone de navegación debe ser 0.55")
	print("  -> Mapeo UI PS4/PS5 y Teclado: OK")

	# --------------------------------------------------------------------------
	# 2. TitleScreen: Foco, Options y Volver (ui_cancel)
	# --------------------------------------------------------------------------
	print("\n--- 2. Verificando TitleScreen (Foco, Options y Volver) ---")
	var title_scene = load("res://scenes/TitleScreen.tscn")
	var title = title_scene.instance()
	root.add_child(title)
	assert(title.start_button != null and title.start_button.has_focus(), "StartButton debe tener foco inicial")

	# Simular Options (JOY_BUTTON_9) para abrir SettingsOverlay
	var ev_opt = InputEventJoypadButton.new()
	ev_opt.button_index = JOY_BUTTON_9
	ev_opt.pressed = true
	title._input(ev_opt)
	var so = root.get_node_or_null("SettingsOverlay")
	assert(so != null and so.is_open(), "Options debe abrir SettingsOverlay en TitleScreen")

	# Cerrar SettingsOverlay con ui_cancel
	var ev_cancel = InputEventAction.new()
	ev_cancel.action = "ui_cancel"
	ev_cancel.pressed = true
	so._input(ev_cancel)
	assert(not so.is_open(), "ui_cancel debe cerrar SettingsOverlay")
	assert(title.start_button.has_focus(), "El foco debe regresar a StartButton al cerrar SettingsOverlay")

	# Pulsar ui_cancel en TitleScreen -> abre aviso de cerrar juego enfocado en 'No'
	title._input(ev_cancel)
	assert(title.quit_confirm_panel != null and title.quit_confirm_panel.visible == true, "ui_cancel en TitleScreen debe abrir aviso de salir del juego")
	assert(title.quit_confirm_no_btn != null and title.quit_confirm_no_btn.has_focus(), "El foco del aviso de salida debe estar en 'No'")
	title._input(ev_cancel)
	assert(title.quit_confirm_panel.visible == false, "Segundo ui_cancel debe cerrar el aviso de salida")
	assert(title.start_button.has_focus(), "El foco debe regresar a StartButton tras cancelar salida")
	title.queue_free()
	print("  -> TitleScreen Options + Aviso Salir + Volver + Foco: OK")

	# --------------------------------------------------------------------------
	# 3. MainGame: Confirmación de volver al título y AdminStoryTree
	# --------------------------------------------------------------------------
	print("\n--- 3. Verificando MainGame y AdminStoryTree (ui_cancel) ---")
	var main_scene = load("res://scenes/MainGame.tscn")
	var main = main_scene.instance()
	root.add_child(main)

	# Abrir AdminStoryTree y cerrarlo con ui_cancel
	main.admin_panel.visible = true
	main.admin_panel._input(ev_cancel)
	assert(main.admin_panel.visible == false, "AdminStoryTree debe cerrarse con ui_cancel")

	# Pulsar ui_cancel en MainGame sin subpaneles -> abre confirmación enfocada en 'No'
	main._input(ev_cancel)
	assert(main.title_confirm_panel != null and main.title_confirm_panel.visible == true, "ui_cancel debe abrir diálogo de confirmación de título")
	assert(main.title_confirm_no_btn.has_focus(), "El foco por seguridad debe estar en 'No'")
	main._input(ev_cancel)
	assert(main.title_confirm_panel.visible == false, "Segundo ui_cancel debe cerrar el diálogo de confirmación")
	main.queue_free()
	print("  -> MainGame confirmación segura y AdminStoryTree: OK")

	# --------------------------------------------------------------------------
	# 4. PitchHUD y FightArena: Menú de Pausa Navegable (4 opciones)
	# --------------------------------------------------------------------------
	print("\n--- 4. Verificando Menú de Pausa Navegable en PitchHUD y FightArena ---")
	var pitch_scene = load("res://scenes/FootballPitch.tscn")
	var pitch = pitch_scene.instance()
	root.add_child(pitch)
	var hud = pitch.get_node("PitchHUD")
	hud._toggle_pause()
	assert(paused == true and hud.pause_panel.visible == true, "PitchHUD debe pausar y mostrar PausePanel")
	assert(hud.pause_resume_btn != null and hud.pause_resume_btn.has_focus(), "PauseResumeButton debe tener foco")
	assert(hud.pause_controls_btn != null and hud.pause_restart_btn != null and hud.pause_exit_btn != null, "Debe tener las 4 opciones")
	var prev_scheme = gs.get_control_scheme()
	hud._on_pause_controls_pressed()
	assert(gs.get_control_scheme() != prev_scheme, "Botón de controles en PitchHUD debe alternar GameSettings al instante")
	hud._toggle_pause()
	assert(paused == false, "Reanudar debe quitar pausa")
	pitch.queue_free()

	var arena_scene = load("res://scenes/FightArena.tscn")
	var arena = arena_scene.instance()
	root.add_child(arena)
	arena.toggle_arena_pause()
	assert(arena.is_arena_paused == true and arena.pause_panel.visible == true, "FightArena debe pausar y mostrar ArenaPausePanel")
	assert(arena.pause_resume_btn != null and arena.pause_resume_btn.has_focus(), "ArenaResumeButton debe tener foco")
	var prev_scheme2 = gs.get_control_scheme()
	arena._on_arena_controls_pressed()
	assert(gs.get_control_scheme() != prev_scheme2, "Botón de controles en FightArena debe alternar GameSettings al instante")
	arena.toggle_arena_pause()
	assert(arena.is_arena_paused == false, "Reanudar debe quitar pausa en FightArena")
	arena.queue_free()
	print("  -> Menús de pausa navegables en PitchHUD y FightArena: OK")

	print("\n==================================================")
	print("TODOS LOS TESTS DE NAVEGACIÓN DE MENÚS Y OPTIONS PASARON")
	print("==================================================")
	quit(0)
