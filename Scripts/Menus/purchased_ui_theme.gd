extends RefCounted

# Purchased sheets remain intact; atlas regions are shared between menu controls.
const RETRO := preload("res://Resources/UI/RetroPaid/retro.png")
const FREE_BUTTONS := preload("res://Resources/UI/Freebuttons/LongButtons2.png")
static var _styles: Dictionary = {}

static func _box(sheet: Texture2D, region: Rect2, border: float, tint := Color.WHITE) -> StyleBoxTexture:
 var atlas := AtlasTexture.new()
 atlas.atlas = sheet
 atlas.region = region
 atlas.filter_clip = true
 var box := StyleBoxTexture.new()
 box.texture = atlas
 box.modulate_color = tint
 for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
  box.set_texture_margin(side, border)
 box.content_margin_left = 14.0
 box.content_margin_right = 14.0
 box.content_margin_top = 5.0
 box.content_margin_bottom = 5.0
 return box

static func button_style(state: String, compact := false) -> StyleBox:
 var key := state + ("_compact" if compact else "")
 if _styles.has(key):
  return _styles[key]
 var tint := Color.WHITE
 if state == "hover" or state == "focus":
  tint = Color(1.18, 1.12, 1.05)
 elif state == "disabled":
  tint = Color(0.62, 0.62, 0.62, 0.8)
 var box: StyleBoxTexture
 if compact:
  var x := 17.0 if state == "pressed" else (33.0 if state in ["hover", "focus"] else 1.0)
  var y := 20.0 if state == "pressed" else 19.0
  box = _box(FREE_BUTTONS, Rect2(x,y,14,9 if state == "pressed" else 10),3,tint)
 else:
  box = _box(RETRO, Rect2(196,37,90,25) if state == "pressed" else Rect2(99,35,90,27),6,tint)
 if state == "focus":
  box.draw_center = false
 _styles[key] = box
 return box

static func panel_style() -> StyleBoxTexture:
 if not _styles.has("panel"):
  _styles["panel"] = _box(RETRO,Rect2(6,80,85,112),8)
 return _styles["panel"]

static func apply_button(button: Button, minimum_size: Vector2) -> void:
 button.custom_minimum_size = minimum_size
 button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 for state in ["normal", "hover", "pressed", "disabled", "focus"]:
  button.add_theme_stylebox_override(state,button_style(state,minimum_size.x<150))
 button.add_theme_font_size_override("font_size",20 if minimum_size.y<48 else 24)
 button.add_theme_color_override("font_color",Color(1.0,0.91,0.80))
 button.add_theme_color_override("font_hover_color",Color(1.0,0.97,0.90))
 button.add_theme_color_override("font_focus_color",Color(1.0,0.97,0.90))
 button.add_theme_color_override("font_pressed_color",Color(0.88,0.76,0.65))
 button.add_theme_color_override("font_disabled_color",Color(0.58,0.51,0.46))
 button.add_theme_color_override("font_shadow_color",Color(0.12,0.07,0.05,0.85))
 button.add_theme_constant_override("shadow_offset_x",1)
 button.add_theme_constant_override("shadow_offset_y",1)

static func apply_panel(panel: Control) -> void:
 panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 panel.add_theme_stylebox_override("panel",panel_style())


static func atlas_texture(region: Rect2) -> AtlasTexture:
 var texture := AtlasTexture.new()
 texture.atlas = RETRO
 texture.region = region
 texture.filter_clip = true
 return texture

static func apply_hud_bar(bar: TextureProgressBar, power := false) -> void:
 bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 bar.texture_under = atlas_texture(Rect2(26,5,52,7))
 bar.texture_progress = atlas_texture(Rect2(26,36,52,7))
 bar.texture_over = null
 bar.tint_under = Color.WHITE
 bar.tint_progress = Color.WHITE
 bar.tint_over = Color.WHITE
 bar.nine_patch_stretch = true
 bar.stretch_margin_left = 3
 bar.stretch_margin_right = 3
 bar.stretch_margin_top = 1
 bar.stretch_margin_bottom = 1
 if power:
  var shader := Shader.new()
  shader.code = """shader_type canvas_item;
varying vec4 bar_tint;
void vertex(){bar_tint=COLOR;}
void fragment(){
 vec4 pixel=texture(TEXTURE,UV);
 if(pixel.r > pixel.g*1.5 && pixel.r>0.18){
  pixel.rgb=vec3(0.55,0.88,0.94)*pixel.r;
 }
 COLOR=pixel*bar_tint;
}"""
  var material := ShaderMaterial.new()
  material.shader = shader
  bar.material = material
