shader_type canvas_item;
render_mode unshaded;

uniform sampler2D native_stone : source_color, filter_nearest, repeat_enable;
uniform float pixel_size = 1.5;
uniform bool native_boulder = false;
uniform bool large_mass = false;
uniform vec3 shadow_color : source_color = vec3(0.035, 0.047, 0.090);
uniform vec3 stone_color : source_color = vec3(0.090, 0.116, 0.205);
varying vec2 world_position;
varying vec4 wall_tint;

vec2 hash2(vec2 p) {
 return fract(sin(vec2(dot(p,vec2(127.1,311.7)),dot(p,vec2(269.5,183.3))))*43758.5453);
}
float noise(vec2 p) {
 vec2 cell=floor(p); vec2 f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash2(cell).x,hash2(cell+vec2(1,0)).x,f.x),
  mix(hash2(cell+vec2(0,1)).x,hash2(cell+vec2(1,1)).x,f.x),f.y);
}
// Unequal angular boulders share their boundaries: there is stone everywhere.
// The two nearest sites supply narrow shadowed joints, never open black gaps.
vec4 rocks(vec2 p) {
 vec2 cell=floor(p); vec2 f=fract(p);
 float first=8.0; float second=8.0; vec2 rock=vec2(0.0); vec2 offset=vec2(0.0);
 for(int y=-1;y<=1;y++) {
  for(int x=-1;x<=1;x++) {
   vec2 n=vec2(float(x),float(y)); vec2 seed=hash2(cell+n);
   vec2 d=n+0.12+0.76*seed-f;
   float distance=dot(d,d);
   if(distance<first) {second=first;first=distance;rock=cell+n;offset=d;}
   else {second=min(second,distance);}
  }
 }
 float edge=(sqrt(second)-sqrt(first));
 float face=clamp(0.48+dot(normalize(offset+vec2(0.001)),normalize(vec2(-0.7,-1.0)))*0.19,0.0,1.0);
 return vec4(edge,hash2(rock).x,face,first);
}
void vertex() {
 world_position=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy;
 wall_tint=COLOR;
}
void fragment() {
 if (native_boulder) {
  vec4 artwork=texture(TEXTURE,UV);
  float value_native=clamp(dot(artwork.rgb,vec3(0.3,0.5,0.2))*1.65,0.0,1.0);
  vec3 rock_native=mix(shadow_color*0.82,stone_color*0.92,value_native);
  float edge=dot(artwork.rgb,vec3(0.3,0.5,0.2));
  float embedded_alpha=artwork.a*smoothstep(0.02,0.13,edge)*0.58;
  COLOR=vec4(rock_native*wall_tint.rgb,embedded_alpha*wall_tint.a);
 } else if (large_mass) {
  vec2 p=floor(world_position/pixel_size)*pixel_size;
  float face=floor(noise(p/160.0)*5.0)/5.0;
  vec3 rock=mix(shadow_color,stone_color,0.18+face*0.35);
  COLOR=vec4(rock*wall_tint.rgb,0.25*wall_tint.a);
 } else {
 // Entirely world anchored: no SCREEN_UV, camera uniforms, TIME or scrolling.
 vec2 p=floor(world_position/pixel_size)*pixel_size;
 float depth=smoothstep(1800.0,4350.0,p.y);
 vec2 warp=vec2(noise(p/470.0),noise(p/530.0+vec2(41.0,7.0)))-0.5;
 vec2 geology=p/vec2(510.0,380.0)+warp*0.64;
 vec4 massive=rocks(geology);
 vec4 blocks=rocks(p/vec2(103.0,79.0)+warp*0.32);
 float chipped_edge=blocks.x+(noise(p/9.0)-0.5)*0.018;
 float joint=1.0-smoothstep(0.012,0.060,chipped_edge);
 float ledge=smoothstep(0.045,0.075,blocks.x)*(1.0-smoothstep(0.075,0.16,blocks.x));
 float seam=(1.0-smoothstep(0.005,0.035,massive.x))*0.34;
 float face=floor(blocks.z*5.0)/5.0;
 float value=0.20+blocks.y*0.31+face*0.46+massive.y*0.10;
 value-=joint*0.26+seam;
 value+=ledge*0.07;
 // Native Crystal Caves mottling stays at constant pixel scale within each rock.
 vec2 uv=p/43.0+hash2(floor(geology))*5.0;
 vec3 native=texture(native_stone,uv).rgb;
 value+=(dot(native,vec3(0.3,0.5,0.2))-0.08)*0.48;
 float fracture=noise(p/17.0+vec2(0.0,noise(p/90.0)*5.0));
 value-=smoothstep(0.76,0.84,fracture)*0.045;
 value=clamp(value,0.035,0.95);
 vec3 stone=mix(shadow_color,stone_color,value)*(1.0-depth*0.18);
 // Broad, authored cavern recesses vary the geology without making empty holes.
 float recess=exp(-dot((p-vec2(-4700.0,3100.0))/vec2(1200.0,650.0),(p-vec2(-4700.0,3100.0))/vec2(1200.0,650.0)));
 float lake=exp(-dot((p-vec2(3300.0,250.0))/vec2(1700.0,950.0),(p-vec2(3300.0,250.0))/vec2(1700.0,950.0)));
 stone*=1.0-recess*0.13;
 stone+=vec3(0.002,0.006,0.010)*lake;
  COLOR=vec4(stone*wall_tint.rgb,wall_tint.a);
 }
}
