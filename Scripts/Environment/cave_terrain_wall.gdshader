shader_type canvas_item;
#include "res://Scripts/Environment/cave_native_tiles.gdshaderinc"
uniform sampler2D native_fill : source_color, filter_nearest, repeat_enable;
uniform float tile_world_size = 32.0;
uniform sampler2D native_side : source_color, filter_nearest, repeat_enable;
uniform float exposed_right_edge = -100000.0;
uniform bool organic_wall = false;
uniform sampler2D native_left_side : source_color, filter_nearest, repeat_enable;
uniform vec2 right_air[16];
uniform vec2 left_air[16];
uniform int right_air_count = 0;
uniform int left_air_count = 0;
varying vec2 world_position;
varying vec4 rock_tint;
void vertex() {
 world_position=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy;
 rock_tint=COLOR;
}
float open_span(float y,vec2 spans[16],int count) {
 float weight=0.0;
 for(int i=0;i<16;i++) {
  if(i>=count) break;
  weight=max(weight,smoothstep(spans[i].x,spans[i].x+12.0,y)*(1.0-smoothstep(spans[i].y-12.0,spans[i].y,y)));
 }
 return weight;
}
void fragment() {
 vec3 color=native_cave_fill(native_fill,world_position,tile_world_size).rgb;
 float right_recess=0.0;
 float left_recess=0.0;
 if(organic_wall) {
  if(world_position.x > -6432.0) {
   right_recess=min(native_rock_contour(world_position,vec2(0.0,1.0)),18.0)*open_span(world_position.y,right_air,right_air_count);
   if(right_recess>0.0 && world_position.x>-6400.0-right_recess) discard;
  }
  if(world_position.x < -6496.0) {
   left_recess=min(native_rock_contour(world_position,vec2(0.0,-1.0)),18.0)*open_span(world_position.y,left_air,left_air_count);
   if(left_recess>0.0 && world_position.x < -6528.0+left_recess) discard;
  }
  float end_recess=min(native_rock_contour(world_position,vec2(1.0,0.0)),18.0);
  if(world_position.y < -400.0+end_recess || world_position.y > 4800.0-end_recess) discard;
 }
 float inset=exposed_right_edge-world_position.x-right_recess;
 if (inset>=0.0 && inset<32.0) {
  vec4 edge=texture(native_side,vec2(1.0-inset/32.0,fract(world_position.y/32.0)));
  color=mix(color,edge.rgb,edge.a*(1.0-smoothstep(18.0,31.0,inset)));
 }
 if(organic_wall) {
  float left_inset=world_position.x+6528.0-left_recess;
  if(left_inset>=0.0 && left_inset<32.0) {
   vec4 edge=texture(native_left_side,vec2(left_inset/32.0,fract(world_position.y/32.0)));
   color=mix(color,edge.rgb,edge.a*(1.0-smoothstep(18.0,31.0,left_inset)));
  }
 }
 COLOR=vec4(color*vec3(0.78,0.82,0.95),texture(TEXTURE,UV).a)*rock_tint;
}
