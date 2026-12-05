extends Node2D

@onready var flame_light: PointLight2D = $PointLight2D
@onready var flame_particles: CPUParticles2D = $CPUParticles2D

var _elapsed := 0.0
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	_random.randomize()
	var flame_texture := _create_radial_gradient()
	flame_light.texture = flame_texture
	flame_particles.texture = flame_texture


func _process(delta: float) -> void:
	_elapsed += delta
	flame_light.energy = 0.35 + sin(_elapsed * 5.2) * 0.045 + _random.randf_range(-0.005, 0.005)
	flame_light.texture_scale = 1.1 + sin(_elapsed * 4.2) * 0.025
	queue_redraw()


func _draw() -> void:
	var sway := sin(_elapsed * 7.0) * 1.2
	draw_rect(Rect2(Vector2(-7.0, -6.0), Vector2(14.0, 5.0)), Color(0.16, 0.16, 0.15))
	draw_line(Vector2(0.0, -3.0), Vector2(0.0, -10.0), Color(0.27, 0.16, 0.09), 3.0, true)
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(-4.0, -9.0),
			Vector2(-2.0 + sway, -15.0),
			Vector2(0.0, -20.0),
			Vector2(3.0 + sway, -14.0),
			Vector2(4.0, -9.0)
		]),
		Color(1.0, 0.7, 0.4, 0.78)
	)
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(-2.0, -9.0),
			Vector2(-1.0 + sway * 0.5, -14.0),
			Vector2(0.0, -17.0),
			Vector2(2.0 + sway * 0.5, -12.0),
			Vector2(2.0, -9.0)
		]),
		Color(1.0, 0.91, 0.68, 0.84)
	)


func _create_radial_gradient() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.18, 0.52, 1.0])
	gradient.colors = PackedColorArray([
		Color(1.0, 0.91, 0.74, 0.62),
		Color(1.0, 0.82, 0.62, 0.34),
		Color(0.96, 0.72, 0.5, 0.08),
		Color(0.94, 0.64, 0.42, 0.0)
	])

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture
