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
signal state_changed(old_state, new_state)
signal cancel_executed(from_attack, to_action)
signal impact_effect(victim, is_blocked, is_heavy)

# ---------------------------------------------------------------------------
# Máquina de estados explícita (inspirada en Rollback Fighter Demo)
# ---------------------------------------------------------------------------
enum FighterState {
	IDLE,
	WALK,
	JUMP,
	ATTACK,
	BLOCK,
	DODGE,
	HITSTUN,
	BLOCKSTUN,
	KO
}

const STATE_NAMES = {
	FighterState.IDLE: "IDLE",
	FighterState.WALK: "WALK",
	FighterState.JUMP: "JUMP",
	FighterState.ATTACK: "ATTACK",
	FighterState.BLOCK: "BLOCK",
	FighterState.DODGE: "DODGE",
	FighterState.HITSTUN: "HITSTUN",
	FighterState.BLOCKSTUN: "BLOCKSTUN",
	FighterState.KO: "KO"
}

# ---------------------------------------------------------------------------
# Buffer de entradas (~140 ms, rango 120-160 ms)
# ---------------------------------------------------------------------------
const INPUT_BUFFER_WINDOW: float = 0.14
const BUFFER_ACTIONS = [
	"special",
	"basic",
	"heavy",
	"kick",
	"dodge",
	"jump",
	"guard",
	"move_left",
	"move_right"
]

# ---------------------------------------------------------------------------
# Hurtbox base del luchador (px, origen en los pies global_position) — editar aquí para cambiar tamaño
const HURTBOX_W: float = 42.0
const HURTBOX_H: float = 102.0

# Constantes de combate arcade (para editar timing/hitbox de cada golpe: active_start, active_end, hb_x, hb_y, hb_w, hb_h, anim_seek, anim_speed)
# ---------------------------------------------------------------------------
const COMBO_DATA = [
	{
		"name": "Jab",
		"damage": 8.0,
		"cooldown": 0.24,
		"active_start": 0.06,
		"active_end": 0.13,
		"cancel_start": 0.14,
		"anim_seek": 0.16,
		"anim_speed": 2.8,
		"hb_x": 48.0, "hb_y": -74.0, "hb_w": 48.0, "hb_h": 28.0,
		"knockback": 225.0,
		"advance": 10.0,
		"hitstun": 0.26,
		"blockstun": 0.13,
		"block_pushback": 195.0,
		"hitstop": 0.032,
		"range_mult": 1.02,
		"cancel_routes": ["special", "basic", "kick", "heavy", "dodge", "jump"]
	},
	{
		"name": "Directo",
		"damage": 9.0,
		"cooldown": 0.26,
		"active_start": 0.07,
		"active_end": 0.14,
		"cancel_start": 0.15,
		"anim_seek": 0.86,
		"anim_speed": 3.2,
		"hb_x": 52.0, "hb_y": -74.0, "hb_w": 52.0, "hb_h": 28.0,
		"knockback": 250.0,
		"advance": 10.0,
		"hitstun": 0.26,
		"blockstun": 0.13,
		"block_pushback": 210.0,
		"hitstop": 0.034,
		"range_mult": 1.02,
		"cancel_routes": ["special", "basic", "kick", "heavy", "dodge", "jump"]
	},
	{
		"name": "Gancho",
		"damage": 11.0,
		"cooldown": 0.28,
		"active_start": 0.07,
		"active_end": 0.15,
		"cancel_start": 0.16,
		"anim_seek": 0.18,
		"anim_speed": 2.7,
		"hb_x": 46.0, "hb_y": -76.0, "hb_w": 52.0, "hb_h": 32.0,
		"knockback": 280.0,
		"advance": 12.0,
		"hitstun": 0.27,
		"blockstun": 0.14,
		"block_pushback": 225.0,
		"hitstop": 0.038,
		"range_mult": 1.05,
		"cancel_routes": ["special", "basic", "kick", "heavy", "dodge", "jump"]
	},
	{
		"name": "Patada media",
		"damage": 12.0,
		"cooldown": 0.32,
		"active_start": 0.10,
		"active_end": 0.18,
		"cancel_start": 0.19,
		"anim_seek": 0.34,
		"anim_speed": 2.8,
		"hb_x": 62.0, "hb_y": -62.0, "hb_w": 66.0, "hb_h": 30.0,
		"knockback": 310.0,
		"advance": 12.0,
		"hitstun": 0.28,
		"blockstun": 0.15,
		"block_pushback": 245.0,
		"hitstop": 0.040,
		"range_mult": 1.08,
		"cancel_routes": ["special", "basic", "kick", "heavy", "dodge", "jump"]
	},
	{
		"name": "Codazo",
		"damage": 14.0,
		"cooldown": 0.30,
		"active_start": 0.09,
		"active_end": 0.16,
		"cancel_start": 0.18,
		"anim_seek": 0.44,
		"anim_speed": 3.0,
		"hb_x": 42.0, "hb_y": -72.0, "hb_w": 46.0, "hb_h": 30.0,
		"knockback": 345.0,
		"advance": 14.0,
		"hitstun": 0.30,
		"blockstun": 0.16,
		"block_pushback": 265.0,
		"hitstop": 0.045,
		"range_mult": 1.10,
		"cancel_routes": ["special", "basic", "heavy", "kick", "dodge"]
	},
	{
		"name": "Remate final",
		"damage": 28.0,
		"cooldown": 0.42,
		"active_start": 0.12,
		"active_end": 0.22,
		"cancel_start": 0.25,
		"anim_seek": 0.14,
		"anim_speed": 2.3,
		"hb_x": 60.0, "hb_y": -68.0, "hb_w": 64.0, "hb_h": 40.0,
		"knockback": 680.0,
		"bounce_y": -185.0,
		"advance": 16.0,
		"hitstun": 0.46,
		"blockstun": 0.20,
		"block_pushback": 325.0,
		"hitstop": 0.072,
		"range_mult": 1.45,
		"cancel_routes": ["special"]
	}
]

const HEAVY_ATTACK_DATA = {
	"name": "Golpe pesado",
	"damage": 26.0,
	"cooldown": 0.66,
	"active_start": 0.17,
	"active_end": 0.27,
	"cancel_start": 0.32,
	"anim_seek": 0.62,
	"anim_speed": 2.6,
	"hb_x": 58.0, "hb_y": -74.0, "hb_w": 62.0, "hb_h": 36.0,
	"knockback": 820.0,
	"bounce_y": -280.0,
	"advance": 12.0,
	"hitstun": 0.56,
	"blockstun": 0.20,
	"block_pushback": 340.0,
	"hitstop": 0.082,
	"range_mult": 1.22,
	"cancel_routes": ["special", "dodge"]
}

const KICK_ATTACK_DATA = {
	"name": "Patada",
	"damage": 22.0,
	"cooldown": 0.46,
	"active_start": 0.13,
	"active_end": 0.22,
	"cancel_start": 0.24,
	"anim_seek": 0.36,
	"anim_speed": 2.6,
	"hb_x": 64.0, "hb_y": -84.0, "hb_w": 68.0, "hb_h": 34.0,
	"knockback": 580.0,
	"bounce_y": -145.0,
	"advance": 14.0,
	"hitstun": 0.42,
	"blockstun": 0.17,
	"block_pushback": 295.0,
	"hitstop": 0.058,
	"range_mult": 1.28,
	"cancel_routes": ["special", "heavy", "dodge", "jump"]
}

const AIR_ATTACK_DATA = {
	"name": "Ataque aereo",
	"damage": 20.0,
	"cooldown": 0.34,
	"active_start": 0.08,
	"active_end": 0.22,
	"cancel_start": 0.24,
	"anim_seek": 0.06,
	"anim_speed": 2.4,
	"hb_x": 54.0, "hb_y": -46.0, "hb_w": 62.0, "hb_h": 40.0,
	"knockback": 340.0,
	"advance": 0.0,
	"hitstun": 0.34,
	"blockstun": 0.15,
	"block_pushback": 225.0,
	"hitstop": 0.055,
	"range_mult": 1.38,
	"cancel_routes": []
}

const SPECIAL_ATTACK_DATA = {
	"name": "Gekitotsu Breaker",
	"damage": 55.0,
	"cooldown": 0.58,
	"active_start": 0.16,
	"active_end": 0.30,
	"cancel_start": 0.55,
	"anim_seek": 0.0,
	"anim_speed": 1.25,
	"hb_x": 58.0, "hb_y": -62.0, "hb_w": 82.0, "hb_h": 56.0,
	"knockback": 520.0,
	"bounce_y": -220.0,
	"advance": 38.0,
	"hitstun": 0.45,
	"blockstun": 0.22,
	"block_pushback": 220.0,
	"hitstop": 0.09,
	"range_mult": 1.60,
	"cancel_routes": []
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
export(float)  var punch_range:            float  = 82.0
export(float)  var punch_cooldown:         float  = 0.45
export(float)  var heavy_cooldown:         float  = 0.68
export(float)  var dodge_speed:            float  = 340.0
export(float)  var dodge_duration:         float  = 0.17
export(float)  var block_dmg_factor:       float  = 0.25
export(float)  var ai_punch_interval:      float  = 0.48
# Combo
export(float)  var combo_window_duration:  float  = 0.58
# Física de salto
export(float)  var gravity:                float  = 1300.0
export(float)  var jump_force:             float  = -575.0
# IA: cooldown entre saltos de la IA
export(float)  var ai_jump_cooldown:       float  = 2.2

# ---------------------------------------------------------------------------
# Estado interno (runtime) y Máquina de Estados
# ---------------------------------------------------------------------------
var current_health:       float   = 100.0 setget set_health, get_health
var velocity:             Vector2 = Vector2.ZERO
var can_punch:            bool    = true
var is_dead:              bool    = false
var is_blocking:          bool    = false
var facing_direction:     int     = 1   # 1 = derecha, -1 = izquierda

# Máquina de estados explícita
var current_state:        int     = FighterState.IDLE
var previous_state:       int     = FighterState.IDLE
var state_timer:          float   = 0.0

# Ventanillas activas, recuperación y cancelaciones de ataque
var attack_phase:         String  = ""
var attack_id:            String  = ""
var attack_timer:         float   = 0.0
var attack_duration:      float   = 0.0
var attack_active_start:  float   = 0.0
var attack_active_end:    float   = 0.0
var attack_cancel_start:  float   = 0.0
var _whiff_checked:       bool    = false
var attack_connected:     bool    = false
var attack_blocked:       bool    = false
var attack_hit_resolved:  bool    = false
var can_cancel_now:       bool    = false
var _active_attack_data:  Dictionary = {}
var _active_attack_step:  int     = -1

# Buffer de entradas
var _input_buffer:        Dictionary = {}
var _prev_raw_inputs:     Dictionary = {}
var _held_move_x:         float   = 0.0
var _held_guard:          bool    = false
var _l_chord_timer:       float   = 0.0
var _r_chord_timer:       float   = 0.0

# Combo
var combo_step:           int     = 0
var max_combo_steps:      int     = 6
var combo_window_timer:   float   = 0.0

# RPG Stats desde GekitotsuStoryManager
var combat_stat:          int     = 0
var discipline_stat:      int     = 0
var damage_multiplier:    float   = 1.0
var combat_damage_scale:  float   = 1.0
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
var ai_reposition_timer:  float   = 0.0
var ai_reposition_dir:    int     = 0
var ai_aggression:        float   = 1.0
var ai_difficulty:        float   = 0.5  # 0.0 = novato (J1), 1.0 = jefe/élite (J8)
var ai_intro_wait:        float   = 0.0
var intro_lock_timer:     float   = 0.0
var cinematic_locked:     bool    = false
var knockdown_timer:      float   = 0.0
var getup_timer:          float   = 0.0
var ai_attack_burst:      int     = 0
var ai_space_cooldown:    float   = 0.0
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
var _mounted_in_25d: bool = false

# AnimationPlayer de animaciones externas cargadas por script
var _ext_anim_player: AnimationPlayer = null

# Estado de animación actual
var _current_anim: String = ""
var _land_anim_timer: float = 0.0
var _attack_anim_timer: float = 0.0
var _hurt_anim_timer: float = 0.0
var _block_hit_anim_timer: float = 0.0
var _guard_anim_elapsed: float = 0.0
var _hitstop_anim_frozen: bool = false
var _saved_anim_speed: float = 1.0

# Nombres lógicos de animaciones (23 clips Mixamo distintos)
const ANIM_IDLE        = "idle"
const ANIM_WALK        = "caminar"
const ANIM_WALK_BACK   = "caminaratras"
const ANIM_JUMP        = "salto"
const ANIM_PUNCH_LOW   = "golpeabajo"
const ANIM_PUNCH_CROSS = "golpe_directo"
const ANIM_PUNCH_HOOK  = "golpe_gancho"
const ANIM_KICK_MID    = "patada_media"
const ANIM_ELBOW       = "golpe_codazo"
const ANIM_PUNCH_MID   = "golpemedio"
const ANIM_HEAVY       = "golpe_pesado"
const ANIM_KICK        = "patada"
const ANIM_AIR_ATTACK  = "ataque_aereo"
const ANIM_SPECIAL          = "especial_furia"
const ANIM_FURIA_GRAB_START = "furia_grab_start"
const ANIM_FURIA_GRAB_ATK   = "furia_grab_atk"
const ANIM_FURIA_GRAB_VIC   = "furia_grab_vic"
const ANIM_DODGE_FWD   = "esquive_adelante"
const ANIM_DODGE_BACK  = "esquive_atras"
const ANIM_GUARD       = "guardia"
const ANIM_BLOCK_HIT   = "bloqueo_impacto"
const ANIM_KO               = "caidaatras"
const ANIM_GETUP            = "levantarse"
const ANIM_HIT_LIGHT   = "recibirgolpemedioarriba"
const ANIM_HIT_KICK    = "recibirgolpemedio"
const ANIM_HIT_HEAVY   = "recibirgolpecara"
const ANIM_VICTORY     = "victoria"

# Puntos clave (en segundos) calibrados a los nuevos clips Mixamo
const JUMP_TAKEOFF_TIME = 0.42
const JUMP_PEAK_TIME    = 0.95
const JUMP_LAND_TIME    = 1.48
const GUARD_HOLD_TIME   = 0.36
const KO_START_TIME     = 0.08

# ---------------------------------------------------------------------------
# _ready
# ---------------------------------------------------------------------------
func _ready() -> void:
	current_health = max_health
	health         = max_health
	ground_y       = global_position.y   # Guardar altura del suelo
	_init_input_buffer()
	if visual_root:
		visual_root.visible = false
	if fist_visual:
		fist_visual.visible = false
	emit_signal("health_changed", current_health, max_health)

	# Desactivar la animación integrada del modelo y cargar reposo + caminar
	_disable_builtin_model_anim()
	_setup_ext_animations()
	_set_facing(1 if not is_ai else -1)
	_change_state(FighterState.IDLE, true)
	_play_anim(ANIM_IDLE, true)

# ---------------------------------------------------------------------------
# Máquina de estados: helpers públicos e internos
# ---------------------------------------------------------------------------
func get_state_name() -> String:
	return STATE_NAMES.get(current_state, "UNKNOWN")

func _change_state(new_state: int, force: bool = false) -> void:
	if current_state == new_state and not force:
		return
	var old_state: int = current_state
	previous_state = old_state
	current_state  = new_state
	state_timer    = 0.0

	# Limpieza coherente al salir de estados específicos
	if old_state == FighterState.ATTACK and new_state != FighterState.ATTACK:
		_clear_attack_runtime()
	if old_state == FighterState.BLOCK and new_state != FighterState.BLOCK and new_state != FighterState.BLOCKSTUN:
		is_blocking = false

	# Inicialización coherente al entrar en estados específicos
	if new_state == FighterState.BLOCK or new_state == FighterState.BLOCKSTUN:
		is_blocking = true
	elif new_state == FighterState.HITSTUN or new_state == FighterState.DODGE or new_state == FighterState.KO:
		is_blocking = false

	emit_signal("state_changed", old_state, new_state)

func _clear_attack_runtime() -> void:
	attack_phase        = ""
	attack_id           = ""
	attack_timer        = 0.0
	attack_duration     = 0.0
	attack_active_end   = 0.0
	attack_cancel_start = 0.0
	attack_connected    = false
	attack_blocked      = false
	attack_hit_resolved = false
	can_cancel_now      = false
	_active_attack_data = {}
	_active_attack_step = -1

# ---------------------------------------------------------------------------
# Buffer de entradas: API limpia (~140 ms)
# ---------------------------------------------------------------------------
func _init_input_buffer() -> void:
	_input_buffer.clear()
	_prev_raw_inputs.clear()
	for act in BUFFER_ACTIONS:
		_input_buffer[act] = 0.0
		_prev_raw_inputs[act] = false
	_held_move_x = 0.0
	_held_guard  = false
	_l_chord_timer = 0.0
	_r_chord_timer = 0.0

func buffer_input(action_name: String, duration: float = INPUT_BUFFER_WINDOW) -> void:
	if duration <= 0.0:
		return
	_input_buffer[action_name] = max(float(_input_buffer.get(action_name, 0.0)), duration)

func has_buffered_input(action_name: String) -> bool:
	return float(_input_buffer.get(action_name, 0.0)) > 0.0

func consume_buffered_input(action_name: String) -> bool:
	if float(_input_buffer.get(action_name, 0.0)) > 0.0:
		_input_buffer[action_name] = 0.0
		return true
	return false

func clear_input_buffer() -> void:
	for act in _input_buffer.keys():
		_input_buffer[act] = 0.0
	_l_chord_timer = 0.0
	_r_chord_timer = 0.0

func _tick_input_buffer(delta: float) -> void:
	for act in _input_buffer.keys():
		var rem: float = float(_input_buffer[act])
		if rem > 0.0:
			_input_buffer[act] = max(0.0, rem - delta)
	_l_chord_timer = max(0.0, _l_chord_timer - delta)
	_r_chord_timer = max(0.0, _r_chord_timer - delta)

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

	# Mapa: nombre_lógico → ruta del GLB (23 animaciones Mixamo ligeras)
	var anim_sources = {
		ANIM_IDLE:        "res://assets/animations/quieto.glb",
		ANIM_WALK:        "res://assets/animations/caminar.glb",
		ANIM_WALK_BACK:   "res://assets/animations/caminaratras.glb",
		ANIM_JUMP:        "res://assets/animations/salto.glb",
		ANIM_PUNCH_LOW:   "res://assets/animations/golpeabajo.glb",
		ANIM_PUNCH_CROSS: "res://assets/animations/golpe_directo.glb",
		ANIM_PUNCH_HOOK:  "res://assets/animations/golpe_gancho.glb",
		ANIM_KICK_MID:    "res://assets/animations/patada_media.glb",
		ANIM_ELBOW:       "res://assets/animations/golpe_codazo.glb",
		ANIM_PUNCH_MID:   "res://assets/animations/golpemedio.glb",
		ANIM_HEAVY:       "res://assets/animations/golpe_pesado.glb",
		ANIM_KICK:        "res://assets/animations/patada.glb",
		ANIM_AIR_ATTACK:  "res://assets/animations/ataque_aereo.glb",
		ANIM_SPECIAL:          "res://assets/animations/especial_furia.glb",
		ANIM_FURIA_GRAB_START: "res://assets/animations/furia_grab_start.glb",
		ANIM_FURIA_GRAB_ATK:   "res://assets/animations/furia_grab_atk.glb",
		ANIM_FURIA_GRAB_VIC:   "res://assets/animations/furia_grab_vic.glb",
		ANIM_DODGE_FWD:   "res://assets/animations/esquive_adelante.glb",
		ANIM_DODGE_BACK:  "res://assets/animations/esquive_atras.glb",
		ANIM_GUARD:       "res://assets/animations/guardia.glb",
		ANIM_BLOCK_HIT:   "res://assets/animations/bloqueo_impacto.glb",
		ANIM_KO:               "res://assets/animations/caidaatras.glb",
		ANIM_GETUP:            "res://assets/animations/futbol_levantarse.glb",
		ANIM_HIT_LIGHT:   "res://assets/animations/recibirgolpemedioarriba.glb",
		ANIM_HIT_KICK:    "res://assets/animations/recibirgolpemedio.glb",
		ANIM_HIT_HEAVY:   "res://assets/animations/recibirgolpecara.glb",
		ANIM_VICTORY:     "res://assets/animations/victoria.glb",
	}

	# Reutilizar caché compartida de animaciones en SceneTree.root (evita cargar los 23 GLB dos veces)
	var shared_cache: Dictionary = {}
	var tree_root = get_tree().root if (get_tree() and get_tree().root) else null
	if tree_root and tree_root.has_meta("_gtp_combat_anims"):
		shared_cache = tree_root.get_meta("_gtp_combat_anims")

	if not shared_cache.empty():
		for anim_name in shared_cache.keys():
			if not ext_ap.has_animation(anim_name):
				ext_ap.add_animation(anim_name, shared_cache[anim_name].duplicate(true))
		print("[Fighter %s] Animaciones 3D cargadas (cache): %s" % [fighter_name, str(ext_ap.get_animation_list())])
		return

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

		# Priorizar "Armature|mixamocom|Base Layer" (compatibilidad) o el clip principal Combat_*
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
			shared_cache[anim_name] = clean_anim.duplicate(true)

		if anim_name == ANIM_WALK:
			walk_anim_for_idle = clean_anim

		glb_inst.free()

	if walk_anim_for_idle != null and not ext_ap.has_animation(ANIM_IDLE):
		var fb_idle = _build_idle_from_walk(walk_anim_for_idle)
		ext_ap.add_animation(ANIM_IDLE, fb_idle)
		shared_cache[ANIM_IDLE] = fb_idle.duplicate(true)

	if tree_root and not shared_cache.empty():
		tree_root.set_meta("_gtp_combat_anims", shared_cache)

	print("[Fighter %s] Animaciones 3D cargadas: %s" % [fighter_name, str(ext_ap.get_animation_list())])

# Reproduce una animación por nombre lógico con mezcla suave.
func _play_anim(anim_name: String, force: bool = false, speed_scale: float = 1.0) -> void:
	if _current_anim == anim_name and not force:
		return
	_current_anim = anim_name
	_saved_anim_speed = speed_scale

	if _ext_anim_player and is_instance_valid(_ext_anim_player):
		if _ext_anim_player.has_animation(anim_name):
			_ext_anim_player.playback_speed = 1.0
			_ext_anim_player.play(anim_name, 0.08, speed_scale)

# Reproduce una animación de golpe empezando en su punto óptimo de arranque
func _play_attack_anim(anim_name: String, speed_scale: float, duration: float, start_offset: float = 0.08) -> void:
	_hurt_anim_timer      = 0.0
	_block_hit_anim_timer = 0.0
	_attack_anim_timer    = duration
	_current_anim         = anim_name
	_saved_anim_speed     = speed_scale
	if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(anim_name):
		_ext_anim_player.playback_speed = 1.0
		_ext_anim_player.play(anim_name, 0.04, speed_scale)
		if start_offset > 0.0:
			_ext_anim_player.seek(start_offset, true)

func start_knockdown(lie_duration: float = 0.78) -> void:
	if is_dead:
		return
	knockdown_timer = max(0.1, lie_duration)
	getup_timer = 0.0
	hitstun_timer = 0.0
	blockstun_timer = 0.0
	dodge_timer = 0.0
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	is_blocking = false
	clear_input_buffer()
	_change_state(FighterState.HITSTUN, true)
	if _ext_anim_player and _ext_anim_player.has_animation(ANIM_GETUP):
		set_cinematic_pose_clip(ANIM_GETUP, 0.0)
	else:
		_play_anim(ANIM_KO, true)

func apply_cinematic_chip_damage(amount: float) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var actual: float = min(amount, max(0.0, current_health - 1.0))
	if actual <= 0.0:
		return 0.0
	current_health -= actual
	health = current_health
	emit_signal("health_changed", current_health, max_health)
	_flash_color(Color(1.0, 0.35, 0.25, 1.0), 0.07)
	return actual

func set_cinematic_pose_clip(anim_name: String, time_sec: float) -> void:
	if not _ext_anim_player or not is_instance_valid(_ext_anim_player):
		return
	if not _ext_anim_player.has_animation(anim_name):
		return
	_current_anim = anim_name
	if _ext_anim_player.current_animation != anim_name:
		_ext_anim_player.stop(true)
		_ext_anim_player.play(anim_name, 0.0, 1.0)
	_ext_anim_player.playback_speed = 0.0
	var anim_res: Animation = _ext_anim_player.get_animation(anim_name)
	var max_t: float = anim_res.length if anim_res else time_sec
	_ext_anim_player.seek(clamp(time_sec, 0.0, max_t), true)

# Reproduce la reacción de impacto absorbido en guardia (blockstun)
func _play_block_hit_anim() -> void:
	_block_hit_anim_timer = 0.22
	_current_anim         = ANIM_BLOCK_HIT
	_saved_anim_speed     = 2.6
	if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(ANIM_BLOCK_HIT):
		_ext_anim_player.playback_speed = 1.0
		_ext_anim_player.play(ANIM_BLOCK_HIT, 0.03, 2.6)
		_ext_anim_player.seek(0.06, true)

# Reproduce pose de victoria al ganar el combate
func play_victory_anim() -> void:
	if is_dead:
		return
	_attack_anim_timer    = 0.0
	_hurt_anim_timer      = 0.0
	_block_hit_anim_timer = 0.0
	_current_anim         = ANIM_VICTORY
	_saved_anim_speed     = 1.15
	if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(ANIM_VICTORY):
		_ext_anim_player.playback_speed = 1.0
		_ext_anim_player.play(ANIM_VICTORY, 0.12, 1.15)

# Reproduce la animación correspondiente al recibir un golpe (rápido, patada o fuerte)
func _play_hit_anim(hit_anim: String) -> void:
	var chosen: String = hit_anim if hit_anim != "" else ANIM_HIT_LIGHT
	var spd: float = 2.4
	var dur: float = 0.34
	var offset: float = 0.05
	if chosen == ANIM_HIT_HEAVY:
		spd = 2.0
		dur = 0.56
		offset = 0.06
	elif chosen == ANIM_HIT_KICK:
		spd = 2.2
		dur = 0.44
		offset = 0.06
	_attack_anim_timer    = 0.0
	_block_hit_anim_timer = 0.0
	_hurt_anim_timer      = dur
	_current_anim         = chosen
	_saved_anim_speed     = spd
	if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(chosen):
		_ext_anim_player.playback_speed = 1.0
		_ext_anim_player.play(chosen, 0.03, spd)
		_ext_anim_player.seek(offset, true)

# Actualiza la animación de movimiento/reposo/esquive/salto cada frame según el estado del fighter
func _update_movement_anim() -> void:
	if is_dead or current_state == FighterState.KO or _current_anim == ANIM_VICTORY:
		return

	if _attack_anim_timer > 0.0 or _hurt_anim_timer > 0.0 or _block_hit_anim_timer > 0.0:
		return

	if dodge_timer > 0.0 or current_state == FighterState.DODGE:
		var dodge_anim: String = ANIM_DODGE_FWD if (dodge_direction == facing_direction) else ANIM_DODGE_BACK
		if _current_anim != dodge_anim:
			_current_anim = dodge_anim
			_saved_anim_speed = 3.2
			if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(dodge_anim):
				_ext_anim_player.playback_speed = 1.0
				_ext_anim_player.play(dodge_anim, 0.04, 3.2)
				_ext_anim_player.seek(0.14, true)
		return

	if (is_blocking or current_state == FighterState.BLOCK or current_state == FighterState.BLOCKSTUN) and not is_jumping:
		if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(ANIM_GUARD):
			if _current_anim != ANIM_GUARD:
				_current_anim = ANIM_GUARD
				_guard_anim_elapsed = 0.12
				_ext_anim_player.playback_speed = 1.0
				_ext_anim_player.play(ANIM_GUARD, 0.05, 0.0)
			else:
				_guard_anim_elapsed = min(GUARD_HOLD_TIME, _guard_anim_elapsed + get_physics_process_delta_time() * 2.2)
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
# _physics_process — bucle determinista por estados y buffer de entradas
# ---------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if is_dead:
		_change_state(FighterState.KO)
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

	if cinematic_locked:
		velocity = Vector2.ZERO
		knockback_velocity = Vector2.ZERO
		is_blocking = false
		clear_input_buffer()
		return

	if knockdown_timer > 0.0:
		knockdown_timer = max(0.0, knockdown_timer - delta)
		velocity = Vector2.ZERO
		knockback_velocity = Vector2.ZERO
		is_blocking = false
		clear_input_buffer()
		if knockdown_timer <= 0.0:
			getup_timer = 0.90
			if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(ANIM_GETUP):
				_ext_anim_player.stop(true)
				_ext_anim_player.playback_speed = 1.0
				_ext_anim_player.play(ANIM_GETUP, 0.05, 1.45)
				_current_anim = ANIM_GETUP
			else:
				getup_timer = 0.0
				_change_state(FighterState.IDLE, true)
				_play_anim(ANIM_IDLE, true)
		return

	if getup_timer > 0.0:
		getup_timer = max(0.0, getup_timer - delta)
		velocity = Vector2.ZERO
		knockback_velocity = Vector2.ZERO
		is_blocking = false
		clear_input_buffer()
		if getup_timer <= 0.0:
			_auto_face_opponent()
			_change_state(FighterState.IDLE, true)
			_play_anim(ANIM_IDLE, true)
		return

	# Capturar entradas incluso durante hitstop para que pulsar en impacto entre al buffer
	if is_player:
		_poll_player_inputs()

	# --- Hitstop (micro-pausa de impacto): congela movimiento, animación, timers y decaimiento del buffer ---
	if hitstop_timer > 0.0:
		if not _hitstop_anim_frozen and _ext_anim_player and is_instance_valid(_ext_anim_player):
			_hitstop_anim_frozen = true
			_ext_anim_player.playback_speed = 0.0
		hitstop_timer = max(0.0, hitstop_timer - delta)
		if hitstop_timer <= 0.0 and _hitstop_anim_frozen:
			_hitstop_anim_frozen = false
			if _ext_anim_player and is_instance_valid(_ext_anim_player):
				_ext_anim_player.playback_speed = 1.0
		return
	elif _hitstop_anim_frozen:
		_hitstop_anim_frozen = false
		if _ext_anim_player and is_instance_valid(_ext_anim_player):
			_ext_anim_player.playback_speed = 1.0

	# Avanzar decaimiento del buffer en frames activos (fuera de hitstop)
	_tick_input_buffer(delta)

	state_timer += delta

	# --- Cooldowns de golpe, timers visuales y ventana de combo ---
	if not can_punch:
		punch_cooldown_timer -= delta
		if punch_cooldown_timer <= 0.0:
			punch_cooldown_timer = 0.0
			can_punch = true

	if heavy_cooldown_timer > 0.0:
		heavy_cooldown_timer = max(0.0, heavy_cooldown_timer - delta)

	if kick_cooldown_timer > 0.0:
		kick_cooldown_timer = max(0.0, kick_cooldown_timer - delta)

	if whiff_recovery_timer > 0.0:
		whiff_recovery_timer = max(0.0, whiff_recovery_timer - delta)

	if ai_evade_cooldown > 0.0:
		ai_evade_cooldown = max(0.0, ai_evade_cooldown - delta)

	if ai_reposition_timer > 0.0:
		ai_reposition_timer = max(0.0, ai_reposition_timer - delta)
	if ai_space_cooldown > 0.0:
		ai_space_cooldown = max(0.0, ai_space_cooldown - delta)

	if combo_window_timer > 0.0:
		combo_window_timer -= delta
		if combo_window_timer <= 0.0:
			_reset_combo()

	if punch_visual_timer > 0.0:
		punch_visual_timer -= delta
		if punch_visual_timer <= 0.0 and fist_visual:
			fist_visual.visible = false

	if _land_anim_timer > 0.0:
		_land_anim_timer = max(0.0, _land_anim_timer - delta)
	if _attack_anim_timer > 0.0:
		_attack_anim_timer = max(0.0, _attack_anim_timer - delta)
	if _hurt_anim_timer > 0.0:
		_hurt_anim_timer = max(0.0, _hurt_anim_timer - delta)
	if _block_hit_anim_timer > 0.0:
		_block_hit_anim_timer = max(0.0, _block_hit_anim_timer - delta)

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

	# --- Bloqueo de entrada inicial en esquinas (no interfiere con gravedad ni saltos) ---
	if intro_lock_timer > 0.0:
		if is_jumping:
			intro_lock_timer = 0.0
		else:
			intro_lock_timer = max(0.0, intro_lock_timer - delta)
			velocity.x = 0.0
			is_blocking = false
			clear_input_buffer()
			_auto_face_opponent()
			_update_movement_anim()
			return

	# --- Estado HITSTUN (aturdimiento por golpe / rebote en esquina) ---
	if hitstun_timer > 0.0:
		_change_state(FighterState.HITSTUN)
		hitstun_timer = max(0.0, hitstun_timer - delta)
		knockback_velocity.x = lerp(knockback_velocity.x, 0.0, clamp(4.0 * delta, 0.0, 1.0))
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
		if hitstun_timer <= 0.0:
			knockback_velocity.x = 0.0
			_change_state(FighterState.JUMP if is_jumping else FighterState.IDLE)
		return

	# --- Estado BLOCKSTUN (retroceso por guardia) ---
	if blockstun_timer > 0.0:
		_change_state(FighterState.BLOCKSTUN)
		blockstun_timer = max(0.0, blockstun_timer - delta)
		knockback_velocity.x = lerp(knockback_velocity.x, 0.0, clamp(6.2 * delta, 0.0, 1.0))
		velocity.x = knockback_velocity.x
		velocity = move_and_slide(velocity, Vector2.UP)
		global_position.x = clamp(global_position.x, 35.0, 989.0)
		_update_movement_anim()
		if blockstun_timer <= 0.0:
			knockback_velocity.x = 0.0
			if is_player and (_held_guard or has_buffered_input("guard")) and not is_jumping:
				_change_state(FighterState.BLOCK)
			elif is_ai and ai_guard_timer > 0.0 and not is_jumping:
				_change_state(FighterState.BLOCK)
			else:
				_change_state(FighterState.JUMP if is_jumping else FighterState.IDLE)
		return

	# --- Estado DODGE (esquive / dash rápido con cross-up) ---
	if dodge_timer > 0.0:
		# Kara-cancel de acorde Q+W / L1+R1 si W/R1 entró unos frames antes que Q/L1
		if is_player and fury >= 100.0 and not is_jumping and dodge_timer >= dodge_duration - 0.14 and has_buffered_input("special"):
			consume_buffered_input("special")
			consume_buffered_input("guard")
			consume_buffered_input("dodge")
			dodge_timer = 0.0
			velocity.x = 0.0
			_manage_crossup_collision(false)
			_execute_special_attack()
			return
		_change_state(FighterState.DODGE)
		dodge_timer = max(0.0, dodge_timer - delta)
		velocity.x  = float(dodge_direction) * dodge_speed
		velocity    = move_and_slide(velocity, Vector2.UP)
		global_position.x = clamp(global_position.x, 35.0, 989.0)
		_manage_crossup_collision(true)
		_update_movement_anim()
		if dodge_timer <= 0.0:
			velocity.x = 0.0
			_change_state(FighterState.JUMP if is_jumping else FighterState.IDLE)
			# Permitir consumir inmediatamente una acción en buffer al terminar el esquive
			if is_player:
				_try_consume_buffered_neutral_actions()
		return
	else:
		_manage_crossup_collision(is_jumping)

	# --- Estado ATTACK (ventanas activas, recuperación y cancels) ---
	if current_state == FighterState.ATTACK:
		_process_attack_state(delta)
		return

	# --- Estados neutrales: IDLE / WALK / JUMP / BLOCK ---
	if is_ai:
		_process_ai(delta)
	elif is_player:
		_process_player_neutral(delta)

	# --- Aplicar movimiento y limitar dentro del área de la arena ---
	velocity = move_and_slide(velocity, Vector2.UP)
	global_position.x = clamp(global_position.x, 35.0, 989.0)

	# --- Habilitar traspaso si está en el aire (cross-up) ---
	_manage_crossup_collision(is_jumping)

	# --- Auto-giro en suelo: mirar hacia el rival ---
	if not is_jumping and not is_blocking and current_state != FighterState.ATTACK:
		_auto_face_opponent()

	# --- Sincronizar estado neutral limpio ---
	if current_state != FighterState.ATTACK and current_state != FighterState.DODGE:
		if is_jumping:
			_change_state(FighterState.JUMP)
		elif is_blocking:
			_change_state(FighterState.BLOCK)
		elif abs(velocity.x) > 10.0:
			_change_state(FighterState.WALK)
		else:
			_change_state(FighterState.IDLE)

	# --- Actualizar animación de movimiento ---
	_update_movement_anim()

# ---------------------------------------------------------------------------
# Procesamiento de estado ATTACK (ventanas activa / cancel / recuperación)
# ---------------------------------------------------------------------------
func _process_attack_state(delta: float) -> void:
	# Kara-cancel de Furia (Q+W / L1+R1) al inicio del ataque
	if is_player and fury >= 100.0 and not is_jumping and attack_id != "special" and attack_timer <= 0.14 and not attack_hit_resolved and has_buffered_input("special"):
		consume_buffered_input("special")
		consume_buffered_input("guard")
		consume_buffered_input("dodge")
		consume_buffered_input("basic")
		consume_buffered_input("heavy")
		if attack_id == "heavy":
			heavy_cooldown_timer = 0.0
		elif attack_id == "kick":
			kick_cooldown_timer = 0.0
		_execute_special_attack()
		return

	attack_timer += delta

	# Fases reales del golpe: startup (preparación) -> active (hitbox activa) -> recovery
	if attack_timer < attack_active_start:
		attack_phase = "startup"
	elif attack_timer <= attack_active_end:
		attack_phase = "active"
		if not attack_hit_resolved:
			_try_resolve_active_attack_hit()
	else:
		attack_phase = "recovery"
		if not _whiff_checked:
			_whiff_checked = true
			if not attack_connected:
				if attack_id == "heavy":
					whiff_recovery_timer = 0.36
				elif attack_id == "special":
					whiff_recovery_timer = 0.42

	# Ventana de cancelación (recuperación temprana tras conectar o tardía)
	can_cancel_now = (attack_timer >= attack_cancel_start)

	if can_cancel_now:
		if is_player and _try_consume_buffered_cancel():
			return
		elif is_ai and _try_ai_cancel():
			return

	# En suelo amortiguar velocidad (menos fricción al retroceder por empuje de impacto para que ambos se separen)
	if not is_jumping:
		var atk_drag: float = 7.2 if (sign(velocity.x) == -float(facing_direction) and abs(velocity.x) > 10.0) else 16.0
		velocity.x = lerp(velocity.x, 0.0, clamp(atk_drag * delta, 0.0, 1.0))

	velocity = move_and_slide(velocity, Vector2.UP)
	global_position.x = clamp(global_position.x, 35.0, 989.0)
	_manage_crossup_collision(is_jumping)
	_update_movement_anim()

	# Fin natural del ataque
	if attack_timer >= attack_duration:
		if not attack_connected and _active_attack_step >= 0:
			_reset_combo()
		can_punch = true
		punch_cooldown_timer = 0.0
		_change_state(FighterState.JUMP if is_jumping else FighterState.IDLE)
		if is_player:
			_try_consume_buffered_neutral_actions()

# ---------------------------------------------------------------------------
# Reglas de cancelación (Chain / Heavy / Kick / Special / Dodge / Jump)
# ---------------------------------------------------------------------------
func can_cancel_into(action_name: String) -> bool:
	if current_state != FighterState.ATTACK:
		return false
	if attack_timer < attack_cancel_start:
		return false

	var routes: Array = _active_attack_data.get("cancel_routes", [])
	if not (action_name in routes):
		return false

	var late_recovery: bool = (attack_duration > 0.0 and attack_timer >= attack_duration * 0.76)

	match action_name:
		"special":
			return fury >= 100.0 and not is_jumping and (attack_connected or late_recovery)
		"basic":
			if is_jumping:
				return false
			# Encadenar combo sobre impacto/bloqueo o en recuperación tardía
			return attack_connected or late_recovery
		"heavy":
			if is_jumping:
				return false
			if combo_step == 5:
				return attack_connected or late_recovery
			return heavy_cooldown_timer <= 0.0 and (attack_connected or late_recovery)
		"kick":
			if is_jumping:
				return false
			return kick_cooldown_timer <= 0.0 and (attack_connected or late_recovery)
		"dodge":
			return not is_jumping and dodge_timer <= 0.0 and (attack_connected or late_recovery)
		"jump":
			return not is_jumping and global_position.y >= ground_y - 4.0 and (attack_connected or late_recovery)
		_:
			return false

func _try_consume_buffered_cancel() -> bool:
	# Orden de prioridad: Especial > Remate/Básico encadenado > Fuerte > Patada > Esquive > Salto
	var from_id: String = attack_id

	if has_buffered_input("special") and can_cancel_into("special"):
		consume_buffered_input("special")
		consume_buffered_input("basic")
		consume_buffered_input("heavy")
		emit_signal("cancel_executed", from_id, "special")
		_execute_special_attack()
		return true

	if has_buffered_input("basic") and can_cancel_into("basic"):
		consume_buffered_input("basic")
		emit_signal("cancel_executed", from_id, "basic")
		can_punch = true
		punch_cooldown_timer = 0.0
		_on_basic_punch_input()
		return true

	if has_buffered_input("heavy") and can_cancel_into("heavy"):
		consume_buffered_input("heavy")
		emit_signal("cancel_executed", from_id, "heavy")
		can_punch = true
		punch_cooldown_timer = 0.0
		_on_heavy_punch_input()
		return true

	if has_buffered_input("kick") and can_cancel_into("kick"):
		consume_buffered_input("kick")
		emit_signal("cancel_executed", from_id, "kick")
		can_punch = true
		punch_cooldown_timer = 0.0
		_on_kick_input()
		return true

	if has_buffered_input("dodge") and can_cancel_into("dodge"):
		consume_buffered_input("dodge")
		emit_signal("cancel_executed", from_id, "dodge")
		_start_dodge(int(sign(_held_move_x)) if _held_move_x != 0.0 else facing_direction)
		return true

	if has_buffered_input("jump") and can_cancel_into("jump"):
		consume_buffered_input("jump")
		emit_signal("cancel_executed", from_id, "jump")
		_start_jump()
		return true

	return false

# ---------------------------------------------------------------------------
# Lectura de entradas del jugador humano (Flechas + mando PS4/PS5, SIN WASD)
# Controles exclusivos unificados:
#   Movimiento:   Flechas Izquierda/Derecha + cruceta/stick izquierdo
#   Salto:        Flecha Arriba + cruceta/stick arriba (KEY_UP / psp_up / joy_y < -0.5)
#   Golpe básico: A (Cuadrado) / Z (Cruz)
#   Golpe fuerte: X / S (Triángulo)
#   Patada:       C / Círculo
#   Guardia:      Q / L1 (psp_l / JOY_BUTTON_4)  — mantener
#   Esquive:      W / R1 (psp_r / JOY_BUTTON_5)  — tap
# ---------------------------------------------------------------------------
func _poll_player_inputs() -> void:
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

	# --- 1. GUARDIA (Q/L1), ESQUIVE (W/R1) y FURIA (Q+W / L1+R1, igual que en cancha) ---
	var raw_guard: bool = (
		Input.is_key_pressed(KEY_Q) or
		Input.is_action_pressed("psp_l") or
		Input.is_joy_button_pressed(0, JOY_BUTTON_4)
	)
	var raw_dodge: bool = (
		Input.is_key_pressed(KEY_W) or
		Input.is_action_pressed("psp_r") or
		Input.is_joy_button_pressed(0, JOY_BUTTON_5)
	)
	var just_guard: bool = raw_guard and not bool(_prev_raw_inputs.get("guard", false))
	var just_dodge: bool = raw_dodge and not bool(_prev_raw_inputs.get("dodge", false))
	if just_guard:
		_l_chord_timer = 0.16
	if just_dodge:
		_r_chord_timer = 0.16
	var chord_lr: bool = (
		(just_guard and (raw_dodge or _r_chord_timer > 0.0)) or
		(just_dodge and (raw_guard or _l_chord_timer > 0.0))
	)
	_held_guard = raw_guard
	if chord_lr and fury >= 100.0:
		buffer_input("special", 0.20)
		consume_buffered_input("guard")
		consume_buffered_input("dodge")
		_l_chord_timer = 0.0
		_r_chord_timer = 0.0
	else:
		if just_guard:
			buffer_input("guard", INPUT_BUFFER_WINDOW)
		if just_dodge:
			buffer_input("dodge", INPUT_BUFFER_WINDOW)
	_prev_raw_inputs["guard"] = raw_guard
	_prev_raw_inputs["dodge"] = raw_dodge

	# --- 2. MOVIMIENTO HORIZONTAL: solo flechas + cruceta/stick (SIN WASD) ---
	var raw_left: bool = (
		Input.is_key_pressed(KEY_LEFT) or
		Input.is_action_pressed("psp_left") or
		Input.is_action_pressed("ui_left") or
		Input.is_joy_button_pressed(0, JOY_DPAD_LEFT)
	)
	var raw_right: bool = (
		Input.is_key_pressed(KEY_RIGHT) or
		Input.is_action_pressed("psp_right") or
		Input.is_action_pressed("ui_right") or
		Input.is_joy_button_pressed(0, JOY_DPAD_RIGHT)
	)
	var joy_x: float = Input.get_joy_axis(0, JOY_AXIS_0)
	if joy_x < -0.25:
		raw_left = true
	elif joy_x > 0.25:
		raw_right = true

	var move_x: float = 0.0
	if raw_left:
		move_x -= 1.0
	if raw_right:
		move_x += 1.0
	_held_move_x = move_x

	if raw_left and not bool(_prev_raw_inputs.get("move_left", false)):
		buffer_input("move_left", INPUT_BUFFER_WINDOW)
	if raw_right and not bool(_prev_raw_inputs.get("move_right", false)):
		buffer_input("move_right", INPUT_BUFFER_WINDOW)
	_prev_raw_inputs["move_left"]  = raw_left
	_prev_raw_inputs["move_right"] = raw_right

	# --- 3. SALTO: Flecha Arriba / psp_up / Cruceta Arriba / Stick hacia arriba ---
	var joy_y: float = Input.get_joy_axis(0, JOY_AXIS_1)
	var raw_jump: bool = (
		Input.is_key_pressed(KEY_UP) or
		Input.is_action_pressed("psp_up") or
		Input.is_action_pressed("ui_up") or
		Input.is_joy_button_pressed(0, JOY_DPAD_UP) or
		joy_y < -0.5
	)
	if raw_jump and not bool(_prev_raw_inputs.get("jump", false)):
		buffer_input("jump", INPUT_BUFFER_WINDOW)
	_prev_raw_inputs["jump"] = raw_jump

	# --- 4. BOTONES DE ATAQUE ---
	var raw_basic: bool = (
		Input.is_key_pressed(KEY_A) or
		Input.is_key_pressed(KEY_Z) or
		Input.is_action_pressed("psp_square") or
		Input.is_action_pressed("psp_cross") or
		Input.is_joy_button_pressed(0, btn_square) or
		Input.is_joy_button_pressed(0, btn_cross)
	)
	var raw_heavy: bool = (
		Input.is_key_pressed(KEY_X) or
		Input.is_key_pressed(KEY_S) or
		Input.is_action_pressed("psp_triangle") or
		Input.is_joy_button_pressed(0, btn_tri)
	)
	var raw_kick: bool = (
		Input.is_key_pressed(KEY_C) or
		Input.is_joy_button_pressed(0, btn_circle)
	)

	if raw_basic and not bool(_prev_raw_inputs.get("basic", false)):
		buffer_input("basic", INPUT_BUFFER_WINDOW)
	if raw_heavy and not bool(_prev_raw_inputs.get("heavy", false)):
		buffer_input("heavy", INPUT_BUFFER_WINDOW)
	if raw_kick and not bool(_prev_raw_inputs.get("kick", false)):
		buffer_input("kick", INPUT_BUFFER_WINDOW)

	_prev_raw_inputs["basic"] = raw_basic
	_prev_raw_inputs["heavy"] = raw_heavy
	_prev_raw_inputs["kick"]  = raw_kick

# Procesamiento en estados neutrales (consumiendo buffer)
func _process_player_neutral(_delta: float) -> void:
	# 0. Ataque de Furia (Q+W / L1+R1): prioridad sobre guardia
	if has_buffered_input("special") and fury >= 100.0 and not is_jumping:
		consume_buffered_input("special")
		consume_buffered_input("guard")
		consume_buffered_input("dodge")
		is_blocking = false
		_execute_special_attack()
		return

	# 1. Guardia en suelo (mantenida o recién en buffer)
	if (_held_guard or has_buffered_input("guard")) and not is_jumping:
		if _held_guard:
			is_blocking = true
			consume_buffered_input("guard")
			velocity.x = 0.0
			return
		elif consume_buffered_input("guard"):
			is_blocking = true
			velocity.x = 0.0
			return
	else:
		is_blocking = false

	# 2. Movimiento horizontal (mantenido o dirección en buffer justo tras recuperación)
	var move_x: float = _held_move_x
	if move_x == 0.0:
		if has_buffered_input("move_left") and not has_buffered_input("move_right"):
			move_x = -1.0
		elif has_buffered_input("move_right") and not has_buffered_input("move_left"):
			move_x = 1.0

	velocity.x = move_x * move_speed
	if move_x != 0.0 and (opponent == null or not is_instance_valid(opponent)):
		_set_facing(int(sign(move_x)))

	# 3. Consumir acciones de combate / movilidad desde el buffer
	_try_consume_buffered_neutral_actions()

func _try_consume_buffered_neutral_actions() -> bool:
	if is_dead or hitstun_timer > 0.0 or blockstun_timer > 0.0 or dodge_timer > 0.0:
		return false

	# Golpe Especial (Q+W / L1+R1): prioridad sobre guardia/esquive al salir de recuperación
	if has_buffered_input("special") and fury >= 100.0 and not is_jumping:
		consume_buffered_input("special")
		consume_buffered_input("guard")
		consume_buffered_input("dodge")
		is_blocking = false
		_execute_special_attack()
		return true

	# Guardia en buffer al aterrizar o salir de recuperación
	if _held_guard and not is_jumping:
		is_blocking = true
		velocity.x = 0.0
		_change_state(FighterState.BLOCK)
		return true

	# Salto
	if has_buffered_input("jump") and not is_jumping and global_position.y >= ground_y - 4.0:
		consume_buffered_input("jump")
		_start_jump()
		return true

	# Esquive (solo en suelo)
	if has_buffered_input("dodge") and dodge_timer <= 0.0 and not is_blocking and not is_jumping:
		consume_buffered_input("dodge")
		var d_dir: int = int(sign(_held_move_x)) if _held_move_x != 0.0 else facing_direction
		_start_dodge(d_dir)
		return true

	# Golpe básico o aéreo
	if has_buffered_input("basic") and can_punch:
		consume_buffered_input("basic")
		_on_basic_punch_input()
		return true

	# Golpe fuerte o remate final (paso 6)
	if has_buffered_input("heavy") and can_punch and (combo_step == 5 or heavy_cooldown_timer <= 0.0 or is_jumping):
		consume_buffered_input("heavy")
		_on_heavy_punch_input()
		return true

	# Patada
	if has_buffered_input("kick") and can_punch and (kick_cooldown_timer <= 0.0 or is_jumping):
		consume_buffered_input("kick")
		_on_kick_input()
		return true

	return false

# Retrocompatibilidad si algún script llama _process_player_input directamente
func _process_player_input(delta: float) -> void:
	_poll_player_inputs()
	_process_player_neutral(delta)

func _start_jump() -> void:
	velocity.y = jump_force
	is_jumping = true
	is_blocking = false
	_change_state(FighterState.JUMP)
	print("[%s] ¡Salta!" % fighter_name)

func _start_dodge(dir: int) -> void:
	dodge_direction = dir if dir != 0 else facing_direction
	dodge_timer     = dodge_duration
	is_blocking     = false
	_change_state(FighterState.DODGE)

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
		_execute_combo_step(5)
	else:
		_execute_combo_step(combo_step)

func _on_heavy_punch_input() -> void:
	if is_jumping:
		if not has_air_attacked:
			_execute_air_attack()
		return

	if combo_step == 5:
		_execute_combo_step(5)
	else:
		_execute_heavy_attack()

func _on_kick_input() -> void:
	if is_jumping:
		if not has_air_attacked:
			_execute_air_attack()
		return
	_execute_kick_attack()

# ---------------------------------------------------------------------------
# IA del rival (más fluida, reactiva y con uso natural de cancels y spacing)
# ---------------------------------------------------------------------------
func _try_ai_cancel() -> bool:
	if not attack_connected:
		return false
	_resolve_opponent()
	if opponent == null or not is_instance_valid(opponent) or opponent.is_dead:
		return false
	var dist: float = abs(opponent.global_position.x - global_position.x)
	if dist > punch_range * 1.35:
		return false

	# Si el rival bloqueó el golpe, retroceder con frecuencia para no quedar pegado
	if attack_blocked:
		ai_attack_burst = 0
		if can_cancel_into("dodge") and ai_evade_cooldown <= 0.0 and randf() < 0.48:
			ai_evade_cooldown = 1.1
			_start_dodge(-facing_direction)
			return true
		var away_dir: int = -facing_direction
		if (away_dir < 0 and global_position.x > 130.0) or (away_dir > 0 and global_position.x < 894.0):
			ai_reposition_dir = away_dir
			ai_reposition_timer = rand_range(0.32, 0.48)
			ai_space_cooldown = 0.85
		return false

	# Encadenar combo de forma fluida con cancels cuando impacta
	var chain_chance: float = clamp(0.58 + (ai_aggression - 1.0) * 0.25, 0.45, 0.88)
	if combo_step > 0 and combo_step < 5 and can_cancel_into("basic") and randf() < chain_chance:
		can_punch = true
		punch_cooldown_timer = 0.0
		_execute_combo_step(combo_step)
		return true
	elif combo_step == 5 and can_cancel_into("basic") and randf() < min(0.92, chain_chance + 0.12):
		can_punch = true
		punch_cooldown_timer = 0.0
		_execute_combo_step(5)
		return true
	elif _active_attack_step >= 1 and _active_attack_step <= 3 and can_cancel_into("kick") and randf() < 0.22:
		can_punch = true
		punch_cooldown_timer = 0.0
		_execute_kick_attack()
		return true

	return false

func _process_ai(delta: float) -> void:
	_resolve_opponent()
	if opponent == null or not is_instance_valid(opponent):
		velocity.x = 0.0
		return
	if opponent.is_dead:
		velocity.x = 0.0
		return

	# Pausa inicial en esquina al empezar combate / round (sin lanzarse al frente si el jugador está lejos)
	if ai_intro_wait > 0.0:
		var intro_dist: float = abs(opponent.global_position.x - global_position.x)
		if intro_dist <= punch_range * 2.2:
			ai_intro_wait = 0.0
		else:
			ai_intro_wait = max(0.0, ai_intro_wait - delta)
			velocity.x = 0.0
			var face_dir: float = sign(opponent.global_position.x - global_position.x)
			if face_dir != 0.0:
				_set_facing(int(face_dir))
			return

	if ai_jump_timer > 0.0:
		ai_jump_timer = max(0.0, ai_jump_timer - delta)

	# Guardia reactiva si recibió cadena de golpes o detecta presión cercana
	if ai_guard_timer > 0.0:
		ai_guard_timer = max(0.0, ai_guard_timer - delta)
		is_blocking = true
		velocity.x = 0.0
		return
	else:
		is_blocking = false

	var dist:            float = abs(opponent.global_position.x - global_position.x)
	var dir_to_opponent: float = sign(opponent.global_position.x - global_position.x)
	if dir_to_opponent != 0.0:
		_set_facing(int(dir_to_opponent))

	var d_ai: float = clamp(ai_difficulty, 0.0, 1.0)
	var base_interval: float = lerp(0.62, 0.40, d_ai)

	# Guardia reactiva escalada por dificultad (en J1 bloquea ocasionalmente tras 4 golpes)
	var guard_threshold: int = 4 if d_ai < 0.45 else (3 if d_ai < 0.80 else 2)
	var guard_chance: float = lerp(0.40, 0.90, d_ai)
	if ai_hits_taken_streak >= guard_threshold and not is_jumping:
		ai_hits_taken_streak = 0
		if randf() < guard_chance:
			ai_guard_timer = rand_range(lerp(0.22, 0.32, d_ai), lerp(0.36, 0.54, d_ai))
			is_blocking = true
			velocity.x = 0.0
			return

	# Reacción defensiva si el rival lanza golpe pesado o tiene Furia lista cerca (escalada por jornada)
	var opp_in_heavy: bool = ("attack_id" in opponent and (opponent.attack_id == "heavy" or opponent.attack_id == "special"))
	var opp_threatening: bool = opp_in_heavy or ("fury" in opponent and opponent.fury >= 100.0)
	if opp_threatening and dist <= punch_range * 1.45 and ai_evade_cooldown <= 0.0 and not is_jumping and global_position.y >= ground_y - 4.0:
		ai_evade_cooldown = lerp(2.6, 1.35, d_ai)
		if randf() < lerp(0.28, 0.92, d_ai):
			var evade_roll: float = randf()
			if evade_roll < 0.42 and dir_to_opponent != 0.0:
				_start_dodge(-int(dir_to_opponent))
				return
			elif evade_roll < 0.72:
				ai_guard_timer = 0.32
				is_blocking = true
				velocity.x = 0.0
				return
			else:
				_start_jump()
				return

	# Castigar si el rival falló un golpe fuerte o especial (whiff punish escalado por dificultad)
	if "whiff_recovery_timer" in opponent and opponent.whiff_recovery_timer > 0.0 and dist <= punch_range * 1.35 and can_punch and not is_jumping:
		if randf() < lerp(0.28, 0.85, d_ai):
			if heavy_cooldown_timer <= 0.0 and randf() < lerp(0.25, 0.65, d_ai):
				_execute_heavy_attack()
			else:
				_execute_combo_step(0)
			return

	# Micro-reposicionamiento (footsies y retroceso táctico para no vivir pegado al jugador)
	if ai_reposition_timer > 0.0 and not is_jumping:
		var can_move_dir: bool = (ai_reposition_dir < 0 and global_position.x > 85.0) or (ai_reposition_dir > 0 and global_position.x < 939.0)
		if can_move_dir:
			velocity.x = float(ai_reposition_dir) * move_speed * 0.88
			return
		else:
			ai_reposition_timer = 0.0

	var can_retreat: bool = (dir_to_opponent > 0.0 and global_position.x > 135.0) or (dir_to_opponent < 0.0 and global_position.x < 889.0)

	# Si ya lanzó una ráfaga en corto o está demasiado encima, abrir espacio retrocediendo
	if dist < punch_range * 1.18 and ai_attack_burst >= 2 and can_retreat and not is_jumping and ai_space_cooldown <= 0.0:
		ai_attack_burst = 0
		ai_space_cooldown = rand_range(0.95, 1.55)
		if ai_evade_cooldown <= 0.0 and randf() < 0.35:
			ai_evade_cooldown = 1.35
			_start_dodge(-int(dir_to_opponent))
		else:
			ai_reposition_dir = -int(dir_to_opponent)
			ai_reposition_timer = rand_range(0.36, 0.58)
		return

	if dist > punch_range * 1.25:
		# Distancia media/larga: alternar acercamiento medido con footsies escalados por dificultad
		var approach_spd: float = move_speed * lerp(0.80, 1.02, d_ai)
		if dist < 210.0 and can_retreat and ai_space_cooldown <= 0.0 and randf() < 0.012 * delta * 60.0:
			ai_reposition_dir = -int(dir_to_opponent)
			ai_reposition_timer = rand_range(0.28, 0.46)
			ai_space_cooldown = rand_range(1.1, 1.8)
			return
		velocity.x = dir_to_opponent * approach_spd
		var prep_interval: float = base_interval / max(0.6, ai_aggression)
		ai_timer = max(ai_timer, prep_interval * 0.58)

		if ai_jump_timer <= 0.0 and not is_jumping and global_position.y >= ground_y - 4.0:
			if dist > punch_range * 2.1 and randf() < 0.010 * delta * 60.0:
				_start_jump()
				ai_jump_timer = max(ai_jump_cooldown, 3.0)
	else:
		# En rango de combate: presión rítmica, retroceso táctico y variación de ataques
		velocity.x = 0.0
		ai_timer += delta
		var is_chaining_combo: bool = (combo_step > 0 and combo_window_timer > 0.0)
		var eff_interval: float = (lerp(0.24, 0.16, d_ai) if is_chaining_combo else base_interval) / max(0.75, ai_aggression)
		if ai_timer >= eff_interval:
			ai_timer = 0.0
			if can_punch:
				if is_jumping:
					if not has_air_attacked:
						_execute_air_attack()
				elif combo_step == 5 and randf() < lerp(0.50, 0.90, d_ai):
					ai_attack_burst += 1
					_execute_combo_step(5)
				elif is_chaining_combo and randf() < lerp(0.42, 0.78, d_ai):
					ai_attack_burst += 1
					_execute_combo_step(combo_step)
				else:
					var roll: float = randf()
					if roll < 0.30 and can_retreat and ai_space_cooldown <= 0.0:
						# Retroceso táctico claro para despegarse del jugador
						ai_attack_burst = 0
						ai_space_cooldown = rand_range(0.85, 1.45)
						if ai_evade_cooldown <= 0.0 and randf() < 0.30:
							ai_evade_cooldown = 1.35
							_start_dodge(-int(dir_to_opponent))
						else:
							ai_reposition_dir = -int(dir_to_opponent)
							ai_reposition_timer = rand_range(0.34, 0.56)
					elif roll < 0.48 and heavy_cooldown_timer <= 0.0:
						ai_attack_burst += 1
						_execute_heavy_attack()
					elif roll < 0.70 and kick_cooldown_timer <= 0.0:
						ai_attack_burst += 1
						_execute_kick_attack()
					else:
						ai_attack_burst += 1
						_execute_combo_step(combo_step)

# ---------------------------------------------------------------------------
# Inicializador común de ataque + resolución de ventana activa
# ---------------------------------------------------------------------------
func get_hurtbox_rect() -> Rect2:
	return Rect2(global_position.x - HURTBOX_W * 0.5, global_position.y - HURTBOX_H, HURTBOX_W, HURTBOX_H)

func get_active_hitbox_rect() -> Rect2:
	if current_state != FighterState.ATTACK or attack_phase != "active" or _active_attack_data.empty():
		return Rect2()
	var hx: float = float(_active_attack_data.get("hb_x", 48.0)) * float(facing_direction)
	var hy: float = float(_active_attack_data.get("hb_y", -70.0))
	var hw: float = float(_active_attack_data.get("hb_w", 48.0))
	var hh: float = float(_active_attack_data.get("hb_h", 30.0))
	return Rect2(global_position.x + hx - hw * 0.5, global_position.y + hy - hh * 0.5, hw, hh)

func _begin_attack(p_id: String, data: Dictionary, step_index: int, visual_dur: float) -> void:
	_change_state(FighterState.ATTACK, true)
	attack_id           = p_id
	attack_timer        = 0.0
	attack_duration     = float(data.get("cooldown", 0.25))
	attack_active_start = float(data.get("active_start", 0.0))
	attack_active_end   = float(data.get("active_end", data.get("active_time", 0.08)))
	attack_cancel_start = float(data.get("cancel_start", attack_duration * 0.5))
	attack_phase        = "startup" if attack_active_start > 0.0 else "active"
	attack_connected    = false
	attack_blocked      = false
	attack_hit_resolved = false
	_whiff_checked      = false
	can_cancel_now      = false
	_active_attack_data = data
	_active_attack_step = step_index

	can_punch            = false
	punch_cooldown_timer = attack_duration
	punch_visual_timer   = visual_dur
	if fist_visual:
		fist_visual.visible = true
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx"):
		var is_heavy_swing: bool = (p_id == "heavy" or p_id == "special" or p_id == "kick")
		if is_heavy_swing:
			am.play_sfx("whoosh_heavy", true, 0.86, 1.10, -2.5)
		else:
			am.play_sfx("whoosh_light", true, 0.90, 1.16, -4.0)
	emit_signal("punched")

func _try_resolve_active_attack_hit() -> bool:
	if attack_hit_resolved:
		return attack_connected
	_resolve_opponent()
	if opponent == null or not is_instance_valid(opponent) or opponent.is_dead:
		return false

	var data: Dictionary = _active_attack_data
	if data.empty():
		return false

	var hb: Rect2 = get_active_hitbox_rect()
	if hb.size.x <= 0.0:
		var hx: float = float(data.get("hb_x", 48.0)) * float(facing_direction)
		var hy: float = float(data.get("hb_y", -70.0))
		var hw: float = float(data.get("hb_w", 48.0))
		var hh: float = float(data.get("hb_h", 30.0))
		hb = Rect2(global_position.x + hx - hw * 0.5, global_position.y + hy - hh * 0.5, hw, hh)
	var opp_hurt: Rect2 = opponent.get_hurtbox_rect() if opponent.has_method("get_hurtbox_rect") else Rect2(opponent.global_position.x - 21.0, opponent.global_position.y - 102.0, 42.0, 102.0)

	if hb.intersects(opp_hurt):
		attack_hit_resolved = true
		attack_connected    = true
		var was_blocking: bool = bool(opponent.is_blocking)
		attack_blocked = was_blocking

		var dmg:       float = float(data.get("damage", 10.0)) * damage_multiplier * combat_damage_scale
		var kb:        float = float(data.get("knockback", 120.0))
		var stun:      float = float(data.get("hitstun", 0.24))
		var b_stun:    float = float(data.get("blockstun", 0.10))
		var b_push:    float = float(data.get("block_pushback", 85.0))
		var stop:      float = float(data.get("hitstop", 0.035))
		var bounce_y:  float = float(data.get("bounce_y", 0.0))

		var hit_anim: String = ANIM_HIT_LIGHT
		var shake: float = 2.5
		var fury_gain: float = 10.0

		if attack_id == "special":
			hit_anim  = ANIM_HIT_HEAVY
			shake     = 12.0
			fury_gain = 0.0
			print("[%s] ¡¡¡GEKITOTSU BREAKER IMPACTÓ SOBRE %s!!!" % [fighter_name, opponent.fighter_name])
			var arena_node = get_parent()
			if not opponent.is_jumping and arena_node and arena_node.has_method("start_fury_cinematic"):
				if arena_node.start_fury_cinematic(self, opponent, dmg, kb, stun, stop, bounce_y):
					return true
		elif attack_id == "heavy":
			hit_anim  = ANIM_HIT_HEAVY
			shake     = 8.0
			fury_gain = 20.0
			print("[%s] ¡Golpe Pesado conectado sobre %s!" % [fighter_name, opponent.fighter_name])
		elif attack_id == "kick":
			hit_anim  = ANIM_HIT_KICK
			shake     = 5.5
			fury_gain = 16.0
			print("[%s] ¡Patada conectada sobre %s!" % [fighter_name, opponent.fighter_name])
		elif attack_id == "air":
			hit_anim  = ANIM_HIT_KICK
			shake     = 4.5
			fury_gain = 15.0
			print("[%s] ¡Ataque aéreo impactó sobre %s!" % [fighter_name, opponent.fighter_name])
		elif _active_attack_step >= 0:
			var hit_num: int = _active_attack_step + 1
			hit_anim = ANIM_HIT_HEAVY if _active_attack_step == 5 else ANIM_HIT_LIGHT
			shake    = 7.0 if hit_num == 6 else 2.5
			fury_gain = 25.0 if hit_num == 6 else (8.0 + float(_active_attack_step) * 2.5)
			print("[%s] ¡Golpe %d conectado sobre %s!" % [fighter_name, hit_num, opponent.fighter_name])

		opponent.take_damage(dmg, kb, stun, facing_direction, bounce_y, hit_anim, b_stun, b_push)

		# Retroceso real del atacante (pushback + corner pushback si el rival está contra la pared)
		if opponent and is_instance_valid(opponent) and not is_jumping:
			var opp_cornered: bool = (opponent.global_position.x <= 72.0 and facing_direction < 0) or (opponent.global_position.x >= 952.0 and facing_direction > 0)
			var self_push: float = (b_push * 0.70) if was_blocking else (kb * 0.32)
			if opp_cornered:
				self_push += (b_push * 0.55) if was_blocking else (kb * 0.55)
			velocity.x = -float(facing_direction) * clamp(self_push, 0.0, 560.0)

		if fury_gain > 0.0:
			add_fury(fury_gain * fury_gain_mult)

		# Hitstop aplicado al atacante y receptor (ligeramente menor si fue bloqueado)
		var eff_stop: float = stop * (0.75 if was_blocking else 1.0)
		hitstop_timer = eff_stop
		if opponent and is_instance_valid(opponent):
			opponent.hitstop_timer = eff_stop

		emit_signal("shake_requested", shake * (0.55 if was_blocking else 1.0))

		# Actualizar contador progresivo de combo si es paso de combo
		if _active_attack_step >= 0:
			var hit_num_c: int = _active_attack_step + 1
			if hit_num_c == max_combo_steps:
				emit_signal("combo_updated", self, 6, get_combo_text(6))
				combo_step         = 0
				combo_window_timer = 0.0
			else:
				combo_step         = hit_num_c
				combo_window_timer = combo_window_duration
				emit_signal("combo_updated", self, combo_step, get_combo_text(combo_step))

		return true

	return false

# ---------------------------------------------------------------------------
# Ejecución de combo de 6 pasos en suelo
# ---------------------------------------------------------------------------
func _execute_combo_step(step_index: int) -> void:
	if step_index < 0 or step_index >= COMBO_DATA.size():
		step_index = 0

	var data: Dictionary = COMBO_DATA[step_index]
	var dmg:  float = float(data["damage"]) * damage_multiplier
	var cd:   float = float(data["cooldown"])
	var adv:  float = float(data["advance"])
	var hit_num: int = step_index + 1

	_begin_attack("combo_%d" % step_index, data, step_index, 0.16)
	_apply_micro_advance(adv)

	# Cada paso del combo usa su animación Mixamo con anim_speed / anim_seek de COMBO_DATA
	var a_spd: float = float(data.get("anim_speed", 2.6))
	var a_seek: float = float(data.get("anim_seek", 0.08))
	var combo_anims = [ANIM_PUNCH_LOW, ANIM_PUNCH_CROSS, ANIM_PUNCH_HOOK, ANIM_KICK_MID, ANIM_ELBOW, ANIM_PUNCH_MID]
	_play_attack_anim(combo_anims[min(step_index, combo_anims.size() - 1)], a_spd, max(cd + 0.10, 0.36), a_seek)

	print("[%s] Lanza combo %d: %s (%.0f dmg) | Orientacion: %d" % [fighter_name, hit_num, data["name"], dmg, facing_direction])

	_resolve_opponent()
	if opponent == null or not is_instance_valid(opponent) or opponent.is_dead:
		_reset_combo()

# ---------------------------------------------------------------------------
# Golpe pesado individual (fuera del paso 6)
# ---------------------------------------------------------------------------
func _execute_heavy_attack() -> void:
	var data: Dictionary = HEAVY_ATTACK_DATA
	var dmg: float = float(data["damage"]) * damage_multiplier
	var cd:  float = float(data["cooldown"])
	var adv: float = float(data["advance"])

	_begin_attack("heavy", data, -1, 0.24)
	heavy_cooldown_timer = cd
	_apply_micro_advance(adv)
	_reset_combo()

	_play_attack_anim(ANIM_HEAVY, float(data.get("anim_speed", 2.6)), 0.62, float(data.get("anim_seek", 0.62)))
	print("[%s] ¡Lanza Golpe Pesado individual (%.0f dmg)!" % [fighter_name, dmg])

# ---------------------------------------------------------------------------
# Patada (C o Círculo)
# ---------------------------------------------------------------------------
func _execute_kick_attack() -> void:
	var data: Dictionary = KICK_ATTACK_DATA
	var dmg: float = float(data["damage"]) * damage_multiplier
	var cd:  float = float(data["cooldown"])
	var adv: float = float(data["advance"])

	_begin_attack("kick", data, -1, 0.22)
	kick_cooldown_timer = cd
	_apply_micro_advance(adv)
	_reset_combo()

	_play_attack_anim(ANIM_KICK, float(data.get("anim_speed", 2.6)), 0.52, float(data.get("anim_seek", 0.36)))
	print("[%s] ¡Lanza Patada (%.0f dmg)!" % [fighter_name, dmg])

# ---------------------------------------------------------------------------
# Ataque aéreo diagonal hacia abajo-adelante
# ---------------------------------------------------------------------------
func _execute_air_attack() -> void:
	var data: Dictionary = AIR_ATTACK_DATA
	var dmg: float = float(data["damage"]) * damage_multiplier

	has_air_attacked = true
	_begin_attack("air", data, -1, 0.24)
	_play_attack_anim(ANIM_AIR_ATTACK, float(data.get("anim_speed", 2.4)), 0.38, float(data.get("anim_seek", 0.06)))

	# Impulso diagonal hacia abajo-adelante
	velocity.x = float(facing_direction) * 155.0
	velocity.y = max(velocity.y, 80.0) + 120.0

	print("[%s] ¡Lanza ataque aéreo diagonal (%.0f dmg)!" % [fighter_name, dmg])

# ---------------------------------------------------------------------------
# Golpe Especial ("Gekitotsu Breaker" — Furia 100%)
# ---------------------------------------------------------------------------
func _execute_special_attack() -> void:
	var data: Dictionary = SPECIAL_ATTACK_DATA
	fury = 0.0
	emit_signal("fury_changed", fury, max_fury)
	emit_signal("special_attack_executed")

	_begin_attack("special", data, -1, 0.34)
	var grab_anim: String = ANIM_FURIA_GRAB_START if (_ext_anim_player and _ext_anim_player.has_animation(ANIM_FURIA_GRAB_START)) else ANIM_SPECIAL
	var grab_seek: float = 0.0 if grab_anim == ANIM_FURIA_GRAB_START else 0.86
	_play_attack_anim(grab_anim, float(data.get("anim_speed", 1.65)), 0.50, grab_seek)
	_reset_combo()
	_apply_micro_advance(float(data["advance"]))
	_flash_color(Color(1.0, 0.75, 0.1, 1.0), 0.15)

	var dmg: float = float(data["damage"]) * damage_multiplier
	print("[%s] ¡¡¡GEKITOTSU BREAKER (GOLPE ESPECIAL)!!! Daño: %.1f | Furia consumida" % [fighter_name, dmg])

# ---------------------------------------------------------------------------
# Método retrocompatible de golpe
# ---------------------------------------------------------------------------
func _execute_punch(dmg: float = 20.0, _cooldown_time: float = 0.45) -> void:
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
			# Evitar pegarse o sobrepasar al oponente en suelo si ya están cerca (~54 px)
			var max_advance = max(0.0, cur_dist - 54.0)
			amount = min(amount, max_advance)
	global_position.x += float(facing_direction) * amount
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
func take_damage(amount: float, knockback: float = 0.0, hitstun: float = 0.24, attacker_facing: int = 0, bounce_y: float = 0.0, hit_anim: String = "", blockstun: float = 0.10, block_pushback: float = 85.0) -> void:
	if is_dead or knockdown_timer > 0.0 or getup_timer > 0.0:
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

		# Guardia: blockstun escalado por ataque y retroceso sin abrir la guardia
		blockstun_timer      = blockstun
		knockback_velocity.x = float(push_dir) * block_pushback
		_change_state(FighterState.BLOCKSTUN)
		_play_block_hit_anim()
		_flash_color(Color(0.6, 0.85, 1.0, 1.0), 0.06)
		emit_signal("impact_effect", self, true, amount >= 25.0)
		print("[%s] ¡Bloqueó! Daño reducido a %.1f, blockstun %.2fs, retroceso %.0f px/s" % [fighter_name, effective, blockstun, block_pushback])

		if current_health <= 0.0:
			_die()
		return

	# Sin guardia:
	if is_ai:
		ai_intro_wait = 0.0
		ai_hits_taken_streak += 1
	var effective: float = amount
	current_health = max(0.0, current_health - effective)
	health         = current_health
	emit_signal("health_changed", current_health, max_health)

	# Interrumpir cualquier ataque, esquive o combo activo
	_reset_combo()
	_clear_attack_runtime()
	dodge_timer = 0.0
	can_punch   = true

	# Hitstun mitigado por Disciplina y knockback amortiguado
	var eff_hitstun: float = hitstun * clamp(1.0 - float(discipline_stat) * 0.005, 0.65, 1.0)
	hitstun_timer        = eff_hitstun
	knockback_velocity.x = float(push_dir) * knockback
	if bounce_y < 0.0:
		velocity.y = min(velocity.y, bounce_y)
	_change_state(FighterState.HITSTUN)

	# Destello de impacto
	_flash_color(Color(1.0, 1.0, 1.0, 1.0), 0.08)
	emit_signal("impact_effect", self, false, amount >= 25.0)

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
			if pause_mode == Node.PAUSE_MODE_PROCESS:
				tw.set_pause_mode(SceneTreeTween.TWEEN_PAUSE_PROCESS)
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
	dodge_timer        = 0.0
	_attack_anim_timer = 0.0
	_hurt_anim_timer   = 0.0
	_clear_attack_runtime()
	clear_input_buffer()
	_change_state(FighterState.KO)
	_manage_crossup_collision(false)
	_current_anim = ANIM_KO
	_hitstop_anim_frozen = false
	if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(ANIM_KO):
		_ext_anim_player.playback_speed = 1.0
		_ext_anim_player.play(ANIM_KO, 0.05, 1.55)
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
	_attack_anim_timer    = 0.0
	_hurt_anim_timer      = 0.0
	_block_hit_anim_timer = 0.0
	_land_anim_timer      = 0.0
	_guard_anim_elapsed   = 0.0
	_hitstop_anim_frozen  = false
	if _ext_anim_player and is_instance_valid(_ext_anim_player):
		_ext_anim_player.playback_speed = 1.0
	punch_cooldown_timer = 0.0
	heavy_cooldown_timer = 0.0
	kick_cooldown_timer  = 0.0
	whiff_recovery_timer = 0.0
	ai_timer             = 0.0
	ai_hits_taken_streak = 0
	ai_guard_timer       = 0.0
	ai_reposition_timer  = 0.0
	ai_intro_wait        = 0.75
	intro_lock_timer     = 0.0
	ai_attack_burst      = 0
	ai_space_cooldown    = 0.0
	can_punch            = true
	combo_step           = 0
	combo_window_timer   = 0.0
	velocity             = Vector2.ZERO
	knockback_velocity   = Vector2.ZERO
	global_position      = spawn_pos
	ground_y             = spawn_pos.y
	_clear_attack_runtime()
	_init_input_buffer()
	_change_state(FighterState.IDLE, true)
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
# Callback al aterrizar (con landing cancel limpio hacia el buffer)
# ---------------------------------------------------------------------------
func _on_landed() -> void:
	has_air_attacked = false
	_manage_crossup_collision(false)

	# Landing cancel: si estaba en ataque aéreo, libera recuperación al tocar suelo
	if current_state == FighterState.ATTACK and attack_id == "air":
		_clear_attack_runtime()
		can_punch = true
		punch_cooldown_timer = 0.0
		_attack_anim_timer = 0.0
		_change_state(FighterState.IDLE)
	elif current_state == FighterState.JUMP:
		_change_state(FighterState.IDLE)

	if not is_dead and _hurt_anim_timer <= 0.0 and hitstun_timer <= 0.0:
		# Si hay una acción en buffer al aterrizar, ejecutarla de inmediato sin rigidez
		if is_player and _try_consume_buffered_neutral_actions():
			print("[%s] Aterrizó y ejecutó acción en buffer." % fighter_name)
			return
		if _ext_anim_player and is_instance_valid(_ext_anim_player) and _ext_anim_player.has_animation(ANIM_JUMP):
			_land_anim_timer = 0.22
			_current_anim = ANIM_JUMP
			_ext_anim_player.play(ANIM_JUMP, -1, 2.6)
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
	if _model_node_3d and is_instance_valid(_model_node_3d) and not _mounted_in_25d:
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
