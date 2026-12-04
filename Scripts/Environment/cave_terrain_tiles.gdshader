shader_type canvas_item;
#include "res://Scripts/Environment/cave_native_tiles.gdshaderinc"
uniform sampler2D native_fill : source_color, filter_nearest, repeat_enable;
uniform sampler2D native_cap : source_color, filter_nearest, repeat_enable;
uniform sampler2D native_left : source_color, filter_nearest, repeat_enable;
uniform sampler2D native_right : source_color, filter_nearest, repeat_enable;
uniform sampler2D native_diagonal_up : source_color, filter_nearest, repeat_enable;
uniform sampler2D native_diagonal_down : source_color, filter_nearest, repeat_enable;
uniform float tile_world_size = 32.0;
uniform vec2 clip_points_0[8];
uniform vec2 clip_points_1[8];
uniform int clip_count_0 = 0;
uniform int clip_count_1 = 0;
uniform bool clip_flip_v = false;
uniform vec2 edge_a[8];
uniform vec2 edge_b[8];
uniform int edge_kind[8];
uniform int edge_count = 0;
uniform bool organic_edges = false;
uniform float edge_limit[8];
uniform sampler2D native_corner : source_color, filter_nearest, repeat_disable;
uniform vec2 corner_anchor[4];
uniform vec2 corner_x[4];
uniform vec2 corner_y[4];
uniform int corner_count = 0;
varying vec4 tile_tint;
varying vec2 world_position;
void vertex() {
 tile_tint = COLOR;
 world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
bool inside_outline(vec2 p, vec2 points[8], int count) {
 bool inside = false;
 for (int i = 0; i < 8; i++) {
  if (i >= count) break;
  vec2 a = points[i]; vec2 b = points[(i + 1) % count];
  if ((a.y > p.y) != (b.y > p.y)) {
   if (p.x < (b.x-a.x)*(p.y-a.y)/(b.y-a.y)+a.x) inside = !inside;
  }
 }
 return inside;
}
void fragment() {
 vec2 cell = UV * 128.0 - 64.0;
 if (clip_flip_v) cell.y = -cell.y;
 if (clip_count_0 > 0 && !inside_outline(cell, clip_points_0, clip_count_0)
     && !(clip_count_1 > 0 && inside_outline(cell, clip_points_1, clip_count_1))) discard;
 for (int i=0;i<4;i++) {
  if (i>=corner_count) break;
  vec2 relative=cell-corner_anchor[i];
  vec2 corner_uv=vec2(dot(relative,corner_x[i]),dot(relative,corner_y[i]))/128.0;
  if (all(greaterThanEqual(corner_uv,vec2(0.0))) && all(lessThan(corner_uv,vec2(1.0)))) {
   if (texture(native_corner,corner_uv).a<0.5) discard;
  }
 }
 vec3 color = native_cave_fill(native_fill, world_position, tile_world_size).rgb;
 float closest = 128.0;
 for (int i = 0; i < 8; i++) {
  if (i >= edge_count) break;
  vec2 ab = edge_b[i] - edge_a[i];
  float u = dot(cell - edge_a[i], ab) / dot(ab, ab);
  vec2 tangent = normalize(ab);
  vec2 inward = vec2(-tangent.y,tangent.x);
  float depth = dot(cell-edge_a[i],inward);
  if (u < -0.025 || u > 1.025 || depth < -0.5) continue;
  float recess=0.0;
  if (organic_edges) {
   vec2 outward=-inward;
   recess=native_rock_contour(world_position,tangent)*4.0;
   // Keep the visible walking crest within a fraction of one world pixel of its collider.
   if (outward.y < -0.35 && world_position.y > -100.0) recess=min(recess,0.65*4.0);
   // A boundary cell is 32 world units; protect narrow rock necks.
   recess=min(recess,(edge_limit[i]>0.0?edge_limit[i]:11.0)*4.0);
   if (depth<recess) discard;
  }
  depth-=recess;
  if (depth>closest) continue;
  closest = depth;
  vec4 cap;
  if (edge_kind[i] == 2) cap=texture(native_left,vec2(depth/128.0,fract(world_position.y*4.0/128.0)));
  else if (edge_kind[i] == 3) cap=texture(native_right,vec2(1.0-depth/128.0,fract(world_position.y*4.0/128.0)));
  else if (edge_kind[i] == 4) {
   float x=fract(world_position.x*4.0/128.0);
   cap=texture(native_diagonal_up,vec2(x,1.0-x+depth*1.41421356/128.0));
  } else if (edge_kind[i] == 5) {
   float x=fract(world_position.x*4.0/128.0);
   cap=texture(native_diagonal_down,vec2(x,x+depth*1.41421356/128.0));
  } else cap=texture(native_cap,vec2(fract(dot(world_position*4.0,tangent)/128.0),depth/128.0));
  color=mix(color,cap.rgb,cap.a*(1.0-smoothstep(72.0,124.0,depth)));
 }
 COLOR = vec4(color,1.0) * tile_tint;
}
