extends Control
class_name BrawlClashFX

# Animación vectorial nítida para la entrada cinematográfica de Duelo en Cancha (estilo Tekken / FIFA Street)
var progress: float = 0.0
var ring_alpha: float = 0.0
var ring_radius: float = 20.0
var speed_alpha: float = 0.0
var slash_alpha: float = 0.0
var time_acc: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_mode = Node.PAUSE_MODE_PROCESS
	anchor_right = 1.0
	anchor_bottom = 1.0
	set_process(false)

func _process(delta: float) -> void:
	if not visible:
		set_process(false)
		return
	time_acc += delta
	update()

func _draw() -> void:
	var sz: Vector2 = rect_size
	if sz.x < 10.0 or sz.y < 10.0:
		return
	var center: Vector2 = sz * 0.5
	var max_r: float = sz.length() * 0.62

	# 1. Líneas de velocidad radiales dinámicas desde el centro del choque
	if speed_alpha > 0.01:
		var count: int = 36
		for i in range(count):
			var base_ang: float = (TAU / float(count)) * float(i) + sin(float(i) * 3.7) * 0.04
			var pulse: float = 0.5 + 0.5 * sin(time_acc * 24.0 + float(i) * 2.1)
			var inner_r: float = max_r * (0.14 + pulse * 0.16)
			var outer_r: float = max_r * 1.08
			var dir := Vector2(cos(base_ang), sin(base_ang))
			var col: Color
			if i % 3 == 0:
				col = Color(1.0, 0.84, 0.28, speed_alpha * (0.35 + pulse * 0.45))
			elif cos(base_ang) < 0.0:
				col = Color(0.08, 0.78, 1.0, speed_alpha * (0.28 + pulse * 0.35))
			else:
				col = Color(1.0, 0.22, 0.34, speed_alpha * (0.28 + pulse * 0.35))
			var w: float = 1.5 + pulse * 2.5
			draw_line(center + dir * inner_r, center + dir * outer_r, col, w, true)

	# 2. Franja diagonal estilizada de choque en el centro (cian izq / carmesí der)
	if slash_alpha > 0.01:
		var band_h: float = 136.0
		var skew: float = 54.0
		var y0: float = center.y - band_h * 0.5
		var y1: float = center.y + band_h * 0.5
		var left_poly := PoolVector2Array([
			Vector2(-20.0, y0),
			Vector2(center.x + skew, y0),
			Vector2(center.x - skew, y1),
			Vector2(-20.0, y1)
		])
		var right_poly := PoolVector2Array([
			Vector2(center.x + skew, y0),
			Vector2(sz.x + 20.0, y0),
			Vector2(sz.x + 20.0, y1),
			Vector2(center.x - skew, y1)
		])
		draw_colored_polygon(left_poly, Color(0.03, 0.14, 0.26, 0.92 * slash_alpha))
		draw_colored_polygon(right_poly, Color(0.24, 0.04, 0.09, 0.92 * slash_alpha))

		# Líneas de acento superior, inferior y corte central dorado
		draw_line(Vector2(0.0, y0), Vector2(center.x + skew, y0), Color(0.10, 0.82, 1.0, slash_alpha), 4.0, true)
		draw_line(Vector2(center.x + skew, y0), Vector2(sz.x, y0), Color(1.0, 0.24, 0.36, slash_alpha), 4.0, true)
		draw_line(Vector2(0.0, y1), Vector2(center.x - skew, y1), Color(0.10, 0.82, 1.0, slash_alpha), 4.0, true)
		draw_line(Vector2(center.x - skew, y1), Vector2(sz.x, y1), Color(1.0, 0.24, 0.36, slash_alpha), 4.0, true)
		draw_line(Vector2(center.x + skew + 12.0, y0 - 18.0), Vector2(center.x - skew - 12.0, y1 + 18.0), Color(1.0, 0.88, 0.34, slash_alpha), 6.0, true)

	# 3. Onda expansiva dorada al golpear el emblema VS
	if ring_alpha > 0.01 and ring_radius > 4.0:
		draw_arc(center, ring_radius, 0.0, TAU, 56, Color(1.0, 0.90, 0.42, ring_alpha), 5.0, true)
		draw_arc(center, ring_radius * 0.78, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, ring_alpha * 0.55), 2.5, true)
