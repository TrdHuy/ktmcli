extends Control

const ItemBox = preload("item_box.gd")
const Markup = preload("markup.gd")
const CENTER := Vector2(543.72,439.91)
const ICON_CENTERS := [Vector2(80.1,-105.1),Vector2(140,53),Vector2(0,165),Vector2(-147,54),Vector2(-98,-108.6)]
const ICON_HEIGHTS := [202,200,200,204,204]
const SIGNS := ["Kim","Mộc","Thủy","Hỏa","Thổ"]

var launch := Button.new()
var panel := Panel.new()
var history := RichTextLabel.new()
var turns := RichTextLabel.new()
var begin := Button.new()
var take := Button.new()
var close := Button.new()
var wheel := TextureRect.new()
var arrow := TextureRect.new()
var fallback := Line2D.new()
var signs := []
var names := []
var events := []
var scroll := ScrollContainer.new()
var content := VBoxContainer.new()
var word := RichTextLabel.new()
var thing := RichTextLabel.new()
var buffs := RichTextLabel.new()
var awards := HBoxContainer.new()
var titles := []
var sheet:Texture2D
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const Kit = preload("kit.gd")
const ELEMENTS := ["nhan-vat/he_kim","nhan-vat/he_moc","nhan-vat/he_thuy","nhan-vat/he_hoa","nhan-vat/he_tho"]
const ART := Kit.RIMS+ELEMENTS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_nguy_hiem","chung/nut_chinh",
	"chung/nut_khoa","chung/nhan_nho","chung/o_nhap","chung/duong_ke","hoat-dong/banh_xe","hoat-dong/bui_nhang"]
# Bánh xe của bộ vẽ ô Kim ở chính giữa phía trên, còn tâm ô Kim của game nằm ở 36 độ. Xoay kim ngược lại thì kim luôn chỉ
# đúng ô, các hình trong bánh xe vẫn đứng thẳng.
const TURN := -36
const HUB := Vector2(437,455)                                # tâm bánh xe trong hình
var kit = null

func place(node:Control,rect:Rect2):
	panel.add_child(node)
	node.position = rect.position
	node.size = rect.size

func rich(label:RichTextLabel):
	label.bbcode_enabled = true
	label.scroll_active = false
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("normal_font_size",30)

func section(title:String,node:Control):
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size",30)
	heading.add_theme_color_override("font_color",Color("ffed00"))
	heading.custom_minimum_size.y = 60
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	titles.append(heading)
	content.add_child(heading)
	if node is RichTextLabel:
		rich(node)
		node.fit_content = true
	content.add_child(node)

func _ready():
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.position = Vector2(930,180)
	launch.size = Vector2(126,45)
	launch.text = "Chúc phúc"
	launch.pressed.connect(request.bind(0))
	add_child(panel)
	panel.size = Vector2(1529,1017)
	panel.hide()
	place(close,Rect2(1407.3,-4.1,100,100))
	place(begin,Rect2(953.1,879.47,225,65))
	place(take,Rect2(1235.1,879.47,225,65))
	close.pressed.connect(panel.hide)
	begin.pressed.connect(request.bind(1))
	take.pressed.connect(request.bind(2))
	wheel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(wheel,Rect2(CENTER-Vector2(321,321),Vector2(642,642)))
	for i in 5:
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		var extent := Vector2(167,202 if i==1 else ICON_HEIGHTS[i])
		place(icon,Rect2(CENTER+ICON_CENTERS[i]-extent/2,extent))
		signs.append(icon)
		var tag := Label.new()
		tag.text = SIGNS[i]
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_font_size_override("font_size",30)
		place(tag,Rect2(CENTER+Vector2.UP.rotated(deg_to_rad(i*72+36))*224-Vector2(60,24),Vector2(120,48)))
		names.append(tag)
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.pivot_offset = Vector2(19,284*(1.0-0.095315866))
	place(arrow,Rect2(CENTER-Vector2(1.6,0.67)-arrow.pivot_offset,Vector2(38,284)))
	arrow.add_child(fallback)
	fallback.position = arrow.pivot_offset
	fallback.points = PackedVector2Array([Vector2.ZERO,Vector2(0,-210),Vector2(-10,-190),Vector2(10,-190),Vector2(0,-210)])
	fallback.width = 5
	fallback.default_color = Color("ffcf68")
	for label in [turns,history]:
		rich(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place(history,Rect2(286.1,810.7,501.25,51.73))
	place(turns,Rect2(286.2,877.55,501,52))
	place(scroll,Rect2(938.5,100.5,533.54,736.86))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",20)
	scroll.add_child(content)
	section("Luận giải chúc phúc",word)
	section("Việc nên làm",thing)
	awards.alignment = BoxContainer.ALIGNMENT_CENTER
	awards.custom_minimum_size.y = 121.23
	awards.add_theme_constant_override("separation",0)
	section("Phần thưởng",awards)
	section("Hiệu quả chúc phúc",buffs)

func dress(next:Kit):
	if kit or not next.ready(ART):
		return
	kit = next
	panel.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	kit.backdrop(panel,"Chúc Phúc",Rect2(20,-6,1489,1023))
	kit.symbol(close,"chung/nut_dong",64)
	kit.button(begin,"chung/nut_nguy_hiem",34)
	kit.button(take,"chung/nut_chinh",34)
	begin.text = "Chúc phúc"
	take.text = "Nhận"
	kit.rule(panel,Rect2(890,110,20,850))
	var incense:TextureRect = kit.picture("hoat-dong/bui_nhang",Rect2(66,760,160,210))
	panel.add_child(incense)
	panel.move_child(incense,wheel.get_index())
	var face := AtlasTexture.new()                           # bỏ dây tua dưới bánh xe, chỗ đó là dòng kết quả
	face.atlas = kit.image("hoat-dong/banh_xe")
	face.region = Rect2(Vector2.ZERO,face.atlas.get_size()*Vector2(1,0.797))
	wheel.texture = face
	wheel.size = Vector2(880,877)*321/HUB.x
	wheel.position = CENTER-HUB*321/HUB.x
	for i in 5:
		var toward := Vector2.UP.rotated(deg_to_rad(i*72))
		signs[i].texture = kit.image(ELEMENTS[i])
		signs[i].size = Vector2(130,130)
		signs[i].position = CENTER+toward*168-signs[i].size/2
		kit.caption(names[i],34)
		names[i].position = CENTER+toward.rotated(deg_to_rad(21))*218-names[i].size/2
	kit.write(turns,Kit.TEXT,34)
	turns.add_theme_stylebox_override("normal",kit.box("chung/o_nhap"))
	kit.write(history,Kit.TEXT,36)
	for label in titles:
		kit.write(label,Kit.TITLE,36,Kit.CREAM)
		label.add_theme_stylebox_override("normal",kit.box("chung/nhan_nho"))
	for label in [word,thing,buffs]:
		kit.write(label,Kit.TEXT,34)

func layout(view:Vector2):
	size = view
	panel.scale = Vector2.ONE*minf(view.x/2230.0,view.y/1080.0)
	panel.position = (view-panel.size*panel.scale)/2

func request(action:int):
	if (action==1 and begin.disabled) or (action==2 and take.disabled):
		return
	events.append({"op":"prayer","action":action})

func point(angle:float,index:int):
	arrow.rotation_degrees = angle+(TURN if kit else 0)
	for i in signs.size():
		signs[i].visible = index==i+1
		names[i].modulate = Color("ffcf68") if index==i+1 else Color.WHITE

func region(rect:Rect2) -> AtlasTexture:
	if not sheet:
		return null
	var image := AtlasTexture.new()
	image.atlas = sheet
	image.region = rect
	return image

func style(node:Control,key:String,rect:Rect2,inset:=0):
	if not sheet:
		node.remove_theme_stylebox_override(key)
		return
	var texture := StyleBoxTexture.new()
	texture.texture = sheet
	texture.region_rect = rect
	texture.set_expand_margin_all(-inset)
	node.add_theme_stylebox_override(key,texture)

func decorate(button:Button,text:String,rect:Rect2,inset:=0):
	button.text = "" if sheet else text
	for key in ["normal","hover","pressed","disabled"]:
		style(button,key,rect,inset)

func skin(atlas:Texture2D):
	sheet = atlas
	arrow.texture = region(Rect2(646,1230,36,284))           # bộ Thủy Mặc không có kim nên vẫn dùng kim cũ
	fallback.visible = not sheet
	if kit:
		return
	style(panel,"panel",Rect2(0,0,1529,1017))
	style(turns,"normal",Rect2(688,1230,501,52))
	for label in titles:
		style(label,"normal",Rect2(688,1286,470,60))
	decorate(begin,"Chúc phúc",Rect2(688,1350,225,65))
	decorate(take,"Nhận thưởng",Rect2(918,1350,225,65))
	decorate(close,"Đóng",Rect2(1148,1350,64,64),18)
	wheel.texture = region(Rect2(0,1020,642,642))
	for i in 5:
		signs[i].texture = region(Rect2(646+i*172,1020,167,ICON_HEIGHTS[i]))
		names[i].visible = not sheet

func enable(allow_start:bool,allow_claim:bool):
	begin.disabled = not allow_start
	take.disabled = not allow_claim
	for button in [begin,take]:
		button.modulate = Color("c8c8c880") if button.disabled and not kit else Color.WHITE

func display(data:Dictionary,result:Dictionary,textures:Dictionary={}):
	if data.action==0:
		skin(textures.get("prayer"))
		scroll.scroll_vertical = 0
		panel.show()
	for row in [[turns,"Số lượt còn lại: [color=green]%d[/color]"%data.left],[history,Markup.colors(result.history)],
			[word,Markup.colors(result.word)],[thing,Markup.colors(result.thing)],[buffs,Markup.colors(result.buffs)]]:
		row[0].text = Kit.on_paper(row[1]) if kit else row[1]
	for child in awards.get_children():
		awards.remove_child(child)
		child.queue_free()
	for award in result.awards:
		var item := ItemBox.new()
		awards.add_child(item)
		item.custom_minimum_size = Vector2(120,120)
		if kit:
			kit.cell(item)
		item.display(award,textures,false)
		item.pressed.connect(inspect.bind(award.source))
	enable(data.start,data.claim)

func inspect(row:Dictionary):
	if panel.visible:
		events.append({"op":"inspect_item","row":row})

func lock():
	enable(false,false)
	for sign in signs:
		sign.hide()
