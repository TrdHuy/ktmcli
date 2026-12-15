extends Control

const COLORS := [Color("b2bac9"),Color("ffd869"),Color("88e8b2")]
const HEIGHT := 110.0
const ROUNDS := 5
const ACCELERATION := 200.0
var rewards := ItemList.new()
var heading := Label.new()
var preview := Button.new()
var back := Button.new()
var reel := Control.new()
var tiles := []
var prizes := []
var stop := -1
var passed := 0
var speed := 0.0
var offset := 0.0
var progress := preload("res://ui/progress_text.gd").new()
var online := Label.new()

func _ready():
	hide()
	position = Vector2(425,80)
	size = Vector2(445,236)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(heading)
	heading.position = Vector2(0,2)
	add_child(rewards)
	rewards.position = Vector2(0,34)
	rewards.size = Vector2(445,202)
	rewards.fixed_icon_size = Vector2i(45,45)
	add_child(reel)
	reel.position = Vector2(0,65)
	reel.size = Vector2(445,HEIGHT)
	reel.clip_contents = true
	for i in 2:
		var tile := Button.new()
		tile.size = reel.size
		tile.mouse_filter = MOUSE_FILTER_IGNORE
		tile.add_theme_constant_override("icon_max_width",72)
		reel.add_child(tile)
		tiles.append(tile)
	add_child(preview)
	preview.position = reel.position
	preview.size = reel.size
	preview.add_theme_constant_override("icon_max_width",72)
	preview.pressed.connect(show_list.bind(true))
	add_child(back)
	back.position = Vector2(355,-6)
	back.size = Vector2(90,38)
	back.text = "Đóng"
	back.pressed.connect(show_list.bind(false))
	add_child(progress)
	progress.position = Vector2(-403,304)
	progress.size = Vector2(598,26)
	add_child(online)
	online.position = Vector2(-403,270)
	set_process(false)

static func duration(seconds:int) -> String:
	var parts := PackedStringArray()
	for unit in [[3600,"giờ"],[60,"phút"],[1,"giây"]]:
		var count := int(seconds/unit[0])
		if count>0:
			parts.append("%d %s"%[count,unit[1]])
		seconds %= unit[0]
	return " ".join(parts) if parts else "0 giây"

static func percent(seconds:int,threshold:int) -> int:
	return clampi(int(seconds*100.0/threshold),0,100) if threshold>0 else 0

static func entries(goods:String,items:Dictionary,icons:Dictionary,textures:Dictionary) -> Array:
	var result := []
	for entry in goods.split("|"):
		var pair := entry.split(",")
		if pair.size()<2 or not pair[0].is_valid_int() or not pair[1].is_valid_int():
			continue
		var id := pair[0].to_int()
		var count := pair[1].to_int()
		var item:Dictionary = items.get(str(id),{})
		if item.is_empty():
			continue
		var key:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
		var box:Array = icons.get(key,[])
		var texture:AtlasTexture
		if box.size()==5 and textures.has("items%d"%int(box[0])):
			texture = AtlasTexture.new()
			texture.atlas = textures["items%d"%int(box[0])]
			texture.region = Rect2(box[1],box[2],box[3],box[4])
		result.append({"id":id,"count":count,"label":"%s ×%d"%[item.Name,count],"icon":texture})
	return result

func display(options:Array,state:int,daily:bool,prize:String):
	show()
	prizes = options
	rewards.clear()
	heading.text = "Nhận ngẫu nhiên một món" if daily and state!=2 else "Vật phẩm nhận được"
	heading.add_theme_color_override("font_color",COLORS[state])
	stop = -1
	passed = 0
	speed = 0
	offset = 0
	var target := prize.split(",")
	for entry in prizes:
		var i := rewards.add_item(entry.label,entry.icon,false)
		rewards.set_item_custom_fg_color(i,COLORS[state])
		if stop<0 and target.size()>=2 and target[0].to_int()==entry.id and target[1].to_int()==entry.count:
			stop = ROUNDS*prizes.size()+i
	preview.visible = daily and not prizes.is_empty()
	back.hide()
	reel.visible = stop>0
	rewards.visible = not preview.visible
	if preview.visible:
		preview.text = "" if reel.visible else prizes[0].label
		preview.icon = null if reel.visible else prizes[0].icon
		preview.flat = reel.visible
	if reel.visible:
		draw_tiles()
	set_process(reel.visible)

func show_list(open:bool):
	back.visible = open
	rewards.visible = open
	preview.visible = not open
	reel.visible = not open and stop>0

func draw_tiles():
	for i in 2:
		var prize:Dictionary = prizes[(passed+i)%prizes.size()]
		tiles[i].text = prize.label
		tiles[i].icon = prize.icon
		tiles[i].position.y = offset-i*HEIGHT

func _process(dt:float):
	if passed>=stop or not is_visible_in_tree():
		return
	speed += ACCELERATION*dt*(1 if passed<=(stop>>1) else -1)
	offset += speed*dt
	if offset>HEIGHT:
		offset -= HEIGHT
		passed += 1
		if passed==stop:
			offset = 0
			set_process(false)
	draw_tiles()

func clear():
	hide()
	set_process(false)
	prizes = []
	preview.icon = null
	rewards.clear()
	stop = -1
	for tile in tiles:
		tile.icon = null
