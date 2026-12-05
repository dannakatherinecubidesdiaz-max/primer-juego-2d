shader_type canvas_item;

uniform vec2 wall_size = vec2(128.0, 18.0);
uniform bool vertical = false;
uniform float moss_strength : hint_range(0.0, 1.0) = 0.0;

float hash_value(float value) {
	return fract(sin(value * 1.73) * 43758.5453);
}

void fragment() {
	vec2 pixel_position = UV * wall_size;
	float along_wall = vertical ? pixel_position.y : pixel_position.x;
	float across_wall = vertical ? pixel_position.x : pixel_position.y;
	float cross_size = vertical ? wall_size.x : wall_size.y;
	float cap_boundary = cross_size * 0.54;
	float front_face = step(cap_boundary, across_wall);

	float cap_stone_id = floor(along_wall / 34.0);
	float cap_variation = hash_value(cap_stone_id + 4.0);
	vec3 cap_color = mix(vec3(0.40, 0.41, 0.40), vec3(0.58, 0.57, 0.53), cap_variation);
	float cap_joint_position = fract(along_wall / 34.0);
	float cap_joint_distance = min(cap_joint_position, 1.0 - cap_joint_position);
	float cap_joint = 1.0 - smoothstep(0.025, 0.065, cap_joint_distance);
	cap_color = mix(cap_color, cap_color * 0.48, cap_joint * 0.45);

	float brick_row = floor(across_wall / 7.0);
	float brick_stagger = mod(brick_row, 2.0) * 10.0;
	float brick_column_position = fract((along_wall + brick_stagger) / 20.0);
	float brick_column_distance = min(brick_column_position, 1.0 - brick_column_position);
	float brick_row_position = fract(across_wall / 7.0);
	float brick_row_distance = min(brick_row_position, 1.0 - brick_row_position);
	float brick_seam = max(
		1.0 - smoothstep(0.025, 0.075, brick_column_distance),
		1.0 - smoothstep(0.045, 0.13, brick_row_distance)
	);
	float brick_variation = hash_value(floor(along_wall / 20.0) + brick_row * 31.0);
	vec3 front_color = mix(vec3(0.20, 0.20, 0.19), vec3(0.31, 0.30, 0.28), brick_variation);
	front_color = mix(front_color, front_color * 0.48, brick_seam * 0.72);

	vec3 stone = mix(cap_color, front_color, front_face);
	float outer_edge_distance = min(
		min(pixel_position.x, wall_size.x - pixel_position.x),
		min(pixel_position.y, wall_size.y - pixel_position.y)
	);
	float outer_outline = 1.0 - smoothstep(0.5, 1.8, outer_edge_distance);
	float ledge_outline = 1.0 - smoothstep(0.5, 1.8, abs(across_wall - cap_boundary));
	stone = mix(stone, stone * 0.38, max(outer_outline, ledge_outline * 0.72));

	float moss_edge = 1.0 - smoothstep(1.0, 3.8, abs(across_wall - cap_boundary));
	float moss_variation = sin(along_wall * 0.19 + hash_value(floor(along_wall / 18.0)) * 6.283) * 0.5 + 0.5;
	float moss = moss_edge * smoothstep(0.58, 0.86, moss_variation) * moss_strength;
	stone = mix(stone, vec3(0.15, 0.27, 0.13), moss * 0.82);

	COLOR = vec4(stone, 1.0);
}
