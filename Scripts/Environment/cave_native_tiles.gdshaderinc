vec4 native_cave_fill(sampler2D native_texture, vec2 position, float world_size) {
 vec2 cell = floor(position / world_size);
 vec2 uv = fract(position / world_size);
 float variation = mod(cell.x * 3.0 + cell.y * 5.0, 8.0);
 if (mod(variation, 2.0) > 0.5) uv.x = 1.0 - uv.x;
 if (mod(floor(variation / 2.0), 2.0) > 0.5) uv.y = 1.0 - uv.y;
 if (variation > 3.5) uv = uv.yx;
 return texture(native_texture, uv);
}

// Opaque edge contours sampled from Crystal Caves Ground Additional 05, 06 and 01.
// Values are world units at uniform native-asset scales; no noise or generated texture.
const float ROCK_PROFILE_0[64] = {0.0000, 0.0000, 0.2240, 0.2240, 0.4480, 0.6720, 1.3440, 2.4640, 3.8080, 4.2560, 4.2560, 4.2560, 4.2560, 4.0320, 4.0320, 4.0320, 4.2560, 4.4800, 4.9280, 5.3760, 5.6000, 6.2720, 6.7200, 8.0640, 8.0640, 8.0640, 8.0640, 8.5120, 8.9600, 9.6320, 10.0800, 10.7520, 12.5440, 13.6640, 14.3360, 14.3360, 14.7840, 15.4560, 16.3520, 16.3520, 16.1280, 15.4560, 15.0080, 14.5600, 14.5600, 14.5600, 14.5600, 14.5600, 14.5600, 14.5600, 14.5600, 14.5600, 14.3360, 13.6640, 13.2160, 12.7680, 12.0960, 11.8720, 11.8720, 12.0960, 12.5440, 13.2160, 14.1120, 14.7840};
const float ROCK_PROFILE_1[64] = {0.0000, 0.0000, 0.0000, 0.0000, 0.0000, 0.1920, 0.3840, 0.9600, 1.5360, 2.3040, 3.6480, 6.3360, 6.7200, 7.2960, 7.6800, 8.0640, 8.4480, 8.6400, 9.0240, 9.0240, 8.8320, 8.6400, 8.6400, 8.4480, 8.0640, 7.2960, 6.3360, 5.5680, 4.9920, 4.8000, 4.8000, 4.6080, 4.6080, 4.6080, 4.8000, 4.8000, 4.9920, 5.5680, 6.1440, 6.5280, 7.1040, 7.4880, 7.8720, 7.8720, 8.0640, 8.0640, 8.2560, 8.4480, 8.6400, 9.0240, 9.9840, 11.1360, 12.4800, 14.2080, 15.3600, 15.9360, 16.5120, 16.8960, 17.4720, 17.8560, 10.7520, 7.6800, 5.7600, 4.8000};
const float ROCK_PROFILE_2[64] = {0.0000, 0.8000, 1.2000, 1.6000, 2.0000, 2.4000, 2.8000, 3.2000, 3.6000, 4.4000, 5.2000, 7.6000, 10.4000, 13.6000, 16.0000, 16.4000, 16.4000, 16.8000, 16.8000, 16.8000, 14.8000, 12.4000, 11.6000, 10.8000, 10.4000, 10.0000, 9.6000, 8.8000, 8.0000, 6.4000, 4.8000, 3.2000, 2.8000, 2.4000, 2.4000, 2.4000, 2.8000, 2.8000, 2.8000, 3.2000, 3.6000, 4.4000, 4.8000, 5.6000, 6.4000, 7.2000, 8.0000, 8.4000, 9.2000, 9.6000, 9.6000, 9.6000, 9.2000, 9.2000, 8.8000, 8.8000, 8.4000, 8.0000, 8.0000, 7.6000, 7.2000, 6.8000, 6.0000, 4.8000};
float rock_profile_value(int which, int index) {
 if (which == 0) return ROCK_PROFILE_0[index];
 if (which == 1) return ROCK_PROFILE_1[index];
 return ROCK_PROFILE_2[index];
}
float native_rock_contour(vec2 world, vec2 tangent) {
 float along = dot(world,tangent);
 // Alternating complete source contours and reflected endpoints keep cell joins continuous.
 float section = floor(along / 256.0);
 int which = int(mod(section,3.0));
 int next = int(mod(section+1.0,3.0));
 float lengths[3] = {57.344,49.152,102.4};
 float t = (1.0-abs(1.0-mod(along/lengths[which],2.0)))*63.0;
 int i = int(floor(t));
 float a = mix(rock_profile_value(which,i),rock_profile_value(which,min(i+1,63)),fract(t));
 t = (1.0-abs(1.0-mod(along/lengths[next],2.0)))*63.0;
 i = int(floor(t));
 float b = mix(rock_profile_value(next,i),rock_profile_value(next,min(i+1,63)),fract(t));
 return mix(a,b,smoothstep(208.0,256.0,mod(along,256.0)));
}
