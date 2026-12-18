extends RigidBody

class_name FootballBall

# Física 3D completa (X, Y, Z) para Godot 3.6 (GLES2) con anti-levitación y recuperación automática
const MAX_BALL_HEIGHT: float = 11.5
const BALL_RADIUS: float = 0.25
const BOUNCINESS: float = 0.48

export var max_vertical_velocity: float = 14.5
export var min_vertical_velocity: float = -24.0
export var grass_rolling_damp: float = 0.35

var _needs_reset: bool = false
var _reset_position: Vector3 = Vector3(0.0, BALL_RADIUS, 0.0)
var _out_of_bounds_cooldown: float = 0.0
var magnus_spin: float = 0.0 # Efecto lateral (+ derecha, - izquierda)
var dip_force: float = 0.0   # Efecto descendente (topspin) en tiros tensos

onready var shadow_node: MeshInstance = get_node_or_null("BallShadow") if get_node_or_null("BallShadow") else get_node_or_null("Shadow")
onready var mesh_node: Spatial = get_node_or_null("BallMesh") as Spatial

func _ready() -> void:
	add_to_group("ball")
	axis_lock_linear_y = false
	gravity_scale = 2.2
	linear_damp = grass_rolling_damp
	angular_damp = 1.2
	continuous_cd = true
	can_sleep = false
	contact_monitor = true
	contacts_reported = 4
	_ensure_shadow_node()

func _ensure_shadow_node() -> void:
	if shadow_node and is_instance_valid(shadow_node):
		return
	var s = MeshInstance.new()
	s.name = "BallShadow"
	var cyl = CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.28
	cyl.height = 0.01
	s.mesh = cyl
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_unshaded = true
	mat.albedo_color = Color(0.0, 0.0, 0.0, 0.42)
	s.material_override = mat
	add_child(s)
	shadow_node = s

func step_ball_physics(delta: float, state: PhysicsDirectBodyState = null) -> void:
	var pos: Vector3 = state.transform.origin if state else global_transform.origin
	var vel: Vector3 = state.linear_velocity if state else linear_velocity

	# 1. Recuperación automática si sale volando fuera del estadio
	if pos.y < -1.0 or pos.y > 14.0 or abs(pos.x) > 38.0 or abs(pos.z) > 56.5:
		var recovery_pos: Vector3 = Vector3(0.0, BALL_RADIUS, 0.0)
		var tree = get_tree()
		if tree and _out_of_bounds_cooldown <= 0.0:
			_out_of_bounds_cooldown = 0.5
			var rules_list = tree.get_nodes_in_group("match_rules")
			if rules_list.size() > 0:
				var rules = rules_list[0]
				var clamped_pos = Vector3(
					clamp(pos.x, -34.2, 34.2),
					BALL_RADIUS,
					clamp(pos.z, -52.8, 52.8)
				)
				if rules.has_method("check_out_of_bounds"):
					var triggered = rules.check_out_of_bounds(clamped_pos)
					if triggered != "" and "pending_restart_spot" in rules:
						recovery_pos = rules.pending_restart_spot

		if state:
			var t_rec = state.transform
			t_rec.origin = recovery_pos
			state.transform = t_rec
			state.linear_velocity = Vector3.ZERO
			state.angular_velocity = Vector3.ZERO
		else:
			global_transform.origin = recovery_pos
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
		return

	# 2. Tope máximo de velocidad vertical y altura máxima
	var dt: float = max(delta, 0.016)
	if pos.y > BALL_RADIUS + 0.04:
		var h_vel := Vector3(vel.x, 0.0, vel.z)
		var h_spd: float = h_vel.length()
		if h_spd > 2.0 and abs(magnus_spin) > 0.02:
			var h_dir: Vector3 = h_vel / h_spd
			var right_vec := Vector3(-h_dir.z, 0.0, h_dir.x)
			vel += right_vec * (magnus_spin * 1.95) * dt
			magnus_spin = lerp(magnus_spin, 0.0, clamp(0.75 * dt, 0.0, 1.0))
		if dip_force > 0.02:
			vel.y -= dip_force * dt
			dip_force = lerp(dip_force, 0.0, clamp(1.15 * dt, 0.0, 1.0))

	vel.y = clamp(vel.y, min_vertical_velocity, max_vertical_velocity)
	if pos.y > MAX_BALL_HEIGHT:
		pos.y = MAX_BALL_HEIGHT
		if vel.y > 0.0:
			vel.y = -vel.y * 0.3

	# 3. Rebote limpio en el césped (Y <= 0.26) y eliminación de micro-rebotes
	if pos.y <= 0.26:
		pos.y = BALL_RADIUS
		magnus_spin *= 0.35
		dip_force = 0.0
		if vel.y < 0.0:
			if abs(vel.y) < 1.1:
				vel.y = 0.0
			else:
				vel.y = -vel.y * BOUNCINESS
	elif pos.y > 0.30 and abs(vel.y) < 0.35:
		# 4. Protección estricta anti-levitación
		vel.y -= 14.0 * dt

	if state:
		var t = state.transform
		t.origin = pos
		state.transform = t
		state.linear_velocity = vel
	else:
		global_transform.origin = pos
		linear_velocity = vel

func _integrate_forces(state: PhysicsDirectBodyState) -> void:
	if _needs_reset:
		_needs_reset = false
		var t = state.transform
		t.origin = _reset_position
		state.transform = t
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		return

	step_ball_physics(state.step, state)

func _physics_process(delta: float) -> void:
	if _out_of_bounds_cooldown > 0.0:
		_out_of_bounds_cooldown = max(0.0, _out_of_bounds_cooldown - delta)
	_update_shadow()

func _update_shadow() -> void:
	if not shadow_node or not is_instance_valid(shadow_node):
		return

	var pos: Vector3 = global_transform.origin
	shadow_node.global_transform.origin = Vector3(pos.x, 0.02, pos.z)

	var height: float = max(0.0, pos.y - BALL_RADIUS)
	var scale_factor: float = clamp(1.0 - (height / 8.0), 0.30, 1.0)
	shadow_node.scale = Vector3(scale_factor, 1.0, scale_factor)

	var mat = shadow_node.material_override
	if not mat:
		mat = shadow_node.get_surface_material(0)
	if mat and mat is SpatialMaterial:
		mat.albedo_color = Color(0.0, 0.0, 0.0, 0.42 * clamp(1.0 - height / 14.0, 0.35, 1.0))

# --- Métodos Públicos para Interacción ---

func set_spin(lateral_spin: float, extra_dip: float = 0.0) -> void:
	magnus_spin = clamp(lateral_spin, -8.0, 8.0)
	dip_force = clamp(extra_dip, 0.0, 12.0)

func clear_spin() -> void:
	magnus_spin = 0.0
	dip_force = 0.0

func apply_kick(impulse: Vector3) -> void:
	apply_central_impulse(impulse)
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_football_kick"):
		am.play_football_kick("power" if impulse.length() >= 18.0 else "soft", true)

func get_speed() -> float:
	return linear_velocity.length()

func reset_ball(pos: Vector3 = Vector3(0.0, BALL_RADIUS, 0.0)) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	magnus_spin = 0.0
	dip_force = 0.0
	translation = pos
	_needs_reset = true
	_reset_position = pos
