shader_type canvas_item;
render_mode unshaded;

uniform sampler2D far_layer : source_color, filter_linear, repeat_disable;
uniform sampler2D near_layer : source_color, filter_linear, repeat_disable;
uniform sampler2D rock_layer : source_color, filter_linear, repeat_disable;
uniform float exploration_y = 600.0;
uniform vec2 middle_depth = vec2(1000.0, 2150.0);
uniform vec2 deep_depth = vec2(2450.0, 3900.0);
uniform vec2 far_scroll = vec2(0.12, 0.10);
uniform vec2 middle_scroll = vec2(0.26, 0.20);
uniform vec2 near_scroll = vec2(0.44, 0.32);
uniform vec4 upper_tint : source_color = vec4(0.65, 0.73, 0.96, 1.0);
uniform vec4 middle_shadow : source_color = vec4(0.035, 0.045, 0.11, 1.0);
uniform vec4 middle_highlight : source_color = vec4(0.13, 0.16, 0.29, 1.0);
uniform vec4 deep_shadow : source_color = vec4(0.028, 0.04, 0.09, 1.0);
uniform vec4 deep_highlight : source_color = vec4(0.09, 0.11, 0.20, 1.0);

varying vec2 world_position;
varying vec2 world_pixel_x;
varying vec2 world_pixel_y;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	// Use the rendered canvas transform, including camera interpolation and zoom.
	mat4 canvas_to_world = inverse(CANVAS_MATRIX);
	world_pixel_x = canvas_to_world[0].xy;
	world_pixel_y = canvas_to_world[1].xy;
}

float image_coverage(vec2 uv) {
	// Fade into matching cave haze before a non-repeating image reaches its edge.
	vec2 edge = smoothstep(vec2(0.0), vec2(0.07), uv)
		* (vec2(1.0) - smoothstep(vec2(0.93), vec2(1.0), uv));
	return edge.x * edge.y;
}

vec3 stone_palette(vec3 source, vec3 shadow, vec3 highlight) {
	float value = smoothstep(0.035, 0.43, dot(source, vec3(0.299, 0.587, 0.114)));
	return mix(shadow, highlight, value);
}

void fragment() {
	vec2 to_center = (vec2(0.5) - SCREEN_UV) / SCREEN_PIXEL_SIZE;
	vec2 camera_center = world_position + world_pixel_x * to_center.x + world_pixel_y * to_center.y;
	vec2 view_position = world_position - camera_center;
	float middle = smoothstep(middle_depth.x, middle_depth.y, exploration_y);
	float deep = smoothstep(deep_depth.x, deep_depth.y, exploration_y);

	// All image sizes retain their source aspect ratio; no tiling or mirroring.
	vec2 far_uv = vec2(0.5, 0.53) + (view_position + (camera_center - vec2(-634.0, 600.0)) * far_scroll)
		/ (vec2(textureSize(far_layer, 0)) * (4800.0 / float(textureSize(far_layer, 0).x)));
	vec3 far_color = texture(far_layer, clamp(far_uv, vec2(0.0), vec2(1.0))).rgb * upper_tint.rgb;
	vec3 upper = mix(vec3(0.075, 0.085, 0.19), far_color, image_coverage(far_uv));

	vec2 middle_uv = vec2(0.5, 0.50) + (view_position + (camera_center - vec2(-634.0, 1900.0)) * middle_scroll)
		/ vec2(5400.0, 1800.0);
	vec3 middle_source = texture(rock_layer, clamp(middle_uv, vec2(0.0), vec2(1.0))).rgb;
	vec3 middle_color = stone_palette(middle_source, middle_shadow.rgb, middle_highlight.rgb);
	middle_color = mix(middle_shadow.rgb, middle_color, image_coverage(middle_uv));

	vec2 deep_uv = vec2(0.5, 0.56) + (view_position + (camera_center - vec2(-5520.0, 3600.0)) * near_scroll)
		/ vec2(3600.0, 1200.0);
	vec3 deep_source = texture(rock_layer, clamp(deep_uv, vec2(0.0), vec2(1.0))).rgb;
	vec3 deep_color = stone_palette(deep_source, deep_shadow.rgb, deep_highlight.rgb);
	deep_color = mix(deep_shadow.rgb, deep_color, image_coverage(deep_uv));

	vec3 cave = mix(upper, middle_color, middle * 0.90);
	// A second, nearer rock plane gradually replaces the distant middle strata.
	cave = mix(cave, deep_color, deep * 0.88);
	vec2 near_uv = vec2(0.5, 0.74) + (view_position + (camera_center - vec2(-634.0, 600.0)) * near_scroll)
		/ (vec2(textureSize(near_layer, 0)) * (6500.0 / float(textureSize(near_layer, 0).x)));
	vec4 vegetation = texture(near_layer, clamp(near_uv, vec2(0.0), vec2(1.0)));
	float vegetation_alpha = vegetation.a * image_coverage(near_uv) * 0.62 * (1.0 - middle);
	cave = mix(cave, vegetation.rgb * vec3(0.56, 0.63, 0.87), vegetation_alpha);

	float enclosure = (1.0 - smoothstep(0.0, 0.40, SCREEN_UV.y)) * 0.26
		+ smoothstep(0.68, 1.0, SCREEN_UV.y) * 0.16;
	cave *= 1.0 - enclosure * deep;
	// Low-opacity cold haze in the background only, leaving the player/HUD clear.
	vec2 mist_position = view_position / vec2(1800.0, 900.0) + camera_center * vec2(0.00010, 0.00007);
	float mist = 0.5 + 0.5 * sin(mist_position.x * 3.5 + sin(mist_position.y * 4.0) + TIME * 0.045);
	mist *= 0.5 + 0.5 * sin(mist_position.y * 2.1 - mist_position.x * 1.4 - TIME * 0.03);
	cave = mix(cave, vec3(0.14, 0.20, 0.30), mist * 0.055 * (0.5 + 0.5 * middle));
	COLOR = vec4(cave, 1.0);
}