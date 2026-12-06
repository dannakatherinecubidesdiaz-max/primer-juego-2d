extends Node2D

@onready var player: Node2D = _find_player(get_parent()) as Node2D
@onready var gate_body: StaticBody2D = $Puerta
@onready var gate_collision: CollisionShape2D = $Puerta/CollisionShape2D
@onready var gate_visual: ColorRect = $Puerta/ColorRect
@onready var gate_detector: Area2D = $DetectorBloqueo
@onready var goal_detector: Area2D = $Meta
@onready var goal_collision: CollisionShape2D = $Meta/CollisionShape2D

var gate_open_logged: bool = false
var victory_triggered: bool = false
var locked_log_cooldown: bool = false
var last_player_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	if player == null:
		push_error("Salida: no se encontró jugador con collect_key() y try_exit().")
		return

	last_player_position = player.global_position

	gate_detector.monitoring = true
	gate_detector.monitorable = false
	gate_detector.collision_mask = 1
	goal_detector.monitoring = true
	goal_detector.monitorable = false
	goal_detector.collision_mask = 1
	gate_collision.one_way_collision = false

	if not gate_detector.body_entered.is_connected(_on_gate_body_entered):
		gate_detector.body_entered.connect(_on_gate_body_entered)
	if not goal_detector.body_entered.is_connected(_on_goal_body_entered):
		goal_detector.body_entered.connect(_on_goal_body_entered)

	# Estado inicial estricto: sin llave = cerrada; con llave = abierta.
	_apply_gate_state(player.get("has_key") == true, "inicio")

	if not player.has_signal("key_collected"):
		push_error("Salida: Player debe declarar la señal key_collected.")
		return
	if not player.is_connected("key_collected", _on_key_collected):
		player.connect("key_collected", _on_key_collected)


func _physics_process(_delta: float) -> void:
	if player == null or victory_triggered or player.get("level_completed") == true:
		return

	var previous_position := last_player_position
	var current_position := player.global_position
	last_player_position = current_position

	var has_key: bool = player.get("has_key") == true

	# Sin llave: bloqueo total. La puerta permanece cerrada y NO se puede salir ni ganar.
	if not has_key:
		if not _gate_is_locked():
			_apply_gate_state(false, "forzado_sin_llave")
		return

	# Con llave: asegurar puerta abierta (solo por tener la llave).
	if not _gate_is_open():
		_apply_gate_state(true, "verificacion_con_llave")

	# Victoria SOLO al llegar realmente a Meta con la llave.
	if _is_player_at_meta(previous_position, current_position):
		_trigger_victory("fisica_en_Meta")


func _on_key_collected() -> void:
	# Recoger la llave SOLO abre la puerta. Nunca dispara victoria.
	if player == null or player.get("has_key") != true:
		return
	_apply_gate_state(true, "recogida_llave")
	print("Salida: apertura solicitada por recoger la llave; jugador en ", player.global_position, " (la victoria NO se dispara aquí).")


func _on_gate_body_entered(body: Node2D) -> void:
	if body != player:
		return
	if player.get("has_key") == true:
		_apply_gate_state(true, "detector_puerta_con_llave")
		return
	_warn_locked_exit("Puerta")


func _on_goal_body_entered(body: Node2D) -> void:
	if body != player:
		return
	if player.get("has_key") != true:
		_warn_locked_exit("Meta")
		return
	# Solo llega aquí con llave y contacto real con Meta.
	_trigger_victory("entrada_Area2D_Meta")


func _warn_locked_exit(source: String) -> void:
	# Sin llave NO se puede salir ni ganar bajo ninguna circunstancia.
	if player == null or player.get("has_key") == true or player.get("level_completed") == true or victory_triggered:
		return
	if not locked_log_cooldown:
		print("Salida bloqueada: intento de pasar o salir sin llave en ", source, ". jugador=", player.global_position)
		locked_log_cooldown = true
		call_deferred("_reset_locked_log_cooldown")
	if player.has_method("show_exit_locked_message"):
		player.call("show_exit_locked_message")


func _reset_locked_log_cooldown() -> void:
	locked_log_cooldown = false


func _trigger_victory(source: String) -> void:
	if victory_triggered or player == null or player.get("level_completed") == true:
		return
	# Doble guardia: nunca ganar sin llave.
	if player.get("has_key") != true:
		_warn_locked_exit("intento_victoria_sin_llave")
		return
	# Doble guardia: la victoria solo es válida dentro de Meta.
	if not _is_player_at_meta(last_player_position, player.global_position):
		return

	victory_triggered = true
	print("Salida: jugador con llave entró en Meta. disparador=", source, " jugador=", player.global_position, " meta=", goal_collision.global_position)
	print("Salida: disparando victoria (try_exit). disparador=", source, " jugador=", player.global_position)
	player.call("try_exit", true)


func _is_player_at_meta(previous_position: Vector2, current_position: Vector2) -> bool:
	if goal_detector.overlaps_body(player):
		return true
	if _point_inside_meta(current_position):
		return true
	return _segment_crosses_meta(previous_position, current_position)


func _point_inside_meta(point: Vector2) -> bool:
	var goal_shape := goal_collision.shape as RectangleShape2D
	if goal_shape == null:
		return false
	var delta := point - goal_collision.global_position
	return abs(delta.x) <= goal_shape.size.x * 0.5 and abs(delta.y) <= goal_shape.size.y * 0.5


func _segment_crosses_meta(from_position: Vector2, to_position: Vector2) -> bool:
	var goal_shape := goal_collision.shape as RectangleShape2D
	if goal_shape == null:
		return false
	var goal_top := goal_collision.global_position.y - goal_shape.size.y * 0.5
	var goal_bottom := goal_collision.global_position.y + goal_shape.size.y * 0.5
	var min_y := minf(from_position.y, to_position.y)
	var max_y := maxf(from_position.y, to_position.y)
	if max_y < goal_top or min_y > goal_bottom:
		var center_y := goal_collision.global_position.y
		if (from_position.y < center_y and to_position.y < center_y) or (from_position.y > center_y and to_position.y > center_y):
			return false
	var dy := to_position.y - from_position.y
	var t := 0.5
	if abs(dy) > 0.0001:
		t = clampf((goal_collision.global_position.y - from_position.y) / dy, 0.0, 1.0)
	var x_at_meta := lerpf(from_position.x, to_position.x, t)
	return abs(x_at_meta - goal_collision.global_position.x) <= goal_shape.size.x * 0.5


func _apply_gate_state(open: bool, source: String) -> void:
	# Sin llave: puerta cerrada/bloqueando. Con llave: puerta abierta.
	gate_visual.visible = not open
	gate_collision.set_deferred("disabled", open)
	gate_body.set_deferred("collision_layer", 0 if open else 1)
	gate_body.set_deferred("collision_mask", 0 if open else 1)

	var player_body := player as PhysicsBody2D
	if player_body != null and is_instance_valid(gate_body):
		if open:
			# Excepción segura para evitar bloqueo residual del solver de física (no crea colisiones nuevas).
			if not player_body.get_collision_exceptions().has(gate_body):
				player_body.add_collision_exception_with(gate_body)
		else:
			if player_body.get_collision_exceptions().has(gate_body):
				player_body.remove_collision_exception_with(gate_body)

	if open and not gate_open_logged:
		gate_open_logged = true
		var pos := player.global_position if player != null else Vector2.ZERO
		print("Salida: puerta abierta con llave (Puerta desactivada, sin bloqueo físico). disparador=", source, " jugador=", pos)
	elif not open:
		# Mantener estado cerrado (sin log ruidoso repetido).
		gate_open_logged = gate_open_logged and open


func _gate_is_open() -> bool:
	return gate_collision.disabled and gate_body.collision_layer == 0 and gate_body.collision_mask == 0


func _gate_is_locked() -> bool:
	var player_body: PhysicsBody2D = player as PhysicsBody2D
	var has_gate_exception: bool = player_body != null and player_body.get_collision_exceptions().has(gate_body)
	return (
		not gate_collision.disabled
		and gate_body.collision_layer == 1
		and gate_body.collision_mask == 1
		and gate_visual.visible
		and not has_gate_exception
	)


func _find_player(node: Node) -> Node:
	for child in node.get_children():
		if child is Node2D and child.has_method("collect_key") and child.has_method("try_exit"):
			return child
		var found_player := _find_player(child)
		if found_player != null:
			return found_player
	return null
