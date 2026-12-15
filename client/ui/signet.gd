extends Panel

var bag := ItemList.new()
var target := Button.new()
var slots := GridContainer.new()
var tabs := []
var details := Label.new()
var estimate := Label.new()
var move := Button.new()
var submit := Button.new()
var close := Button.new()
var events := []
var chosen := {}
var flash:Tween

func _ready():
	hide()
	size = Vector2(900,554)
	for node in [[bag,20,70,420,302],[target,464,70,406,56],[slots,464,139,406,231],
			[details,20,388,591,54],[move,650,386,220,52],[estimate,20,456,597,75],
			[submit,650,464,220,64],[close,747,10,125,48]]:
		add_child(node[0])
		node[0].position = Vector2(node[1],node[2])
		node[0].size = Vector2(node[3],node[4])
	var group := ButtonGroup.new()
	for i in 2:
		var tab := Button.new()
		tab.text = "Cường hóa ngũ hành tương khắc" if i==0 else "Nhược hóa ngũ hành tương khắc"
		tab.toggle_mode = true
		tab.button_group = group
		tab.position = Vector2(20+i*340,10)
		tab.size = Vector2(330,48)
		tab.pressed.connect(func(): events.append({"action":"kind","kind":i}))
		tabs.append(tab)
		add_child(tab)
	bag.fixed_icon_size = Vector2i(38,38)
	bag.item_selected.connect(func(index): select(bag.get_item_metadata(index),-2))
	target.pressed.connect(func():select(target.get_meta("entry"),-1))
	target.add_theme_constant_override("icon_max_width",42)
	target.expand_icon = true
	target.clip_text = true
	slots.columns = 5
	for i in 15:
		var cell := Button.new()
		cell.custom_minimum_size = Vector2(78,74)
		cell.expand_icon = true
		cell.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.clip_text = true
		cell.pressed.connect(func():select(cell.get_meta("entry"),i))
		slots.add_child(cell)
		var count := Label.new()
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		count.add_theme_constant_override("outline_size",5)
		cell.add_child(count)
		count.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	close.text = "Đóng"
	close.pressed.connect(func():events.append({"action":"close"}))
	submit.text = "Cường hóa"
	submit.pressed.connect(func():events.append({"action":"submit"}))
	estimate.add_theme_color_override("font_color",Color("ffe224"))
	estimate.add_theme_font_size_override("font_size",20)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	move.pressed.connect(func():
		if chosen:
			events.append(chosen))
	hidden.connect(events.clear)

func drain() -> Array:
	var batch := events.duplicate()
	events.clear()
	return batch

static func texture(entry:Dictionary,icons:Dictionary,textures:Dictionary) -> AtlasTexture:
	var box:Array = icons.get(entry.get("icon",""),[])
	if not box or not textures.has("items%d"%int(box[0])):
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = textures["items%d"%int(box[0])]
	atlas.region = Rect2(box[1],box[2],box[3],box[4])
	return atlas

func select(item:Dictionary,index:int):
	if not item:
		return
	var add := index==-2
	chosen = {"action":"add","id":item.db} if add else {"action":"remove","index":index}
	details.text = "%s × %d"%[item.name,item.count]
	move.visible = item.enabled
	move.text = "Đặt lên" if add else "Tháo xuống"

func display(result:Dictionary,icons:Dictionary={},textures:Dictionary={}):
	if result.get("close",false):
		hide()
		return
	if not result.has("view"):
		return
	var data:Dictionary = result.view
	chosen = {}
	details.text = ""
	move.hide()
	tabs[data.kind].button_pressed = true
	estimate.text = data.preview
	bag.clear()
	for item in data.bag:
		var index := bag.add_item("%s × %d"%[item.name,item.count],texture(item,icons,textures))
		bag.set_item_metadata(index,item)
	target.set_meta("entry",data.target)
	target.text = data.target.get("name","Ngũ Hành Ấn")
	target.icon = texture(data.target,icons,textures)
	target.disabled = data.target.is_empty()
	for i in 15:
		var item:Dictionary = data.stones.get(i,{})
		var cell:Button = slots.get_child(i)
		cell.set_meta("entry",item)
		cell.icon = texture(item,icons,textures)
		cell.text = item.get("name","") if cell.icon==null else ""
		cell.get_child(0).text = str(item.get("count",""))
		cell.disabled = item.is_empty()
	show()
	if result.get("flash",false):
		if flash and flash.is_valid():
			flash.kill()
		target.modulate = Color(2.4,2.1,1.1)
		flash = target.create_tween()
		flash.tween_property(target,"modulate",Color.WHITE,0.45)
