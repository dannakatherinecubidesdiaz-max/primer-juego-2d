extends CharacterBody2D

signal key_collected

@export var speed: float = 200.0
var keys_collected: int = 0
var has_key: bool = false
var level_completed: bool = false
var is_disguised: bool = false
var last_exit_blocker_id: int = 0

@onready var message_panel: PanelContainer = $HUD/MessagePanel
@onready var message_label: Label = $HUD/MessagePanel/Message
@onready var message_timer: Timer = $HUD/MessageTimer
@onready var hud: CanvasLayer = $HUD
@onready var victory_panel: PanelContainer = $HUD/VictoryPanel
@onready var victory_title: Label = $HUD/VictoryPanel/Content/Title
@onready var victory_subtitle: Label = $HUD/VictoryPanel/Content/Subtitle
@onready var victory_style: StyleBoxFlat = victory_panel.get_theme_stylebox("panel") as StyleBoxFlat


func _ready() -> void:
	hud.visible = true
	hud.layer = 100
	message_panel.hide()
	victory_panel.hide()
	message_timer.timeout.connect(_on_message_timer_timeout)


func _physics_process(_delta: float) -> void:
	if level_completed:
		return

	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	velocity = input_dir * speed
	move_and_slide()
	_log_exit_blocker()


func _log_exit_blocker() -> void:
	if not has_key or global_position.x < 740.0 or global_position.y < 580.0:
		last_exit_blocker_id = 0
		return
	if get_slide_collision_count() == 0:
		last_exit_blocker_id = 0
		return
	var collider := get_slide_collision(0).get_collider() as Node
	if collider == null:
		return
	var collider_id := collider.get_instance_id()
	if collider_id != last_exit_blocker_id:
		var blocker_detail: String = str(collider.get_path())
		if collider is Node2D:
			blocker_detail += " global_position=" + str((collider as Node2D).global_position)
		for child in collider.get_children():
			if child is CollisionShape2D:
				blocker_detail += " shape=" + str(child.get_path()) + " shape_global_position=" + str(child.global_position)
				break
		print("Jugador con llave bloqueado en la salida por: ", blocker_detail, "; Player position=", global_position)
		last_exit_blocker_id = collider_id


func collect_key() -> void:
	if has_key:
		return

	has_key = true
	keys_collected += 1
	print("Llave recogida: has_key=", has_key, " keys_collected=", keys_collected)
	key_collected.emit()
	_show_message("¡Felicidades! Has conseguido la llave.", 4.0)


func show_exit_locked_message() -> void:
	if has_key or level_completed:
		return
	_show_message("Necesitas la llave para salir.", 2.5)


func try_exit(exit_conditions_validated: bool) -> void:
	if level_completed:
		return
	if not exit_conditions_validated:
		print("Victoria ignorada: Salida no validó cruce de Puerta y llegada a Meta.")
		return
	if not has_key:
		print("Salida bloqueada: el jugador no tiene la llave.")
		show_exit_locked_message()
		return
	if hud == null or victory_panel == null or victory_title == null or victory_subtitle == null:
		push_error("VICTORIA no mostrada: falta HUD, VictoryPanel, Title o Subtitle.")
		return

	level_completed = true
	velocity = Vector2.ZERO
	set_physics_process(false)
	message_timer.stop()
	message_panel.hide()
	victory_title.text = "¡VICTORIA!"
	victory_subtitle.text = "¡Has salido del laberinto! ¡Felicidades!"
	hud.visible = true
	hud.layer = 100
	victory_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	victory_panel.size = Vector2(520, 200)
	victory_panel.position = (get_viewport_rect().size - victory_panel.size) * 0.5
	victory_panel.scale = Vector2(0.82, 0.82)
	victory_panel.z_index = 100
	victory_panel.modulate = Color(1, 1, 1, 1)
	victory_panel.visible = true
	victory_panel.show()
	victory_title.modulate = Color(1, 1, 1, 1)
	victory_title.visible = true
	victory_title.show()
	victory_subtitle.modulate = Color(1, 1, 1, 1)
	victory_subtitle.visible = true
	victory_subtitle.show()
	message_panel.visible = false
	if not hud.visible or not victory_panel.visible or not victory_title.visible or not victory_subtitle.visible:
		push_error("VICTORIA no mostrada: el HUD o uno de sus controles sigue oculto.")
		return
	print("VICTORIA: nivel completado")

	var entrance_tween := create_tween()
	entrance_tween.tween_property(victory_panel, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if victory_style == null:
		push_warning("VICTORIA visible, pero falta StyleBoxFlat; se omitió el pulso de color.")
	else:
		var celebration_tween := create_tween().set_loops()
		celebration_tween.tween_property(victory_style, "border_color", Color(1.0, 0.76, 0.22), 0.6)
		celebration_tween.tween_property(victory_style, "border_color", Color(0.25, 0.9, 0.85), 0.6)
		celebration_tween.tween_property(victory_style, "border_color", Color(1.0, 0.42, 0.62), 0.6)


func _show_message(message: String, duration: float) -> void:
	message_label.text = message
	message_panel.show()
	message_timer.start(duration)


func _on_message_timer_timeout() -> void:
	if not level_completed:
		message_panel.hide()
