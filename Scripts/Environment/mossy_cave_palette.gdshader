shader_type canvas_item;

uniform vec4 rock_color : source_color = vec4(0.075, 0.08, 0.11, 1.0);
uniform vec4 moss_tint : source_color = vec4(0.72, 0.83, 1.0, 1.0);
uniform float saturation : hint_range(0.0, 1.0) = 0.5;
uniform float dark_base_fade : hint_range(0.0, 1.0) = 0.0;
uniform float dark_base_canvas_height = 768.0;
// Wet zone: inside wet_rect (world x0, y0, x1, y1) the moss keeps its natural green;
// outside it stays icy, blending over wet_feather px. A zero-size rect disables it.
uniform vec4 wet_moss_tint : source_color = vec4(0.78, 1.0, 0.74, 1.0);
uniform float wet_saturation : hint_range(0.0, 1.0) = 0.95;
uniform vec4 wet_rect = vec4(0.0);
uniform float wet_feather = 500.0;
uniform vec4 wet_rect2 = vec4(0.0);
uniform float wet_feather2 = 250.0;
varying vec4 sprite_tint;
varying vec2 world_pos;
varying float source_y;

void vertex() {
	sprite_tint = COLOR;
	source_y = VERTEX.y / dark_base_canvas_height + 0.5;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float value = dot(source.rgb, vec3(0.299, 0.587, 0.114));
	vec2 outside = max(wet_rect.xy - world_pos, world_pos - wet_rect.zw);
	float wet = wet_rect.z > wet_rect.x ? 1.0 - smoothstep(0.0, wet_feather, length(max(outside, vec2(0.0)))) : 0.0;
	vec2 outside2 = max(wet_rect2.xy - world_pos, world_pos - wet_rect2.zw);
	if (wet_rect2.z > wet_rect2.x) {
		wet = max(wet, 1.0 - smoothstep(0.0, wet_feather2, length(max(outside2, vec2(0.0)))));
	}
	float sat = mix(saturation, wet_saturation, wet);
	vec3 tint = mix(moss_tint.rgb, wet_moss_tint.rgb, wet);
	vec3 moss = mix(vec3(value), source.rgb, sat) * tint;
	vec3 shaded = mix(rock_color.rgb, moss, smoothstep(0.0, 0.22, value));
	float base_alpha = mix(1.0, smoothstep(0.0, 0.06, value), dark_base_fade * smoothstep(0.65, 0.85, source_y));
	COLOR = vec4(shaded, source.a * base_alpha) * sprite_tint;
}
