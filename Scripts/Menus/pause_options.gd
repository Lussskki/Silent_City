extends Control

const PurchasedUI = preload("res://Scripts/Menus/purchased_ui_theme.gd")
const GraphicsMenu = preload("res://Scripts/Menus/settings/graphics_menu.gd")
const BrightnessMenu = preload("res://Scripts/Menus/brightness/brightness_menu.gd")

var hud: CanvasLayer
var pages: Control
var options_page: VBoxContainer
var graphics_menu: Node
var brightness_menu: Node

func setup(owner_hud: CanvasLayer) -> void:
 hud=owner_hud
 process_mode=Node.PROCESS_MODE_ALWAYS
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 offset_left=18
 offset_right=-18
 offset_top=16
 offset_bottom=-16
 pages=Control.new()
 pages.name="Pages"
 pages.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 add_child(pages)
 options_page=VBoxContainer.new()
 options_page.name="Options"
 options_page.alignment=BoxContainer.ALIGNMENT_CENTER
 options_page.add_theme_constant_override("separation",10)
 options_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 pages.add_child(options_page)
 var title:=Label.new()
 title.text="Options"
 title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 title.custom_minimum_size=Vector2(330,60)
 title.add_theme_font_size_override("font_size",32)
 title.add_theme_color_override("font_color",Color(1.0,0.91,0.8))
 options_page.add_child(title)
 _add_button("Audio",hud._open_pause_audio)
 _add_button("Graphics",_open_graphics)
 _add_button("Brightness",_open_brightness)
 _add_button("Back",hud._show_pause_root)
 visible=false

func _add_button(caption: String,callback: Callable) -> void:
 var button:=Button.new()
 button.name=caption+"Button"
 button.text=caption
 button.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
 PurchasedUI.apply_button(button,Vector2(330,46))
 options_page.add_child(button)
 button.pressed.connect(callback)

func open() -> void:
 hud.get_node("PauseMenu/Box").visible=false
 hud.pause_options_submenu_open=true
 hud.pause_audio_submenu_open=false
 hud.pause_save_submenu_open=false
 visible=true
 _show_page(options_page)

func close() -> void:
 visible=false
 hud.pause_options_submenu_open=false
 hud.get_node("PauseMenu/Box").visible=true

func back() -> void:
 if options_page.visible:
  hud._show_pause_root()
 else:
  _show_page(options_page)

func buttons() -> Array[Button]:
 var result: Array[Button]=[]
 for node in find_children("*","Button",true,false):
  result.append(node as Button)
 return result

func _services() -> Dictionary:
 return {"show_page":Callable(self,"_show_page"),"translate":Callable(self,"_text"),"apply_button_sprite":Callable(self,"_style_button")}

func _open_graphics() -> void:
 if graphics_menu==null:
  graphics_menu=GraphicsMenu.new()
  graphics_menu.embedded_layout=true
  graphics_menu.name="GraphicsMenu"
  add_child(graphics_menu)
  graphics_menu.setup_runtime(_services())
 graphics_menu.open(pages,options_page)

func _open_brightness() -> void:
 if brightness_menu==null:
  brightness_menu=BrightnessMenu.new()
  brightness_menu.name="BrightnessMenu"
  add_child(brightness_menu)
  brightness_menu.setup_runtime(_services())
 brightness_menu.open(pages,options_page)

func _show_page(page: Control) -> void:
 for child in pages.get_children():
  if child is Control:
   child.visible=child==page
 page.offset_top=0
 page.offset_bottom=0
 for node in page.get_children():
  if node is Label:
   node.add_theme_color_override("font_color",Color(1.0,0.91,0.8))
 hud._setup_pause_controller_focus()
 for button in buttons():
  if button.is_visible_in_tree() and not button.disabled:
   hud._set_pause_focus.call_deferred(button)
   break

func _style_button(button: Button,_path: String,minimum_size: Vector2) -> void:
 PurchasedUI.apply_button(button,Vector2(minf(minimum_size.x,330),minf(minimum_size.y,42)))
 button.add_theme_font_size_override("font_size",20)

func _text(key: String) -> String:
 var text: Dictionary={"graphics":"Graphics","brightness":"Brightness","fullscreen":"Fullscreen","vsync":"VSync","resolution":"Resolution","fps_limit":"FPS Limit","apply":"Apply","back":"Back","on":"On","off":"Off","unlimited":"Unlimited","renderer":"Renderer"}
 return String(text.get(key,key.replace("_"," ").capitalize()))
