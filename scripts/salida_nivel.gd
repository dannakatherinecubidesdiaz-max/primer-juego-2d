extends Node2D

@onready var player: Node2D = _find_player(get_parent()) as Node2D
@onready var gate_body: StaticBody2D = $Puerta
@onready var gate_collision: CollisionShape2D = $Puerta/CollisionShape2D
@onready var gate_visual: ColorRect = $Puerta/ColorRect
@onready var gate_detector: Area2D = $DetectorBloqueo
@onready var goal_detector: Area2D = $Meta
var locked_warning_active: bool = false


func _ready() -> void:
	if player == null:
		push_error("No se encontró un jugador con collect_key() y try_exit().")
		return

	gate_detector.monitoring = true
	gate_detector.collision_mask = 1
	goal_detector.monitoring = true
	goal_detector.collision_mask = 1
	var gate_callback := Callable(self, "_on_body_entered")
	if not gate_detector.body_entered.is_connected(gate_callback):
		gate_detector.body_entered.connect(gate_callback)
	var goal_callback := Callable(self, "_on_goal_entered")
	if not goal_detector.body_entered.is_connected(goal_callback):
		goal_detector.body_entered.connect(goal_callback)
	var has_key: bool = player.get("has_key") == true
	gate_body.collision_layer = 0 if has_key else 1
	gate_collision.disabled = has_key
	gate_visual.visible = not has_key
	if not has_key:
		print("Puerta de salida cerrada: el jugador aún no tiene la llave.")

	if not player.has_signal("key_collected"):
		push_error("Player debe declarar la señal key_collected.")
		return
	var key_callback := Callable(self, "_unlock_exit")
	if not player.is_connected("key_collected", key_callback):
		player.connect("key_collected", key_callback)
	if has_key:
		_unlock_exit()


func _physics_process(_delta: float) -> void:
	if player == null or player.get("level_completed") == true:
		return

	if gate_detector.overlaps_body(player) or goal_detector.overlaps_body(player):
		_try_complete_level(player)
	else:
		locked_warning_active = false


func _on_body_entered(body: Node2D) -> void:
	_try_complete_level(body)


func _on_goal_entered(body: Node2D) -> void:
	_try_complete_level(body)


func _try_complete_level(body: Node2D) -> void:
	if not body.has_method("collect_key") or not body.has_method("try_exit"):
		return
	if body.get("level_completed") == true:
		return
	if body.get("has_key") != true:
		if not locked_warning_active:
			print("Intento de salida bloqueado: el jugador no tiene la llave.")
			if not body.has_method("show_exit_locked_message"):
				push_error("Player debe implementar show_exit_locked_message().")
				return
			body.call("show_exit_locked_message")
		locked_warning_active = true
		return
	locked_warning_active = false
	body.call("try_exit")


func _find_player(node: Node) -> Node:
	for child in node.get_children():
		if child is Node2D and child.has_method("collect_key") and child.has_method("try_exit"):
			return child
		var found_player := _find_player(child)
		if found_player != null:
			return found_player
	return null


func _unlock_exit() -> void:
	if player.get("has_key") != true:
		push_error("No se puede abrir la salida sin que Player tenga la llave.")
		return
	gate_visual.hide()
	gate_body.set_deferred("collision_layer", 0)
	gate_collision.set_deferred("disabled", true)
	print("Puerta de salida abierta: el jugador recogió la llave.")
