extends Camera

# Dynamic camera that follows the ball while keeping the player (Ryu) in view
# and preserving the angled aerial perspective set on OverheadCamera.

export var tilt_x_deg: float = -48.0
export var base_height: float = 22.0
export var max_height: float = 31.0
export var z_offset_from_tilt: float = 19.8
export var margin: float = 10.0
export var look_ahead_dist: float = 7.0
export var smooth_speed: float = 6.0

# Fallback values if used in orthogonal mode
export var min_size: float = 40.0
export var max_size: float = 72.0

var player = null
var ball = null

# Modo cinematográfico para duelos y KO en cancha
var is_cinematic_zoom: bool = false
var cinematic_target_pos: Vector3 = Vector3.ZERO
var ko_focus_timer: float = 0.0
var ko_focus_pos: Vector3 = Vector3.ZERO

# Game juice: trauma de cámara y punch de FOV
var _shake_trauma: float = 0.0
var _fov_punch: float = 0.0
var _base_fov: float = 55.0
var _shake_time: float = 0.0

func _ready():
	add_to_group("pitch_camera")
	pause_mode = Node.PAUSE_MODE_PROCESS
	current = true
	_base_fov = fov
	rotation_degrees = Vector3(tilt_x_deg, 0.0, 0.0)
	_refresh_targets()

func add_trauma(amount: float, fov_impulse: float = 0.0) -> void:
	_shake_trauma = clamp(_shake_trauma + amount, 0.0, 1.0)
	_fov_punch = clamp(_fov_punch + fov_impulse, -10.0, 10.0)

func start_cinematic_zoom(target_midpoint: Vector3) -> void:
	is_cinematic_zoom = true
	cinematic_target_pos = target_midpoint
	print("[PitchCamera] Zoom cinematográfico iniciado hacia: ", target_midpoint)

func reset_cinematic_zoom() -> void:
	is_cinematic_zoom = false
	print("[PitchCamera] Zoom cinematográfico restablecido.")

func focus_knocked_out_player(pos: Vector3, duration: float = 2.6) -> void:
	is_cinematic_zoom = false
	ko_focus_pos = pos
	ko_focus_timer = max(0.0, duration)
	var tan_tilt = max(tan(deg2rad(abs(tilt_x_deg))), 0.35)
	var h: float = 18.5
	translation = Vector3(clamp(pos.x, -26.0, 26.0), h, clamp(pos.z + h / tan_tilt, -42.0, 72.0))
	rotation_degrees = Vector3(tilt_x_deg, 0.0, 0.0)
	print("[PitchCamera] Enfocando jugador noqueado en: ", pos)

func _refresh_targets():
	var players = get_tree().get_nodes_in_group("player")
	for p in players:
		if p is Spatial and is_instance_valid(p) and not p.is_queued_for_deletion():
			player = p
			break
	if not is_instance_valid(player) and has_node("../Player"):
		player = get_node("../Player")

	var balls = get_tree().get_nodes_in_group("ball")
	for b in balls:
		if b is Spatial and is_instance_valid(b) and not b.is_queued_for_deletion():
			ball = b
			break
	if not is_instance_valid(ball) and has_node("../FootballBall"):
		ball = get_node("../FootballBall")

func _process(delta):
	if is_cinematic_zoom:
		var target_x = clamp(cinematic_target_pos.x, -18.0, 18.0)
		var target_y = 15.0 # Altura de primer plano dramático
		var target_z = cinematic_target_pos.z + 6.0 # Offset cercano con ángulo aéreo
		var blend_fast = clamp(12.0 * delta, 0.0, 1.0)
		translation.x = lerp(translation.x, target_x, blend_fast)
		translation.y = lerp(translation.y, target_y, blend_fast)
		translation.z = lerp(translation.z, target_z, blend_fast)
		rotation_degrees = Vector3(tilt_x_deg, 0.0, 0.0)
		return

	if ko_focus_timer > 0.0:
		ko_focus_timer = max(0.0, ko_focus_timer - delta)
		var tan_ko = max(tan(deg2rad(abs(tilt_x_deg))), 0.35)
		var h_ko: float = 18.5
		var kx: float = clamp(ko_focus_pos.x, -26.0, 26.0)
		var kz: float = clamp(ko_focus_pos.z + h_ko / tan_ko, -42.0, 72.0)
		var k_blend = clamp(8.0 * delta, 0.0, 1.0)
		translation.x = lerp(translation.x, kx, k_blend)
		translation.y = lerp(translation.y, h_ko, k_blend)
		translation.z = lerp(translation.z, kz, k_blend)
		rotation_degrees = Vector3(tilt_x_deg, 0.0, 0.0)
		return

	if not is_instance_valid(player) or not is_instance_valid(ball):
		_refresh_targets()
		if not is_instance_valid(player) or not is_instance_valid(ball):
			return

	var player_pos = player.global_transform.origin
	var ball_pos = ball.global_transform.origin

	# Focus weighted towards the ball while anchoring Ryu in frame
	var focus = player_pos.linear_interpolate(ball_pos, 0.58)

	# Slight look-ahead towards north or south goal in the final third
	var field_z_half = 52.5
	if ball_pos.z > field_z_half * 0.66:
		focus.z += look_ahead_dist
	elif ball_pos.z < -field_z_half * 0.66:
		focus.z -= look_ahead_dist

	_shake_time += delta
	_shake_trauma = max(0.0, _shake_trauma - delta * 1.85)
	_fov_punch = lerp(_fov_punch, 0.0, clamp(delta * 8.5, 0.0, 1.0))
	var shake_s: float = _shake_trauma * _shake_trauma
	var pitch_shake: float = cos(_shake_time * 53.0) * 1.25 * shake_s
	var yaw_shake: float = sin(_shake_time * 47.0) * 1.45 * shake_s
	var roll_shake: float = sin(_shake_time * 61.0) * 0.90 * shake_s
	if projection == PROJECTION_PERSPECTIVE:
		fov = clamp(_base_fov + _fov_punch, 28.0, 82.0)

	# Keep the slight aerial tilt angle intact (+ subtle trauma shake)
	rotation_degrees = Vector3(tilt_x_deg + pitch_shake, yaw_shake, roll_shake)

	# Dynamic distance/height based on separation between player and ball
	var dx = abs(ball_pos.x - player_pos.x)
	var dz = abs(ball_pos.z - player_pos.z)
	var spread = (dx + dz + margin) * 0.45

	var desired_y = clamp(base_height + spread * 0.28, base_height, max_height)
	var tan_tilt = max(tan(deg2rad(abs(tilt_x_deg))), 0.35)
	var dynamic_z_offset = desired_y / tan_tilt
	var desired_x = clamp(focus.x, -26.0, 26.0)
	var desired_z = clamp(focus.z + dynamic_z_offset, -42.0, 72.0)

	var blend = clamp(smooth_speed * delta, 0.0, 1.0)
	var next_pos = translation
	next_pos.x = lerp(next_pos.x, desired_x, blend)
	next_pos.y = lerp(next_pos.y, desired_y, blend)
	next_pos.z = lerp(next_pos.z, desired_z, blend)
	translation = next_pos

	if projection == PROJECTION_ORTHOGONAL:
		var desired_size = clamp(min_size + (dx + dz + margin) * 0.5, min_size, max_size)
		size = lerp(size, desired_size, blend)
