extends Area2D

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if body.name == "Player":
		if not body.has_method("collect_key"):
			push_error("Player debe implementar collect_key().")
			return
		body.call("collect_key")
		queue_free()
