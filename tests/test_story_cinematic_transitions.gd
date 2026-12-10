extends SceneTree

# Test: Verifica estética Tekken 8 (StyleBoxFlat biselados, CPUParticles2D, Badges, BalanceBar)
# y transiciones narrativas por viñetas en TitleScreen, SettingsMenu y MainGame.

func _init() -> void:
	print("==================================================")
	print("[TEST] Estética Tekken 8 y Viñetas Cinematográficas")
	print("==================================================")

	var gs = root.get_node_or_null("GameSettings")
	assert(gs != null, "GameSettings autoload debe existir")
	gs.reset_save()

	# 1. MenuTheme.tres: StyleBoxFlat biselado y transparente en reposo
	var theme_res = load("res://scenes/fonts/MenuTheme.tres")
	assert(theme_res != null, "MenuTheme.tres debe cargar")
	var btn_style = theme_res.get_stylebox("normal", "Button")
	assert(btn_style is StyleBoxFlat, "Botón normal debe usar StyleBoxFlat")
	assert(btn_style.bg_color.a == 0.0, "Botón normal debe ser transparente en reposo")
	assert(btn_style.border_width_left == 3, "Borde izquierdo sutil = 3")
	assert(btn_style.corner_radius_top_left == 12 and btn_style.corner_radius_bottom_right == 12, "Esquinas asimétricas biseladas 12/0/12/0")
	assert(btn_style.corner_radius_top_right == 0 and btn_style.corner_radius_bottom_left == 0, "Esquinas opuestas en 0")
	print("  -> MenuTheme Tekken 8 StyleBoxFlat: OK")

	# 1b. PlayerStatsHUD autoload compacto (<= 44 px) y visibilidad por fase
	var stats_hud = root.get_node_or_null("PlayerStatsHUD")
	assert(stats_hud != null and stats_hud.bar_panel != null, "PlayerStatsHUD debe existir como Autoload")
	assert(stats_hud.bar_panel.rect_min_size.y <= 44.0, "PlayerStatsHUD debe tener altura <= 44 px")
	for hidden_phase in ["CREATE_PLAYER", "PROLOGUE_HIT", "SELECT_ACADEMY", "ENDING"]:
		gs.story_phase = hidden_phase
		stats_hud.refresh_stats()
		assert(stats_hud.visible == false, "PlayerStatsHUD debe ocultarse en %s" % hidden_phase)
	for visible_phase in ["LEAGUE", "MID_J4_OFFER", "AMBUSH_J6_BRAWL", "POST_J8_CHOICE", "FINAL_BRAWL"]:
		gs.story_phase = visible_phase
		stats_hud.refresh_stats()
		assert(stats_hud.visible == true, "PlayerStatsHUD debe mostrarse en %s" % visible_phase)
	print("  -> PlayerStatsHUD barra superior compacta y visibilidad por fase: OK")

	# 1c. Tipografía Games.ttf unificada en fuentes de menú y cuerpo
	for font_path in ["res://scenes/fonts/MenuFont.tres", "res://scenes/fonts/MenuSubtitleFont.tres", "res://scenes/fonts/MenuTitleFont.tres", "res://scenes/fonts/BodyGamesFont.tres"]:
		var f = load(font_path)
		assert(f != null and f.font_data != null and "Games.ttf" in str(f.font_data.font_path), "%s debe usar Games.ttf" % font_path)
	print("  -> Tipografía Games.ttf unificada: OK")

	# 2. TitleScreen: CPUParticles2D + CardPanel biselado
	var title_scene = load("res://scenes/TitleScreen.tscn")
	assert(title_scene != null, "TitleScreen.tscn debe cargar")
	var title = title_scene.instance()
	root.add_child(title)
	assert(title.get_node_or_null("Background/SparksRed") is CPUParticles2D, "TitleScreen debe usar CPUParticles2D rojas")
	assert(title.get_node_or_null("Background/SparksBlue") is CPUParticles2D, "TitleScreen debe usar CPUParticles2D azules")
	title.queue_free()
	print("  -> TitleScreen atmósfera CPUParticles2D: OK")

	# 3. SettingsMenu: PanelContainer biselado
	var so = root.get_node_or_null("SettingsOverlay")
	assert(so != null, "SettingsOverlay debe existir")
	var settings_panel = so.get_node_or_null("ModalRoot/CenterContainer/PanelContainer")
	assert(settings_panel != null, "SettingsMenu PanelContainer debe existir")
	var sp_style = settings_panel.get_stylebox("panel")
	assert(sp_style is StyleBoxFlat and sp_style.border_width_left == 6, "SettingsMenu debe usar tarjeta biselada Tekken 8")
	print("  -> SettingsMenu estilo Tekken 8: OK")

	# 4. MainGame: HUD Badges, BalanceProgressBar, CPUParticles2D y Viñetas
	gs.story_phase = "PROLOGUE_HIT"
	var main_scene = load("res://scenes/MainGame.tscn")
	assert(main_scene != null, "MainGame.tscn debe cargar")
	var main = main_scene.instance()
	root.add_child(main)

	assert(main.get_node_or_null("Background/SparksRed") is CPUParticles2D, "MainGame debe usar CPUParticles2D")
	assert(main.badge_matchday_lbl != null and main.badge_discipline_lbl != null, "MainGame debe tener insignias HUD")
	assert(main.balance_progress_bar != null, "MainGame debe tener BalanceProgressBar")
	assert(main.scene_banner_label != null and main.continue_beat_label != null, "MainGame debe tener banner y indicador de viñeta")
	assert(main.continue_beat_label.align == Label.ALIGN_CENTER, "ContinueBeatLabel debe estar centrado")

	# Verificar secuencia de 2 viñetas en PROLOGUE_HIT y cartel temporal por acto
	assert(main._beats_completed == false, "PROLOGUE_HIT debe iniciar en secuencia de viñetas")
	assert(main.left_button.visible == false, "Botones de decisión deben ocultarse durante viñetas")
	assert(main.continue_beat_label.visible == true, "Debe mostrarse indicador de continuar viñeta")
	assert(main.scene_banner_label.visible == true, "ActBanner debe mostrarse al iniciar nuevo acto")

	# Completar typewriter de viñeta 1 -> pasar a viñeta 2 -> completar typewriter -> desplegar decisiones
	main.description_label.percent_visible = 1.0
	main.advance_story_beat()
	assert(main._beat_index == 1, "Debe avanzar a la segunda viñeta")
	assert(main.scene_banner_label.visible == false, "ActBanner debe ocultarse en viñetas siguientes del mismo acto")
	assert(main._beats_completed == false, "Aún falta confirmar la última viñeta")

	main.description_label.percent_visible = 1.0
	main.advance_story_beat()
	assert(main._beats_completed == true, "Debe completar las viñetas")
	assert(main.continue_beat_label.visible == false, "Debe ocultarse indicador al terminar viñetas")
	assert(main.left_button.visible == true, "Debe desplegarse botón de decisión al final de la escena")
	print("  -> Viñetas en PROLOGUE_HIT y despliegue de decisiones: OK")

	# Verificar viñetas en LEAGUE y etiquetas claras de impacto
	gs.story_phase = "LEAGUE"
	main.update_ui()
	assert(main._beats_completed == false, "LEAGUE debe iniciar con viñetas de jornada")
	assert(main.left_button.visible == false, "Botones ocultos durante viñetas de LEAGUE")
	main.description_label.percent_visible = 1.0
	main.advance_story_beat()
	main.description_label.percent_visible = 1.0
	main.advance_story_beat()
	assert(main._beats_completed == true, "LEAGUE debe completar viñetas")
	assert(main.left_button.visible == true and "[CANTERA]" in main.left_button.text, "Botón izquierdo debe mostrar etiqueta [CANTERA]")
	assert(main.right_button.visible == true and "[CALLEJON]" in main.right_button.text, "Botón derecho debe mostrar etiqueta [CALLEJON]")
	assert(main.reset_button == null or main.reset_button.visible == false, "Nueva Carrera no debe mostrarse en barra inferior durante LEAGUE")
	print("  -> Viñetas en LEAGUE y etiquetas [CANTERA]/[CALLEJON]: OK")

	main.queue_free()
	gs.reset_save()

	print("==================================================")
	print("TODAS LAS PRUEBAS TEKKEN 8 Y VIÑETAS PASARON OK")
	print("==================================================")
	quit(0)
