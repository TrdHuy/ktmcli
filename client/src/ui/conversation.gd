extends ColorRect

const Markup = preload("markup.gd")
const ItemBox = preload("item_box.gd")
const Fit = preload("fit_text.gd")
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const ART := preload("kit.gd").RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong",
	"chung/khung_sang","chung/dong_ds","chung/nut_chinh","chung/nut_khoa","chung/cuon_nen","chung/cuon_num"]
const PLATE := 660.0
var kit = null
var textures := {}
var frame := Panel.new()
var close := Button.new()
var header := RichTextLabel.new()
var body := RichTextLabel.new()
var title := Label.new()
var rewards := ScrollContainer.new()
var items := HBoxContainer.new()
var scroll := ScrollContainer.new()
var content := VBoxContainer.new()
var events := []
var current := {}
var revision := 0
var selected := -1
var accept := Button.new()
var options := {}
var answers := {}                                            # mã câu trả lời -> nút, cho lớp hướng dẫn
var glow:TextureRect
var elapsed := 0.0

func place(node:Control,rect:Rect2):
	frame.add_child(node)
	node.position = rect.position
	node.size = rect.size

func rich(label:RichTextLabel,points:int):
	label.bbcode_enabled = true
	Markup.resize(label,points)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _ready():
	hide()
	set_process(false)
	color = Color(0,0,0,0.14117648)
	add_child(frame)
	frame.size = Vector2(899,1080)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("171f24f5")
	style.border_color = Color("bc9d69")
	style.set_border_width_all(2)
	frame.add_theme_stylebox_override("panel",style)
	rich(header,36)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_color_override("default_color",Color("34ff00"))
	place(header,Rect2(100,24,699,70))
	close.text = "×"
	close.add_theme_font_size_override("font_size",48)
	close.pressed.connect(display.bind({"close":true}))
	place(close,Rect2(799,0,100,100))
	rich(body,30)
	place(body,Rect2(37,100,825.7,343.8262))
	title.add_theme_color_override("font_color",Color("fff600"))
	title.add_theme_font_size_override("font_size",30)
	place(title,Rect2(38,451,825.7,41))
	rewards.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	place(rewards,Rect2(38,503,825.7,124.72))
	items.add_theme_constant_override("separation",20)
	rewards.add_child(items)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	place(scroll,Rect2(38,674,825.7,367.8983))
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",20)
	scroll.add_child(content)
	accept.text = "Xác nhận chọn vật phẩm"
	accept.add_theme_color_override("font_color",Color("faff00"))
	accept.add_theme_font_size_override("font_size",30)
	accept.pressed.connect(confirm)
	place(accept,Rect2(38,674,825.7,93.028))

func layout(view:Vector2):
	size = view
	frame.scale = Vector2.ONE * minf(view.x/2230.0,view.y/1080.0)
	frame.position = Vector2(0,(view.y-frame.size.y*frame.scale.y)/2)

# Thay hình và font. Lời thoại nằm trên một tờ giấy vừa đúng khung chữ cũ, nút và vùng cuộn giữ nguyên chỗ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	kit.backdrop(frame,"",Rect2(2,38,895,1040),PLATE,0.0)
	header.position.y = 18
	header.size.y = 82
	header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var page = kit.box("chung/khung_sang",0.5)
	page.content_margin_left = 24
	page.content_margin_right = 24
	page.content_margin_top = 12
	page.content_margin_bottom = 12
	body.add_theme_stylebox_override("normal",page)
	kit.write(body,kit.TEXT,36)
	kit.write(title,kit.TITLE,34,kit.ACCENT)
	kit.symbol(close,"chung/nut_dong",74)
	kit.button(accept,"chung/nut_chinh",36)
	for bar in [body.get_v_scroll_bar(),scroll.get_v_scroll_bar(),rewards.get_h_scroll_bar()]:
		kit.scrollbar(bar)

func skin(node:Control,region:Rect2):
	if kit:
		return
	var atlas:Texture2D = textures.get("milestones")
	if not atlas or atlas.get_width()<1819:
		return
	var box := StyleBoxTexture.new()
	box.texture = atlas
	box.region_rect = region
	if node is Panel:
		node.add_theme_stylebox_override("panel",box)
	else:
		for state in ["normal","hover","pressed","disabled","hover_pressed"]:
			node.add_theme_stylebox_override(state,box)
		if node==close:
			close.text = ""

func display(data:Dictionary):
	revision += 1
	set_process(false)
	glow = null
	options.clear()
	answers.clear()
	events.clear()
	selected = -1
	current = data
	hide()
	for group in [items,content]:
		for child in group.get_children():
			group.remove_child(child)
			child.queue_free()
	if data.get("close",false):
		return
	skin(frame,Rect2(1024,0,795,955))
	skin(close,Rect2(1661,955,57,57))
	skin(accept,Rect2(1024,955,637,65))
	header.text = Markup.colors(data.title)
	body.text = Markup.colors(data.body)
	if kit:
		body.text = kit.on_paper(body.text)
		kit.write(header,kit.TITLE,Fit.points(kit.font(kit.TITLE),header.get_parsed_text(),Vector2(PLATE-230,INF),44,20,false),kit.CREAM)
	body.scroll_to_line(0)
	var has_items:bool = data.get("has_rewards",not data.items.is_empty())
	body.size.y = 343.8262 if has_items else (529.07 if data.choices else 942.31)
	title.visible = has_items
	rewards.visible = has_items
	title.text = "Chọn một vật phẩm trong danh sách sau:" if data.selectable else "Danh sách vật phẩm:"
	for item in data.items:
		var option := ItemBox.new()
		if kit:
			option.rims = kit.rims()
			option.add_theme_font_override("font",kit.font(kit.TEXT))
		items.add_child(option)
		option.custom_minimum_size = Vector2(120,120)
		option.display({"id":item.source[2],"count":item.quantity,"icon":item.icon,
			"name":item.name,"unbound":not item.bound},textures,false)
		options[item.index] = option
		option.pressed.connect(inspect_reward.bind(item))
	accept.visible = has_items and data.selectable
	accept.disabled = true
	scroll.visible = not accept.visible and not data.choices.is_empty()
	if scroll.visible:
		for key in data.choices:
			var choice := Button.new()
			choice.custom_minimum_size.y = 93.028
			skin(choice,Rect2(1024,955,637,65))
			choice.pressed.connect(answer.bind(key))
			content.add_child(choice)
			answers[key] = choice
			var label := RichTextLabel.new()
			rich(label,30)
			label.add_theme_color_override("default_color",Color("faff00"))
			label.mouse_filter = MOUSE_FILTER_IGNORE
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.text = Markup.colors(data.choices[key])
			if kit:
				kit.button(choice,"chung/dong_ds",36,kit.INK)
				label.text = kit.on_paper(label.text)
				kit.write(label,kit.TITLE,Fit.points(kit.font(kit.TITLE),label.get_parsed_text(),Vector2(745,84),36,16))
			choice.add_child(label)
			label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			label.offset_left = 35
			label.offset_right = -35
	scroll.scroll_vertical = 0
	rewards.scroll_horizontal = 0
	show()

func inspect_reward(item:Dictionary):
	if selected==item.index:
		options[selected].button_pressed = true
	var actions := []
	if current.selectable:
		actions.append({"label":"Chọn","intent":{"op":"answer","pick":item.index,"dialog_revision":revision}})
	events.append({"op":"inspect_item","row":item.source,"actions":actions,"dialog_revision":revision})

func select_from_card(intent:Dictionary):
	if intent.dialog_revision==revision:
		pick(intent.pick)

func animate_selection():
	if glow:
		glow.hide()
		glow.queue_free()
		glow = null
	var atlas:Texture2D = textures.get("milestones")
	if not atlas or atlas.get_height()<1760:
		return
	var sprite := AtlasTexture.new()
	sprite.atlas = atlas
	glow = TextureRect.new()
	glow.mouse_filter = MOUSE_FILTER_IGNORE
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.texture = sprite
	options[selected].add_child(glow)
	glow.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	elapsed = 0.0
	_process(0)
	set_process(true)

func _process(delta:float):
	elapsed = fmod(elapsed+delta,2.0)
	var index := floori(elapsed*12)
	glow.texture.region = Rect2(index%10*80,1520+floori(index/10.0)*80,80,80)

func response(key:String,value:int):
	var intent := {"op":"answer","id":current.id,"npc":current.npc}
	if current.has("item_id"):
		intent.item_id = current.item_id
		intent.db_id = current.db_id
	intent[key] = value
	events.append(intent)

func answer(key:int):
	if not visible or not scroll.visible or not current.choices.has(key):
		return
	response("choice",key)

func pick(index:int):
	if not visible or not current.selectable or not options.has(index):
		return
	if selected>=0:
		options[selected].button_pressed = false
		options[selected].toggle_mode = false
	selected = index
	options[index].toggle_mode = true
	options[index].button_pressed = true
	animate_selection()
	accept.disabled = false

func confirm():
	if visible and not accept.disabled and selected>=0:
		response("item",selected)

func drain() -> Array:
	var result := events
	events = []
	return result
