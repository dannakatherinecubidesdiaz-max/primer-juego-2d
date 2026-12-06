extends Node2D

@onready var player: Node2D = _find_player(get_parent()) as Node2D
@onready var gate_body: StaticBody2D = $Puerta
@onready var gate_collision: CollisionShape2D = $Puerta/CollisionShape2D
@onready var gate_visual: ColorRect = $Puerta/ColorRect
@onready var gate_detector: Area2D = $DetectorBloqueo
@onready var goal_detector: Area2D = $Meta
@onready var goal_collision: CollisionShape2D = $Meta/CollisionShape2D

var gate_open_logged: bool = false
var meta_entry_logged: bool = false
var locked_log_cooldown: bool = false
var last_player_position: Vector2 = Vector2.ZERO
var audit_done: bool = false


func _ready() -> void:
	if player == null:
		push_error("Salida[AUDIT]: no se encontró jugador con collect_key() y try_exit().")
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
	_apply_gate_state(player.get("has_key") == true)

	if not player.has_signal("key_collected"):
		push_error("Salida[AUDIT]: Player debe declarar la señal key_collected.")
		return
	if not player.is_connected("key_collected", _unlock_exit):
		player.connect("key_collected", _unlock_exit)

	_run_audit()


func _run_audit() -> void:
	if audit_done:
		return
	audit_done = true
	var gate_shape := gate_collision.shape as RectangleShape2D
	var goal_shape := goal_collision.shape as RectangleShape2D
	var gate_size := gate_shape.size if gate_shape != null else Vector2.ZERO
	var goal_size := goal_shape.size if goal_shape != null else Vector2.ZERO
	var has_key: bool = player.get("has_key") == true
	print("Salida[AUDIT]: has_key=", has_key, " player=", player.global_position)
	print("Salida[AUDIT]: Puerta bloqueando=", not _gate_is_open(), " disabled=", gate_collision.disabled, " layer=", gate_body.collision_layer, " mask=", gate_body.collision_mask, " size=", gate_size, " pos=", gate_collision.global_position)
	print("Salida[AUDIT]: Meta pos=", goal_collision.global_position, " size=", goal_size, " (debe cubrir el recorrido real de salida).")
	if goal_size.y < 28.0:
		push_warning("Salida[AUDIT]: Meta es muy delgada (alto=", goal_size.y, "); podría no registrar el cruce.")
	if not _gate_is_open() and not has_key:
		print("Salida[AUDIT]: OK sin llave -> Puerta activa/bloqueando, salir/ganar imposible.")


func _physics_process(_delta: float) -> void:
	if player == null or player.get("level_completed") == true:
		return

	var previous_position := last_player_position
	var current_position := player.global_position
	last_player_position = current_position

	var has_key: bool = player.get("has_key") == true

	# Solo se abre con llave. Sin llave, se fuerza cerrada y nunca se permite ganar.
	if has_key:
		if not _gate_is_open():
			_apply_gate_state(true)
	else:
		if _gate_is_open():
			_apply_gate_state(false)
		# Sin llave no hay victoria, aunque por error se llegue a Meta.
		return

	if _is_player_at_meta(previous_position, current_position):
		_trigger_victory()


func _on_gate_body_entered(body: Node2D) -> void:
	if body != player:
		return
	if player.get("has_key") == true:
		_apply_gate_state(true)
		return
	_warn_locked_exit("Puerta")


func _on_goal_body_entered(body: Node2D) -> void:
	if body != player:
		return
	if player.get("has_key") != true:
		_warn_locked_exit("Meta")
		return
	_trigger_victory()


func _warn_locked_exit(source: String) -> void:
	# Sin llave NO se puede salir ni ganar.
	if player == null or player.get("has_key") == true or player.get("level_completed") == true:
		return
	if not locked_log_cooldown:
		print("Salida bloqueada: intento de salir sin llave (%s)." % source)
		locked_log_cooldown = true
		call_deferred("_reset_locked_log_cooldown")
	if player.has_method("show_exit_locked_message"):
		player.call("show_exit_locked_message")


func _reset_locked_log_cooldown() -> void:
	locked_log_cooldown = false


func _trigger_victory() -> void:
	if player == null or player.get("level_completed") == true:
		return
	if player.get("has_key") != true:
		_warn_locked_exit("Meta")
		return
	if not meta_entry_logged:
		print("Salida: jugador con llave entró en Meta.")
		meta_entry_logged = true
	# Validación confirmada (tiene llave y llegó a Meta): ejecutar victoria.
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
	# Detecta cruce de la franja de Meta en cualquier dirección (evita perder el disparo por un paso de física).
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


func _unlock_exit() -> void:
	if player == null or player.get("has_key") != true:
		return
	_apply_gate_state(true)
	# Si por cualquier motivo ya está en Meta al abrir, completar de inmediato.
	if _is_player_at_meta(last_player_position, player.global_position):
		_trigger_victory()


func _apply_gate_state(open: bool) -> void:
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
		print("Salida: puerta abierta con llave (Puerta desactivada, sin bloqueo físico).")
		gate_open_logged = true


func _gate_is_open() -> bool:
	return gate_collision.disabled and gate_body.collision_layer == 0 and gate_body.collision_mask == 0


func _find_player(node: Node) -> Node:
	for child in node.get_children():
		if child is Node2D and child.has_method("collect_key") and child.has_method("try_exit"):
			return child
		var found_player := _find_player(child)
		if found_player != null:
			return found_player
	return null
