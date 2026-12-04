shader_type canvas_item;
uniform sampler2D column_body : source_color, filter_linear, repeat_disable;
uniform sampler2D column_top : source_color, filter_linear, repeat_disable;
uniform sampler2D column_base : source_color, filter_linear, repeat_disable;
uniform sampler2D native_fill : source_color, filter_nearest, repeat_enable;
uniform float center_x = 0.0;
uniform float top_y = 0.0;
uniform float bottom_y = 1000.0;
uniform float part_size = 256.0;
uniform float part_width = 256.0;
varying vec2 world_position;
varying vec4 pillar_tint;
void vertex(){
 world_position=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy;
 pillar_tint=COLOR;
}
void fragment(){
 float x=(world_position.x-center_x)/part_width+0.5;
 float down=(world_position.y-top_y)/part_size;
 float up=(bottom_y-world_position.y)/part_size;
 // Each authored 320px module has the same uniform scale in both directions.
 vec4 middle=texture(column_body,vec2(clamp(x,0.0,1.0),fract(down)));
 vec4 top=texture(column_top,vec2(clamp(x,0.0,1.0),clamp(down,0.0,1.0)));
 vec4 foot=texture(column_base,vec2(clamp(x,0.0,1.0),clamp(1.0-up,0.0,1.0)));
 middle.rgb*=middle.a; top.rgb*=top.a; foot.rgb*=foot.a;
 vec4 column=mix(top,middle,smoothstep(0.82,1.0,down));
 column=mix(column,foot,1.0-smoothstep(0.82,1.0,up));
 vec3 fill=texture(native_fill,fract(world_position/32.0)).rgb*vec3(0.65,0.62,0.78);
 // The existing polygon supplies the silhouette, including every narrow neck.
 COLOR=vec4(fill*(1.0-column.a)+column.rgb,1.0)*pillar_tint;
}
