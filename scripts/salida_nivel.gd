extends Node2D

@onready var player: Node2D = _find_player(get_parent()) as Node2D
@onready var gate_body: StaticBody2D = $Puerta
@onready var gate_collision: CollisionShape2D = $Puerta/CollisionShape2D
@onready var gate_visual: ColorRect = $Puerta/ColorRect
@onready var gate_detector: Area2D = $DetectorBloqueo
@onready var gate_detector_collision: CollisionShape2D = $DetectorBloqueo/CollisionShape2D
@onready var goal_detector: Area2D = $Meta
@onready var goal_collision: CollisionShape2D = $Meta/CollisionShape2D
var locked_warning_active: bool = false
var gate_opening_started: bool = false


func _ready() -> void:
	if player == null:
		push_error("No se encontró un jugador con collect_key() y try_exit().")
		return

	gate_detector.monitoring = true
	gate_detector.collision_mask = 1
	goal_detector.monitoring = true
	goal_detector.collision_mask = 1
	gate_collision.one_way_collision = false
	gate_detector_collision.one_way_collision = false
	goal_collision.one_way_collision = false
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
	print("Salida diagnóstico: Player layer=", player.get("collision_layer"), " has_key=", has_key)
	print("Salida diagnóstico: ", gate_collision.get_path(), " disabled=", gate_collision.disabled, " one_way=", gate_collision.one_way_collision, " global_position=", gate_collision.global_position, " Puerta layer=", gate_body.collision_layer)
	print("Salida diagnóstico: ", gate_detector_collision.get_path(), " global_position=", gate_detector_collision.global_position, " one_way=", gate_detector_collision.one_way_collision, " mask=", gate_detector.collision_mask, " monitoring=", gate_detector.monitoring)
	print("Salida diagnóstico: ", goal_collision.get_path(), " global_position=", goal_collision.global_position, " one_way=", goal_collision.one_way_collision, " mask=", goal_detector.collision_mask, " monitoring=", goal_detector.monitoring)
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

	if player.get("has_key") == true and not gate_opening_started:
		_unlock_exit()

	if gate_detector.overlaps_body(player) or goal_detector.overlaps_body(player):
		_try_complete_level(player)
	else:
		locked_warning_active = false


func _on_body_entered(body: Node2D) -> void:
	print("Salida: DetectorBloqueo detectó un cuerpo.")
	_try_complete_level(body)


func _on_goal_entered(body: Node2D) -> void:
	print("Salida: Meta detectó un cuerpo.")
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
	_unlock_exit()
	print("Salida: jugador con llave detectado; ejecutando try_exit().")
	body.call("try_exit")
	if body.get("level_completed") != true:
		push_error("Salida detectó al jugador con llave, pero try_exit() no completó el nivel.")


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
	if gate_opening_started:
		return
	gate_opening_started = true
	gate_visual.hide()
	gate_body.set_deferred("collision_layer", 0)
	gate_collision.set_deferred("disabled", true)
	print("Salida: desactivando Puerta/CollisionShape2D y capa física de Puerta.")
	call_deferred("_confirm_gate_open")


func _confirm_gate_open() -> void:
	if not gate_collision.disabled or gate_body.collision_layer != 0:
		push_error("La puerta no se abrió: Puerta/CollisionShape2D o collision_layer sigue activo.")
		return
	print("Salida: Puerta/CollisionShape2D deshabilitada; puerta física abierta. one_way=", gate_collision.one_way_collision)
