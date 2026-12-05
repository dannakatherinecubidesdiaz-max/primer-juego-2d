extends Node2D

const WALL_SHADER: Shader = preload("res://shaders/stone_wall.gdshader")
const SHADOW_OFFSET := Vector2(4.0, 7.0)
const SHADOW_COLOR := Color(0.025, 0.02, 0.025, 0.38)


func _ready() -> void:
	for child in get_children():
		if child is StaticBody2D and String(child.name).begins_with("Muros"):
			_style_wall(child)


func _style_wall(wall: StaticBody2D) -> void:
	var wall_rect := wall.get_node_or_null("ColorRect") as ColorRect
	if wall_rect == null:
		push_warning("No se encontró el ColorRect visual de %s." % wall.name)
		return

	var wall_size := wall_rect.size
	var material := ShaderMaterial.new()
	material.shader = WALL_SHADER
	material.set_shader_parameter("wall_size", wall_size)
	material.set_shader_parameter("vertical", wall_size.y > wall_size.x)

	var wall_number := String(wall.name).trim_prefix("Muros").to_int()
	material.set_shader_parameter("moss_strength", 0.7 if wall_number % 5 == 0 else 0.0)
	wall_rect.material = material

	var shadow := ColorRect.new()
	shadow.name = "WallShadow"
	shadow.position = wall_rect.position + SHADOW_OFFSET
	shadow.size = wall_size
	shadow.color = SHADOW_COLOR
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.z_index = -1
	wall.add_child(shadow)
