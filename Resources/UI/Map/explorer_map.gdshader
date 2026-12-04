shader_type canvas_item;

// Full-screen explorer map: parchment + painted terrain, revealed through soft fog.
// All inputs are cached textures; the map only changes when the view moves.

uniform sampler2D terrain_mask : filter_linear, repeat_disable; // R = solid rock, G = one-way platform
uniform sampler2D explored_mask : filter_linear, repeat_disable; // one texel per exploration cell
uniform sampler2D paper_tex : source_color, filter_linear, repeat_disable;
uniform sampler2D rock_tex : source_color, filter_linear, repeat_enable;
uniform sampler2D wood_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;

uniform vec2 view_origin = vec2(0.0);
uniform vec2 view_size = vec2(2000.0, 1200.0);
uniform vec2 canvas_px = vec2(1000.0, 600.0);
uniform vec2 mask_origin = vec2(0.0);
uniform vec2 mask_world_size = vec2(1.0);
uniform bool mask_flip_y = false;
uniform vec2 grid_origin = vec2(0.0);
uniform vec2 grid_world_size = vec2(1.0);

uniform vec3 ink_color : source_color = vec3(0.18, 0.11, 0.07);
uniform vec3 rock_tint : source_color = vec3(0.95, 0.95, 1.05);
uniform vec3 rim_color : source_color = vec3(0.70, 0.76, 0.86);
uniform vec3 air_wash : source_color = vec3(0.80, 0.82, 0.90);
uniform vec3 fog_color : source_color = vec3(0.24, 0.21, 0.29);
uniform float fog_strength : hint_range(0.0, 1.0) = 0.62;
uniform float rock_scale = 900.0;
uniform float wood_scale = 96.0;

float in_rect(vec2 uv) {
	return step(0.0, uv.x) * step(0.0, uv.y) * step(uv.x, 1.0) * step(uv.y, 1.0);
}

vec2 mask_at(vec2 world) {
	vec2 uv = (world - mask_origin) / mask_world_size;
	float inside = in_rect(uv);
	if (mask_flip_y) {
		uv.y = 1.0 - uv.y;
	}
	return texture(terrain_mask, uv).rg * inside;
}

void fragment() {
	vec2 world = view_origin + UV * view_size;
	vec2 px = view_size / canvas_px; // world units per screen pixel

	// Paper stays fixed to the sheet; crop the parchment's torn edges.
	vec3 paper = texture(paper_tex, vec2(0.07, 0.08) + UV * vec2(0.86, 0.84)).rgb;

	// Terrain coverage with a small screen-space blur for soft painted edges.
	vec2 m = mask_at(world);
	float near_r = 0.0;
	float wide_r = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398;
		vec2 d = vec2(cos(a), sin(a));
		vec2 near_m = mask_at(world + d * px * 2.0);
		vec2 wide_m = mask_at(world + d * px * 5.0);
		near_r += max(near_m.r, near_m.g);
		wide_r += max(wide_m.r, wide_m.g);
	}
	near_r /= 8.0;
	wide_r /= 8.0;
	float solid = smoothstep(0.3, 0.7, m.r);
	float plat = smoothstep(0.3, 0.7, m.g) * (1.0 - solid);
	float body = max(solid, plat);
	vec2 above_m = mask_at(world - vec2(0.0, px.y * 4.0));
	float above = max(above_m.r, above_m.g);
	vec2 shadow_m = mask_at(world - px * vec2(4.0, 5.0));
	float shadow = max(shadow_m.r, shadow_m.g) * (1.0 - body);

	// Watercolour noise shared by fills, washes and fog.
	vec4 n_big = texture(noise_tex, world / 3100.0);
	vec4 n_mid = texture(noise_tex, world / 1270.0 + 0.37);
	float blot = n_big.r * 0.6 + n_mid.g * 0.4;

	// Explored: painted rock / wooden platforms on a cool washed paper.
	vec3 air = paper * mix(vec3(1.0), air_wash, 0.35 + 0.25 * blot);
	air *= 1.0 - shadow * 0.28;
	// Two offset samples at unrelated scales hide tiling and soften the cracks.
	vec3 rock = mix(texture(rock_tex, world / rock_scale).rgb, texture(rock_tex, world / (rock_scale * 1.73) + 0.31).rgb, 0.45);
	rock = mix(rock, vec3(dot(rock, vec3(0.3, 0.5, 0.2))), 0.22) * rock_tint;
	rock *= 0.85 + 0.3 * n_mid.b;
	vec3 wood = texture(wood_tex, world / wood_scale).rgb;
	vec3 fill = mix(rock, wood, plat / max(body, 0.001));
	float rim = body * (1.0 - smoothstep(0.0, 0.5, above)); // lit top surfaces
	fill = mix(fill, rim_color, rim * 0.55);
	float inner_edge = body * (1.0 - smoothstep(0.55, 0.95, wide_r)); // darker paint near edges
	fill *= 1.0 - inner_edge * 0.35;
	vec3 explored = mix(air, fill, body);
	float outline = clamp((near_r - 0.08) * 3.0, 0.0, 1.0) * (1.0 - body);
	outline = max(outline, body * (1.0 - smoothstep(0.25, 0.6, near_r)));
	explored = mix(explored, ink_color, outline * 0.85);

	// Reveal mask with ragged, ink-bled frontier.
	vec2 warp = (vec2(n_big.b, n_mid.r) - 0.5) * 260.0; // ragged frontier instead of cell blocks
	vec2 euv = (world + warp - grid_origin) / grid_world_size;
	float e = texture(explored_mask, euv).r * in_rect(euv);
	float ev = e + (blot - 0.5) * 0.6 + (n_mid.b - 0.5) * 0.15;
	float reveal = smoothstep(0.40, 0.56, ev);
	float frontier = smoothstep(0.26, 0.42, ev) * (1.0 - smoothstep(0.46, 0.6, ev));

	// Unexplored: dusky fog clouds drifting over aged parchment.
	float cloud = smoothstep(0.15, 0.9, n_big.g * 0.75 + n_mid.r * 0.25);
	vec3 unexplored = mix(paper * 0.82, fog_color, fog_strength * (0.55 + 0.45 * cloud));

	vec3 col = mix(unexplored, explored, reveal);
	col = mix(col, ink_color * 0.9 + paper * 0.1, frontier * 0.5);

	// Sheet vignette.
	vec2 c = UV - 0.5;
	col *= 1.0 - smoothstep(0.32, 0.75, length(c * vec2(1.0, 1.2))) * 0.35;
	COLOR = vec4(col, 1.0);
}
