shader_type canvas_item;

uniform vec2 floor_size = vec2(1120.0, 920.0);
uniform vec2 tile_size = vec2(36.0, 36.0);

float hash_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 pixel_position = UV * floor_size;
	vec2 cell = floor(pixel_position / tile_size);
	vec2 local_uv = fract(pixel_position / tile_size);
	float variation = hash_cell(cell);

	vec3 stone = mix(vec3(0.30, 0.32, 0.34), vec3(0.39, 0.40, 0.40), variation);
	float edge_distance = min(min(local_uv.x, 1.0 - local_uv.x), min(local_uv.y, 1.0 - local_uv.y));
	float grout = 1.0 - smoothstep(0.025, 0.075, edge_distance);
	stone = mix(stone, stone * 0.48, grout * 0.78);

	float crack_path = 0.38 + sin(local_uv.x * 8.0 + variation * 6.283) * 0.045;
	float crack_distance = abs(local_uv.y - crack_path);
	float crack_segment = step(0.16, local_uv.x) * (1.0 - step(0.78, local_uv.x));
	float crack = (1.0 - smoothstep(0.012, 0.035, crack_distance)) * crack_segment * step(0.56, variation);
	stone = mix(stone, stone * 0.58, crack * 0.55);

	COLOR = vec4(stone, 1.0);
}
