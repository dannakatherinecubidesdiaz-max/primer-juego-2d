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
var gate_confirmation_pending: bool = false
var gate_open_confirmed: bool = false
var gate_entry_logged: bool = false
var goal_position_fallback_logged: bool = false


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
	gate_visual.visible = not has_key
	print("Salida diagnóstico: Player layer=", player.get("collision_layer"), " has_key=", has_key)
	var gate_shape := gate_collision.shape as RectangleShape2D
	var gate_shape_size := gate_shape.size if gate_shape != null else Vector2.ZERO
	print("Salida diagnóstico: bloqueo físico=", gate_collision.get_path(), " size=", gate_shape_size, " disabled=", gate_collision.disabled, " one_way=", gate_collision.one_way_collision, " global_position=", gate_collision.global_position, " layer=", gate_body.collision_layer, " mask=", gate_body.collision_mask)
	print("Salida diagnóstico: ", gate_detector_collision.get_path(), " global_position=", gate_detector_collision.global_position, " one_way=", gate_detector_collision.one_way_collision, " mask=", gate_detector.collision_mask, " monitoring=", gate_detector.monitoring)
	print("Salida diagnóstico: ", goal_collision.get_path(), " global_position=", goal_collision.global_position, " one_way=", goal_collision.one_way_collision, " mask=", goal_detector.collision_mask, " monitoring=", goal_detector.monitoring)
	_log_exit_corridor_walls()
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

	if player.get("has_key") == true and not _gate_is_open():
		_unlock_exit()

	var inside_gate_detector := gate_detector.overlaps_body(player)
	var inside_goal_detector := goal_detector.overlaps_body(player)
	if inside_gate_detector:
		_handle_gate_entry(player)
	elif not inside_goal_detector:
		locked_warning_active = false
		gate_entry_logged = false

	var reached_goal_by_position := _body_overlaps_goal_bounds(player)
	if inside_goal_detector or reached_goal_by_position:
		if reached_goal_by_position and not inside_goal_detector and not goal_position_fallback_logged:
			print("Salida: el jugador alcanzó las coordenadas de Meta aunque Area2D no reportó solapamiento.")
			goal_position_fallback_logged = true
		_try_complete_level(player)


func _on_body_entered(body: Node2D) -> void:
	print("Salida: DetectorBloqueo detectó un cuerpo.")
	_handle_gate_entry(body)


func _on_goal_entered(body: Node2D) -> void:
	print("Salida: Meta detectó al jugador después de la puerta.")
	_try_complete_level(body)


func _handle_gate_entry(body: Node2D) -> void:
	if not body.has_method("collect_key") or not body.has_method("try_exit"):
		return
	if body.get("has_key") == true:
		_unlock_exit()
		if not gate_entry_logged:
			print("Salida: jugador con llave cruzando Puerta; victoria se activa al llegar a Meta.")
			gate_entry_logged = true
		return
	if not locked_warning_active:
		print("Intento de atravesar Puerta bloqueado: el jugador no tiene la llave.")
		if not body.has_method("show_exit_locked_message"):
			push_error("Player debe implementar show_exit_locked_message().")
			return
		body.call("show_exit_locked_message")
	locked_warning_active = true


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


func _log_exit_corridor_walls() -> void:
	for relative_path in [
		"../Muros34/CollisionShape2D",
		"../Muros31/CollisionShape2D",
		"../Muros8/CollisionShape2D",
		"../Muros30/CollisionShape2D"
	]:
		var wall_shape := get_node_or_null(NodePath(relative_path)) as CollisionShape2D
		if wall_shape == null:
			push_warning("No se pudo inspeccionar la colisión cercana a la salida: " + relative_path)
			continue
		var rectangle := wall_shape.shape as RectangleShape2D
		var shape_size := rectangle.size if rectangle != null else Vector2.ZERO
		print("Salida diagnóstico muro: ", wall_shape.get_path(), " position=", wall_shape.global_position, " size=", shape_size)


func _body_overlaps_goal_bounds(body: Node2D) -> bool:
	var goal_shape := goal_collision.shape as RectangleShape2D
	var body_collision := body.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if goal_shape == null or body_collision == null:
		return false
	var body_shape := body_collision.shape as RectangleShape2D
	if body_shape == null:
		return false

	var delta := body.global_position - goal_collision.global_position
	var overlap_x := (goal_shape.size.x + body_shape.size.x) * 0.5
	var overlap_y := (goal_shape.size.y + body_shape.size.y) * 0.5
	return abs(delta.x) <= overlap_x and abs(delta.y) <= overlap_y


func _unlock_exit() -> void:
	if player == null or player.get("has_key") != true:
		push_error("No se puede abrir la salida sin que Player tenga la llave.")
		return
	gate_visual.hide()
	if not gate_opening_started:
		var player_body := player as PhysicsBody2D
		if player_body != null:
			player_body.call_deferred("add_collision_exception_with", gate_body)
		print("Salida: abriendo ", gate_body.get_path(), "; desactivando ", gate_collision.get_path(), " (disabled=", gate_collision.disabled, ", layer=", gate_body.collision_layer, ", mask=", gate_body.collision_mask, ").")
		print("Salida: agregando excepción de colisión entre ", player.get_path(), " y ", gate_body.get_path(), ".")
	gate_opening_started = true
	gate_body.set_deferred("collision_layer", 0)
	gate_body.set_deferred("collision_mask", 0)
	gate_collision.set_deferred("disabled", true)
	if not gate_confirmation_pending:
		gate_confirmation_pending = true
		call_deferred("_confirm_gate_open")


func _confirm_gate_open() -> void:
	gate_confirmation_pending = false
	if not _gate_is_open():
		push_error("La puerta sigue bloqueando: ", gate_collision.get_path(), " disabled=", gate_collision.disabled, ", layer=", gate_body.collision_layer, ", mask=", gate_body.collision_mask)
		return
	if not gate_open_confirmed:
		print("Salida confirmada: ", gate_collision.get_path(), " disabled=true; ", gate_body.get_path(), " layer=0 mask=0. Paso físico abierto.")
		gate_open_confirmed = true


func _gate_is_open() -> bool:
	return gate_collision.disabled and gate_body.collision_layer == 0 and gate_body.collision_mask == 0
