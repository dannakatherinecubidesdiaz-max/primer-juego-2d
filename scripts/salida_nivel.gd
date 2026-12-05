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
var crossed_gate_toward_meta: bool = false
var meta_rejection_logged: bool = false
var crossed_meta_this_tick: bool = false
var last_player_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	if player == null:
		push_error("No se encontró un jugador con collect_key() y try_exit().")
		return
	last_player_position = player.global_position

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
	var goal_shape := goal_collision.shape as RectangleShape2D
	var goal_shape_size: Vector2 = goal_shape.size if goal_shape != null else Vector2.ZERO
	print("Salida diagnóstico: Meta node=", goal_detector.global_position, " shape=", goal_collision.get_path(), " shape_global_position=", goal_collision.global_position, " size=", goal_shape_size, " one_way=", goal_collision.one_way_collision, " mask=", goal_detector.collision_mask, " monitoring=", goal_detector.monitoring)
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

	var previous_player_position := last_player_position
	var current_player_position := player.global_position
	crossed_meta_this_tick = _segment_crosses_meta(previous_player_position, current_player_position)
	_update_gate_crossing(previous_player_position, current_player_position)

	if player.get("has_key") == true and not _gate_is_open():
		_unlock_exit()

	var inside_gate_detector := gate_detector.overlaps_body(player)
	var inside_goal_detector := goal_detector.overlaps_body(player)
	var centered_in_meta := _body_center_inside_meta(player)
	if inside_gate_detector:
		_handle_gate_entry(player)
	elif not inside_goal_detector and not centered_in_meta:
		locked_warning_active = false
		gate_entry_logged = false

	if inside_goal_detector or centered_in_meta or crossed_meta_this_tick:
		if centered_in_meta and not inside_goal_detector and not goal_position_fallback_logged:
			print("Salida: posición del jugador dentro del rectángulo real de Meta; Area2D no reportó solapamiento.")
			goal_position_fallback_logged = true
		elif crossed_meta_this_tick:
			print("Salida: el movimiento del jugador cruzó la franja real de Meta entre pasos de física.")
		_try_complete_level(player)


func _on_body_entered(body: Node2D) -> void:
	print("Salida: DetectorBloqueo detectó un cuerpo.")
	_handle_gate_entry(body)


func _on_goal_entered(body: Node2D) -> void:
	print("Salida: Meta recibió al jugador en ", body.global_position, "; Meta=", goal_detector.global_position, " shape=", goal_collision.global_position, ". Validando cruce de Puerta.")
	if _body_center_inside_meta(body):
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
	if not _body_center_inside_meta(body) and not crossed_meta_this_tick:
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
	if not _has_crossed_gate_toward_meta(body):
		if not meta_rejection_logged:
			print("Meta ignorada: jugador fuera del lado de salida de Puerta. Player=", body.global_position, " Puerta=", gate_collision.global_position, " Meta=", goal_collision.global_position)
			meta_rejection_logged = true
		return
	locked_warning_active = false
	meta_rejection_logged = false
	_unlock_exit()
	print("Salida: has_key=true, Puerta cruzada y centro dentro de Meta; ejecutando try_exit().")
	body.call("try_exit", true)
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


func _update_gate_crossing(previous_position: Vector2, current_position: Vector2) -> void:
	var gate_shape := gate_collision.shape as RectangleShape2D
	if player.get("has_key") == true and gate_shape != null:
		var inside_gate_span: bool = abs(current_position.x - gate_collision.global_position.x) <= gate_shape.size.x * 0.5
		if inside_gate_span:
			var gate_y := gate_collision.global_position.y
			if previous_position.y < gate_y and current_position.y >= gate_y:
				crossed_gate_toward_meta = true
				print("Salida: jugador cruzó la línea de Puerta hacia Meta; posición=", current_position)
			elif previous_position.y >= gate_y and current_position.y < gate_y:
				crossed_gate_toward_meta = false
				print("Salida: jugador volvió al lado de entrada; debe cruzar Puerta hacia Meta otra vez.")
	last_player_position = current_position


func _segment_crosses_meta(from_position: Vector2, to_position: Vector2) -> bool:
	var goal_shape := goal_collision.shape as RectangleShape2D
	if goal_shape == null or to_position.y <= from_position.y:
		return false

	var goal_center := goal_collision.global_position
	if from_position.y > goal_center.y or to_position.y < goal_center.y:
		return false
	var progress: float = (goal_center.y - from_position.y) / (to_position.y - from_position.y)
	var x_at_meta: float = lerpf(from_position.x, to_position.x, progress)
	return abs(x_at_meta - goal_center.x) <= goal_shape.size.x * 0.5


func _body_center_inside_meta(body: Node2D) -> bool:
	var goal_shape := goal_collision.shape as RectangleShape2D
	if goal_shape == null:
		return false

	var delta := body.global_position - goal_collision.global_position
	return abs(delta.x) <= goal_shape.size.x * 0.5 and abs(delta.y) <= goal_shape.size.y * 0.5


func _has_crossed_gate_toward_meta(body: Node2D) -> bool:
	if crossed_gate_toward_meta:
		return true
	var gate_shape := gate_collision.shape as RectangleShape2D
	if gate_shape == null:
		return false

	var meta_is_beyond_gate: bool = goal_collision.global_position.y > gate_collision.global_position.y
	var player_is_beyond_gate: bool = body.global_position.y >= gate_collision.global_position.y
	var player_within_gate_span: bool = abs(body.global_position.x - gate_collision.global_position.x) <= gate_shape.size.x * 0.5
	if meta_is_beyond_gate and player_is_beyond_gate and player_within_gate_span:
		crossed_gate_toward_meta = true
		print("Salida: cruce de Puerta confirmado por posición del jugador en el lado de Meta.")
		return true
	return false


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
