extends Spatial

# FootballPitch.gd - Controlador de Cancha y Gestión de Plantillas 11 vs 11

const KitPalette = preload("res://scripts/KitPaletteManager.gd")

var shared_mesh: CapsuleMesh = null
var shared_shape: CapsuleShape = null
var _pitch_anims_cache: Dictionary = {}
var _player_kit: Dictionary = {}
var _rival_kit: Dictionary = {}
var _ally_gk_kit: Dictionary = {}
var _rival_gk_kit: Dictionary = {}
var _shared_ryu_mats: Dictionary = {}
var _shared_ally_mats: Dictionary = {}
var _shared_rival_mats: Dictionary = {}
var _shared_ally_gk_mats: Dictionary = {}
var _shared_rival_gk_mats: Dictionary = {}
var _shared_ref_mats: Dictionary = {}
var _shared_blob_mesh: PlaneMesh = null
var _shared_blob_mat: ShaderMaterial = null

var mat_teammate: SpatialMaterial = null
var mat_opponent: SpatialMaterial = null
var mat_ally_gk: SpatialMaterial = null
var mat_rival_gk: SpatialMaterial = null

var current_rival_formation: String = "4-4-2"
var rival_formations: Array = ["4-4-2", "5-2-3", "4-3-3", "5-3-2"]
var current_rival_formation_idx: int = 0
var is_training_mode: bool = false
var current_training_stage: int = 1
var current_training_rep: int = 0
var admin_ai_frozen: bool = false

func _ready() -> void:
	var am = get_node_or_null("/root/AudioManager")
	if am:
		if am.has_method("stop_music"):
			am.stop_music()
		if am.has_method("play_ambience"):
			am.play_ambience("stadium", 2.0)
	add_to_group("football_pitch")
	var gs = get_node_or_null("/root/GameSettings")
	is_training_mode = (gs != null and "pitch_mode" in gs and gs.pitch_mode == "TRAINING")
	_setup_stadium_model()
	_setup_stadium_lighting()
	_apply_stylized_pitch_ground()
	_init_shared_resources()
	_init_team_kits_and_anims()
	ensure_11v11_roster()
	apply_formations()
	ensure_referee_and_rules()
	_attach_all_pitch_visuals()
	if not is_training_mode:
		call_deferred("_start_initial_match_kickoff")

func _start_initial_match_kickoff() -> void:
	if not is_inside_tree():
		return
	var tree = get_tree()
	if not tree or tree.current_scene != self:
		return
	var rules_list = tree.get_nodes_in_group("match_rules")
	if rules_list.size() > 0 and rules_list[0].has_method("trigger_match_start_countdown"):
		rules_list[0].trigger_match_start_countdown(3.0)

func _disable_shadow_casting_recursive(node: Node) -> void:
	if node is GeometryInstance:
		(node as GeometryInstance).cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadow_casting_recursive(child)

func _setup_stadium_model() -> void:
	# Ocultar geometría duplicada del GLB (césped plano Object_3 y porterías Object_21)
	# para evitar Z-fighting y solapamiento con PitchGround y GoalsVisual.
	var stadium = get_node_or_null("StadiumModel/EstadioProyect")
	if not stadium:
		return
	for mesh_name in ["Object_3", "Object_21", "Object_13"]:
		var node = stadium.find_node(mesh_name, true, false)
		if node and node is VisualInstance:
			node.visible = false
	_disable_shadow_casting_recursive(stadium)
	for extra_name in ["PitchLines", "GoalsVisual", "StadiumStands"]:
		var extra_node = get_node_or_null(extra_name)
		if extra_node:
			_disable_shadow_casting_recursive(extra_node)

func _setup_stadium_lighting() -> void:
	# Iluminación cinematográfica Golden Hour (estética Sifu / FIFA Street: cálido solar + sombras azul cielo)
	var we = get_node_or_null("StadiumWorldEnv") as WorldEnvironment
	if not we:
		we = WorldEnvironment.new()
		we.name = "StadiumWorldEnv"
		add_child(we)

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := ProceduralSky.new()
	sky.sky_top_color = Color(0.14, 0.34, 0.66)
	sky.sky_horizon_color = Color(0.94, 0.72, 0.46)
	sky.sky_curve = 0.22
	sky.ground_bottom_color = Color(0.12, 0.17, 0.22)
	sky.ground_horizon_color = Color(0.54, 0.48, 0.42)
	sky.sun_color = Color(1.0, 0.88, 0.62)
	sky.sun_latitude = 26.0
	sky.sun_longitude = 36.0
	sky.sun_energy = 1.35
	env.background_sky = sky
	env.ambient_light_color = Color(0.42, 0.56, 0.78)
	env.ambient_light_energy = 0.40
	env.ambient_light_sky_contribution = 0.32
	env.fog_enabled = true
	env.fog_color = Color(0.74, 0.68, 0.64)
	env.fog_depth_begin = 68.0
	env.fog_depth_end = 185.0
	env.fog_depth_curve = 1.2
	we.environment = env

	var sun = get_node_or_null("DirectionalLight") as DirectionalLight
	if sun:
		sun.rotation_degrees = Vector3(-38.0, 36.0, 0.0)
		sun.light_color = Color(1.0, 0.89, 0.72)
		sun.light_energy = 0.90
		sun.shadow_enabled = false

	var fill = get_node_or_null("StadiumFillLight") as DirectionalLight
	if not fill:
		fill = DirectionalLight.new()
		fill.name = "StadiumFillLight"
		add_child(fill)
	fill.rotation_degrees = Vector3(-24.0, -144.0, 0.0)
	fill.light_color = Color(0.50, 0.72, 1.0)
	fill.light_energy = 0.34
	fill.shadow_enabled = false

	# Aplicar shader Toon pictórico al estadio y porterías para unificarlo con jugadores y césped
	for stad_node_name in ["StadiumModel", "GoalsVisual"]:
		var sn = get_node_or_null(stad_node_name)
		if sn:
			KitPalette.apply_environment_toon_shader(sn, Color(0.30, 0.40, 0.62), Color(1.0, 0.94, 0.80), 1.0, 0.032, 0.12)

func _apply_stadium_toon_lighting(mat_dict: Dictionary) -> void:
	for k in mat_dict.keys():
		var m = mat_dict[k]
		if m is ShaderMaterial:
			m.set_shader_param("stage_tint", Color(1.0, 0.96, 0.89))
			m.set_shader_param("shadow_tint", Color(0.56, 0.64, 0.80))
			m.set_shader_param("shadow_floor", 0.24)
			m.set_shader_param("rim_color", Color(1.0, 0.90, 0.62))
			m.set_shader_param("rim_strength", 0.24)
			m.set_shader_param("stage_exposure", 0.96)

func _apply_stylized_pitch_ground() -> void:
	var pitch_ground = get_node_or_null("PitchGround")
	if pitch_ground and pitch_ground is MeshInstance:
		pitch_ground.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		var turf_shader = load("res://shaders/turf_stylized.shader")
		if turf_shader:
			var smat = ShaderMaterial.new()
			smat.shader = turf_shader
			pitch_ground.material_override = smat

	var stad_ground = get_node_or_null("StadiumGround")
	if stad_ground and stad_ground is MeshInstance:
		stad_ground.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		var surround_shader = load("res://shaders/stadium_surround.shader")
		if surround_shader:
			var smat = ShaderMaterial.new()
			smat.shader = surround_shader
			stad_ground.material_override = smat
		else:
			var amat = SpatialMaterial.new()
			amat.albedo_color = Color("5a626b")
			amat.roughness = 0.88
			stad_ground.material_override = amat

func ensure_referee_and_rules() -> void:
	var referees = get_tree().get_nodes_in_group("referee")
	if referees.empty():
		var ref_script = load("res://scripts/Referee.gd")
		if ref_script:
			var ref_node = KinematicBody.new()
			ref_node.name = "Referee"
			ref_node.set_script(ref_script)
			ref_node.translation = Vector3(-6.0, 0.8, 0.0)
			add_child(ref_node)
	if is_training_mode:
		for r in get_tree().get_nodes_in_group("referee"):
			r.set_process(false)
			r.set_physics_process(false)
			if r is Spatial:
				r.visible = false

	var rules_nodes = get_tree().get_nodes_in_group("match_rules")
	if rules_nodes.empty():
		var rules_script = load("res://scripts/MatchRules.gd")
		if rules_script:
			var rules_node = Node.new()
			rules_node.name = "MatchRules"
			rules_node.set_script(rules_script)
			add_child(rules_node)

func _init_shared_resources() -> void:
	if not shared_mesh:
		shared_mesh = CapsuleMesh.new()
		shared_mesh.radius = 0.4
		shared_mesh.mid_height = 0.8

	if not shared_shape:
		shared_shape = CapsuleShape.new()
		shared_shape.radius = 0.4
		shared_shape.height = 0.8

	if not mat_teammate:
		mat_teammate = SpatialMaterial.new()
		mat_teammate.albedo_color = Color(0.0, 0.8, 0.85, 1.0) # Cyan / Azul
		mat_teammate.roughness = 0.4

	if not mat_opponent:
		mat_opponent = SpatialMaterial.new()
		mat_opponent.albedo_color = Color(0.85, 0.22, 0.22, 1.0) # Rojo
		mat_opponent.roughness = 0.4

	if not mat_ally_gk:
		mat_ally_gk = SpatialMaterial.new()
		mat_ally_gk.albedo_color = Color(0.2, 0.2, 0.75, 1.0) # Azul oscuro
		mat_ally_gk.roughness = 0.4

	if not mat_rival_gk:
		mat_rival_gk = SpatialMaterial.new()
		mat_rival_gk.albedo_color = Color(0.3, 0.3, 0.3, 1.0) # Gris oscuro
		mat_rival_gk.roughness = 0.5

func _init_team_kits_and_anims() -> void:
	var gs = get_node_or_null("/root/GameSettings")
	var academy = gs.academy_name if (gs and "academy_name" in gs) else ""
	var matchday: int = 1
	if get_tree() and get_tree().root and get_tree().root.has_meta("gtp_stats"):
		matchday = int(get_tree().root.get_meta("gtp_stats").get("matchday", 1))
	elif gs and gs.has_method("load_progress"):
		matchday = int(gs.load_progress().get("matchday", 1))

	_player_kit = KitPalette.get_academy_kit(academy) if academy != "" else KitPalette.get_ryu_default_kit()
	_rival_kit = KitPalette.get_rival_kit(matchday, _player_kit)
	_ally_gk_kit = KitPalette.get_goalkeeper_kit(true, _rival_kit)
	_rival_gk_kit = KitPalette.get_goalkeeper_kit(false, _rival_kit)
	_pitch_anims_cache = KitPalette.load_pitch_animations()

	_shared_blob_mesh = PlaneMesh.new()
	_shared_blob_mesh.size = Vector2(1.18, 1.18)
	_shared_blob_mat = ShaderMaterial.new()
	_shared_blob_mat.shader = KitPalette.SHADER_BLOB_SHADOW

	_shared_ryu_mats = KitPalette.build_kit_material_set(_player_kit, true)
	_shared_ally_mats = KitPalette.build_kit_material_set(_player_kit, false)
	_shared_rival_mats = KitPalette.build_kit_material_set(_rival_kit, false)
	_shared_ally_gk_mats = KitPalette.build_kit_material_set(_ally_gk_kit, false)
	_shared_rival_gk_mats = KitPalette.build_kit_material_set(_rival_gk_kit, false)
	_shared_ref_mats = KitPalette.build_kit_material_set(KitPalette.get_referee_kit(), false)
	for mset in [_shared_ryu_mats, _shared_ally_mats, _shared_rival_mats, _shared_ally_gk_mats, _shared_rival_gk_mats, _shared_ref_mats]:
		_apply_stadium_toon_lighting(mset)

func _attach_all_pitch_visuals() -> void:
	for p in get_tree().get_nodes_in_group("player"):
		KitPalette.attach_pitch_character(p, _player_kit, _pitch_anims_cache, _shared_ryu_mats, true, _shared_blob_mesh, _shared_blob_mat)
		var ring = p.get_node_or_null("IndicatorRing")
		if ring and ring is Spatial:
			ring.visible = true

	for t in get_tree().get_nodes_in_group("teammates"):
		KitPalette.attach_pitch_character(t, _player_kit, _pitch_anims_cache, _shared_ally_mats, false, _shared_blob_mesh, _shared_blob_mat)

	for opp in get_tree().get_nodes_in_group("opponents"):
		KitPalette.attach_pitch_character(opp, _rival_kit, _pitch_anims_cache, _shared_rival_mats, false, _shared_blob_mesh, _shared_blob_mat)

	for gk in get_tree().get_nodes_in_group("goalkeepers"):
		var is_ally = ("is_player_team" in gk and gk.is_player_team)
		KitPalette.attach_pitch_character(gk, _ally_gk_kit if is_ally else _rival_gk_kit, _pitch_anims_cache, _shared_ally_gk_mats if is_ally else _shared_rival_gk_mats, false, _shared_blob_mesh, _shared_blob_mat)

	var ref_kit = KitPalette.get_referee_kit()
	for r in get_tree().get_nodes_in_group("referee"):
		KitPalette.attach_pitch_character(r, ref_kit, _pitch_anims_cache, _shared_ref_mats, false, _shared_blob_mesh, _shared_blob_mat)

# Devuelve únicamente los jugadores de campo de un grupo (excluyendo porteros)
func _get_field_actors(group_name: String) -> Array:
	var result: Array = []
	for actor in get_tree().get_nodes_in_group(group_name):
		if not ("role" in actor and actor.role == "goalkeeper"):
			result.append(actor)
	return result

func ensure_11v11_roster() -> void:
	var ai_actors = get_node_or_null("AIActors")
	if not ai_actors:
		ai_actors = Spatial.new()
		ai_actors.name = "AIActors"
		add_child(ai_actors)

	# 1. Asegurar Equipo Aliado (1 GK aliado + 9 compañeros IA + Ryu = 11 jugadores)
	var ally_gks = []
	for gk in get_tree().get_nodes_in_group("goalkeepers"):
		if "is_player_team" in gk and gk.is_player_team:
			ally_gks.append(gk)

	if ally_gks.empty():
		var ally_gk = _create_player_node("AllyGoalkeeper", "goalkeeper", true, mat_ally_gk)
		ai_actors.add_child(ally_gk)

	var allies = _get_field_actors("teammates")
	var needed_teammates = 9 - allies.size()
	for i in range(needed_teammates):
		var t_idx = allies.size() + i + 1
		var t_node = _create_player_node("Teammate" + str(t_idx), "teammate", true, mat_teammate)
		ai_actors.add_child(t_node)

	# 2. Asegurar Equipo Rival (1 GK rival + 10 rivales IA = 11 jugadores)
	var rival_gks = []
	for gk in get_tree().get_nodes_in_group("goalkeepers"):
		if "is_player_team" in gk and not gk.is_player_team:
			rival_gks.append(gk)

	if rival_gks.empty():
		var rival_gk = _create_player_node("RivalGoalkeeper", "goalkeeper", false, mat_rival_gk)
		ai_actors.add_child(rival_gk)

	var opponents = _get_field_actors("opponents")
	var needed_opponents = 10 - opponents.size()
	for i in range(needed_opponents):
		var o_idx = opponents.size() + i + 1
		var o_node = _create_player_node("Opponent" + str(o_idx), "opponent", false, mat_opponent)
		ai_actors.add_child(o_node)

func _create_player_node(node_name: String, role: String, is_player_team: bool, mat: SpatialMaterial) -> KinematicBody:
	var body = KinematicBody.new()
	body.name = node_name
	var ai_script = load("res://scripts/FootballAI.gd")
	body.set_script(ai_script)
	body.role = role
	body.is_player_team = is_player_team

	var mesh_inst = MeshInstance.new()
	mesh_inst.name = "BodyMesh"
	mesh_inst.mesh = shared_mesh
	mesh_inst.transform = Transform(Basis().rotated(Vector3.RIGHT, deg2rad(90)), Vector3.ZERO)
	mesh_inst.set_surface_material(0, mat)
	body.add_child(mesh_inst)

	var col = CollisionShape.new()
	col.name = "CollisionShape"
	col.shape = shared_shape
	col.transform = Transform(Basis().rotated(Vector3.RIGHT, deg2rad(90)), Vector3.ZERO)
	body.add_child(col)

	body.collision_layer = 1
	body.collision_mask = 7

	var kit: Dictionary = _rival_kit
	var shared_mats: Dictionary = _shared_rival_mats
	if role == "goalkeeper":
		kit = _ally_gk_kit if is_player_team else _rival_gk_kit
		shared_mats = _shared_ally_gk_mats if is_player_team else _shared_rival_gk_mats
	elif is_player_team:
		kit = _player_kit
		shared_mats = _shared_ally_mats
	KitPalette.attach_pitch_character(body, kit, _pitch_anims_cache, shared_mats, false, _shared_blob_mesh, _shared_blob_mat)
	return body

func apply_formations() -> void:
	apply_ally_formation_4213()

	var matchday = 1
	if get_tree() and get_tree().root and get_tree().root.has_meta("gtp_stats"):
		matchday = int(get_tree().root.get_meta("gtp_stats").get("matchday", 1))
	else:
		var gs = get_node_or_null("/root/GameSettings")
		if gs and gs.has_method("load_progress"):
			matchday = int(gs.load_progress().get("matchday", 1))

	current_rival_formation_idx = int(max(0, matchday - 1)) % rival_formations.size()
	set_rival_formation(rival_formations[current_rival_formation_idx])

func apply_ally_formation_4213() -> void:
	# 1. Ryu como ST en tridente ofensivo (punto de saque, Z = 0.6)
	var players = get_tree().get_nodes_in_group("player")
	for p in players:
		if p is Spatial:
			p.set("tactical_slot", "ST")
			p.set("home_position", Vector3(0.0, 0.8, 0.6))
			p.set("initial_position", Vector3(0.0, 0.8, 0.6))
			p.global_transform.origin = Vector3(0.0, 0.8, 0.6)

	# 2. Portero Aliado en Sur (Z = +50.2, X = 0.0 — centrado en portería FIFA 105m)
	for gk in get_tree().get_nodes_in_group("goalkeepers"):
		if "is_player_team" in gk and gk.is_player_team:
			gk.tactical_slot = "GK"
			gk.home_position = Vector3(0.0, 0.8, 50.2)
			gk.initial_position = Vector3(0.0, 0.8, 50.2)
			gk.formation_name = "4-2-1-3"
			gk.global_transform.origin = Vector3(0.0, 0.8, 50.2)

	# 3. 9 Compañeros IA en 4-2-1-3 (todos en campo Sur, Z >= 0.0, ancho 68m)
	var slots = [
		{"slot": "LB", "pos": Vector3(-24.0, 0.8, 19.5)},
		{"slot": "LCB", "pos": Vector3(-8.5, 0.8, 21.0)},
		{"slot": "RCB", "pos": Vector3(8.5, 0.8, 21.0)},
		{"slot": "RB", "pos": Vector3(24.0, 0.8, 19.5)},
		{"slot": "LDM", "pos": Vector3(-9.5, 0.8, 12.5)},
		{"slot": "RDM", "pos": Vector3(9.5, 0.8, 12.5)},
		{"slot": "CAM", "pos": Vector3(0.0, 0.8, 6.5)},
		{"slot": "LW", "pos": Vector3(-22.5, 0.8, 2.2)},
		{"slot": "RW", "pos": Vector3(22.5, 0.8, 2.2)}
	]
	var teammates = _get_field_actors("teammates")
	for i in range(min(teammates.size(), slots.size())):
		var tm = teammates[i]
		tm.tactical_slot = slots[i]["slot"]
		tm.home_position = slots[i]["pos"]
		tm.initial_position = slots[i]["pos"]
		tm.formation_name = "4-2-1-3"
		tm.global_transform.origin = slots[i]["pos"]

func set_rival_formation(form_name: String) -> void:
	current_rival_formation = form_name
	current_rival_formation_idx = rival_formations.find(form_name)
	if current_rival_formation_idx == -1:
		current_rival_formation_idx = 0

	# Portero Rival en Norte (Z = -50.2, X = 0.0 — centrado en portería FIFA 105m)
	for gk in get_tree().get_nodes_in_group("goalkeepers"):
		if "is_player_team" in gk and not gk.is_player_team:
			gk.tactical_slot = "GK"
			gk.home_position = Vector3(0.0, 0.8, -50.2)
			gk.initial_position = Vector3(0.0, 0.8, -50.2)
			gk.formation_name = form_name
			gk.global_transform.origin = Vector3(0.0, 0.8, -50.2)

	# Todas las posiciones rivales en campo Norte (Z <= -1.5, ancho 68m) para respetar saque inicial
	var formation_slots = {
		"4-4-2": [
			{"slot": "LB", "pos": Vector3(-24.0, 0.8, -19.5)},
			{"slot": "LCB", "pos": Vector3(-8.5, 0.8, -21.0)},
			{"slot": "RCB", "pos": Vector3(8.5, 0.8, -21.0)},
			{"slot": "RB", "pos": Vector3(24.0, 0.8, -19.5)},
			{"slot": "LM", "pos": Vector3(-22.5, 0.8, -10.5)},
			{"slot": "LCM", "pos": Vector3(-8.0, 0.8, -11.0)},
			{"slot": "RCM", "pos": Vector3(8.0, 0.8, -11.0)},
			{"slot": "RM", "pos": Vector3(22.5, 0.8, -10.5)},
			{"slot": "LST", "pos": Vector3(-6.5, 0.8, -2.5)},
			{"slot": "RST", "pos": Vector3(6.5, 0.8, -2.5)}
		],
		"5-2-3": [
			{"slot": "LWB", "pos": Vector3(-25.0, 0.8, -17.5)},
			{"slot": "LCB", "pos": Vector3(-11.5, 0.8, -20.5)},
			{"slot": "CB", "pos": Vector3(0.0, 0.8, -21.5)},
			{"slot": "RCB", "pos": Vector3(11.5, 0.8, -20.5)},
			{"slot": "RWB", "pos": Vector3(25.0, 0.8, -17.5)},
			{"slot": "LCM", "pos": Vector3(-8.0, 0.8, -10.5)},
			{"slot": "RCM", "pos": Vector3(8.0, 0.8, -10.5)},
			{"slot": "LW", "pos": Vector3(-22.0, 0.8, -3.5)},
			{"slot": "ST", "pos": Vector3(0.0, 0.8, -4.0)},
			{"slot": "RW", "pos": Vector3(22.0, 0.8, -3.5)}
		],
		"4-3-3": [
			{"slot": "LB", "pos": Vector3(-24.0, 0.8, -19.5)},
			{"slot": "LCB", "pos": Vector3(-8.5, 0.8, -21.0)},
			{"slot": "RCB", "pos": Vector3(8.5, 0.8, -21.0)},
			{"slot": "RB", "pos": Vector3(24.0, 0.8, -19.5)},
			{"slot": "LCM", "pos": Vector3(-10.5, 0.8, -10.5)},
			{"slot": "CM", "pos": Vector3(0.0, 0.8, -12.0)},
			{"slot": "RCM", "pos": Vector3(10.5, 0.8, -10.5)},
			{"slot": "LW", "pos": Vector3(-22.0, 0.8, -3.5)},
			{"slot": "ST", "pos": Vector3(0.0, 0.8, -4.0)},
			{"slot": "RW", "pos": Vector3(22.0, 0.8, -3.5)}
		],
		"5-3-2": [
			{"slot": "LWB", "pos": Vector3(-25.0, 0.8, -17.5)},
			{"slot": "LCB", "pos": Vector3(-11.5, 0.8, -20.5)},
			{"slot": "CB", "pos": Vector3(0.0, 0.8, -21.5)},
			{"slot": "RCB", "pos": Vector3(11.5, 0.8, -20.5)},
			{"slot": "RWB", "pos": Vector3(25.0, 0.8, -17.5)},
			{"slot": "LCM", "pos": Vector3(-10.5, 0.8, -10.5)},
			{"slot": "CM", "pos": Vector3(0.0, 0.8, -11.5)},
			{"slot": "RCM", "pos": Vector3(10.5, 0.8, -10.5)},
			{"slot": "LST", "pos": Vector3(-6.5, 0.8, -2.5)},
			{"slot": "RST", "pos": Vector3(6.5, 0.8, -2.5)}
		]
	}

	var slots = formation_slots.get(form_name, formation_slots["4-4-2"])
	var opponents = _get_field_actors("opponents")
	for i in range(min(opponents.size(), slots.size())):
		var opp = opponents[i]
		opp.tactical_slot = slots[i]["slot"]
		opp.home_position = slots[i]["pos"]
		opp.initial_position = slots[i]["pos"]
		opp.formation_name = form_name
		# Reposicionar suavemente si está iniciando o en reposición
		if opp.velocity.length_squared() < 0.1:
			opp.global_transform.origin = slots[i]["pos"]

	print("[FootballPitch] Formación táctica rival actualizada a: ", form_name)

# --- API de Consola Admin F12 ("Modo Director") ---

func admin_set_ai_frozen(frozen: bool) -> int:
	admin_ai_frozen = frozen
	var count: int = 0
	var visited: Dictionary = {}
	var tree = get_tree()
	if tree:
		for grp in ["teammates", "opponents", "ai"]:
			for node in tree.get_nodes_in_group(grp):
				if is_instance_valid(node) and not visited.has(node) and node.has_method("set_test_freeze"):
					visited[node] = true
					node.set_test_freeze(frozen, 0.0)
					count += 1
	for child in get_children():
		if is_instance_valid(child) and not visited.has(child) and child.has_method("set_test_freeze"):
			visited[child] = true
			child.set_test_freeze(frozen, 0.0)
			count += 1
	return count

func admin_toggle_ai_frozen() -> bool:
	admin_set_ai_frozen(not admin_ai_frozen)
	return admin_ai_frozen

func admin_trigger_duel(instant: bool = true) -> bool:
	var player_node = get_node_or_null("Player")
	if not player_node and get_tree():
		var players = get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			player_node = players[0]
	if not player_node or not is_instance_valid(player_node):
		return false
	if get_tree():
		get_tree().paused = false
	if player_node.has_method("set_fury"):
		player_node.set_fury(100.0)
	var rival_node = null
	if get_tree():
		var opps = get_tree().get_nodes_in_group("opponents")
		for o in opps:
			if is_instance_valid(o) and o is Spatial:
				if "role" in o and str(o.role) == "goalkeeper":
					continue
				rival_node = o
				break
	if rival_node and player_node is Spatial:
		var p_pos = player_node.global_transform.origin
		rival_node.global_transform.origin = Vector3(p_pos.x + 2.0, p_pos.y, p_pos.z)
	if player_node.has_method("trigger_pitch_brawl"):
		return player_node.trigger_pitch_brawl(instant)
	return false

# -------------------------------------------------------------------------
# Configuración de Ejercicios Estructurados de Entrenamiento (3 Etapas)
# -------------------------------------------------------------------------
func _set_training_actor_state(actor: Node, active: bool, pos: Vector3, facing: Vector3, drill_stage: int) -> void:
	if not actor or not is_instance_valid(actor) or not (actor is Spatial):
		return
	if "training_drill_mode" in actor:
		actor.training_drill_mode = drill_stage if active else 0
	if actor.has_method("reset_position"):
		actor.reset_position()
	if active:
		actor.visible = true
		if actor is CollisionObject:
			actor.collision_layer = 1
			actor.collision_mask = 1
		actor.global_transform.origin = pos
		if "home_position" in actor:
			actor.home_position = pos
		if "initial_position" in actor:
			actor.initial_position = pos
		if "facing_direction" in actor:
			actor.facing_direction = facing.normalized()
		if "target_facing" in actor:
			actor.target_facing = facing.normalized()
		if "is_frozen_for_test" in actor:
			actor.is_frozen_for_test = false
		if "test_freeze_timer" in actor:
			actor.test_freeze_timer = 0.0
	else:
		actor.visible = false
		if actor is CollisionObject:
			actor.collision_layer = 0
			actor.collision_mask = 0
		if "is_frozen_for_test" in actor:
			actor.is_frozen_for_test = true
		if "has_ball" in actor:
			actor.has_ball = false
		if "is_dribbling" in actor:
			actor.is_dribbling = false
		actor.global_transform.origin = Vector3(-42.0 if ("is_player_team" in actor and actor.is_player_team) else 42.0, 0.8, 0.0)

func _place_player_and_ball_for_training(player_pos: Vector3, facing: Vector3) -> void:
	var p = get_node_or_null("Player")
	var b = get_node_or_null("FootballBall")
	var fdir: Vector3 = facing.normalized() if facing.length_squared() > 0.01 else Vector3(0.0, 0.0, -1.0)
	if p and is_instance_valid(p):
		p.global_transform.origin = player_pos
		if "facing_direction" in p:
			p.facing_direction = fdir
		if "velocity" in p:
			p.velocity = Vector3.ZERO
		if "kick_cooldown" in p:
			p.kick_cooldown = 0.0
		if "is_dribbling" in p:
			p.is_dribbling = true
		if "is_ball_controlled" in p:
			p.is_ball_controlled = true
		if "stamina" in p and "max_stamina" in p:
			p.stamina = p.max_stamina
		if "is_exhausted" in p:
			p.is_exhausted = false
	if b and is_instance_valid(b):
		var ball_pos: Vector3 = player_pos + fdir * 0.9
		ball_pos.y = 0.25
		b.global_transform.origin = ball_pos
		if b is RigidBody:
			b.linear_velocity = Vector3.ZERO
			b.angular_velocity = Vector3.ZERO
		if b.has_method("clear_spin"):
			b.clear_spin()

func setup_training_stage(stage: int) -> void:
	if not is_training_mode:
		return
	current_training_stage = stage
	current_training_rep = 0

	var teammates: Array = _get_field_actors("teammates")
	var opponents: Array = _get_field_actors("opponents")
	var ally_gk = null
	var rival_gk = null
	for gk in get_tree().get_nodes_in_group("goalkeepers"):
		if "is_player_team" in gk and gk.is_player_team:
			ally_gk = gk
		else:
			rival_gk = gk

	# Ocultar/pausar primero todos los actores para montar el ejercicio limpio
	for t in teammates:
		_set_training_actor_state(t, false, Vector3.ZERO, Vector3(0, 0, -1), stage)
	for o in opponents:
		_set_training_actor_state(o, false, Vector3.ZERO, Vector3(0, 0, 1), stage)
	if ally_gk:
		_set_training_actor_state(ally_gk, false, Vector3(0, 0.8, 50.2), Vector3(0, 0, -1), stage)
	if rival_gk:
		_set_training_actor_state(rival_gk, false, Vector3(0, 0.8, -50.2), Vector3(0, 0, 1), stage)

	if stage == 1:
		# EJERCICIO 1: Rondo / Precisión de pases (4 compañeros a distintas distancias + 1 rival de sombra)
		var rondo_spots = [
			Vector3(-7.5, 0.8, -6.5),
			Vector3(8.0, 0.8, -6.0),
			Vector3(-2.0, 0.8, -16.5),
			Vector3(11.5, 0.8, -21.0)
		]
		for i in range(min(rondo_spots.size(), teammates.size())):
			_set_training_actor_state(teammates[i], true, rondo_spots[i], Vector3(0.0, 0.0, 1.0), 1)
		if opponents.size() > 0:
			_set_training_actor_state(opponents[0], true, Vector3(-1.5, 0.8, -10.5), Vector3(0.0, 0.0, 1.0), 1)
		_place_player_and_ball_for_training(Vector3(0.0, 0.8, 0.0), Vector3(0.0, 0.0, -1.0))

	elif stage == 2:
		# EJERCICIO 2: Definición a puerta (Portero rival + 1 defensor lateral + 1 compañero apoyo)
		if rival_gk:
			_set_training_actor_state(rival_gk, true, Vector3(0.0, 0.8, -50.2), Vector3(0.0, 0.0, 1.0), 2)
		if opponents.size() > 0:
			_set_training_actor_state(opponents[0], true, Vector3(-7.0, 0.8, -39.5), Vector3(0.0, 0.0, 1.0), 2)
		if teammates.size() > 0:
			_set_training_actor_state(teammates[0], true, Vector3(11.0, 0.8, -33.5), Vector3(-1.0, 0.0, -0.4), 2)
		reset_training_rep(2, 0)

	else:
		# EJERCICIO 3: Regate en sprint y duelo físico (3 defensores escalonados + portero rival)
		if rival_gk:
			_set_training_actor_state(rival_gk, true, Vector3(0.0, 0.8, -50.2), Vector3(0.0, 0.0, 1.0), 3)
		var def_spots = [
			Vector3(0.8, 0.8, -11.5),
			Vector3(-4.0, 0.8, -21.0),
			Vector3(3.5, 0.8, -30.5)
		]
		for i in range(min(def_spots.size(), opponents.size())):
			_set_training_actor_state(opponents[i], true, def_spots[i], Vector3(0.0, 0.0, 1.0), 3)
		_place_player_and_ball_for_training(Vector3(0.0, 0.8, -2.0), Vector3(0.0, 0.0, -1.0))

func reset_training_rep(stage: int = -1, rep_idx: int = -1) -> void:
	if not is_training_mode:
		return
	var st: int = current_training_stage if stage < 0 else stage
	if rep_idx >= 0:
		current_training_rep = rep_idx
	if st == 1:
		_place_player_and_ball_for_training(Vector3(0.0, 0.8, 0.0), Vector3(0.0, 0.0, -1.0))
	elif st == 2:
		var shot_spots = [
			Vector3(0.0, 0.8, -31.5),
			Vector3(-8.5, 0.8, -33.0),
			Vector3(8.5, 0.8, -33.0)
		]
		var idx: int = current_training_rep % shot_spots.size()
		var p_pos: Vector3 = shot_spots[idx]
		var to_goal: Vector3 = Vector3(0.0, 0.0, -52.5) - Vector3(p_pos.x, 0.0, p_pos.z)
		_place_player_and_ball_for_training(p_pos, to_goal)
		# Reposicionar portero y defensor ligero para la siguiente repetición
		for gk in get_tree().get_nodes_in_group("goalkeepers"):
			if "is_player_team" in gk and not gk.is_player_team:
				gk.global_transform.origin = Vector3(0.0, 0.8, -50.2)
				gk.velocity = Vector3.ZERO
				gk.target_velocity = Vector3.ZERO
		var opps = _get_field_actors("opponents")
		if opps.size() > 0 and opps[0].visible:
			var def_x: float = 6.5 if p_pos.x <= 0.0 else -6.5
			opps[0].global_transform.origin = Vector3(def_x, 0.8, -39.5)
			opps[0].velocity = Vector3.ZERO
	else:
		_place_player_and_ball_for_training(Vector3(0.0, 0.8, -2.0), Vector3(0.0, 0.0, -1.0))
