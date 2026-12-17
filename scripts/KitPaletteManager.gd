extends Reference
class_name KitPaletteManager

const PLAYER_MODEL_SCENE = preload("res://assets/models/playerfutblue.glb")
const PLAYER_PITCH_MODEL_SCENE = preload("res://assets/models/playerfutblue_pitch.glb")
const STREET_MODEL_SCENE = preload("res://assets/models/street_fighter.glb")

const PITCH_ANIM_PATHS = {
	"futbol_idle": "res://assets/animations/futbol_idle.glb",
	"futbol_correr": "res://assets/animations/futbol_correr.glb",
	"futbol_sprint": "res://assets/animations/futbol_sprint.glb",
	"futbol_pase_quieto": "res://assets/animations/futbol_pase_quieto.glb",
	"futbol_pase_correr": "res://assets/animations/futbol_pase_correr.glb",
	"futbol_disparo": "res://assets/animations/futbol_disparo.glb",
	"futbol_disparo_quieto": "res://assets/animations/futbol_disparo_quieto.glb",
	"futbol_disparo_correr": "res://assets/animations/futbol_disparo_correr.glb",
	"futbol_tiro_especial": "res://assets/animations/futbol_tiro_especial.glb",
	"futbol_tiro_libre": "res://assets/animations/futbol_tiro_libre.glb",
	"futbol_cabezazo": "res://assets/animations/futbol_cabezazo.glb",
	"futbol_levantarse": "res://assets/animations/futbol_levantarse.glb",
	"futbol_celebrar": "res://assets/animations/futbol_celebrar.glb",
	"futbol_saque_banda": "res://assets/animations/futbol_saque_banda.glb",
	"futbol_ko": "res://assets/animations/futbol_ko.glb",
	"gk_idle": "res://assets/animations/gk_idle.glb",
	"gk_sidestep_l": "res://assets/animations/gk_sidestep_l.glb",
	"gk_sidestep_r": "res://assets/animations/gk_sidestep_r.glb",
	"gk_estirada_l": "res://assets/animations/gk_estirada_l.glb",
	"gk_estirada_r": "res://assets/animations/gk_estirada_r.glb",
	"gk_atajar": "res://assets/animations/gk_atajar.glb",
	"gk_saque_mano": "res://assets/animations/gk_saque_mano.glb",
	"gk_despeje": "res://assets/animations/gk_despeje.glb"
}

const SHADER_TOON = preload("res://shaders/toon_street.shader")
const SHADER_TOON_BAKED = preload("res://shaders/toon_street_baked.shader")
const SHADER_OUTLINE = preload("res://shaders/toon_outline.shader")
const SHADER_BLOB_SHADOW = preload("res://shaders/blob_shadow.shader")
const SHADER_ENV_TOON = preload("res://shaders/toon_environment.shader")
const SHADER_ENV_TOON_BAKED = preload("res://shaders/toon_environment_baked.shader")

const MASK_BODY = preload("res://assets/textures/characters/kit_mask_body.png")
const MASK_TOPS = preload("res://assets/textures/characters/kit_mask_tops.png")
const MASK_BOTTOMS = preload("res://assets/textures/characters/kit_mask_bottoms.png")
const MASK_SHOES = preload("res://assets/textures/characters/kit_mask_shoes.png")
const REF_MASK_TOPS = preload("res://assets/textures/characters/kit_mask_referee_tops.png")

const STREET_MASK_BODY = preload("res://assets/textures/characters/kit_mask_street_body.png")
const STREET_MASK_TOPS = preload("res://assets/textures/characters/kit_mask_street_tops.png")
const STREET_MASK_BOTTOMS = preload("res://assets/textures/characters/kit_mask_street_bottoms.png")

static func get_ryu_default_kit() -> Dictionary:
	return {
		"primary": Color("009ee0"),
		"accent": Color("ffc83d"),
		"trim": Color("f2f5fa"),
		"dark": Color("141926"),
		"skin": Color("e3a682"),
		"hair": Color("191e2d"),
		"iris": Color("00a8e8"),
		"rim": Color("00d4ff")
	}

static func get_academy_kit(academy_name: String) -> Dictionary:
	var kit = get_ryu_default_kit()
	if "Mérida" in academy_name or "Merida" in academy_name:
		kit["primary"] = Color("d61f32")
		kit["accent"] = Color("ffc83d")
		kit["trim"] = Color("f2f5fa")
		kit["dark"] = Color("161a26")
		kit["rim"] = Color("ff4757")
	elif "Barcelona" in academy_name:
		kit["primary"] = Color("004d98")
		kit["accent"] = Color("a50044")
		kit["trim"] = Color("edbb00")
		kit["dark"] = Color("111626")
		kit["rim"] = Color("3b82f6")
	elif "Madrid" in academy_name:
		kit["primary"] = Color("f2f5fa")
		kit["accent"] = Color("2d3a8c")
		kit["trim"] = Color("ffc83d")
		kit["dark"] = Color("1b2236")
		kit["rim"] = Color("ffd166")
	return kit

static func _color_distance(a: Color, b: Color) -> float:
	var dr = a.r - b.r
	var dg = a.g - b.g
	var db = a.b - b.b
	return sqrt(dr * dr + dg * dg + db * db)

static func get_rival_kit(matchday: int, player_kit: Dictionary) -> Dictionary:
	var rival_kits = [
		{"primary": Color("e0243c"), "accent": Color("ffc83d"), "trim": Color("f2f5fa"), "dark": Color("141926"), "rim": Color("ff4d6d")}, # J1 Barrio Norte
		{"primary": Color("7a28cb"), "accent": Color("00d4ff"), "trim": Color("f2f5fa"), "dark": Color("131624"), "rim": Color("a855f7")}, # J2 Deportivo Callejon
		{"primary": Color("ff6b1a"), "accent": Color("141926"), "trim": Color("f2f5fa"), "dark": Color("1a1d28"), "rim": Color("ff9f43")}, # J3 Atletico San Cristobal
		{"primary": Color("1fa85b"), "accent": Color("ffc83d"), "trim": Color("f2f5fa"), "dark": Color("121d1b"), "rim": Color("34d399")}, # J4 Real Chama
		{"primary": Color("242b3d"), "accent": Color("ff2a4b"), "trim": Color("f2f5fa"), "dark": Color("0f131d"), "rim": Color("ff2a4b")}, # J5 Furia del Asfalto
		{"primary": Color("e6a817"), "accent": Color("141926"), "trim": Color("f2f5fa"), "dark": Color("171923"), "rim": Color("ffd166")}, # J6 Titanes de Merida
		{"primary": Color("009e88"), "accent": Color("f2f5fa"), "trim": Color("ffc83d"), "dark": Color("101c22"), "rim": Color("2dd4bf")}, # J7 Guerreros del Cesped
		{"primary": Color("a8184b"), "accent": Color("ffc83d"), "trim": Color("f2f5fa"), "dark": Color("181322"), "rim": Color("f43f5e")}, # J8 Los Andes
	]
	var idx = int(clamp(matchday - 1, 0, rival_kits.size() - 1))
	var chosen: Dictionary = rival_kits[idx].duplicate()

	# Anti-clash check against player's academy kit
	var p_prim: Color = player_kit.get("primary", Color("009ee0"))
	if _color_distance(chosen["primary"], p_prim) < 0.42:
		for candidate in rival_kits:
			if _color_distance(candidate["primary"], p_prim) >= 0.55:
				chosen = candidate.duplicate()
				break

	chosen["skin"] = Color("d89670")
	chosen["hair"] = Color("221c1a")
	chosen["iris"] = Color("ff3b30")
	return chosen

static func get_goalkeeper_kit(is_player_team: bool, rival_kit: Dictionary) -> Dictionary:
	if is_player_team:
		return {
			"primary": Color("2ee874"),
			"accent": Color("141926"),
			"trim": Color("f2f5fa"),
			"dark": Color("10221b"),
			"skin": Color("e3a682"),
			"hair": Color("1c202e"),
			"iris": Color("00d4ff"),
			"rim": Color("34d399")
		}
	var base_prim = Color("ff9f1c")
	if _color_distance(base_prim, rival_kit.get("primary", Color.red)) < 0.45:
		base_prim = Color("8b3dff")
	return {
		"primary": base_prim,
		"accent": Color("141926"),
		"trim": Color("f2f5fa"),
		"dark": Color("181826"),
		"skin": Color("d89670"),
		"hair": Color("261e1a"),
		"iris": Color("ffc83d"),
		"rim": Color("fbbf24")
	}

static func get_random_street_kit(phase: String = "LEAGUE", is_pitch_brawl: bool = false) -> Dictionary:
	if phase == "AMBUSH_J6_BRAWL":
		return {
			"primary": Color("6f22c2"),
			"accent": Color("ffc83d"),
			"trim": Color("f2f5fa"),
			"dark": Color("111420"),
			"skin": Color("c98462"),
			"hair": Color("cfd8e8"),
			"iris": Color("c084fc"),
			"rim": Color("a855f7")
		}
	if phase == "FINAL_BRAWL":
		return {
			"primary": Color("f5b700"),
			"accent": Color("ff2a4b"),
			"trim": Color("f2f5fa"),
			"dark": Color("0d1018"),
			"skin": Color("d89670"),
			"hair": Color("171923"),
			"iris": Color("ff2a4b"),
			"rim": Color("ffc83d")
		}
	if is_pitch_brawl:
		return {
			"primary": Color("e0243c"),
			"accent": Color("ffc83d"),
			"trim": Color("f2f5fa"),
			"dark": Color("141926"),
			"skin": Color("d89670"),
			"hair": Color("2b1d17"),
			"iris": Color("ff3b30"),
			"rim": Color("ff4757")
		}

	var rng = RandomNumberGenerator.new()
	rng.randomize()

	# Paleta urbana realista (sin neones extravagantes ni peinados fantasía)
	var outfit_pool = [
		{"primary": Color("8b2635"), "accent": Color("d4a359"), "dark": Color("181b22"), "rim": Color("c95a66")}, # Burdeos urbano
		{"primary": Color("3f533c"), "accent": Color("c7b28a"), "dark": Color("1a1d1b"), "rim": Color("6e8b69")}, # Verde militar / oliva
		{"primary": Color("2c3e55"), "accent": Color("b8c4d4"), "dark": Color("141923"), "rim": Color("587498")}, # Azul marino / mezclilla
		{"primary": Color("353942"), "accent": Color("b84435"), "dark": Color("14161b"), "rim": Color("7d8597")}, # Grafito / asfalto
		{"primary": Color("5c3a28"), "accent": Color("d19a58"), "dark": Color("1c1614"), "rim": Color("8c5d43")}, # Cuero marrón / ocre
		{"primary": Color("4a4e58"), "accent": Color("e0e4ec"), "dark": Color("191c22"), "rim": Color("7b8190")}, # Gris sudadera / blanco
		{"primary": Color("7c4728"), "accent": Color("d8c8b0"), "dark": Color("1b1716"), "rim": Color("a86843")}, # Terracota / beige
		{"primary": Color("242834"), "accent": Color("c99738"), "dark": Color("11141b"), "rim": Color("5c657d")}, # Negro callejero / oro apagado
	]
	var hair_pool = [
		Color("171920"), # Negro natural
		Color("2c1e16"), # Castaño oscuro
		Color("4a3222"), # Castaño medio
		Color("383a40"), # Gris oscuro / rapado
		Color("5e4532"), # Castaño claro
	]
	var skin_pool = [
		Color("e4ab87"),
		Color("d69670"),
		Color("b97752"),
		Color("8f553b"),
	]

	var pick = outfit_pool[rng.randi_range(0, outfit_pool.size() - 1)]
	return {
		"primary": pick["primary"],
		"accent": pick["accent"],
		"trim": Color("e8ecf2"),
		"dark": pick["dark"],
		"skin": skin_pool[rng.randi_range(0, skin_pool.size() - 1)],
		"hair": hair_pool[rng.randi_range(0, hair_pool.size() - 1)],
		"iris": Color("3b2a22"),
		"rim": pick["rim"]
	}

static func get_referee_kit() -> Dictionary:
	return {
		"is_referee": true,
		"primary": Color("f5d020"),
		"accent": Color("ff3b30"),
		"trim": Color("f2f5fa"),
		"dark": Color("141926"),
		"skin": Color("d89670"),
		"hair": Color("191e2d"),
		"iris": Color("00a8e8"),
		"rim": Color("ffd166")
	}

static func _make_toon_mat(mask_tex: Texture, use_mask: bool, kit: Dictionary, outline_mat: ShaderMaterial = null, solid_color: Color = Color.white, skin_on_black: bool = false) -> ShaderMaterial:
	var mat = ShaderMaterial.new()
	mat.shader = SHADER_TOON
	if use_mask and mask_tex != null:
		mat.set_shader_param("use_mask", 1.0)
		mat.set_shader_param("mask_tex", mask_tex)
	else:
		mat.set_shader_param("use_mask", 0.0)
	mat.set_shader_param("skin_on_black", 1.0 if skin_on_black else 0.0)

	mat.set_shader_param("color_primary", kit.get("primary", Color("009ee0")) if use_mask else solid_color)
	mat.set_shader_param("color_accent", kit.get("accent", Color("ffc83d")))
	mat.set_shader_param("color_trim", kit.get("trim", Color("f2f5fa")))
	mat.set_shader_param("color_dark", kit.get("dark", Color("141926")))
	mat.set_shader_param("color_skin", kit.get("skin", Color("e3a682")))
	mat.set_shader_param("rim_color", kit.get("rim", Color("00d4ff")))
	mat.set_shader_param("rim_strength", 0.24 if outline_mat != null else 0.16)
	if outline_mat != null:
		mat.next_pass = outline_mat
	return mat

static func build_kit_material_set(kit: Dictionary, use_outline: bool = true, is_street_model: bool = false) -> Dictionary:
	var outline_mat: ShaderMaterial = null
	var body_outline_mat: ShaderMaterial = null
	if use_outline:
		outline_mat = ShaderMaterial.new()
		outline_mat.shader = SHADER_OUTLINE
		outline_mat.set_shader_param("outline_color", Color("111520"))
		outline_mat.set_shader_param("outline_width", 0.0014)

		body_outline_mat = ShaderMaterial.new()
		body_outline_mat.shader = SHADER_OUTLINE
		body_outline_mat.set_shader_param("outline_color", Color("1b1922"))
		body_outline_mat.set_shader_param("outline_width", 0.0006)

	var m_body_tex = STREET_MASK_BODY if is_street_model else MASK_BODY
	var m_tops_tex = REF_MASK_TOPS if kit.get("is_referee", false) else (STREET_MASK_TOPS if is_street_model else MASK_TOPS)
	var m_bots_tex = STREET_MASK_BOTTOMS if is_street_model else MASK_BOTTOMS

	var mat_eye_w = SpatialMaterial.new()
	mat_eye_w.albedo_color = Color("eef2f7")
	mat_eye_w.roughness = 0.45
	mat_eye_w.emission_enabled = true
	mat_eye_w.emission = Color("cfd8e3")
	mat_eye_w.emission_energy = 0.18

	var mat_eye_ir = SpatialMaterial.new()
	mat_eye_ir.albedo_color = kit.get("iris", Color("00a8e8"))
	mat_eye_ir.roughness = 0.35
	mat_eye_ir.emission_enabled = true
	mat_eye_ir.emission = kit.get("iris", Color("00a8e8"))
	mat_eye_ir.emission_energy = 0.22

	var mat_pupil = SpatialMaterial.new()
	mat_pupil.albedo_color = Color("0c1018")
	mat_pupil.roughness = 0.50

	return {
		"body": _make_toon_mat(m_body_tex, true, kit, body_outline_mat, Color.white, true),
		"tops": _make_toon_mat(m_tops_tex, true, kit, outline_mat, Color.white, false),
		"bottoms": _make_toon_mat(m_bots_tex, true, kit, outline_mat, Color.white, false),
		"shoes": _make_toon_mat(MASK_SHOES, true, kit, outline_mat, Color.white, false),
		"hair": _make_toon_mat(null, false, kit, outline_mat, kit.get("hair", Color("191e2d")), false),
		"eye_w": mat_eye_w,
		"eye_ir": mat_eye_ir,
		"pupil": mat_pupil
	}

static func apply_material_set(model_root: Node, mats: Dictionary) -> void:
	if not model_root or mats.empty():
		return
	_apply_recursive(
		model_root,
		mats.get("body"),
		mats.get("tops"),
		mats.get("bottoms"),
		mats.get("shoes"),
		mats.get("hair"),
		mats.get("eye_w"),
		mats.get("eye_ir"),
		mats.get("pupil")
	)

static func apply_toon_kit(model_root: Node, kit: Dictionary, use_outline: bool = true, is_street_model: bool = false) -> void:
	if not model_root:
		return
	var mats = build_kit_material_set(kit, use_outline, is_street_model)
	apply_material_set(model_root, mats)

static func _apply_recursive(node: Node, m_body, m_tops, m_bots, m_shoe, m_hair, m_ew, m_eir, m_ep) -> void:
	if node is MeshInstance:
		var mi: MeshInstance = node
		mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		var n_low = mi.name.to_lower()
		for s in range(mi.get_surface_material_count()):
			var sm = mi.get_active_material(s)
			var m_low = sm.resource_name.to_lower() if (sm and sm.resource_name) else ""
			var key = n_low + " " + m_low
			if "eyes" in key or "eye" in n_low:
				if "iris" in m_low:
					mi.set_surface_material(s, m_eir)
				elif "pupil" in m_low:
					mi.set_surface_material(s, m_ep)
				elif s == 1:
					mi.set_surface_material(s, m_eir)
				elif s == 2:
					mi.set_surface_material(s, m_ep)
				else:
					mi.set_surface_material(s, m_ew)
			elif "hair" in key:
				mi.set_surface_material(s, m_hair)
			elif "tops" in key or "top" in key:
				mi.set_surface_material(s, m_tops)
			elif "bottoms" in key or "bottom" in key:
				mi.set_surface_material(s, m_bots)
			elif "shoes" in key or "shoe" in key:
				mi.set_surface_material(s, m_shoe)
			elif "body" in key:
				mi.set_surface_material(s, m_body)
	for child in node.get_children():
		_apply_recursive(child, m_body, m_tops, m_bots, m_shoe, m_hair, m_ew, m_eir, m_ep)

static func _find_anim_player_recursive(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found = _find_anim_player_recursive(child)
		if found:
			return found
	return null

static func load_pitch_animations() -> Dictionary:
	var cache: Dictionary = {}
	for anim_key in PITCH_ANIM_PATHS.keys():
		var path: String = PITCH_ANIM_PATHS[anim_key]
		if not ResourceLoader.exists(path):
			continue
		var scene = load(path)
		if scene == null:
			continue
		var inst = scene.instance()
		var ap = _find_anim_player_recursive(inst)
		if ap:
			var anim_list = ap.get_animation_list()
			if anim_list.size() > 0:
				var chosen = anim_list[0]
				for cand in anim_list:
					if cand != "Idle_Base" and not ("mixamo" in cand.to_lower()):
						chosen = cand
						break
				var res: Animation = ap.get_animation(chosen)
				if res:
					var dup: Animation = res.duplicate(true)
					dup.loop = (anim_key in ["futbol_idle", "futbol_correr", "futbol_sprint", "gk_idle", "gk_sidestep_l", "gk_sidestep_r"])
					cache[anim_key] = dup
		inst.free()
	return cache

static func attach_pitch_character(actor: Node, kit: Dictionary, anim_cache: Dictionary, shared_mats: Dictionary = {}, use_outline: bool = false, shared_blob_mesh: Mesh = null, shared_blob_mat: Material = null) -> void:
	if not actor or actor.has_node("CharacterVisual"):
		return

	# Hide placeholder capsule mesh if present (keep VisionCone, IndicatorRing & RefereeCollar visible!)
	for child in actor.get_children():
		if child is MeshInstance and not (child.name in ["IndicatorRing", "VisionCone", "RefereeCollar", "BlobShadow"]):
			child.visible = false

	# Sombra circular suave debajo del jugador sin artefactos de shadowmap pixelado
	if not actor.has_node("BlobShadow"):
		var bshad = MeshInstance.new()
		bshad.name = "BlobShadow"
		if shared_blob_mesh != null:
			bshad.mesh = shared_blob_mesh
		else:
			var pm = PlaneMesh.new()
			pm.size = Vector2(1.18, 1.18)
			bshad.mesh = pm
		bshad.translation = Vector3(0.0, -0.785, 0.0)
		bshad.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		if shared_blob_mat != null:
			bshad.material_override = shared_blob_mat
		else:
			var smat = ShaderMaterial.new()
			smat.shader = SHADER_BLOB_SHADOW
			bshad.material_override = smat
		actor.add_child(bshad)

	var model = PLAYER_PITCH_MODEL_SCENE.instance()
	model.name = "CharacterVisual"
	model.translation = Vector3(0.0, -0.8, 0.0)
	model.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	# Escala equilibrada para el campo y porterías con cámara aérea broadcast
	model.scale = Vector3(1.18, 1.18, 1.18)
	actor.add_child(model)

	var builtin_ap = _find_anim_player_recursive(model)
	if builtin_ap:
		builtin_ap.stop(true)
		for an in builtin_ap.get_animation_list():
			builtin_ap.remove_animation(an)

	if not shared_mats.empty():
		apply_material_set(model, shared_mats)
	else:
		apply_toon_kit(model, kit, use_outline)

	var pitch_ap = AnimationPlayer.new()
	pitch_ap.name = "PitchAnimPlayer"
	pitch_ap.root_node = NodePath("..")
	model.add_child(pitch_ap)
	for anim_key in anim_cache.keys():
		pitch_ap.add_animation(anim_key, anim_cache[anim_key])

	if pitch_ap.has_animation("futbol_idle"):
		pitch_ap.play("futbol_idle")
		actor.set_meta("_pitch_cur_anim", "futbol_idle")
	actor.set_meta("_pitch_ap", pitch_ap)

static func update_pitch_locomotion(actor: Node, speed: float, is_sprinting: bool, action_timer: float) -> void:
	if not actor or not actor.has_meta("_pitch_ap"):
		return
	if "stun_timer" in actor and actor.stun_timer > 0.0:
		return
	var ap: AnimationPlayer = actor.get_meta("_pitch_ap") as AnimationPlayer
	if not ap or not is_instance_valid(ap):
		return
	if action_timer > 0.0:
		return

	var target_anim = "futbol_idle"
	var target_speed = 1.0
	var is_gk: bool = ("role" in actor and actor.role == "goalkeeper")
	if speed > 0.35:
		if is_gk and ("velocity" in actor) and actor is Spatial and ap.has_animation("gk_sidestep_l") and ap.has_animation("gk_sidestep_r"):
			var vel_h := Vector3(actor.velocity.x, 0.0, actor.velocity.z)
			var right_dir: Vector3 = actor.global_transform.basis.x
			right_dir.y = 0.0
			var fwd_dir: Vector3 = -actor.global_transform.basis.z
			fwd_dir.y = 0.0
			var lat_v: float = vel_h.dot(right_dir.normalized()) if right_dir.length_squared() > 0.01 else vel_h.x
			var fwd_v: float = vel_h.dot(fwd_dir.normalized()) if fwd_dir.length_squared() > 0.01 else vel_h.z
			if abs(lat_v) >= abs(fwd_v) * 0.85:
				target_anim = "gk_sidestep_r" if lat_v >= 0.0 else "gk_sidestep_l"
				target_speed = clamp(speed / 4.2, 0.85, 1.55)
			else:
				target_anim = "futbol_correr"
				target_speed = clamp(speed / 6.0, 0.72, 1.45)
		elif is_sprinting or speed > 8.6:
			target_anim = "futbol_sprint"
			target_speed = clamp(speed / 9.2, 1.0, 1.65)
		else:
			target_anim = "futbol_correr"
			target_speed = clamp(speed / 6.0, 0.72, 1.50)
	elif is_gk and ap.has_animation("gk_idle"):
		target_anim = "gk_idle"

	var cur = str(actor.get_meta("_pitch_cur_anim")) if actor.has_meta("_pitch_cur_anim") else ""
	if cur != target_anim and ap.has_animation(target_anim):
		ap.play(target_anim, 0.12, 1.0)
		ap.playback_speed = target_speed
		actor.set_meta("_pitch_cur_anim", target_anim)
	elif cur == target_anim:
		ap.playback_speed = target_speed
		if not ap.is_playing() and ap.has_animation(target_anim):
			ap.play(target_anim, 0.12, 1.0)

static func show_stun_ring(actor: Node, active: bool) -> void:
	if not actor or not is_instance_valid(actor):
		return
	var ring = actor.get_node_or_null("StunRing")
	if not active:
		if ring and ring is Spatial:
			ring.visible = false
		return
	if not ring:
		ring = MeshInstance.new()
		ring.name = "StunRing"
		var cyl = CylinderMesh.new()
		cyl.top_radius = 0.78
		cyl.bottom_radius = 0.78
		cyl.height = 0.02
		cyl.radial_segments = 24
		ring.mesh = cyl
		ring.translation = Vector3(0.0, -0.76, 0.0)
		ring.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		var rmat = SpatialMaterial.new()
		rmat.flags_transparent = true
		rmat.flags_unshaded = true
		rmat.albedo_color = Color(1.0, 0.22, 0.22, 0.75)
		ring.material_override = rmat
		actor.add_child(ring)
	ring.visible = true

static func apply_environment_toon_shader(root_node: Node, shadow_tint: Color = Color(0.32, 0.38, 0.52), highlight_tint: Color = Color(1.0, 0.96, 0.90), stage_exposure: float = 1.0, grain_strength: float = 0.045, rim_strength: float = 0.14) -> void:
	if not root_node or not SHADER_ENV_TOON:
		return
	var mat_cache := {}
	_apply_env_toon_recursive(root_node, mat_cache, shadow_tint, highlight_tint, stage_exposure, grain_strength, rim_strength)

static func _apply_env_toon_recursive(node: Node, mat_cache: Dictionary, shadow_tint: Color, highlight_tint: Color, stage_exposure: float, grain_strength: float, rim_strength: float) -> void:
	if node is MeshInstance:
		node.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		if node.material_override is ShaderMaterial:
			for c in node.get_children():
				_apply_env_toon_recursive(c, mat_cache, shadow_tint, highlight_tint, stage_exposure, grain_strength, rim_strength)
			return
		var surf_cnt: int = node.get_surface_material_count()
		if surf_cnt == 0 and node.mesh:
			surf_cnt = node.mesh.get_surface_count()
		for s in range(surf_cnt):
			var orig = node.get_active_material(s)
			if orig is SpatialMaterial:
				if orig.flags_transparent:
					continue
				var cid: int = orig.get_instance_id()
				var smat: ShaderMaterial = mat_cache.get(cid, null)
				if smat == null:
					smat = ShaderMaterial.new()
					smat.shader = SHADER_ENV_TOON
					smat.set_shader_param("albedo_color", orig.albedo_color)
					if orig.albedo_texture:
						smat.set_shader_param("albedo_tex", orig.albedo_texture)
						smat.set_shader_param("use_albedo_tex", 1.0)
					else:
						smat.set_shader_param("use_albedo_tex", 0.0)
					if orig.emission_enabled:
						smat.set_shader_param("emission_color", orig.emission)
						smat.set_shader_param("emission_energy", orig.emission_energy)
					else:
						smat.set_shader_param("emission_color", Color(0.0, 0.0, 0.0))
						smat.set_shader_param("emission_energy", 0.0)
					smat.set_shader_param("roughness_val", clamp(orig.roughness, 0.12, 1.0))
					smat.set_shader_param("metallic_val", clamp(orig.metallic, 0.0, 1.0))
					smat.set_shader_param("shadow_tint", shadow_tint)
					smat.set_shader_param("highlight_tint", highlight_tint)
					smat.set_shader_param("stage_exposure", stage_exposure)
					smat.set_shader_param("grain_strength", grain_strength)
					smat.set_shader_param("rim_strength", rim_strength)
					mat_cache[cid] = smat
				node.set_surface_material(s, smat)
	for c in node.get_children():
		_apply_env_toon_recursive(c, mat_cache, shadow_tint, highlight_tint, stage_exposure, grain_strength, rim_strength)

static func trigger_pitch_action(actor: Node, anim_name: String, speed_scale: float = 1.0, start_time: float = -1.0) -> void:
	if not actor or not actor.has_meta("_pitch_ap"):
		return
	var ap: AnimationPlayer = actor.get_meta("_pitch_ap") as AnimationPlayer
	if ap and is_instance_valid(ap) and ap.has_animation(anim_name):
		ap.playback_speed = speed_scale
		if start_time >= 0.0:
			ap.play(anim_name, 0.0, 1.0)
			ap.seek(start_time, true)
		else:
			ap.play(anim_name, 0.05, 1.0)
		actor.set_meta("_pitch_cur_anim", anim_name)

static func hold_pitch_action_frame(actor: Node, anim_name: String, time_sec: float = 0.0) -> void:
	if not actor or not actor.has_meta("_pitch_ap"):
		return
	var ap: AnimationPlayer = actor.get_meta("_pitch_ap") as AnimationPlayer
	if ap and is_instance_valid(ap) and ap.has_animation(anim_name):
		var cur = str(actor.get_meta("_pitch_cur_anim")) if actor.has_meta("_pitch_cur_anim") else ""
		if cur != anim_name or not ap.is_playing():
			ap.play(anim_name, 0.0, 1.0)
			actor.set_meta("_pitch_cur_anim", anim_name)
		ap.seek(time_sec, true)
		ap.playback_speed = 0.0
