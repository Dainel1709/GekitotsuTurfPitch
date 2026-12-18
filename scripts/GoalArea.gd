extends Area

class_name GoalArea

# Si es true, representa la portería rival (anotar aquí otorga punto al jugador)
# Si es false, representa la portería propia (anotar aquí otorga punto al rival)
export(bool) var is_rival_goal: bool = true
export(String) var goal_name: String = "Portería Rival"
export(Vector3) var reset_point: Vector3 = Vector3(0.0, 0.25, 0.0)

# Señal emitida cuando ocurre un gol: goal_scored(is_rival_goal, player_score, opponent_score)
signal goal_scored(is_rival_goal, player_score, opponent_score)

# Variables de respaldo local para marcador en caso de no disponer de la instancia C++
var fallback_player_score: int = 0
var fallback_opponent_score: int = 0

func _ready() -> void:
	# Escuchar la señal body_entered del Area
	connect("body_entered", self, "_on_body_entered")
	_ensure_goal_height_and_post_colliders()

func _ensure_goal_height_and_post_colliders() -> void:
	# Asegurar que el área de gol cubra desde el césped (Y=0.0) hasta el larguero (Y=2.44m)
	var col = get_node_or_null("CollisionShape")
	if col and col.shape is BoxShape:
		var box = col.shape.duplicate()
		box.extents = Vector3(box.extents.x, 1.22, box.extents.z)
		col.shape = box
		col.translation.y = 1.22 - global_transform.origin.y

	# Añadir colisión física a los postes y larguero para rebotes 3D reales
	var parent = get_parent()
	if not parent:
		return
	var goals_vis = parent.get_node_or_null("GoalsVisual")
	if not goals_vis or goals_vis.has_meta("post_colliders_added"):
		return
	goals_vis.set_meta("post_colliders_added", true)

	var post_mat = PhysicsMaterial.new()
	post_mat.bounce = 0.72
	post_mat.friction = 0.2

	for child in goals_vis.get_children():
		if child is MeshInstance and child.get_node_or_null("PostStaticBody") == null:
			if "Crossbar" in child.name:
				var sb = StaticBody.new()
				sb.name = "PostStaticBody"
				sb.collision_layer = 4
				sb.collision_mask = 2
				sb.physics_material_override = post_mat
				var cs = CollisionShape.new()
				var b = BoxShape.new()
				b.extents = Vector3(3.74, 0.08, 0.08)
				cs.shape = b
				sb.add_child(cs)
				child.add_child(sb)
			elif "Post" in child.name:
				var sb = StaticBody.new()
				sb.name = "PostStaticBody"
				sb.collision_layer = 4
				sb.collision_mask = 2
				sb.physics_material_override = post_mat
				var cs = CollisionShape.new()
				var c = CylinderShape.new()
				c.radius = 0.08
				c.height = 2.44
				cs.shape = c
				sb.add_child(cs)
				child.add_child(sb)

func _on_body_entered(body: Node) -> void:
	# Verificar si el cuerpo que ingresa es el FootballBall y está por debajo del larguero (Y <= 2.44)
	if body.is_in_group("ball") or body is FootballBall or body.name == "FootballBall":
		if body is Spatial and body.global_transform.origin.y > 2.44:
			return
		_process_goal(body)

func _process_goal(ball: Node) -> void:
	var mechanics = _find_mechanics()
	var player_score: int = 0
	var opponent_score: int = 0

	if is_rival_goal:
		print("=========================================")
		print("[GOLAZO] ¡GOL DEL JUGADOR en la " + goal_name + "! (Porteria Rival)")
		if mechanics and mechanics.has_method("score_goal_player"):
			mechanics.score_goal_player()
			player_score = mechanics.get_player_score()
			opponent_score = mechanics.get_opponent_score()
		else:
			fallback_player_score += 1
			player_score = fallback_player_score
			opponent_score = fallback_opponent_score
		print("[MARCADOR C++] Jugador: " + str(player_score) + " | Rival: " + str(opponent_score))
		print("=========================================")
	else:
		print("=========================================")
		print("[GOL RIVAL] ¡Gol recibido en la " + goal_name + "! (Porteria Propia)")
		if mechanics and mechanics.has_method("score_goal_opponent"):
			mechanics.score_goal_opponent()
			player_score = mechanics.get_player_score()
			opponent_score = mechanics.get_opponent_score()
		else:
			fallback_opponent_score += 1
			player_score = fallback_player_score
			opponent_score = fallback_opponent_score
		print("[MARCADOR C++] Jugador: " + str(player_score) + " | Rival: " + str(opponent_score))
		print("=========================================")

		# Notificar a los jugadores para sumar furia por gol en contra (+25.0)
		var players = get_tree().get_nodes_in_group("player")
		for p in players:
			if p.has_method("on_goal_conceded"):
				p.on_goal_conceded()
			elif p.has_method("add_fury"):
				var mult = p.fury_gain_mult if "fury_gain_mult" in p else 1.0
				p.add_fury(25.0 * mult)

	# Emitir señal para notificar a la UI u otros controladores
	emit_signal("goal_scored", is_rival_goal, player_score, opponent_score)
	_trigger_goal_celebration_juice(is_rival_goal)
	var am = get_node_or_null("/root/AudioManager")
	if am and am.has_method("play_sfx_var"):
		am.play_sfx_var(["net_hit_1", "net_hit_2"], true, 0.90, 1.10, 2.0)

	# En modo entrenamiento, evitar reinicio de partido 11v11 y pausa de saque de centro
	var gs_tr = get_node_or_null("/root/GameSettings")
	if gs_tr and "pitch_mode" in gs_tr and gs_tr.pitch_mode == "TRAINING":
		var tree_tr = get_tree()
		if tree_tr:
			var huds_tr = tree_tr.get_nodes_in_group("pitch_hud")
			var is_stage2_goal: bool = is_rival_goal and huds_tr.size() > 0 and ("training_stage" in huds_tr[0]) and huds_tr[0].training_stage == 2
			if not is_stage2_goal:
				for fp in tree_tr.get_nodes_in_group("football_pitch"):
					if fp.has_method("reset_training_rep"):
						fp.reset_training_rep()
						break
		return

	# Reiniciar posición del balón al centro del campo (reseteando velocidad lineal y angular)
	if ball.has_method("reset_ball"):
		ball.reset_ball(reset_point)
	else:
		if ball is RigidBody:
			ball.linear_velocity = Vector3.ZERO
			ball.angular_velocity = Vector3.ZERO
		ball.global_transform.origin = reset_point

	# Reiniciar posición de todos los actores (Jugador, IA) y pausar brevemente para saque de centro
	_reset_all_actors()
	var tree = get_tree()
	if tree:
		for r in tree.get_nodes_in_group("match_rules"):
			if r.has_method("trigger_kickoff_pause"):
				r.trigger_kickoff_pause(is_rival_goal)
				break

func _trigger_goal_celebration_juice(is_player_goal: bool) -> void:
	var tree = get_tree()
	if not tree:
		return
	for c in tree.get_nodes_in_group("pitch_camera"):
		if is_instance_valid(c) and c.has_method("add_trauma"):
			c.add_trauma(0.48, 7.0)
			break
	var host = get_parent() if get_parent() else self
	var burst = CPUParticles.new()
	var smesh = SphereMesh.new()
	smesh.radius = 0.22
	smesh.height = 0.44
	smesh.radial_segments = 8
	smesh.rings = 4
	var col = Color(0.25, 0.90, 1.0, 0.95) if is_player_goal else Color(1.0, 0.35, 0.22, 0.95)
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_unshaded = true
	mat.albedo_color = col
	smesh.material = mat
	burst.mesh = smesh
	burst.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	burst.amount = 36
	burst.lifetime = 1.4
	burst.one_shot = true
	burst.explosiveness = 0.92
	burst.direction = Vector3(0.0, 1.0, 0.0)
	burst.spread = 65.0
	burst.gravity = Vector3(0.0, -9.8, 0.0)
	burst.initial_velocity = 11.5
	burst.initial_velocity_random = 0.45
	burst.scale_amount = 1.0
	burst.scale_amount_random = 0.4
	burst.color = col
	burst.translation = global_transform.origin + Vector3(0.0, 1.4, 0.0)
	burst.emitting = true
	host.add_child(burst)
	var t = Timer.new()
	t.wait_time = 2.0
	t.one_shot = true
	t.autostart = true
	t.connect("timeout", burst, "queue_free")
	burst.add_child(t)

func _find_mechanics() -> Object:
	# 1. Buscar en nodos del grupo "player" (donde Player.gd instancia FootballMechanics)
	var players = get_tree().get_nodes_in_group("player")
	for p in players:
		if "mechanics" in p and p.mechanics != null:
			return p.mechanics

	# 2. Buscar en la escena activa un nodo llamado "FootballMechanics"
	var current_scene = get_tree().get_current_scene()
	if current_scene:
		var mechanics_node = current_scene.find_node("FootballMechanics", true, false)
		if mechanics_node:
			return mechanics_node

	# 3. Fallback de instanciación dinámica vía ClassDB si está registrado
	if ClassDB.class_exists("FootballMechanics"):
		if ClassDB.has_method("can_instantiate") and ClassDB.can_instantiate("FootballMechanics"):
			return ClassDB.instantiate("FootballMechanics")
		elif ClassDB.has_method("can_instance") and ClassDB.can_instance("FootballMechanics"):
			return ClassDB.instance("FootballMechanics")

	return null

func _reset_all_actors() -> void:
	var tree = get_tree()
	if not tree:
		return

	# Reiniciar jugador principal
	var players = tree.get_nodes_in_group("player")
	for p in players:
		if p is Spatial:
			if "is_dribbling" in p:
				p.is_dribbling = false
			if "is_ball_controlled" in p:
				p.is_ball_controlled = false
			if "kick_cooldown" in p:
				p.kick_cooldown = 0.0
			if "tackle_cooldown" in p:
				p.tackle_cooldown = 0.0
			# Reposicionar al jugador en su posición táctica o inicial
			if "home_position" in p and p.home_position != Vector3.ZERO:
				p.global_transform.origin = p.home_position
			elif p.has_method("get") and p.get("initial_position") != null:
				p.global_transform.origin = p.initial_position
			else:
				p.global_transform.origin = Vector3(0.0, 0.8, 0.6)
			if "velocity" in p:
				p.velocity = Vector3.ZERO
		print("[GoalArea] Jugador principal reposicionado tras gol.")

	# Reiniciar IA: compañeros, rivales y porteros
	var ai_groups = ["teammates", "opponents", "goalkeepers"]
	for grp in ai_groups:
		var nodes = tree.get_nodes_in_group(grp)
		for ai in nodes:
			if "is_sent_off" in ai and ai.is_sent_off:
				continue
			if ai.has_method("reset_position"):
				ai.reset_position()
			elif ai is Spatial:
				if "home_position" in ai and ai.home_position != Vector3.ZERO:
					ai.global_transform.origin = ai.home_position
				elif "initial_position" in ai:
					ai.global_transform.origin = ai.initial_position
				if "has_ball" in ai:
					ai.has_ball = false
				if "is_dribbling" in ai:
					ai.is_dribbling = false
				if "velocity" in ai:
					ai.velocity = Vector3.ZERO
				if "target_velocity" in ai:
					ai.target_velocity = Vector3.ZERO

	for ref in tree.get_nodes_in_group("referee"):
		if ref.has_method("reset_position"):
			ref.reset_position()

	for rules in tree.get_nodes_in_group("match_rules"):
		if "state" in rules:
			rules.state = 0
		if "restart_cooldown" in rules:
			rules.restart_cooldown = 1.5
		if "pending_offside_target" in rules:
			rules.pending_offside_target = null
	print("[GoalArea] Todas las posiciones de IA reiniciadas tras gol.")
