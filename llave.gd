extends Area2D

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if body.name == "Player":
		body.keys_collected += 1
		print("Llaves recogidas: ", body.keys_collected)
		queue_free()
