// Samples six real painted regions of the existing mixed_rock_ground atlas.
// The hash only selects/reflects artwork; it does not generate noise or surface detail.
vec2 cave_patch_origin(float id) {
	if (id < 0.5) return vec2(64.0, 96.0);
	if (id < 1.5) return vec2(256.0, 48.0);
	if (id < 2.5) return vec2(700.0, 96.0);
	if (id < 3.5) return vec2(1000.0, 112.0);
	if (id < 4.5) return vec2(1300.0, 80.0);
	return vec2(1792.0, 80.0);
}

vec3 cave_painted_patch(sampler2D atlas, vec2 cell, vec2 local_uv) {
	float choice = floor(fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453) * 1024.0);
	float id = mod(choice, 6.0);
	// Rotate/reflect and translate the painted crop at a constant scale, so the
	// same embedded pebble/fissure does not recur at the same place in every cell.
	float turn = mod(floor(choice / 6.0), 4.0);
	if (turn < 0.5) local_uv = local_uv;
	else if (turn < 1.5) local_uv = vec2(1.0 - local_uv.y, local_uv.x);
	else if (turn < 2.5) local_uv = vec2(1.0) - local_uv;
	else local_uv = vec2(local_uv.y, 1.0 - local_uv.x);
	local_uv.x = mix(local_uv.x, 1.0 - local_uv.x, mod(floor(choice / 24.0), 2.0));
	vec2 phase = fract(vec2(choice * 0.754877666, choice * 0.569840296)) - vec2(0.5);
	local_uv += phase * 0.24;
	vec2 uv = (cave_patch_origin(id) + vec2(0.5) + clamp(local_uv, vec2(0.0), vec2(1.0)) * 255.0)
		/ vec2(textureSize(atlas, 0));
	return texture(atlas, uv).rgb;
}

vec3 cave_painted_rock(sampler2D atlas, vec2 world_position) {
	// Every patch has the same uniform scale on floors, slopes, walls and undersides.
	vec2 p = world_position / 128.0 - vec2(0.5);
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 blend = smoothstep(vec2(0.36), vec2(0.64), f);
	vec3 a = cave_painted_patch(atlas, cell, f * 0.5 + vec2(0.5));
	vec3 b = cave_painted_patch(atlas, cell + vec2(1.0, 0.0), f * 0.5 + vec2(0.0, 0.5));
	vec3 c = cave_painted_patch(atlas, cell + vec2(0.0, 1.0), f * 0.5 + vec2(0.5, 0.0));
	vec3 d = cave_painted_patch(atlas, cell + vec2(1.0), f * 0.5);
	vec3 source = mix(mix(a, b, blend.x), mix(c, d, blend.x), blend.y);
	// Preserve the painted fissures/facets and their contrast, with a cold cave tint.
	float value = dot(source, vec3(0.299, 0.587, 0.114));
	vec3 mineral = mix(vec3(value), source, 0.80);
	return clamp(mineral * vec3(0.96, 1.04, 1.20) * 1.15 + vec3(0.02, 0.025, 0.04), vec3(0.0), vec3(1.0));
}