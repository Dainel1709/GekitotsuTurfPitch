extends CanvasLayer

# Autoload global para la Consola Admin F12 ("Modo Director").
# Se mantiene por encima de todas las escenas y HUDs (layer = 100) y funciona incluso en pausa.

var panel = null

func _ready() -> void:
	layer = 100
	pause_mode = Node.PAUSE_MODE_PROCESS
	var admin_scene = load("res://scenes/AdminStoryTree.tscn")
	if admin_scene:
		panel = admin_scene.instance()
		panel.name = "AdminStoryTree"
		panel.pause_mode = Node.PAUSE_MODE_PROCESS
		add_child(panel)
		if panel.has_method("_enforce_input_ready"):
			panel._enforce_input_ready(self)

func open_console() -> void:
	layer = 100
	pause_mode = Node.PAUSE_MODE_PROCESS
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if panel and is_instance_valid(panel):
		panel.visible = true
		if panel.has_method("refresh_tree"):
			panel.refresh_tree()
		if panel.has_method("_enforce_input_ready"):
			panel._enforce_input_ready(self)

func close_console() -> void:
	if panel and is_instance_valid(panel):
		panel.visible = false
