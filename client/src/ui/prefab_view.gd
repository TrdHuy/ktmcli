extends Control
# Dựng một bảng từ bố cục sinh bởi scripts/panel_layouts.py. File này không biết gì về từng bảng cụ thể.
#
#   var view := preload("prefab_view.gd").new()
#   if view.build(panels.get("role_info",{})):          false khi gói nội dung chưa có bảng này
#       add_child(view)
#       view.layout(get_viewport_rect().size)
#       view.write("Frame/Role Info/Role Name/Background/Name Text","Tên")
#
# Đường dẫn là tên các node trong prefab, bỏ node gốc. Node cùng tên với anh em đứng trước có đuôi #2, #3.

# Viền chữ theo material mặc định của TextMesh Pro trong bản Unity (underlay 0.45, màu nâu đỏ sẫm).
const RIM := Color(0.245,0,0)
const RIM_SIZE := 0.18
# Bố cục đo theo font hẹp của bản Unity. Font mặc định của Godot rộng hơn nên thu nhỏ lại cho vừa ô.
const SUBSTITUTE_SCALE := 0.82
const ALIGN := {"left":HORIZONTAL_ALIGNMENT_LEFT,"center":HORIZONTAL_ALIGNMENT_CENTER,"right":HORIZONTAL_ALIGNMENT_RIGHT,
	"fill":HORIZONTAL_ALIGNMENT_FILL,"top":VERTICAL_ALIGNMENT_TOP,"middle":VERTICAL_ALIGNMENT_CENTER,"bottom":VERTICAL_ALIGNMENT_BOTTOM}
const GROW := {"left":GROW_DIRECTION_END,"center":GROW_DIRECTION_BOTH,"right":GROW_DIRECTION_BEGIN,"fill":GROW_DIRECTION_END,
	"top":GROW_DIRECTION_END,"middle":GROW_DIRECTION_BOTH,"bottom":GROW_DIRECTION_BEGIN}

var canvas := Vector2.ZERO
var sheet:Texture2D
var face:Font
var sprites := {}
var specs := {}                                             # đường dẫn → dữ liệu gốc của node
var nodes := {}                                             # đường dẫn → Control
var buttons := {}                                           # đường dẫn → Button của node bấm được
var tints := {}                                             # đường dẫn → màu nhân thêm theo trạng thái nút
var white:Texture2D

func build(panel:Dictionary) -> bool:
	if not nodes.is_empty() or not panel.get("root") is Dictionary or not panel.get("sheet") is Texture2D:
		return false
	canvas = panel.canvas
	sheet = panel.sheet
	sprites = panel.sprites
	face = panel.get("font")
	var pixel := Image.create(1,1,false,Image.FORMAT_RGBA8)
	pixel.fill(Color.WHITE)
	white = ImageTexture.create_from_image(pixel)
	specs[""] = panel.root
	nodes[""] = self
	mouse_filter = MOUSE_FILTER_IGNORE
	size = canvas
	for child in panel.root.get("children",[]):
		grow(child,"",self,canvas,false)
	for path in specs:
		connect_states(path,specs[path])
	return true

# Khung tham chiếu luôn nằm trọn trong màn hình, phần dư chia đều qua các mốc neo của prefab.
func layout(view:Vector2):
	var factor := minf(view.x/canvas.x,view.y/canvas.y)
	scale = Vector2.ONE*factor
	position = Vector2.ZERO
	size = view/factor

# null khi prefab không có node này.
func at(path:String) -> Control:
	return nodes.get(path)

func press(path:String) -> Button:
	return buttons.get(path)

func sprite(key:String) -> Texture2D:
	var box = sprites.get(key)
	if not box:
		return null
	var result := AtlasTexture.new()
	result.atlas = sheet
	result.region = Rect2(box[0],box[1],box[2],box[3])
	result.filter_clip = true
	return result

func show_sprite(path:String,key:String):
	nodes[path].texture = sprite(key)

func write(path:String,value:String,tint=null):
	var text:Dictionary = specs[path].text
	var color:Color = tint if tint is Color else shade(text.color)
	if "upper" in text.get("style",[]):
		value = value.to_upper()
	var node:Control = nodes[path]
	if node is Label:
		node.text = value
		node.add_theme_color_override("font_color",color)
	else:
		spell(node,text,[[value,[color.r,color.g,color.b,color.a]]])

# Đặt một Control có sẵn phủ kín vùng của node, nằm trên các hình của node.
func seat(path:String,node:Control):
	nodes[path].add_child(node)
	node.scale = Vector2.ONE
	node.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

# Đổi công tắc theo dữ liệu, không phát sự kiện bấm.
func turn(path:String,on:bool):
	buttons[path].set_pressed_no_signal(on)
	flip(on,specs[path].toggle)

# Thanh máu, nội lực, thể lực: ratio từ 0 đến 1.
func fill(path:String,ratio:float):
	nodes[specs[path].slider.fill].set_anchor(SIDE_RIGHT,clampf(ratio,0,1),true)

# Mở một tab của UITabPanel tại path, đổi hình các nút tab như bản Unity.
func open_tab(path:String,index:int):
	var tabs:Array = specs[path].tabs
	for i in tabs.size():
		buttons[tabs[i].header].set_pressed_no_signal(i==index)
		show_sprite(tabs[i].header+"/"+specs[tabs[i].header].children[0].name,tabs[i].on if i==index else tabs[i].off)
		if nodes.has(tabs[i].content):
			nodes[tabs[i].content].visible = i==index

func grow(spec:Dictionary,above:String,parent:Control,extent:Vector2,inside:bool):
	var path:String = above+"/"+spec.name if above else spec.name
	var node := visual(spec)
	specs[path] = spec
	nodes[path] = node
	node.name = str(spec.name).validate_node_name()
	node.visible = not spec.get("hidden",false)
	node.clip_contents = spec.get("clip",false)
	parent.add_child(node)
	var anchor:Array = spec.get("anchor",[0,0,0,0])
	var rect := Rect2(spec.rect[0],spec.rect[1],spec.rect[2],spec.rect[3])
	var edges := [rect.position.x,rect.position.y,rect.end.x,rect.end.y]
	for side in [SIDE_RIGHT,SIDE_BOTTOM,SIDE_LEFT,SIDE_TOP]:       # mốc trái không được vượt mốc phải
		node.set_anchor(side,anchor[side],false,false)
		node.set_offset(side,edges[side]-anchor[side]*extent[side%2])
	var active := spec.has("button") or spec.has("toggle")
	# Hình trong một nút nhường chạm cho nút đó. Hình còn lại chặn chạm xuống phía dưới như Image của Unity.
	node.mouse_filter = MOUSE_FILTER_STOP if spec.has("image") and not (active or inside or spec.get("through",false)) else MOUSE_FILTER_IGNORE
	if active:
		var button := Button.new()
		button.flat = true
		button.toggle_mode = spec.has("toggle")
		for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
			button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		button.disabled = spec.get("button",spec.get("toggle")).get("disabled",false)
		node.add_child(button)
		button.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		buttons[path] = button
	for child in spec.get("children",[]):
		grow(child,path,node,rect.size,inside or active)

func visual(spec:Dictionary) -> Control:
	if spec.has("text"):
		return words(spec.text)
	if not spec.has("image") and not spec.has("raw"):
		return Control.new()
	var picture:Dictionary = spec.get("image",spec.get("raw"))
	var key:String = picture.get("sprite","")
	var node:Control
	if picture.get("sliced",false) and sprites.get(key,[]).size()==8:
		node = NinePatchRect.new()
		for side in 4:
			node.set_patch_margin(side,int(sprites[key][4+side]))
	else:
		node = TextureRect.new()
		node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		node.stretch_mode = TextureRect.STRETCH_SCALE
	# Image không có sprite là một ô màu đặc, RawImage thì chờ bên gọi gán hình.
	node.texture = sprite(key) if key else (white if spec.has("image") else null)
	node.self_modulate = shade(picture.color)
	return node

func words(text:Dictionary) -> Control:
	var style:Array = text.get("style",[])
	var rich := text.has("runs") or "underline" in style or "italic" in style
	var node:Control = RichTextLabel.new() if rich else Label.new()
	var letters := face
	if "bold" in style:
		letters = FontVariation.new()
		letters.base_font = face
		letters.variation_embolden = 0.6
	var letter_size := roundi(text.size*(1.0 if face else SUBSTITUTE_SCALE))
	node.add_theme_font_size_override("normal_font_size" if rich else "font_size",letter_size)
	if letters:
		node.add_theme_font_override("normal_font" if rich else "font",letters)
	node.add_theme_color_override("default_color" if rich else "font_color",shade(text.color))
	node.add_theme_color_override("font_outline_color",RIM)
	node.add_theme_constant_override("outline_size",roundi(letter_size*RIM_SIZE))
	node.horizontal_alignment = ALIGN[text.align[0]]
	node.vertical_alignment = ALIGN[text.align[1]]
	# Chữ dài hơn ô thì tràn ra theo hướng căn lề, không đẩy lệch điểm neo.
	node.grow_horizontal = GROW[text.align[0]]
	node.grow_vertical = GROW[text.align[1]]
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if text.wrap else TextServer.AUTOWRAP_OFF
	if rich:
		node.scroll_active = false
		node.fit_content = text.overflow=="show"
		spell(node,text,text.get("runs",[[text.value,text.color]]))
	else:
		node.clip_text = text.overflow=="clip"
		if text.overflow=="ellipsis":
			node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		node.text = text.value
	return node

func spell(node:RichTextLabel,text:Dictionary,runs:Array):
	var style:Array = text.get("style",[])
	node.clear()
	if "underline" in style:
		node.push_underline()
	if "italic" in style:
		node.push_italics()
	for run in runs:
		node.push_color(shade(run[1]))
		node.add_text(run[0])
		node.pop()

func connect_states(path:String,spec:Dictionary):
	if spec.has("slider"):
		fill(path,spec.slider.value)
	if spec.has("tabs"):
		for i in spec.tabs.size():
			buttons[spec.tabs[i].header].pressed.connect(open_tab.bind(path,i))
		open_tab(path,0)
	if not buttons.has(path):
		return
	var button:Button = buttons[path]
	var state:Dictionary = spec.get("button",spec.get("toggle"))
	if state.has("tint"):
		button.button_down.connect(dye.bind(state.tint,"pressed"))
		button.button_up.connect(dye.bind(state.tint,"normal"))
		dye(state.tint,"disabled" if button.disabled else "normal")
	if spec.has("toggle"):
		button.toggled.connect(flip.bind(state))
		button.set_pressed_no_signal(state.on)
		flip(state.on,state)

func flip(on:bool,state:Dictionary):
	if state.has("swap"):
		show_sprite(state.swap.target,state.swap.on if on else state.swap.off)
	if state.has("mark"):
		nodes[state.mark].visible = on

func dye(tint:Dictionary,state:String):
	var spec:Dictionary = specs[tint.target]
	var own := Color.WHITE if spec.has("text") else shade(spec.get("image",spec.get("raw")).color)
	nodes[tint.target].self_modulate = own*shade(tint[state])

static func shade(value:Array) -> Color:
	return Color(value[0],value[1],value[2],value[3])
