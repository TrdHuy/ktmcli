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
#
# Danh sách cuộn: dòng mẫu là một node ẩn nằm trong phần cuộn. Mỗi lần gọi add() ra một bản sao có đường dẫn riêng.
#   view.clear(LIST)
#   var row := view.add(LIST+"/Item - Prefab")
#   view.write(row+"/Name Text","Tên dài thì xuống dòng, dòng tự cao lên và đẩy các dòng sau xuống")
#
# Node có "hold" (panel_layouts.py) là phần bên gọi tự vẽ: chỉ dựng khung rỗng đúng chỗ, số đo và hình của các node bên
# trong tra ở specs.

const Fit = preload("fit_text.gd")
const Markup = preload("markup.gd")
# Viền chữ theo material mặc định của TextMesh Pro trong bản Unity (underlay 0.45, màu nâu đỏ sẫm).
const RIM := Color(0.245,0,0)
const RIM_SIZE := 0.18
# Bố cục đo theo font hẹp của bản Unity. Font mặc định của Godot rộng hơn nên thu nhỏ lại cho vừa ô.
const SUBSTITUTE_SCALE := 0.82
# Chữ ghi lúc chạy mà dài hơn ô thì thu nhỏ dần, không nhỏ quá mức này.
const SMALLEST := 0.6
const SMALLEST_ROW := 0.45                                     # một hàng không xuống dòng được nên phải thu nhỏ hơn
const WRAP_SLACK := 3.0
# Căn đều như Unity: dòng cuối của đoạn, kể cả đoạn chỉ có một dòng, không bị kéo giãn.
const JUSTIFY := TextServer.JUSTIFICATION_KASHIDA|TextServer.JUSTIFICATION_WORD_BOUND|TextServer.JUSTIFICATION_SKIP_LAST_LINE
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
var scrolls := {}                                           # đường dẫn khung nhìn hoặc phần cuộn → dữ liệu ScrollRect
var rows := {}                                              # đường dẫn phần cuộn → đường dẫn các dòng đã thêm
var texts := {}                                             # đường dẫn dòng → đường dẫn các chữ trong dòng
var groups := {}                                            # đường dẫn ToggleGroup → ButtonGroup
var fresh := []                                             # node vừa dựng, chưa nối trạng thái
var added := 0
# Bộ Thủy Mặc (kit.gd), gán trước build(). null thì vẽ bằng hình trong prefab.
var kit = null
var skins := {}                                             # tên hình hoặc đường dẫn node → món thay, xem wear()
var inks := {}                                              # đường dẫn chữ nằm trên nền tối → màu chữ
var captions := {}                                          # node → nhãn dựng thêm cho hình cũ có chữ in sẵn
const KIT_LETTERS := 1.2                                    # font của bộ nét nhỏ hơn font của prefab cùng cỡ, chữ nội dung vẽ to hơn
const KIT_HEADING := 36.0                                   # từ cỡ này là tiêu đề, giữ nguyên
var mixed := []                                             # đường dẫn các chữ sẽ được ghi nhiều màu

func build(panel:Dictionary) -> bool:
	if not nodes.is_empty() or not panel.get("root") is Dictionary or not panel.get("sheet") is Texture2D:
		return false
	canvas = panel.canvas
	sheet = panel.sheet
	sprites = panel.sprites
	face = kit.font(kit.TEXT) if kit else panel.get("font")
	var pixel := Image.create(1,1,false,Image.FORMAT_RGBA8)
	pixel.fill(Color.WHITE)
	white = ImageTexture.create_from_image(pixel)
	specs[""] = panel.root
	nodes[""] = self
	mouse_filter = MOUSE_FILTER_IGNORE
	size = canvas
	for child in panel.root.get("children",[]):
		grow(child,"",self,canvas,false)
	settle()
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

# Lót một khung ngay dưới node, thứ tự các node khác giữ nguyên nên chạm vẫn vào đúng chỗ cũ.
func lay(path:String,sheet:Control):
	var above := at(path)
	var parent := at(path.get_base_dir())
	parent.add_child(sheet)
	parent.move_child(sheet,above.get_index())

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

# Hình của bảng làm nền cho nút hoặc khung, co giãn theo viền 9-slice. null khi gói không có hình này.
func box(key:String) -> StyleBox:
	if not sprites.has(key):
		return null
	var result := StyleBoxTexture.new()
	result.texture = sprite(key)
	var frame:Array = sprites[key]
	for side in 4:
		result.set_texture_margin(side,frame[4+side] if frame.size()==8 else 0)
		result.set_content_margin(side,0)
	return result

func show_sprite(path:String,key:String):
	if nodes[path] is Panel:
		wear(nodes[path],skin_of(path,key))
	else:
		nodes[path].texture = sprite(key)

# Món thay cho một hình của prefab, null khi giữ hình cũ.
func skin_of(path:String,key:String):
	return skins.get(origin(path),skins.get(key)) if kit else null

# Vẽ món thay: piece là món, ratio, spread và whole như ink_box.gd, alpha là độ mờ, text và tint là chữ hình cũ in sẵn.
# frame và full là ruột của một thanh trong khung đó. Rỗng thì không vẽ gì.
func wear(node:Panel,skin:Dictionary):
	kit.Motion.mark(node,skin.get("piece",""))
	var look:StyleBox = kit.box(skin.piece,skin.get("ratio",0.0)) if skin else StyleBoxEmpty.new()
	if skin.has("frame"):
		look = kit.filling(skin.piece,skin.full,false,skin.frame)
	if skin.has("spread"):
		look.spread = skin.spread
	if skin.has("whole"):
		look.whole = true
	node.modulate.a = skin.get("alpha",1.0)
	node.add_theme_stylebox_override("panel",look)
	if skin.has("text"):
		var caption:Label = captions.get(node)
		if not caption:
			caption = Label.new()
			captions[node] = caption
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			caption.add_theme_constant_override("line_spacing",-12)
			node.add_child(caption)
			caption.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		caption.text = skin.text
		kit.write(caption,kit.TITLE,skin.get("size",32),skin.get("tint",kit.CREAM))

# Màu chữ trên giấy: màu nhạt thành màu mực, màu đậm giữ sắc. Chữ trên nền tối lấy ở inks, null là giữ màu gốc.
func tone(path:String,color:Color) -> Color:
	if not kit:
		return color
	var own = inks.get(origin(path),kit.tone(color))
	return own if own is Color else color

func rim(path:String,points:int) -> int:
	return 0 if kit and not inks.has(origin(path)) else roundi(points*RIM_SIZE)

# Chữ nhiều màu: [[chữ, màu], ...], thêm true ở cuối để gạch ngang. Node phải có trong mixed trước khi dựng, hoặc đã có nhiều màu trong prefab.
func write_runs(path:String,runs:Array):
	spell(nodes[path],specs[path].text,runs.map(func(run): return [run[0],[run[1].r,run[1].g,run[1].b,run[1].a]]+run.slice(2)),path)

func write(path:String,value:String,tint=null):
	var text:Dictionary = specs[path].text
	var color := tone(path,tint if tint is Color else shade(text.color))
	if "upper" in text.get("style",[]):
		value = value.to_upper()
	var node:Control = nodes[path]
	if node is Label:
		node.text = value
		node.add_theme_color_override("font_color",color)
		squeeze(path)
	else:
		spell(node,text,[[value,[color.r,color.g,color.b,color.a]]],path)

# Chữ nằm trong một ô cố định: dài quá thì thu nhỏ cho vừa cả chiều cao. node là chữ đã được lend() vào ô.
func fit(path:String,node:Control=nodes[path],smallest:=SMALLEST):
	var text:Dictionary = specs[path].text
	var rich := node is RichTextLabel
	var font := node.get_theme_font("normal_font" if rich else "font")
	var normal := letter_size(text)
	var room := Vector2(specs[path].rect[2]-WRAP_SLACK-Fit.overhang(font,normal),maxf(specs[path].rect[3],font.get_height(normal)))
	var words:String = node.get_parsed_text() if rich else node.text
	var points := normal
	while points>ceili(normal*smallest) and font.get_multiline_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,room.x,points).y>room.y:
		points -= 1
	# Ô thấp hơn một dòng mà bật xuống dòng thì Godot ẩn luôn cả dòng đó, nên chữ vừa một dòng thì tắt đi.
	var tall := font.get_multiline_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,room.x,points).y>font.get_height(points)*1.5
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if tall else TextServer.AUTOWRAP_OFF
	for key in Markup.SIZES if rich else ["font_size"]:
		node.add_theme_font_size_override(key,points)
	node.add_theme_constant_override("outline_size",rim(path,points))

# Đặt một chữ có định dạng của bên gọi vào chỗ một node chữ, theo phông, màu và căn lề của node đó.
func lend(path:String,node:RichTextLabel):
	write(path,"")
	seat(path,node)
	dress(path,node)
	fit(path,node)

# Cho một chữ của bên gọi dáng của node chữ này, kể cả node nằm trong phần "hold".
func dress(path:String,node:Control):
	var text:Dictionary = specs[path].text
	var rich := node is RichTextLabel
	for style in [["normal_font",[]],["italics_font",[]],["bold_font",["bold"]],["bold_italics_font",["bold"]]] if rich else [["font",text.get("style",[])]]:
		if font_of(style[1],path):
			node.add_theme_font_override(style[0],font_of(style[1],path))
	for key in Markup.SIZES if rich else ["font_size"]:
		node.add_theme_font_size_override(key,letter_size(text))
	node.add_theme_color_override("default_color" if rich else "font_color",tone(path,shade(text.color)))
	node.add_theme_color_override("font_outline_color",RIM)
	node.add_theme_constant_override("outline_size",rim(path,letter_size(text)))
	node.horizontal_alignment = ALIGN[text.align[0]]
	node.justification_flags = JUSTIFY
	node.vertical_alignment = ALIGN[text.align[1]]
	if kit:
		kit.tail(node,letter_size(text))
	node.show()

# Chỗ của node above+part, tính từ góc của above. Dùng được cho cả node trong phần "hold", part có thể đi lên bằng "..".
func spot_of(above:String,part:String) -> Rect2:
	var path := (above+part).simplify_path()
	return Rect2(corner(path)-corner(above),Vector2(specs[path].rect[2],specs[path].rect[3]))

func corner(path:String) -> Vector2:
	return Vector2(specs[path].rect[0],specs[path].rect[1])+corner(path.get_base_dir()) if path else Vector2.ZERO

# Xếp các Control của bên gọi vào chỗ của prefab: parts là [[phần đường dẫn sau above, Control], ...]. Cha của Control phải
# nằm đúng góc của above. Chữ nhận luôn kiểu chữ, hàng và cột nhận khoảng cách.
func arrange(above:String,parts:Array):
	for part in parts:
		var node:Control = part[1]
		var path:String = (above+part[0]).simplify_path()
		var spot := spot_of(above,part[0])
		if node is BoxContainer:
			node.add_theme_constant_override("separation",roundi(specs[path].flow.gap))
		node.custom_minimum_size = spot.size
		node.position = spot.position
		node.size = spot.size
		if specs[path].has("text"):
			var seen := node.visible
			dress(path,node)
			node.visible = seen

# Đặt một Control có sẵn phủ kín vùng của node, nằm trên các hình của node.
func seat(path:String,node:Control):
	if node.get_index(true)>=0:                              # đang nằm trong bảng cũ
		node.reparent(nodes[path],false)
	else:
		nodes[path].add_child(node)
	node.scale = Vector2.ONE
	node.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

# Đặt ô nhập có sẵn vào ô của prefab, chữ và gợi ý theo kiểu của prefab.
func seat_input(path:String,input:LineEdit,align:=HORIZONTAL_ALIGNMENT_CENTER):
	seat(path,input)
	var text:Dictionary = specs[path+"/Text"].text
	var hint:Dictionary = specs[path+"/Placeholder"].text
	for part in ["/Text","/Placeholder"]:                     # chữ mẫu của prefab, LineEdit tự vẽ thay
		at(path+part).hide()
	if face:
		input.add_theme_font_override("font",face)
	input.add_theme_font_size_override("font_size",letter_size(text))
	for key in ["font_color","caret_color"]:
		input.add_theme_color_override(key,tone(path+"/Text",shade(text.color)))
	input.add_theme_color_override("font_placeholder_color",Color(tone(path+"/Placeholder",shade(hint.color)),hint.color[3]))
	input.alignment = align
	input.placeholder_text = hint.value
	# Ô cao ghi chữ sát mép trên như Unity; cả ô vẫn bấm được.
	var blank := StyleBoxEmpty.new()
	if kit:                                                  # dòng của font này cao hơn ô: nới đều trên dưới, ô nhập tự cắt chữ
		at(path).clip_contents = false
		input.grow_vertical = GROW_DIRECTION_BOTH
	if hint.align[1]=="top":
		blank.content_margin_bottom = maxf(0,specs[path].rect[3]-input.get_theme_font("font").get_height(letter_size(text)))
	for state in ["normal","focus","read_only"]:
		input.add_theme_stylebox_override(state,blank)

# Đổi công tắc theo dữ liệu, không phát sự kiện bấm.
func turn(path:String,on:bool):
	buttons[path].set_pressed_no_signal(on)
	flip(on,specs[path].toggle)

# Bật hoặc khóa một nút, đổi màu như Selectable của Unity.
func enable(path:String,on:bool):
	buttons[path].disabled = not on
	rest(path)

# Thêm một dòng vào danh sách bằng cách nhân bản node mẫu, trả về đường dẫn của bản sao.
func add(template:String) -> String:
	added += 1
	var list := template.get_base_dir()
	var row := "%s@%d"%[template,added]
	var spec:Dictionary = moved(specs[template],template,row)
	spec.name = row.get_file()
	spec.erase("hidden")
	grow(spec,list,nodes[list],nodes[list].size,false)
	texts[row] = fresh.filter(func(path): return specs[path].has("text"))
	for path in texts[row]:
		if nodes[path] is Label:
			nodes[path].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nodes[path].clip_text = false
		if path.get_base_dir()==row:                         # chữ cao theo dòng, không tràn lên dòng trước
			var box:Array = specs[path].rect
			nodes[path].set_anchor_and_offset(SIDE_BOTTOM,1,box[1]+box[3]-specs[row].rect[3])
			nodes[path].set_anchor_and_offset(SIDE_TOP,0,box[1])
		nodes[path].minimum_size_changed.connect(raise.bind(row))
	settle()
	raise(row)
	rows[list] = rows.get(list,[])+[row]
	return row

# Bỏ mọi dòng đã thêm vào một danh sách. Vị trí cuộn giữ nguyên nếu thêm lại đủ dòng ngay sau đó.
func clear(list:String):
	var gone := {}
	for row in rows.get(list,[]):
		gone[row] = true
		texts.erase(row)
		nodes[list].remove_child(nodes[row])
		nodes[row].queue_free()
	rows.erase(list)
	if gone:                                                 # danh sách có thể dài hàng trăm dòng nên chỉ duyệt một lượt
		forget(list,gone)

# Quên mọi node thuộc các con vừa bỏ của một node.
func forget(above:String,gone:Dictionary):
	var lead := above+"/" if above else ""
	for known in [buttons,specs,nodes]:
		for path in known.keys():
			if path.begins_with(lead) and gone.has(lead+path.substr(lead.length()).get_slice("/",0)):
				if is_same(known,buttons):
					buttons[path].button_group = null        # nút sắp bỏ không còn nhận lệnh tắt từ nhóm
				known.erase(path)

# Bỏ một bản sao khỏi khung chứa nó.
func discard(copy:String,parent:Control):
	parent.remove_child(nodes[copy])
	nodes[copy].queue_free()
	forget(copy.get_base_dir(),{copy:true})

# Dựng một bản sao của mẫu nằm trong phần "hold" vào khung do bên gọi tạo. Trả về đường dẫn của bản sao.
func stamp(template:String,parent:Control) -> String:
	added += 1
	var copy := "%s@%d"%[template,added]
	var spec:Dictionary = moved(specs[template],template,copy)
	var extent := Vector2(spec.rect[2],spec.rect[3])
	spec.name = copy.get_file()
	spec.rect = [0,0,extent.x,extent.y]
	spec.erase("hidden")
	spec.erase("anchor")
	grow(spec,template.get_base_dir(),parent,extent,true)
	nodes[copy].custom_minimum_size = extent
	settle()
	return copy

# Đường dẫn của mẫu mà node này được sao ra.
static func origin(path:String) -> String:
	return "/".join(Array(path.split("/")).map(func(name): return name.get_slice("@",0)))

# Xếp lại một hàng hoặc cột sau khi đổi chữ, như LayoutGroup căn giữa bên trái của Unity: chữ tự xuống dòng, phần sau dời
# theo. Cột dài hơn chỗ dành sẵn thì lấn lên khoảng trống phía trên (headroom), vẫn thiếu mới thu nhỏ chữ, không bỏ chữ nào.
func stack(path:String,headroom:=0.0):
	var spec:Dictionary = specs[path]
	var axis := 0 if spec.flow.kind=="row" else 1
	var parts:Array = spec.children.map(func(child): return path+"/"+child.name).filter(func(part): return nodes[part].visible)
	var room:float = spec.rect[2+axis]-spec.flow.gap*(parts.size()-1)
	var shrink := 1.0
	var sizes := parts.map(func(part): return extent_of(part,axis,shrink))
	var above := clampf(sizes.reduce(func(sum,value): return sum+value,0.0)-room,0,headroom)
	room += above
	while shrink>(SMALLEST if axis==1 else SMALLEST_ROW) and sizes.reduce(func(sum,value): return sum+value,0.0)>room:
		shrink -= 0.05
		sizes = parts.map(func(part): return extent_of(part,axis,shrink))
	var at_now:float = 0.0 if axis==0 else maxf(0,(room-sizes.reduce(func(sum,value): return sum+value,0.0))/2)-above
	for i in parts.size():
		var node:Control = nodes[parts[i]]
		node.set_anchors_preset(PRESET_TOP_LEFT)
		node.position[axis] = at_now
		node.size[axis] = sizes[i]
		at_now += sizes[i]+spec.flow.gap

func extent_of(part:String,axis:int,shrink:float) -> float:
	var spec:Dictionary = specs[part]
	if not spec.has("text"):
		return spec.rect[2+axis]
	var node:Control = nodes[part]
	var rich := node is RichTextLabel
	var font := node.get_theme_font("normal_font" if rich else "font")
	var points := roundi(letter_size(spec.text)*shrink)
	node.add_theme_font_size_override("normal_font_size" if rich else "font_size",points)
	var words:String = node.get_parsed_text() if rich else node.text
	if axis==0:
		return ceilf(font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x+Fit.overhang(font,points))+2
	# Label ngắt dòng sớm hơn phép đo một chút khi chữ vừa khít, nên đo hẹp hơn để không sót dòng cuối.
	return font.get_multiline_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,spec.rect[2]-WRAP_SLACK-Fit.overhang(font,points),points).y

# Khung cuộn chứa danh sách này.
func scroller(list:String) -> ScrollContainer:
	return nodes[scrolls[list].viewport]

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
	var held:bool = spec.get("hold",false)
	if spec.has("scroll") and not held:
		scrolls[spec.scroll.viewport] = spec.scroll
		scrolls[spec.scroll.content] = spec.scroll
	var node := scroll_part(path,spec) if scrolls.has(path) else (Control.new() if held else visual(spec,path))
	specs[path] = spec
	nodes[path] = node
	fresh.append(path)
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
	var listed:bool = scrolls.has(above) and scrolls[above].content==above
	if listed:                                               # dòng của danh sách: phần cuộn tự xếp chỗ
		node.custom_minimum_size.y = rect.size.y
	inside = inside or listed
	if held:
		node.mouse_filter = MOUSE_FILTER_IGNORE
		keep(spec,path)
		return
	var active := spec.has("button") or spec.has("toggle")
	# Hình trong một nút nhường chạm cho nút đó. Hình còn lại chặn chạm xuống phía dưới như Image của Unity.
	node.mouse_filter = MOUSE_FILTER_STOP if spec.has("image") and not (active or inside or spec.get("through",false)) else MOUSE_FILTER_IGNORE
	if node is ScrollContainer:
		node.mouse_filter = MOUSE_FILTER_STOP                # nhận kéo ở cả khoảng trống giữa các dòng
	if active:
		var button := Button.new()
		button.flat = true
		button.toggle_mode = spec.has("toggle")
		for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
			button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		button.disabled = spec.get("button",spec.get("toggle")).get("disabled",false)
		if inside:
			button.mouse_filter = MOUSE_FILTER_PASS          # kéo bắt đầu từ nút vẫn cuộn được danh sách
		var group:String = spec.get("toggle",{}).get("group","")
		if group:
			if not groups.has(group):
				groups[group] = ButtonGroup.new()
			button.button_group = groups[group]
		button.set_meta("picture",node)
		node.add_child(button)
		button.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		buttons[path] = button
	for child in spec.get("children",[]):
		grow(child,path,node,rect.size,inside or active)

func keep(spec:Dictionary,path:String):
	specs[path] = spec
	for child in spec.get("children",[]):
		keep(child,path+"/"+child.name)

# Khung nhìn và phần cuộn của một ScrollRect. unity_prefab.py chỉ cho qua danh sách xếp dọc, không lề.
func scroll_part(path:String,spec:Dictionary) -> Control:
	if path==scrolls[path].content:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation",roundi(spec.get("flow",{}).get("gap",0)))
		return column
	var frame := ScrollContainer.new()
	frame.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	frame.scroll_deadzone = 8
	return frame

# Bản sao của dữ liệu một node, các đường dẫn trỏ vào chính nó đổi theo tên mới.
static func moved(value,from:String,to:String):
	if value is Dictionary:
		var result := {}
		for key in value:
			result[key] = moved(value[key],from,to)
		return result
	if value is Array:
		return value.map(func(item): return moved(item,from,to))
	if value is String and (value==from or value.begins_with(from+"/")):
		return to+value.substr(from.length())
	return value

# Dòng cao thêm đúng phần chữ vượt ô, để dòng sau không đè lên.
func raise(row:String):
	if not nodes.has(row):
		return
	var extra := 0.0
	for path in texts.get(row,[]):
		if nodes[path].visible:
			var room:float = specs[path].rect[3]
			if kit:                                          # một dòng của font này cao hơn ô nhưng vẫn nằm trong dòng danh sách
				room = maxf(room,kit.font(kit.TEXT).get_height(letter_size(specs[path].text)))
			extra = maxf(extra,nodes[path].get_combined_minimum_size().y-room)
	nodes[row].custom_minimum_size.y = specs[row].rect[3]+extra

func visual(spec:Dictionary,path:String) -> Control:
	if spec.has("text"):
		return words(spec.text,path)
	var skin = skin_of(path,spec.get("image",{}).get("sprite",""))
	if skin!=null and (not spec.has("image") or spec.image.color[3]>0):    # hình trong suốt chỉ là vùng bấm
		var drawn := Panel.new()
		wear(drawn,skin)
		return drawn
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

func words(text:Dictionary,path:String) -> Control:
	var style:Array = text.get("style",[])
	var rich := origin(path) in mixed or text.has("runs") or "underline" in style or "italic" in style
	var node:Control = RichTextLabel.new() if rich else Label.new()
	var letters := font_of(style,path)
	var letter_size := letter_size(text)
	node.add_theme_font_size_override("normal_font_size" if rich else "font_size",letter_size)
	if letters:
		node.add_theme_font_override("normal_font" if rich else "font",letters)
	node.add_theme_color_override("default_color" if rich else "font_color",tone(path,shade(text.color)))
	node.add_theme_color_override("font_outline_color",RIM)
	node.add_theme_constant_override("outline_size",rim(path,letter_size))
	node.horizontal_alignment = ALIGN[text.align[0]]
	node.justification_flags = JUSTIFY
	node.vertical_alignment = ALIGN[text.align[1]]
	# Chữ dài hơn ô thì tràn ra theo hướng căn lề, không đẩy lệch điểm neo.
	node.grow_horizontal = GROW[text.align[0]]
	node.grow_vertical = GROW[text.align[1]]
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if text.wrap else TextServer.AUTOWRAP_OFF
	if kit:
		kit.tail(node,letter_size)
	if rich:
		node.scroll_active = false
		node.fit_content = text.overflow=="show"
		spell(node,text,text.get("runs",[[text.value,text.color]]),path)
	else:
		if kit:                                              # dòng của font này đã cao, thêm nữa thì mất dòng cuối
			node.add_theme_constant_override("line_spacing",0)
		node.clip_text = text.overflow=="clip"
		if text.overflow=="ellipsis":
			node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		node.text = text.value
	return node

# null khi gói không kèm font, lúc đó dùng font mặc định.
# path là node của chữ: chữ trên nút và tab dùng font của nút, chữ có viền tối nằm trên hình thì dùng nét đậm hơn.
func font_of(style:Array,path:="") -> Font:
	if kit and path and on_button(path):
		return kit.font(kit.TITLE)
	if not "bold" in style:
		return kit.font(kit.BRIGHT) if kit and path and rim(path,100)>0 else face
	return kit.heavy(kit.TEXT) if kit else Fit.embolden(face)

# Chữ nằm trong một nút hay tab. Dòng của danh sách cũng bấm được nhưng nền là món khác, nên vẫn là nội dung.
func on_button(path:String) -> bool:
	var above := origin(path).get_base_dir()
	while above and not (specs.has(above) and (specs[above].has("button") or specs[above].has("toggle"))):
		above = above.get_base_dir()
	return above!="" and plated(above,specs[above])

func plated(path:String,spec:Dictionary) -> bool:
	var skin = skin_of(path,spec.get("image",{}).get("sprite",""))
	if skin and ["chung/nut_","chung/tab_"].any(func(start): return skin.get("piece","").begins_with(start)):
		return true
	return spec.get("children",[]).any(func(child): return not (child.has("button") or child.has("toggle")) and plated(path+"/"+child.name,child))

func letter_size(text:Dictionary) -> int:
	return roundi(text.size*((KIT_LETTERS if text.size<KIT_HEADING else 1.0) if kit else (1.0 if face else SUBSTITUTE_SCALE)))

# Thu nhỏ chữ vừa ghi cho vừa ô. Chữ trong danh sách được xuống dòng, vì dòng tự cao lên.
func squeeze(path:String):
	var node:Label = nodes[path]
	var text:Dictionary = specs[path].text
	var font := node.get_theme_font("font")
	var normal := letter_size(text)
	var tall:bool = scrolls.keys().any(func(list): return path.begins_with(list+"/"))
	var room := Vector2(specs[path].rect[2]-Fit.overhang(font,normal),maxf(specs[path].rect[3],font.get_height(normal)))
	var size_now := normal
	while size_now>ceili(normal*SMALLEST):
		var need := font.get_multiline_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,room.x if text.wrap or tall else -1.0,size_now)
		if need.x<=room.x+0.5 and (tall or need.y<=room.y+0.5):
			break
		size_now -= 1
	node.add_theme_font_size_override("font_size",size_now)
	node.add_theme_constant_override("outline_size",rim(path,size_now))

func spell(node:RichTextLabel,text:Dictionary,runs:Array,path:String):
	var style:Array = text.get("style",[])
	node.clear()
	if "underline" in style:
		node.push_underline()
	if "italic" in style:
		node.push_italics()
	for run in runs:
		node.push_color(tone(path,shade(run[1])))
		if run.size()>2:
			node.push_strikethrough()
		node.add_text(run[0])
		if run.size()>2:
			node.pop()
		node.pop()

func settle():
	for path in fresh:
		if kit and specs[path].has("text"):                  # chữ có sẵn của prefab cũng phải vừa ô với font của bộ
			if nodes[path] is Label:
				squeeze(path)
			else:
				fit(path)
		connect_states(path,specs[path])
	fresh = []

func connect_states(path:String,spec:Dictionary):
	if spec.has("slider"):
		fill(path,spec.slider.value)
	if spec.has("tabs") and spec.tabs.all(func(tab): return buttons.has(tab.header)):   # thiếu nút tab thì complete() của bảng loại gói
		for i in spec.tabs.size():
			buttons[spec.tabs[i].header].pressed.connect(open_tab.bind(path,i))
		open_tab(path,0)
	if not buttons.has(path):
		return
	var button:Button = buttons[path]
	var state:Dictionary = spec.get("button",spec.get("toggle"))
	if state.has("tint"):
		button.button_down.connect(dye.bind(state.tint,"pressed"))
		button.button_up.connect(rest.bind(path))
	rest(path)
	if spec.has("toggle"):
		button.toggled.connect(flip.bind(state))
		var on:bool = state.on and not button.button_group   # nhóm chỉ có một nút bật, bên gọi chọn bằng turn()
		button.set_pressed_no_signal(on)
		flip(on,state)

func flip(on:bool,state:Dictionary):
	if state.has("swap"):
		show_sprite(state.swap.target,state.swap.on if on else state.swap.off)
	if state.has("mark"):
		nodes[state.mark].visible = on
		if state.get("tint",{}).get("target")==state.mark:
			dye(state.tint,"pressed" if on else "normal")    # Selectable đang chọn giữ màu đậm

# Màu và hình của nút khi không ai chạm vào.
func rest(path:String):
	var state:Dictionary = specs[path].get("button",specs[path].get("toggle"))
	if specs[path].has("button") and state.has("swap"):      # UIButtonSprite: nút bị khóa đổi sang hình khác
		show_sprite(state.swap.target,state.swap.disabled if buttons[path].disabled else state.swap.normal)
	if state.has("tint"):
		var on:bool = specs[path].has("toggle") and buttons[path].button_pressed and state.get("mark")==state.tint.target
		dye(state.tint,"disabled" if buttons[path].disabled else ("pressed" if on else "normal"))

func dye(tint:Dictionary,state:String):
	var spec:Dictionary = specs[tint.target]
	var own := Color.WHITE if spec.has("text") or nodes[tint.target] is Panel else shade(spec.get("image",spec.get("raw")).color)
	nodes[tint.target].self_modulate = own*shade(tint[state])

static func shade(value:Array) -> Color:
	return Color(value[0],value[1],value[2],value[3])
