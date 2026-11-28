extends KinematicBody

class_name Referee

# Árbitro visible en cancha con cono de visión sutil y control de tarjetas

export(float) var move_speed: float = 5.4
export(float) var sprint_speed: float = 7.2
export(float) var vision_range: float = 16.0
export(float) var vision_half_angle_deg: float = 55.0

var facing_direction: Vector3 = Vector3(0.0, 0.0, -1.0)
var velocity: Vector3 = Vector3.ZERO
var ball_ref: RigidBody = null

var vision_cone_mesh: MeshInstance = null
var vision_cone_mat: SpatialMaterial = null
var whistle_flash_timer: float = 0.0
var is_stopped_for_set_piece: bool = false

# Registro de tarjetas por jugador (instance_id -> {"yellow": int, "red": bool})
var card_records: Dictionary = {}

const CONE_NORMAL_COLOR: Color = Color(1.0, 0.95, 0.45, 0.10)
const CONE_ALERT_COLOR: Color = Color(1.0, 0.28, 0.18, 0.22)

func _ready() -> void:
	add_to_group("referee")
	collision_layer = 0
	collision_mask = 0
	_build_visuals()

func _build_visuals() -> void:
	if not get_node_or_null("RefereeBodyMesh"):
		var body_mesh = MeshInstance.new()
		body_mesh.name = "RefereeBodyMesh"
		var cap = CapsuleMesh.new()
		cap.radius = 0.36
		cap.mid_height = 0.78
		body_mesh.mesh = cap
		body_mesh.transform = Transform(Basis().rotated(Vector3.RIGHT, deg2rad(90.0)), Vector3.ZERO)

		var mat = SpatialMaterial.new()
		mat.albedo_color = Color(0.10, 0.10, 0.12, 1.0) # Negro arbitral clásico
		mat.roughness = 0.35
		mat.emission_enabled = true
		mat.emission = Color(0.95, 0.82, 0.12, 1.0)
		mat.emission_energy = 0.15
		body_mesh.material_override = mat
		add_child(body_mesh)

	if not get_node_or_null("RefereeCollar"):
		var collar = MeshInstance.new()
		collar.name = "RefereeCollar"
		var ring = CylinderMesh.new()
		ring.top_radius = 0.44
		ring.bottom_radius = 0.44
		ring.height = 0.05
		collar.mesh = ring
		collar.translation = Vector3(0.0, -0.74, 0.0)
		var ring_mat = SpatialMaterial.new()
		ring_mat.flags_transparent = true
		ring_mat.flags_unshaded = true
		ring_mat.albedo_color = Color(1.0, 0.88, 0.15, 0.75)
		collar.material_override = ring_mat
		add_child(collar)

	if not get_node_or_null("VisionCone"):
		vision_cone_mesh = MeshInstance.new()
		vision_cone_mesh.name = "VisionCone"
		vision_cone_mesh.mesh = _create_vision_cone_mesh(vision_range, vision_half_angle_deg, 24)
		vision_cone_mesh.translation = Vector3(0.0, -0.75, 0.0)

		vision_cone_mat = SpatialMaterial.new()
		vision_cone_mat.flags_transparent = true
		vision_cone_mat.flags_unshaded = true
		vision_cone_mat.params_cull_mode = SpatialMaterial.CULL_DISABLED
		vision_cone_mat.albedo_color = CONE_NORMAL_COLOR
		vision_cone_mesh.material_override = vision_cone_mat
		add_child(vision_cone_mesh)
	else:
		vision_cone_mesh = get_node_or_null("VisionCone")
		if vision_cone_mesh and vision_cone_mesh.material_override is SpatialMaterial:
			vision_cone_mat = vision_cone_mesh.material_override

func _create_vision_cone_mesh(radius: float, half_angle_deg: float, segments: int) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_rad = deg2rad(half_angle_deg)
	var origin = Vector3(0.0, 0.0, 0.0)

	# En Godot, look_at apunta el eje -Z hacia adelante
	for i in range(segments):
		var t0 = float(i) / float(segments)
		var t1 = float(i + 1) / float(segments)
		var a0 = lerp(-half_rad, half_rad, t0)
		var a1 = lerp(-half_rad, half_rad, t1)

		var p0 = Vector3(sin(a0) * radius, 0.0, -cos(a0) * radius)
		var p1 = Vector3(sin(a1) * radius, 0.0, -cos(a1) * radius)

		st.add_normal(Vector3.UP)
		st.add_vertex(origin)
		st.add_normal(Vector3.UP)
		st.add_vertex(p0)
		st.add_normal(Vector3.UP)
		st.add_vertex(p1)

	return st.commit()

func _resolve_ball() -> void:
	if ball_ref == null or not is_instance_valid(ball_ref):
		var tree = get_tree()
		if not tree:
			return
		for b in tree.get_nodes_in_group("ball"):
			if b is RigidBody:
				ball_ref = b
				break

func _physics_process(delta: float) -> void:
	if whistle_flash_timer > 0.0:
		whistle_flash_timer = max(0.0, whistle_flash_timer - delta)
		if vision_cone_mat:
			var t = whistle_flash_timer / 1.2
			vision_cone_mat.albedo_color = CONE_NORMAL_COLOR.linear_interpolate(CONE_ALERT_COLOR, clamp(t, 0.0, 1.0))
	elif vision_cone_mat:
		vision_cone_mat.albedo_color = CONE_NORMAL_COLOR

	_resolve_ball()
	if not ball_ref or not is_instance_valid(ball_ref):
		return

	var ball_pos: Vector3 = ball_ref.global_transform.origin
	var my_pos: Vector3 = global_transform.origin

	# Sistema diagonal arbitral: mantener distancia óptima de 8.5–11 m respecto al balón
	var side_bias: float = -7.5 if ball_pos.x >= 0.0 else 7.5
	var z_bias: float = 4.5 if ball_pos.z < 0.0 else -4.5
	var target_pos = Vector3(
		clamp(ball_pos.x + side_bias, -17.0, 17.0),
		0.8,
		clamp(ball_pos.z + z_bias, -25.0, 25.0)
	)

	var to_target = target_pos - my_pos
	to_target.y = 0.0
	var dist = to_target.length()

	var target_vel = Vector3.ZERO
	if not is_stopped_for_set_piece and dist > 1.2:
		var spd = sprint_speed if dist > 10.0 else move_speed
		target_vel = to_target.normalized() * spd

	velocity = velocity.linear_interpolate(target_vel, clamp(8.0 * delta, 0.0, 1.0))
	velocity = move_and_slide(velocity, Vector3.UP)
	translation.x = clamp(translation.x, -18.5, 18.5)
	translation.z = clamp(translation.z, -26.5, 26.5)
	translation.y = 0.8

	# Orientar siempre el cono de visión hacia el balón / jugada activa
	var to_ball = ball_pos - global_transform.origin
	to_ball.y = 0.0
	if to_ball.length_squared() > 0.01:
		var desired_dir = to_ball.normalized()
		facing_direction = facing_direction.linear_interpolate(desired_dir, clamp(9.0 * delta, 0.0, 1.0)).normalized()
		var look_target = translation + facing_direction
		look_target.y = translation.y
		if translation.distance_squared_to(look_target) > 0.001:
			look_at(look_target, Vector3.UP)

func can_see_position(world_pos: Vector3) -> bool:
	var to_pos = world_pos - global_transform.origin
	to_pos.y = 0.0
	var dist = to_pos.length()
	if dist > vision_range:
		return false
	if dist < 0.5:
		return true
	var dir = to_pos / dist
	var fwd = Vector3(facing_direction.x, 0.0, facing_direction.z)
	if fwd.length_squared() < 0.001:
		fwd = Vector3(0.0, 0.0, -1.0)
	else:
		fwd = fwd.normalized()
	var min_dot = cos(deg2rad(vision_half_angle_deg))
	return fwd.dot(dir) >= min_dot

func trigger_whistle_flash(duration: float = 1.2) -> void:
	whistle_flash_timer = max(whistle_flash_timer, duration)
	if vision_cone_mat:
		vision_cone_mat.albedo_color = CONE_ALERT_COLOR

func get_player_cards(actor: Node) -> Dictionary:
	if not actor:
		return {"yellow": 0, "red": false}
	var key = actor.get_instance_id()
	if not card_records.has(key):
		return {"yellow": 0, "red": false}
	return card_records[key]

func issue_card(actor: Node, direct_red: bool = false) -> String:
	if not actor:
		return "none"
	var key = actor.get_instance_id()
	var rec = card_records.get(key, {"yellow": 0, "red": false})
	if direct_red or rec["yellow"] >= 1:
		rec["red"] = true
		rec["yellow"] = max(rec["yellow"], 1 if direct_red else 2)
		card_records[key] = rec
		trigger_whistle_flash(1.5)
		return "red"
	else:
		rec["yellow"] = 1
		card_records[key] = rec
		trigger_whistle_flash(1.2)
		return "yellow"

func reset_position() -> void:
	global_transform.origin = Vector3(-6.0, 0.8, 0.0)
	facing_direction = Vector3(1.0, 0.0, 0.0)
	velocity = Vector3.ZERO
	is_stopped_for_set_piece = false
