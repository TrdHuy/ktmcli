extends ColorRect

const Item = preload("item_box.gd")
const Region = preload("recharge_card.gd")
const Markup = preload("markup.gd")
const RANDOM := "Danh sách vật phẩm ngẫu nhiên nhận được."
const WELFARE := "Danh sách vật phẩm khi nhận sẽ nhận được <color=orange>ngẫu nhiên</color> <color=green>một món</color>."
var frame := Panel.new()
var heading := RichTextLabel.new()
var scroll := ScrollContainer.new()
var rewards := HBoxContainer.new()
var back := Button.new()
var events := []
var report_choice := false
var close_action := {}

func place(node:Control,rect:Rect2):
	frame.add_child(node)
	node.position = rect.position
	node.size = rect.size

func _ready():
	hide()
	color = Color(0,0,0,0.392)
	add_child(frame)
	frame.size = Vector2(551.04,398)
	var title := Label.new()
	place(title,Rect2(31,25,395,50))
	title.text = "Danh sách vật phẩm"
	title.add_theme_font_size_override("font_size",36)
	title.add_theme_color_override("font_color",Color("ffe900"))
	place(back,Rect2(451,0,100,100))
	back.tooltip_text = "Đóng"
	back.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	back.pressed.connect(close_list)
	place(heading,Rect2(30.52,99.34,494.63,118.23))
	heading.bbcode_enabled = true
	heading.scroll_active = false
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_FILL
	heading.add_theme_font_size_override("normal_font_size",28)
	place(scroll,Rect2(30.52,234,494.63,120))
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.add_child(rewards)
	rewards.add_theme_constant_override("separation",20)

var kit = null

func dress(next):
	kit = next
	frame.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kit.popup(frame)
	for title in frame.get_children():
		if title is Label:
			kit.write(title,kit.TITLE,40)
	kit.write(heading,kit.TEXT,32)
	kit.symbol(back,"chung/nut_dong",64)

func layout(view:Vector2):
	size = view
	var factor := minf(view.x/2230.0,view.y/1080.0)
	frame.scale = Vector2.ONE*factor
	frame.position = (view-frame.size*factor)/2-Vector2(0,16.93)*factor

func decorate(sheet:Texture2D):
	if kit:
		return
	if sheet:
		var style := StyleBoxTexture.new()
		style.texture = sheet
		style.region_rect = Rect2(823,953,450,380)
		frame.add_theme_stylebox_override("panel",style)
	else:
		frame.remove_theme_stylebox_override("panel")
	back.icon = Region.region(sheet,Rect2(648,953,42,50)) if sheet else null
	back.flat = sheet!=null
	back.text = "" if sheet else "Đóng"

func display(options:Array,textures:Dictionary,description:=RANDOM,select_only:=false,on_close:Dictionary={}):
	dismiss()
	decorate(textures.get("hand_skill"))
	report_choice = select_only
	close_action = on_close.duplicate(true)
	heading.text = kit.on_paper(Markup.colors(description)) if kit else Markup.colors(description)
	for option in options:
		var box := Item.new()
		rewards.add_child(box)
		box.custom_minimum_size = Vector2(120,120)
		if kit:
			kit.cell(box)
		box.display(option,textures,false)
		box.pressed.connect(inspect.bind(box))
	scroll.scroll_horizontal = 0
	show()

func inspect(box:Item):
	if visible and is_instance_valid(box) and box in rewards.get_children():
		events.append({"op":"reward_selected" if report_choice else "inspect_item","row":box.entry.source})

func close_list():
	if not visible:
		return
	if close_action:
		events.append(close_action)
	clear_boxes()

func dismiss():
	events.clear()
	clear_boxes()

func clear_boxes():
	hide()
	close_action = {}
	for box in rewards.get_children():
		rewards.remove_child(box)
		box.queue_free()
