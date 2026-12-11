extends KinematicBody2D

class_name Fighter

# ---------------------------------------------------------------------------
# Señales
# ---------------------------------------------------------------------------
signal health_changed(new_health, max_health)
signal died()
signal defeated()
signal punched()
signal combo_updated(fighter, step_count, combo_text)
signal combo_broken()
signal shake_requested(intensity)
signal fury_changed(new_fury, max_fury)
signal special_attack_executed()

# ---------------------------------------------------------------------------
# Constantes de combate arcade
# ---------------------------------------------------------------------------
const COMBO_DATA = [
	{
		"name": "Jab",
		"damage": 8.0,
		"cooldown": 0.24,
		"knockback": 125.0,
		"advance": 18.0,
		"hitstun": 0.24,
		"hitstop": 0.03,
		"range_mult": 1.0
	},
	{
		"name": "Directo",
		"damage": 9.0,
		"cooldown": 0.25,
		"knockback": 130.0,
		"advance": 18.0,
		"hitstun": 0.24,
		"hitstop": 0.03,
		"range_mult": 1.0
	},
	{
		"name": "Gancho",
		"damage": 11.0,
		"cooldown": 0.26,
		"knockback": 140.0,
		"advance": 22.0,
		"hitstun": 0.24,
		"hitstop": 0.03,
		"range_mult": 1.0
	},
	{
		"name": "Patada media",
		"damage": 12.0,
		"cooldown": 0.27,
		"knockback": 150.0,
		"advance": 22.0,
		"hitstun": 0.24,
		"hitstop": 0.03,
		"range_mult": 1.0
	},
	{
		"name": "Codazo",
		"damage": 14.0,
		"cooldown": 0.28,
		"knockback": 160.0,
		"advance": 22.0,
		"hitstun": 0.24,
		"hitstop": 0.03,
		"range_mult": 1.0
	},
	{
		"name": "Remate final",
		"damage": 28.0,
		"cooldown": 0.40,
		"knockback": 540.0,
		"bounce_y": -180.0,
		"advance": 25.0,
		"hitstun": 0.42,
		"hitstop": 0.07,
		"range_mult": 1.45
	}
]

const HEAVY_ATTACK_DATA = {
	"name": "Golpe pesado",
	"damage": 26.0,
	"cooldown": 0.80,
	"knockback": 760.0,
	"bounce_y": -290.0,
	"advance": 15.0,
	"hitstun": 0.56,
	"hitstop": 0.085,
	"range_mult": 1.20
}

const KICK_ATTACK_DATA = {
	"name": "Patada",
	"damage": 22.0,
	"cooldown": 0.50,
	"knockback": 490.0,
	"bounce_y": -150.0,
	"advance": 18.0,
	"hitstun": 0.42,
	"hitstop": 0.06,
	"range_mult": 1.25
}

const AIR_ATTACK_DATA = {
	"name": "Ataque aereo",
	"damage": 20.0,
	"cooldown": 0.35,
	"knockback": 180.0,
	"advance": 0.0,
	"hitstun": 0.30,
	"hitstop": 0.055,
	"range_mult": 1.35
}

# ---------------------------------------------------------------------------
# Propiedades exportadas
# ---------------------------------------------------------------------------
export(bool)   var is_player:              bool   = false setget set_is_player, get_is_player
export(bool)   var is_ai:                  bool   = false
export(String) var fighter_name:           String = "Luchador"
export(float)  var max_health:             float  = 100.0
export(float)  var health:                 float  = 100.0 setget set_health, get_health
export(float)  var speed:                  float  = 220.0 setget set_speed, get_speed
export(float)  var move_speed:             float  = 220.0 setget set_speed, get_speed
export(float)  var attack_damage:          float  = 20.0  setget set_attack_damage, get_attack_damage
export(float)  var punch_damage:           float  = 20.0  setget set_punch_damage,  get_punch_damage
export(float)  var heavy_damage:           float  = 26.0
export(float)  var punch_range:            float  = 65.0
export(float)  var punch_cooldown:         float  = 0.45
export(float)  var heavy_cooldown:         float  = 0.80
export(float)  var dodge_speed:            float  = 320.0
export(float)  var dodge_duration:         float  = 0.18
export(float)  var block_dmg_factor:       float  = 0.25
export(float)  var ai_punch_interval:      float  = 0.55
# Combo
export(float)  var combo_window_duration:  float  = 0.55
# Física de salto
export(float)  var gravity:                float  = 1300.0
export(float)  var jump_force:             float  = -575.0
# IA: cooldown entre saltos de la IA
export(float)  var ai_jump_cooldown:       float  = 2.2

# ---------------------------------------------------------------------------
# Estado interno (runtime)
# ---------------------------------------------------------------------------
var current_health:       float   = 100.0 setget set_health, get_health
var velocity:             Vector2 = Vector2.ZERO
var can_punch:            bool    = true
var is_dead:              bool    = false
var is_blocking:          bool    = false
var facing_direction:     int     = 1   # 1 = derecha, -1 = izquierda

# Combo
var combo_step:           int     = 0
var max_combo_steps:      int     = 6
var combo_window_timer:   float   = 0.0

# RPG Stats desde GekitotsuStoryManager
var combat_stat:          int     = 0
var discipline_stat:      int     = 0
var damage_multiplier:    float   = 1.0
var fury_gain_mult:       float   = 1.0

# Furia y Ataque Especial
var fury:                 float   = 0.0 setget set_fury, get_fury
var max_fury:             float   = 100.0

# Hitstun / Blockstun / Hitstop / Knockback
var hitstun_timer:        float   = 0.0
var blockstun_timer:      float   = 0.0
var hitstop_timer:        float   = 0.0
var knockback_velocity:   Vector2 = Vector2.ZERO

# Ataque aéreo
var has_air_attacked:     bool    = false

var punch_cooldown_timer: float   = 0.0
var heavy_cooldown_timer: float   = 0.0
var kick_cooldown_timer:  float   = 0.0
var dodge_timer:          float   = 0.0
var dodge_direction:      int     = 0
var ai_timer:             float   = 0.0
var ai_jump_timer:        float   = 0.0
var ai_hits_taken_streak: int     = 0
var ai_guard_timer:       float   = 0.0
var ai_evade_cooldown:    float   = 0.0
var ai_aggression:        float   = 1.0
var whiff_recovery_timer: float   = 0.0
var punch_visual_timer:   float   = 0.0

# Salto / suelo
var ground_y:             float   = 0.0   # Y del suelo guardada en _ready()
var is_jumping:           bool    = false # true mientras está en el aire

# Sin anotación de tipo Fighter (evita crash de cast en Godot 3.6)
var opponent = null

# Rastreo de excepción de colisión con el rival (cross-up)
var _collision_excepted:  bool    = false

# ---------------------------------------------------------------------------
# Referencias a nodos hijos (pueden no existir en escenas de prueba)
# ---------------------------------------------------------------------------
onready var visual_root = $Visual      if has_node("Visual")      else null
onready var fist_visual = $Visual/Fist if has_node("Visual/Fist") else null
onready var body_rect   = $Visual/Body if has_node("Visual/Body") else null

# ---------------------------------------------------------------------------
# Animaciones 3D — referencia al AnimationPlayer del modelo 3D
# Usa quieto.glb, caminar.glb, caminaratras.glb, salto.glb,
# golpeabajo.glb (A/Z) y golpemedio.glb (X/S).
# ---------------------------------------------------------------------------
onready var _model_anim: AnimationPlayer = _find_model_anim_player()
onready var _model_node_3d: Spatial = get_node_or_null("ModelViewport/ModelRoot/playerfutblue") as Spatial

# AnimationPlayer de animaciones externas cargadas por script
var _ext_anim_player: AnimationPlayer = null

# Estado de animación actual
var _current_anim: String = ""
var _land_anim_timer: float = 0.0
var _attack_anim_timer: float = 0.0
var _hurt_anim_timer: float = 0.0
var _guard_anim_elapsed: float = 0.0

# Nombres lógicos de animaciones
const ANIM_IDLE       = "idle"
const ANIM_WALK       = "caminar"
const ANIM_WALK_BACK  = "caminaratras"
const ANIM_JUMP       = "salto"
const ANIM_PUNCH_LOW  = "golpeabajo"
const ANIM_PUNCH_MID  = "golpemedio"
const ANIM_KICK       = "patada"
const ANIM_GUARD      = "guardia"
const ANIM_KO         = "caidaatras"
const ANIM_HIT_LIGHT  = "recibirgolpemedioarriba"
const ANIM_HIT_KICK   = "recibirgolpemedio"
const ANIM_HIT_HEAVY  = "recibirgolpecara"

# Puntos clave (en segundos) de salto.glb, guardia.glb y caidaatras.glb
const JUMP_TAKEOFF_TIME = 0.44
const JUMP_PEAK_TIME    = 0.92
const JUMP_LAND_TIME    = 1.44
const GUARD_HOLD_TIME   = 0.40
const KO_START_TIME     = 0.62

# ---------------------------------------------------------------------------
# _ready
# ---------------------------------------------------------------------------
func _ready() -> void:
	current_health = max_health
	health         = max_health
	ground_y       = global_position.y   # Guardar altura del suelo
	if visual_root:
		visual_root.visible = false
	if fist_visual:
		fist_visual.visible = false
	emit_signal("health_changed", current_health, max_health)

	# Desactivar la animación integrada del modelo y cargar reposo + caminar
	_disable_builtin_model_anim()
	_setup_ext_animations()
	_set_facing(1 if not is_ai else -1)
	_play_anim(ANIM_IDLE, true)

# ---------------------------------------------------------------------------
# Helpers de animación 3D
# ---------------------------------------------------------------------------

# Busca el AnimationPlayer del modelo 3D cargado en el Viewport
func _find_model_anim_player() -> AnimationPlayer:
	var vp = get_node_or_null("ModelViewport")
	if not vp:
		return null
	var ap = vp.get_node_or_null("ModelRoot/playerfutblue/AnimationPlayer")
	if not ap:
		# Búsqueda recursiva en caso de diferente jerarquía
		for child in vp.get_children():
			var found = _find_anim_recursive(child)
			if found:
				return found
	return ap as AnimationPlayer

func _find_anim_recursive(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found = _find_anim_recursive(child)
		if found:
			return found
	return null

# Detiene y elimina la animación integrada del modelo (Armature|mixamocom|Layer0)
# para que no interfiera con caminar ni se mueva solo en reposo.
func _disable_builtin_model_anim() -> void:
	if _model_anim and is_instance_valid(_model_anim):
		_model_anim.stop(true)
		for an in _model_anim.get_animation_list():
			_model_anim.remove_animation(an)

# Construye una animación de reposo estática (guardia de combate firme)
# usando el primer fotograma de la animación de caminar (Base Layer).
func _build_idle_from_walk(walk_anim: Animation) -> Animation:
	var idle_anim := Animation.new()
	idle_anim.length = 0.4
	idle_anim.loop = true
	for t in range(walk_anim.get_track_count()):
		if walk_anim.track_get_type(t) != Animation.TYPE_TRANSFORM:
			continue
		if walk_anim.track_get_key_count(t) == 0:
			continue
		var new_t: int = idle_anim.add_track(Animation.TYPE_TRANSFORM)
		idle_anim.track_set_path(new_t, walk_anim.track_get_path(t))
		var kv = walk_anim.track_get_key_value(t, 0)
		if typeof(kv) == TYPE_DICTIONARY:
			idle_anim.transform_track_insert_key(
				new_t,
				0.0,
				kv.get("location", Vector3.ZERO),
				kv.get("rotation", Quat.IDENTITY),
				kv.get("scale", Vector3.ONE)
			)
	return idle_anim

# Carga las animaciones de caminar adelante/atrás y genera el reposo en guardia.
func _setup_ext_animations() -> void:
	if not has_node("ModelViewport"):
		return  # Escenas de test sin modelo 3D

	var vp = get_node("ModelViewport")
	var root3d = vp.get_node_or_null("ModelRoot")
	if not root3d:
		return

	# Crear un AnimationPlayer dedicado en el Spatial raíz para las animaciones externas
	var ext_ap = AnimationPlayer.new()
	ext_ap.name = "ExtAnimPlayer"
	ext_ap.root_node = NodePath("../playerfutblue")
	root3d.add_child(ext_ap)
	_ext_anim_player = ext_ap

	# Mapa: nombre_lógico → ruta del GLB
	var anim_sources = {
		ANIM_IDLE:       "res://assets/animations/quieto.glb",
		ANIM_WALK:       "res://assets/animations/caminar.glb",
		ANIM_WALK_BACK:  "res://assets/animations/caminaratras.glb",
		ANIM_JUMP:       "res://assets/animations/salto.glb",
		ANIM_PUNCH_LOW:  "res://assets/animations/golpeabajo.glb",
		ANIM_PUNCH_MID:  "res://assets/animations/golpemedio.glb",
		ANIM_KICK:       "res://assets/animations/patada.glb",
		ANIM_GUARD:      "res://assets/animations/guardia.glb",
		ANIM_KO:         "res://assets/animations/caidaatras.glb",
		ANIM_HIT_LIGHT:  "res://assets/animations/recibirgolpemedioarriba.glb",
		ANIM_HIT_KICK:   "res://assets/animations/recibirgolpemedio.glb",
		ANIM_HIT_HEAVY:  "res://assets/animations/recibirgolpecara.glb",
	}

	var walk_anim_for_idle: Animation = null

	for anim_name in anim_sources.keys():
		var glb_path: String = anim_sources[anim_name]
		if not ResourceLoader.exists(glb_path):
			push_warning("[Fighter] GLB aún no importado por Godot: " + glb_path)
			continue
		var glb_scene = load(glb_path)
		if glb_scene == null:
			push_warning("[Fighter] No se pudo cargar GLB de animación: " + glb_path)
			continue

		var glb_inst = glb_scene.instance()
		var src_ap = _find_anim_recursive(glb_inst)
		if src_ap == null:
			push_warning("[Fighter] AnimationPlayer no encontrado en: " + glb_path)
			glb_inst.free()
			continue

		var src_anims = src_ap.get_animation_list()
		if src_anims.size() == 0:
			push_warning("[Fighter] Sin animaciones en: " + glb_path)
			glb_inst.free()
			continue

		# Priorizar "Armature|mixamocom|Base Layer" (caminata in-place en guardia)
		var src_anim_name: String = src_anims[0]
		if src_ap.has_animation("Armature|mixamocom|Base Layer"):
			src_anim_name = "Armature|mixamocom|Base Layer"

		var anim_res: Animation = src_ap.get_animation(src_anim_name)
		if anim_res == null:
			glb_inst.free()
			continue

		# Conservar las pistas completas (incluida la cadera) porque estos clips ya son in-place
		var clean_anim: Animation = anim_res.duplicate(true)
		clean_anim.loop = (anim_name == ANIM_IDLE or anim_name == ANIM_WALK or anim_name == ANIM_WALK_BACK)

		if not ext_ap.has_animation(anim_name):
			ext_ap.add_animation(anim_name, clean_anim)

		if anim_name == ANIM_WALK:
			walk_anim_for_idle = clean_anim

		glb_inst.free()

	if walk_anim_for_idle != null and not ext_ap.has_animation(ANIM_IDLE):
		ext_ap.add_animation(ANIM_IDLE, _build_idle_from_walk(walk_anim_for_idle))

	print("[Fighter %s] Animaciones 3D cargadas: %s" % [fighter_name, str(ext_ap.get_animation_list())])

# Reproduce una animación por nombre lógico con mezcla suave.
func _play_anim(anim_name: String, force: bool = false, speed_scale: float = 1.0) -> void:
	if _current_anim == anim_name and not force:
		return
	_current_anim = anim_name

	if _ext_anim_player and is_instance_valid(_ext_anim_player):
		if _ext_anim_player.has_animation(anim_name):
			_ext_anim_player.play(anim_name, 0.10, speed_scale)

# Reproduce una animación de golpe empezando justo al iniciar el movimiento (0.10s)
func _play_attack_anim(anim_name: String, speed_scale: float, duration: float, start_offset: float = 0.10) -> void:
	_hurt_anim_timer   = 0.0
	_attack_anim_timer = duration
	_current_anim = anim_name
	if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(anim_name):
		_ext_anim_player.play(anim_name, 0.05, speed_scale)
		_ext_anim_player.seek(start_offset, true)

# Reproduce la animación correspondiente al recibir un golpe (rápido, patada o fuerte)
func _play_hit_anim(hit_anim: String) -> void:
	var chosen: String = hit_anim if hit_anim != "" else ANIM_HIT_LIGHT
	var spd: float = 3.2
	var dur: float = 0.36
	var offset: float = 0.14
	if chosen == ANIM_HIT_HEAVY:
		spd = 2.2
		dur = 0.58
		offset = 0.16
	elif chosen == ANIM_HIT_KICK:
		spd = 2.1
		dur = 0.44
		offset = 0.08
	_attack_anim_timer = 0.0
	_hurt_anim_timer   = dur
	_current_anim      = chosen
	if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(chosen):
		_ext_anim_player.play(chosen, 0.04, spd)
		_ext_anim_player.seek(offset, true)

# Actualiza la animación de movimiento/reposo/salto cada frame según el estado del fighter
func _update_movement_anim() -> void:
	if is_dead:
		return

	if _attack_anim_timer > 0.0 or _hurt_anim_timer > 0.0:
		return

	if is_blocking and not is_jumping:
		if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(ANIM_GUARD):
			if _current_anim != ANIM_GUARD:
				_current_anim = ANIM_GUARD
				_guard_anim_elapsed = 0.0
				_ext_anim_player.play(ANIM_GUARD, 0.06, 0.0)
			else:
				_guard_anim_elapsed = min(GUARD_HOLD_TIME, _guard_anim_elapsed + get_physics_process_delta_time() * 1.6)
			_ext_anim_player.seek(_guard_anim_elapsed, true)
		return
	else:
		_guard_anim_elapsed = 0.0

	if is_jumping:
		if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(ANIM_JUMP):
			if _current_anim != ANIM_JUMP:
				_current_anim = ANIM_JUMP
				_ext_anim_player.play(ANIM_JUMP, -1, 0.0)
			var anim_t: float = JUMP_PEAK_TIME
			if velocity.y < 0.0:
				var up_p: float = clamp(1.0 - (velocity.y / jump_force), 0.0, 1.0)
				anim_t = lerp(JUMP_TAKEOFF_TIME, JUMP_PEAK_TIME, up_p)
			else:
				var down_p: float = clamp(velocity.y / abs(jump_force), 0.0, 1.0)
				anim_t = lerp(JUMP_PEAK_TIME, JUMP_LAND_TIME, down_p)
			_ext_anim_player.seek(anim_t, true)
		return

	var vx: float = abs(velocity.x)
	if vx > 10.0:
		_land_anim_timer = 0.0
		if (velocity.x > 0.0 and facing_direction > 0) or (velocity.x < 0.0 and facing_direction < 0):
			_play_anim(ANIM_WALK, false, 1.2)
		else:
			_play_anim(ANIM_WALK_BACK, false, 1.2)
	elif _land_anim_timer > 0.0:
		return
	else:
		_play_anim(ANIM_IDLE)

# ---------------------------------------------------------------------------
# Setters / Getters
# ---------------------------------------------------------------------------
func set_is_player(val: bool) -> void:
	is_player = val
	is_ai     = not val

func get_is_player() -> bool:
	return is_player

func set_speed(val: float) -> void:
	speed      = val
	move_speed = val

func get_speed() -> float:
	return speed

func set_health(val: float) -> void:
	current_health = clamp(val, 0.0, max_health)
	health         = current_health
	emit_signal("health_changed", current_health, max_health)
	if current_health <= 0.0 and not is_dead:
		_die()

func get_health() -> float:
	return current_health

func set_attack_damage(val: float) -> void:
	attack_damage = val
	punch_damage  = val

func get_attack_damage() -> float:
	return attack_damage

func set_punch_damage(val: float) -> void:
	punch_damage  = val
	attack_damage = val

func get_punch_damage() -> float:
	return punch_damage

func set_fury(val: float) -> void:
	fury = clamp(val, 0.0, max_fury)
	emit_signal("fury_changed", fury, max_fury)

func get_fury() -> float:
	return fury

func add_fury(amount: float) -> void:
	if amount <= 0.0:
		return
	var prev = fury
	fury = clamp(fury + amount, 0.0, max_fury)
	if fury != prev:
		emit_signal("fury_changed", fury, max_fury)

func apply_rpg_stats(p_combat: int, p_discipline: int) -> void:
	combat_stat       = p_combat
	discipline_stat   = p_discipline
	damage_multiplier = 1.0 + float(p_combat) * 0.015
	fury_gain_mult    = 1.0 + float(p_combat) * 0.015
	block_dmg_factor  = clamp(0.25 - float(p_discipline) * 0.003, 0.12, 0.25)
	print("[%s] RPG Stats C++ aplicados: Combate=%d (dmg x%.2f, furia x%.2f) | Disciplina=%d (bloqueo %.0f%% mit)" % [
		fighter_name, p_combat, damage_multiplier, fury_gain_mult, p_discipline, (1.0 - block_dmg_factor) * 100.0
	])

# ---------------------------------------------------------------------------
# _physics_process
# ---------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if is_dead:
		velocity.x = 0.0
		if global_position.y < ground_y:
			velocity.y += gravity * delta
		else:
			global_position.y = ground_y
			velocity.y = 0.0
		velocity = move_and_slide(velocity, Vector2.UP)
		if global_position.y > ground_y:
			global_position.y = ground_y
			velocity.y = 0.0
		return

	# --- Hitstop (micro-pausa de impacto): congela movimiento y temporizadores ---
	if hitstop_timer > 0.0:
		hitstop_timer -= delta
		return

	# --- Cooldowns de golpe y ventana de combo ---
	if not can_punch:
		punch_cooldown_timer -= delta
		if punch_cooldown_timer <= 0.0:
			can_punch = true

	if heavy_cooldown_timer > 0.0:
		heavy_cooldown_timer -= delta

	if kick_cooldown_timer > 0.0:
		kick_cooldown_timer -= delta

	if whiff_recovery_timer > 0.0:
		whiff_recovery_timer -= delta

	if ai_evade_cooldown > 0.0:
		ai_evade_cooldown -= delta

	if combo_window_timer > 0.0:
		combo_window_timer -= delta
		if combo_window_timer <= 0.0:
			_reset_combo()

	# --- Visual de puño ---
	if punch_visual_timer > 0.0:
		punch_visual_timer -= delta
		if punch_visual_timer <= 0.0 and fist_visual:
			fist_visual.visible = false

	# --- Gravedad / Aterrizaje ---
	if global_position.y < ground_y:
		velocity.y += gravity * delta
	elif velocity.y >= 0.0:
		if global_position.y >= ground_y:
			global_position.y = ground_y
			velocity.y = 0.0
		if is_jumping:
			is_jumping = false
			_on_landed()

	# --- Hitstun (aturdimiento por golpe / rebote) ---
	if hitstun_timer > 0.0:
		hitstun_timer -= delta
		knockback_velocity.x = lerp(knockback_velocity.x, 0.0, 5.5 * delta)
		velocity.x = knockback_velocity.x
		velocity = move_and_slide(velocity, Vector2.UP)
		if global_position.y > ground_y:
			global_position.y = ground_y
			velocity.y = 0.0
		if global_position.x <= 36.0 and knockback_velocity.x < 0.0:
			knockback_velocity.x = -knockback_velocity.x * 0.45
		elif global_position.x >= 988.0 and knockback_velocity.x > 0.0:
			knockback_velocity.x = -knockback_velocity.x * 0.45
		global_position.x = clamp(global_position.x, 35.0, 989.0)
		return

	# --- Blockstun (retroceso por guardia) ---
	if blockstun_timer > 0.0:
		blockstun_timer -= delta
		knockback_velocity.x = lerp(knockback_velocity.x, 0.0, 12.0 * delta)
		velocity.x = knockback_velocity.x
		velocity = move_and_slide(velocity, Vector2.UP)
		global_position.x = clamp(global_position.x, 35.0, 989.0)
		_update_movement_anim()
		return

	# --- Esquive activo (dodge) ---
	if dodge_timer > 0.0:
		dodge_timer -= delta
		velocity.x   = dodge_direction * dodge_speed
		velocity     = move_and_slide(velocity, Vector2.UP)
		global_position.x = clamp(global_position.x, 35.0, 989.0)
		_manage_crossup_collision(true)
		_update_movement_anim()
		return
	else:
		_manage_crossup_collision(false)

	# --- Input o IA ---
	if is_ai:
		_process_ai(delta)
	elif is_player:
		_process_player_input(delta)

	# --- Aplicar movimiento y limitar dentro del área de la arena ---
	velocity = move_and_slide(velocity, Vector2.UP)
	global_position.x = clamp(global_position.x, 35.0, 989.0)

	# --- Habilitar traspaso si está en el aire (cross-up) ---
	_manage_crossup_collision(is_jumping)

	# --- Auto-giro en suelo: mirar hacia el rival ---
	if not is_jumping and not is_blocking:
		_auto_face_opponent()

	if _land_anim_timer > 0.0:
		_land_anim_timer = max(0.0, _land_anim_timer - delta)
	if _attack_anim_timer > 0.0:
		_attack_anim_timer = max(0.0, _attack_anim_timer - delta)
	if _hurt_anim_timer > 0.0:
		_hurt_anim_timer = max(0.0, _hurt_anim_timer - delta)

	# --- Actualizar animación de movimiento ---
	_update_movement_anim()

# ---------------------------------------------------------------------------
# Entrada del jugador humano
# Controles exclusivos unificados:
#   Movimiento:   Flechas Izquierda/Derecha + cruceta/stick izquierdo
#   Salto:        Flecha Arriba + cruceta/stick arriba (KEY_UP / psp_up / joy_y < -0.5)
#   Golpe básico: A (Cuadrado) / Z (Cruz)
#   Golpe fuerte: X / S (Triángulo)
#   Patada:       C / Círculo
#   Guardia:      Q / L1 (psp_l / JOY_BUTTON_4)  — mantener
#   Esquive:      W / R1 (psp_r / JOY_BUTTON_5)  — tap
# ---------------------------------------------------------------------------
func _process_player_input(_delta: float) -> void:
	# --- Leer GameSettings para PS4/PS5 ---
	var gs         = get_node_or_null("/root/GameSettings")
	var btn_square = JOY_BUTTON_2
	var btn_cross  = JOY_BUTTON_0
	var btn_circle = JOY_BUTTON_1
	var btn_tri    = JOY_BUTTON_3
	if gs:
		if gs.has_method("get_button_square"):   btn_square = gs.get_button_square(0)
		if gs.has_method("get_button_cross"):    btn_cross  = gs.get_button_cross(0)
		if gs.has_method("get_button_circle"):   btn_circle = gs.get_button_circle(0)
		if gs.has_method("get_button_triangle"): btn_tri    = gs.get_button_triangle(0)

	# --- 1. GUARDIA / BLOQUEO: Q o L1 ---
	is_blocking = (
		Input.is_key_pressed(KEY_Q) or
		Input.is_action_pressed("psp_l") or
		Input.is_joy_button_pressed(0, JOY_BUTTON_4)
	)
	if is_blocking and not is_jumping:
		velocity.x = 0.0
		return

	# --- 2. MOVIMIENTO HORIZONTAL: solo flechas + cruceta/stick ---
	var move_x: float = 0.0

	if Input.is_key_pressed(KEY_LEFT) or Input.is_action_pressed("psp_left") or Input.is_action_pressed("ui_left"):
		move_x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_action_pressed("psp_right") or Input.is_action_pressed("ui_right"):
		move_x += 1.0

	# Cruceta digital
	if Input.is_joy_button_pressed(0, JOY_DPAD_LEFT):
		move_x = -1.0
	if Input.is_joy_button_pressed(0, JOY_DPAD_RIGHT):
		move_x = 1.0

	# Stick analógico izquierdo — eje X
	var joy_x: float = Input.get_joy_axis(0, JOY_AXIS_0)
	if abs(joy_x) > 0.25:
		move_x = sign(joy_x)

	velocity.x = move_x * move_speed
	if move_x != 0.0 and (opponent == null or not is_instance_valid(opponent)):
		_set_facing(int(sign(move_x)))

	# --- 3. SALTO: Flecha Arriba / psp_up / Cruceta Arriba / Stick hacia arriba ---
	var jump_just: bool = (
		Input.is_key_pressed(KEY_UP) or
		Input.is_action_just_pressed("psp_up") or
		Input.is_action_just_pressed("ui_up") or
		Input.is_joy_button_pressed(0, JOY_DPAD_UP)
	)
	var joy_y: float = Input.get_joy_axis(0, JOY_AXIS_1)
	if joy_y < -0.5:
		jump_just = true

	if jump_just and not is_jumping and global_position.y >= ground_y - 4.0:
		velocity.y = jump_force
		is_jumping = true
		print("[%s] ¡Salta!" % fighter_name)

	# --- 4. ESQUIVE: W o R1 — tap (solo en suelo) ---
	var dodge_just: bool = (
		Input.is_key_pressed(KEY_W) or
		Input.is_action_just_pressed("psp_r") or
		Input.is_joy_button_pressed(0, JOY_BUTTON_5)
	)
	if dodge_just and dodge_timer <= 0.0 and not is_blocking and not is_jumping:
		dodge_direction = facing_direction
		dodge_timer     = dodge_duration
		return

	# --- 5. DETECCIÓN DE BOTONES DE ATAQUE ---
	var basic_pressed: bool = (
		Input.is_key_pressed(KEY_A) or
		Input.is_key_pressed(KEY_Z) or
		Input.is_action_just_pressed("psp_square") or
		Input.is_action_just_pressed("psp_cross") or
		Input.is_joy_button_pressed(0, btn_square) or
		Input.is_joy_button_pressed(0, btn_cross)
	)

	var heavy_pressed: bool = (
		Input.is_key_pressed(KEY_X) or
		Input.is_key_pressed(KEY_S) or
		Input.is_action_just_pressed("psp_triangle") or
		Input.is_joy_button_pressed(0, btn_tri)
	)

	var kick_pressed: bool = (
		Input.is_key_pressed(KEY_C) or
		Input.is_joy_button_pressed(0, btn_circle)
	)

	# --- 6. GOLPE ESPECIAL ("Gekitotsu Breaker"): A+X / Z+S / Cuadrado+Círculo / Cruz+Triángulo ---
	var special_pressed: bool = (
		(basic_pressed and heavy_pressed) or
		(Input.is_key_pressed(KEY_A) and Input.is_key_pressed(KEY_X)) or
		(Input.is_key_pressed(KEY_Z) and Input.is_key_pressed(KEY_S)) or
		(Input.is_joy_button_pressed(0, btn_square) and Input.is_joy_button_pressed(0, btn_circle)) or
		(Input.is_joy_button_pressed(0, btn_cross) and Input.is_joy_button_pressed(0, btn_tri))
	)
	if special_pressed and fury >= 100.0 and not is_jumping and can_punch:
		_execute_special_attack()
		return

	# Golpe básico individual o encadenado
	if basic_pressed and can_punch:
		_on_basic_punch_input()

	# Golpe fuerte individual
	elif heavy_pressed and heavy_cooldown_timer <= 0.0 and can_punch:
		_on_heavy_punch_input()

	# Patada (C o Círculo)
	elif kick_pressed and kick_cooldown_timer <= 0.0 and can_punch:
		_on_kick_input()

# ---------------------------------------------------------------------------
# Lógica de inputs de ataque
# ---------------------------------------------------------------------------
func _on_basic_punch_input() -> void:
	if is_jumping:
		if not has_air_attacked:
			_execute_air_attack()
		return

	# En el suelo: encadenar combo
	if combo_step == 5:
		# Tras el 5.º golpe: activable con Golpe Básico -> Remate final
		_execute_combo_step(5)
	else:
		_execute_combo_step(combo_step)

func _on_heavy_punch_input() -> void:
	if is_jumping:
		if not has_air_attacked:
			_execute_air_attack()
		return

	# En el suelo:
	if combo_step == 5:
		# Tras el 5.º golpe: activable con Golpe Fuerte -> Remate final
		_execute_combo_step(5)
	else:
		# Fuera del paso 6: ejecuta directamente el golpe pesado individual
		_execute_heavy_attack()

func _on_kick_input() -> void:
	if is_jumping:
		if not has_air_attacked:
			_execute_air_attack()
		return
	_execute_kick_attack()

# ---------------------------------------------------------------------------
# IA del rival
# ---------------------------------------------------------------------------
func _process_ai(delta: float) -> void:
	_resolve_opponent()
	if opponent == null or not is_instance_valid(opponent):
		velocity.x = 0.0
		return
	if opponent.is_dead:
		velocity.x = 0.0
		return

	if ai_jump_timer > 0.0:
		ai_jump_timer -= delta

	# Guardia reactiva si recibió cadena de 3+ golpes
	if ai_guard_timer > 0.0:
		ai_guard_timer -= delta
		is_blocking = true
		velocity.x = 0.0
		return
	else:
		is_blocking = false

	if ai_hits_taken_streak >= 3 and not is_jumping:
		ai_hits_taken_streak = 0
		ai_guard_timer = 0.55
		is_blocking = true
		velocity.x = 0.0
		return

	var dist:            float = abs(opponent.global_position.x - global_position.x)
	var dir_to_opponent: float = sign(opponent.global_position.x - global_position.x)
	if dir_to_opponent != 0.0:
		_set_facing(int(dir_to_opponent))

	# Esquive atrás o salto evasivo si el rival carga golpe pesado o Furia al 100%
	var opp_threatening: bool = ("fury" in opponent and opponent.fury >= 100.0) or ("heavy_cooldown_timer" in opponent and opponent.heavy_cooldown_timer > 0.85)
	if opp_threatening and dist <= punch_range * 1.45 and ai_evade_cooldown <= 0.0 and not is_jumping and global_position.y >= ground_y - 4.0:
		ai_evade_cooldown = 1.6
		if randf() < 0.55 and dir_to_opponent != 0.0:
			dodge_direction = -int(dir_to_opponent)
			dodge_timer = dodge_duration
			return
		else:
			velocity.y = jump_force
			is_jumping = true
			return

	# Castigar si el rival falló un golpe fuerte o especial (whiff)
	if "whiff_recovery_timer" in opponent and opponent.whiff_recovery_timer > 0.0 and dist <= punch_range * 1.35 and can_punch and not is_jumping:
		_execute_heavy_attack()
		return

	if dist > punch_range * 1.05:
		# Lejos: cerrar distancia rápido y dejar el temporizador precargado para atacar al llegar
		velocity.x = dir_to_opponent * move_speed * 1.25
		var prep_interval: float = ai_punch_interval / max(0.6, ai_aggression)
		ai_timer = max(ai_timer, prep_interval * 0.70)

		if ai_jump_timer <= 0.0 and not is_jumping and global_position.y >= ground_y - 4.0:
			if randf() < 0.015 * delta * 60.0:
				velocity.y    = jump_force
				is_jumping    = true
				ai_jump_timer = max(ai_jump_cooldown, 3.0)
				print("[%s IA] ¡Salta!" % fighter_name)
	else:
		# Cerca: detenerse y atacar con combos, patadas y golpes pesados
		velocity.x  = 0.0
		ai_timer   += delta
		var is_chaining_combo: bool = (combo_step > 0 and combo_window_timer > 0.0)
		var eff_interval: float = (0.24 if is_chaining_combo else ai_punch_interval) / max(0.6, ai_aggression)
		if ai_timer >= eff_interval:
			ai_timer = 0.0
			if can_punch:
				if is_jumping:
					if not has_air_attacked:
						_execute_air_attack()
				elif combo_step == 5:
					_execute_combo_step(5)
				elif is_chaining_combo and randf() < 0.78:
					_execute_combo_step(combo_step)
				else:
					var roll: float = randf()
					if roll < 0.22 and heavy_cooldown_timer <= 0.0:
						_execute_heavy_attack()
					elif roll < 0.50 and kick_cooldown_timer <= 0.0:
						_execute_kick_attack()
					else:
						_execute_combo_step(combo_step)

# ---------------------------------------------------------------------------
# Ejecución de combo de 6 pasos en suelo
# ---------------------------------------------------------------------------
func _execute_combo_step(step_index: int) -> void:
	if step_index < 0 or step_index >= COMBO_DATA.size():
		step_index = 0

	var data   = COMBO_DATA[step_index]
	var dmg:    float = data["damage"] * damage_multiplier
	var cd:     float = data["cooldown"]
	var kb:     float = data["knockback"]
	var adv:    float = data["advance"]
	var stun:   float = data["hitstun"]
	var stop:   float = data["hitstop"]
	var r_mult: float = data["range_mult"]
	var hit_num: int   = step_index + 1

	can_punch            = false
	punch_cooldown_timer = cd
	punch_visual_timer   = 0.16
	if fist_visual:
		fist_visual.visible = true

	emit_signal("punched")
	_apply_micro_advance(adv)

	# Golpe basico (A/Z) usa golpeabajo; remate final (paso 6) usa golpemedio
	if step_index == 5:
		_play_attack_anim(ANIM_PUNCH_MID, 2.4, 0.54, 0.10)
	else:
		_play_attack_anim(ANIM_PUNCH_LOW, 3.0, max(cd + 0.14, 0.40), 0.10)

	print("[%s] Lanza combo %d: %s (%.0f dmg) | Orientacion: %d" % [fighter_name, hit_num, data["name"], dmg, facing_direction])

	_resolve_opponent()
	if opponent == null or not is_instance_valid(opponent) or opponent.is_dead:
		_reset_combo()
		return

	var dist:       float = abs(opponent.global_position.x - global_position.x)
	var dir_to_opp: float = sign(opponent.global_position.x - global_position.x)
	var eff_range:  float = punch_range * r_mult

	if dist <= eff_range and (dir_to_opp == 0.0 or int(dir_to_opp) == facing_direction):
		# ¡Golpe conectado!
		print("[%s] ¡Golpe %d conectado sobre %s!" % [fighter_name, hit_num, opponent.fighter_name])
		var bounce_y: float = float(data.get("bounce_y", 0.0))
		var hit_anim: String = ANIM_HIT_HEAVY if step_index == 5 else ANIM_HIT_LIGHT
		opponent.take_damage(dmg, kb, stun, facing_direction, bounce_y, hit_anim)

		# Cargar Furia: más en combos altos y escalado por Combate
		var base_fury: float = 8.0 + float(step_index) * 2.5
		if hit_num == 6:
			base_fury = 25.0
		add_fury(base_fury * fury_gain_mult)

		# Hitstop aplicado al atacante y receptor
		hitstop_timer = stop
		if opponent and is_instance_valid(opponent):
			opponent.hitstop_timer = stop

		# Sacudida de cámara
		var shake = 7.0 if hit_num == 6 else 2.5
		emit_signal("shake_requested", shake)

		# Actualizar contador progresivo de combo
		if hit_num == max_combo_steps:
			var combo_str = get_combo_text(6)
			emit_signal("combo_updated", self, 6, combo_str)
			# Remate final completa el combo: se reinicia la cadena
			combo_step         = 0
			combo_window_timer = 0.0
		else:
			combo_step         = hit_num
			combo_window_timer = combo_window_duration
			var combo_str = get_combo_text(combo_step)
			emit_signal("combo_updated", self, combo_step, combo_str)
	else:
		# Whiff al aire: reinicio de combo
		print("[%s] ¡Whiff! Golpe %d falló al aire." % [fighter_name, hit_num])
		_reset_combo()

# ---------------------------------------------------------------------------
# Golpe pesado individual (fuera del paso 6)
# ---------------------------------------------------------------------------
func _execute_heavy_attack() -> void:
	var data   = HEAVY_ATTACK_DATA
	var dmg:    float = data["damage"] * damage_multiplier
	var cd:     float = data["cooldown"]
	var kb:     float = data["knockback"]
	var adv:    float = data["advance"]
	var stun:   float = data["hitstun"]
	var stop:   float = data["hitstop"]
	var r_mult: float = data["range_mult"]
	var bounce_y: float = float(data.get("bounce_y", 0.0))

	can_punch            = false
	punch_cooldown_timer = cd
	heavy_cooldown_timer = cd
	punch_visual_timer   = 0.20
	if fist_visual:
		fist_visual.visible = true

	emit_signal("punched")
	_apply_micro_advance(adv)
	_reset_combo()

	# Golpe fuerte (X/S) usa golpemedio
	_play_attack_anim(ANIM_PUNCH_MID, 2.4, 0.55, 0.10)

	print("[%s] ¡Lanza Golpe Pesado individual (%.0f dmg)!" % [fighter_name, dmg])

	_resolve_opponent()
	if opponent == null or not is_instance_valid(opponent) or opponent.is_dead:
		return

	var dist:       float = abs(opponent.global_position.x - global_position.x)
	var dir_to_opp: float = sign(opponent.global_position.x - global_position.x)
	var eff_range:  float = punch_range * r_mult

	if dist <= eff_range and (dir_to_opp == 0.0 or int(dir_to_opp) == facing_direction):
		print("[%s] ¡Golpe Pesado conectado sobre %s!" % [fighter_name, opponent.fighter_name])
		opponent.take_damage(dmg, kb, stun, facing_direction, bounce_y, ANIM_HIT_HEAVY)
		add_fury(20.0 * fury_gain_mult)
		hitstop_timer = stop
		if opponent and is_instance_valid(opponent):
			opponent.hitstop_timer = stop
		emit_signal("shake_requested", 8.0)
	else:
		whiff_recovery_timer = 0.40
		print("[%s] ¡Golpe Pesado falló al aire!" % fighter_name)

# ---------------------------------------------------------------------------
# Patada (C o Círculo)
# ---------------------------------------------------------------------------
func _execute_kick_attack() -> void:
	var data   = KICK_ATTACK_DATA
	var dmg:    float = data["damage"] * damage_multiplier
	var cd:     float = data["cooldown"]
	var kb:     float = data["knockback"]
	var adv:    float = data["advance"]
	var stun:   float = data["hitstun"]
	var stop:   float = data["hitstop"]
	var r_mult: float = data["range_mult"]
	var bounce_y: float = float(data.get("bounce_y", 0.0))

	can_punch            = false
	punch_cooldown_timer = cd
	kick_cooldown_timer  = cd
	punch_visual_timer   = 0.18
	if fist_visual:
		fist_visual.visible = true

	emit_signal("punched")
	_apply_micro_advance(adv)
	_reset_combo()

	_play_attack_anim(ANIM_KICK, 2.2, 0.56, 0.14)

	print("[%s] ¡Lanza Patada (%.0f dmg)!" % [fighter_name, dmg])

	_resolve_opponent()
	if opponent == null or not is_instance_valid(opponent) or opponent.is_dead:
		return

	var dist:       float = abs(opponent.global_position.x - global_position.x)
	var dir_to_opp: float = sign(opponent.global_position.x - global_position.x)
	var eff_range:  float = punch_range * r_mult

	if dist <= eff_range and (dir_to_opp == 0.0 or int(dir_to_opp) == facing_direction):
		print("[%s] ¡Patada conectada sobre %s!" % [fighter_name, opponent.fighter_name])
		opponent.take_damage(dmg, kb, stun, facing_direction, bounce_y, ANIM_HIT_KICK)
		add_fury(16.0 * fury_gain_mult)
		hitstop_timer = stop
		if opponent and is_instance_valid(opponent):
			opponent.hitstop_timer = stop
		emit_signal("shake_requested", 5.5)
	else:
		print("[%s] ¡Patada falló al aire!" % fighter_name)

# ---------------------------------------------------------------------------
# Ataque aéreo diagonal hacia abajo-adelante
# ---------------------------------------------------------------------------
func _execute_air_attack() -> void:
	var data   = AIR_ATTACK_DATA
	var dmg:    float = data["damage"] * damage_multiplier
	var cd:     float = data["cooldown"]
	var kb:     float = data["knockback"]
	var stun:   float = data["hitstun"]
	var stop:   float = data["hitstop"]
	var r_mult: float = data["range_mult"]

	has_air_attacked     = true
	can_punch            = false
	punch_cooldown_timer = cd
	punch_visual_timer   = 0.22
	if fist_visual:
		fist_visual.visible = true

	emit_signal("punched")
	_play_attack_anim(ANIM_PUNCH_MID, 3.0, 0.36, 0.15)

	# Impulso diagonal hacia abajo-adelante
	velocity.x = facing_direction * 150.0
	velocity.y = max(velocity.y, 80.0) + 120.0

	print("[%s] ¡Lanza ataque aéreo diagonal (%.0f dmg)!" % [fighter_name, dmg])

	_resolve_opponent()
	if opponent == null or not is_instance_valid(opponent) or opponent.is_dead:
		return

	var dist:       float = abs(opponent.global_position.x - global_position.x)
	var dir_to_opp: float = sign(opponent.global_position.x - global_position.x)
	var eff_range:  float = punch_range * r_mult

	if dist <= eff_range and (dir_to_opp == 0.0 or int(dir_to_opp) == facing_direction):
		print("[%s] ¡Ataque aéreo impactó sobre %s!" % [fighter_name, opponent.fighter_name])
		opponent.take_damage(dmg, kb, stun, facing_direction, 0.0, ANIM_HIT_KICK)
		add_fury(15.0 * fury_gain_mult)
		hitstop_timer = stop
		if opponent and is_instance_valid(opponent):
			opponent.hitstop_timer = stop
		emit_signal("shake_requested", 4.5)
	else:
		print("[%s] Ataque aéreo falló al aire." % fighter_name)

# ---------------------------------------------------------------------------
# Golpe Especial ("Gekitotsu Breaker" — Furia 100%)
# ---------------------------------------------------------------------------
func _execute_special_attack() -> void:
	fury = 0.0
	emit_signal("fury_changed", fury, max_fury)
	emit_signal("special_attack_executed")
	emit_signal("punched")
	_play_attack_anim(ANIM_PUNCH_MID, 2.1, 0.62, 0.10)

	can_punch            = false
	punch_cooldown_timer = 0.55
	punch_visual_timer   = 0.30
	_reset_combo()

	if fist_visual:
		fist_visual.visible = true

	_apply_micro_advance(30.0)
	_flash_color(Color(1.0, 0.75, 0.1, 1.0), 0.15)

	var base_special_dmg: float = 55.0
	var dmg:              float = base_special_dmg * damage_multiplier
	var kb:               float = 520.0
	var stun:             float = 0.45
	var stop:             float = 0.09
	var eff_range:        float = punch_range * 1.6

	print("[%s] ¡¡¡GEKITOTSU BREAKER (GOLPE ESPECIAL)!!! Daño: %.1f | Furia consumida" % [fighter_name, dmg])

	_resolve_opponent()
	if opponent == null or not is_instance_valid(opponent) or opponent.is_dead:
		return

	var dist:       float = abs(opponent.global_position.x - global_position.x)
	var dir_to_opp: float = sign(opponent.global_position.x - global_position.x)

	if dist <= eff_range and (dir_to_opp == 0.0 or int(dir_to_opp) == facing_direction):
		print("[%s] ¡¡¡GEKITOTSU BREAKER IMPACTÓ SOBRE %s!!!" % [fighter_name, opponent.fighter_name])
		opponent.take_damage(dmg, kb, stun, facing_direction, -220.0, ANIM_HIT_HEAVY)
		hitstop_timer = stop
		if opponent and is_instance_valid(opponent):
			opponent.hitstop_timer = stop
		emit_signal("shake_requested", 12.0)
	else:
		whiff_recovery_timer = 0.45
		print("[%s] Gekitotsu Breaker falló al aire." % fighter_name)

# ---------------------------------------------------------------------------
# Método retrocompatible de golpe
# ---------------------------------------------------------------------------
func _execute_punch(dmg: float = 20.0, cooldown_time: float = 0.45) -> void:
	if is_jumping and not has_air_attacked:
		_execute_air_attack()
	elif combo_step == 5:
		_execute_combo_step(5)
	elif dmg >= 25.0:
		_execute_heavy_attack()
	else:
		_execute_combo_step(combo_step)

# ---------------------------------------------------------------------------
# Micro-avance del atacante
# ---------------------------------------------------------------------------
func _apply_micro_advance(amount: float) -> void:
	if amount <= 0.0:
		return
	if opponent and is_instance_valid(opponent) and not is_jumping and dodge_timer <= 0.0:
		var dir_to_opp = sign(opponent.global_position.x - global_position.x)
		if dir_to_opp != 0.0 and int(dir_to_opp) == facing_direction:
			var cur_dist = abs(opponent.global_position.x - global_position.x)
			# Evitar sobrepasar al oponente en suelo si ya están en contacto (~36 px)
			var max_advance = max(0.0, cur_dist - 36.0)
			amount = min(amount, max_advance)
	global_position.x += facing_direction * amount
	global_position.x = clamp(global_position.x, 35.0, 989.0)

# ---------------------------------------------------------------------------
# Formateador de texto de combo
# ---------------------------------------------------------------------------
func get_combo_text(step: int) -> String:
	match step:
		1: return "1-HIT"
		2: return "2-HIT"
		3: return "3-HIT"
		4: return "4-HIT"
		5: return "5-HIT"
		6: return "6-HIT COMBO!"
		_: return "%d-HIT" % step

# ---------------------------------------------------------------------------
# Reinicio de combo por whiff, expiración o interrupción
# ---------------------------------------------------------------------------
func _reset_combo() -> void:
	if combo_step > 0:
		emit_signal("combo_broken")
	combo_step         = 0
	combo_window_timer = 0.0

# ---------------------------------------------------------------------------
# Recibir daño
# ---------------------------------------------------------------------------
func take_damage(amount: float, knockback: float = 0.0, hitstun: float = 0.24, attacker_facing: int = 0, bounce_y: float = 0.0, hit_anim: String = "") -> void:
	if is_dead:
		return

	var push_dir: int = attacker_facing
	if push_dir == 0:
		if opponent and is_instance_valid(opponent):
			push_dir = int(sign(global_position.x - opponent.global_position.x))
		if push_dir == 0:
			push_dir = -facing_direction

	if is_blocking:
		ai_hits_taken_streak = 0
		var effective: float = amount * block_dmg_factor
		current_health = max(0.0, current_health - effective)
		health         = current_health
		emit_signal("health_changed", current_health, max_health)

		# Cargar un poco de furia al bloquear
		add_fury(5.0 * fury_gain_mult)

		# Guardia: blockstun breve (0.10s) y retroceso corto (85 px/s) sin abrir la guardia
		blockstun_timer      = 0.10
		knockback_velocity.x = float(push_dir) * 85.0
		_flash_color(Color(0.6, 0.85, 1.0, 1.0), 0.06)
		print("[%s] ¡Bloqueó! Daño reducido a %.1f, blockstun 0.10s, retroceso 85 px/s" % [fighter_name, effective])

		if current_health <= 0.0:
			_die()
		return

	# Sin guardia:
	if is_ai:
		ai_hits_taken_streak += 1
	var effective: float = amount
	current_health = max(0.0, current_health - effective)
	health         = current_health
	emit_signal("health_changed", current_health, max_health)

	# Interrumpir cualquier ataque o combo activo
	_reset_combo()
	can_punch = true

	# Hitstun mitigado por Disciplina y knockback amortiguado
	var eff_hitstun: float = hitstun * clamp(1.0 - float(discipline_stat) * 0.005, 0.65, 1.0)
	hitstun_timer        = eff_hitstun
	knockback_velocity.x = float(push_dir) * knockback
	if bounce_y < 0.0:
		velocity.y = min(velocity.y, bounce_y)

	# Destello de impacto
	_flash_color(Color(1.0, 1.0, 1.0, 1.0), 0.08)

	print("[%s] Recibió %.1f daño. Hitstun: %.2fs (base: %.2fs), Knockback: %.1f px/s" % [fighter_name, effective, eff_hitstun, hitstun, knockback])

	if current_health <= 0.0:
		_die()
	else:
		_play_hit_anim(hit_anim)

# ---------------------------------------------------------------------------
# Flash visual de impacto / bloqueo
# ---------------------------------------------------------------------------
func _flash_color(col: Color, duration: float) -> void:
	if body_rect and is_instance_valid(body_rect):
		var orig_color = body_rect.color
		body_rect.color = col
		if is_inside_tree() and get_tree():
			var tw = get_tree().create_tween()
			tw.bind_node(self)
			tw.tween_interval(duration)
			tw.tween_property(body_rect, "color", orig_color, 0.0)

# ---------------------------------------------------------------------------
# Muerte / derrota
# ---------------------------------------------------------------------------
func _die() -> void:
	if is_dead:
		return
	is_dead            = true
	is_blocking        = false
	hitstun_timer      = 0.0
	blockstun_timer    = 0.0
	_attack_anim_timer = 0.0
	_hurt_anim_timer   = 0.0
	_manage_crossup_collision(false)
	_current_anim = ANIM_KO
	if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(ANIM_KO):
		_ext_anim_player.play(ANIM_KO, 0.05, 1.35)
		_ext_anim_player.seek(KO_START_TIME, true)
	emit_signal("defeated")
	emit_signal("died")
	print("[%s] ¡Ha sido noqueado / derrotado!" % fighter_name)

# Reinicia estado, posición, animaciones y salud completa para un nuevo round
func reset_for_new_round(spawn_pos: Vector2, default_facing: int) -> void:
	is_dead              = false
	is_blocking          = false
	is_jumping           = false
	has_air_attacked     = false
	hitstun_timer        = 0.0
	blockstun_timer      = 0.0
	hitstop_timer        = 0.0
	dodge_timer          = 0.0
	_attack_anim_timer   = 0.0
	_hurt_anim_timer     = 0.0
	_land_anim_timer     = 0.0
	_guard_anim_elapsed  = 0.0
	punch_cooldown_timer = 0.0
	heavy_cooldown_timer = 0.0
	kick_cooldown_timer  = 0.0
	whiff_recovery_timer = 0.0
	ai_timer             = 0.0
	ai_hits_taken_streak = 0
	ai_guard_timer       = 0.0
	can_punch            = true
	combo_step           = 0
	combo_window_timer   = 0.0
	velocity             = Vector2.ZERO
	knockback_velocity   = Vector2.ZERO
	global_position      = spawn_pos
	ground_y             = spawn_pos.y
	if fist_visual:
		fist_visual.visible = false
	_manage_crossup_collision(false)
	_set_facing(default_facing)
	current_health = max_health
	health         = max_health
	emit_signal("health_changed", current_health, max_health)
	_play_anim(ANIM_IDLE, true)
	set_physics_process(true)

# ---------------------------------------------------------------------------
# Callback al aterrizar
# ---------------------------------------------------------------------------
func _on_landed() -> void:
	has_air_attacked = false
	_manage_crossup_collision(false)
	if not is_dead and _hurt_anim_timer <= 0.0 and hitstun_timer <= 0.0:
		if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(ANIM_JUMP):
			_land_anim_timer = 0.30
			_current_anim = ANIM_JUMP
			_ext_anim_player.play(ANIM_JUMP, -1, 2.4)
			_ext_anim_player.seek(JUMP_LAND_TIME, true)
	print("[%s] Aterrizó." % fighter_name)

# ---------------------------------------------------------------------------
# Cross-up: habilitar/deshabilitar colisión con el rival
# ---------------------------------------------------------------------------
func _manage_crossup_collision(allow_pass: bool) -> void:
	if opponent == null or not is_instance_valid(opponent):
		_collision_excepted = false
		return

	if allow_pass and not _collision_excepted:
		add_collision_exception_with(opponent)
		_collision_excepted = true
	elif not allow_pass and _collision_excepted:
		var overlap: float = abs(global_position.x - opponent.global_position.x)
		if overlap > 42.0:
			remove_collision_exception_with(opponent)
			_collision_excepted = false

# ---------------------------------------------------------------------------
# Auto-giro en suelo: siempre mirar hacia el rival
# ---------------------------------------------------------------------------
func _auto_face_opponent() -> void:
	if opponent == null or not is_instance_valid(opponent):
		return
	var dir: float = sign(opponent.global_position.x - global_position.x)
	if dir != 0.0:
		_set_facing(int(dir))

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _set_facing(dir: int) -> void:
	if dir == 0:
		return
	facing_direction = dir
	if visual_root and is_instance_valid(visual_root):
		visual_root.scale.x = float(dir)
	if _model_node_3d and is_instance_valid(_model_node_3d):
		var target_yaw: float = 65.0 if dir > 0 else -65.0
		if abs(_model_node_3d.rotation_degrees.y - target_yaw) > 0.1:
			_model_node_3d.rotation_degrees.y = target_yaw

func _resolve_opponent() -> void:
	if opponent != null and is_instance_valid(opponent):
		return
	var fighters = get_tree().get_nodes_in_group("fighters")
	for f in fighters:
		if f != self and f.has_method("take_damage"):
			opponent = f
			break
