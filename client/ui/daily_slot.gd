extends Control

const Card = preload("res://ui/recharge_card.gd")
const Item = preload("res://ui/item_box.gd")
# Distances in the original simulation are measured in prefab units.
const HEIGHT := 110.0
const ROUNDS := 5
const ACCELERATION := 200.0
const SIZE := 76.0

var row := {}
var prizes := []
var preview := Button.new()
var title := Label.new()
var progress := preload("res://ui/progress_text.gd").new()
var mark := TextureRect.new()
var taken := Label.new()
var effect := TextureRect.new()
var tiles := []
var state := -1
var frame := 0
var elapsed := 0.0
var stop := -1
var passed := 0
var first := 0
var speed := 0.0
var offset := 0.0

func _ready():
	custom_minimum_size = Vector2(108,140)
	add_child(title)
	title.size = Vector2(108,28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",14)
	title.clip_text = true
	add_child(preview)
	preview.position = Vector2(16,33)
	preview.size = Vector2(SIZE,SIZE)
	preview.clip_contents = true
	preview.flat = true
	preview.mouse_filter = MOUSE_FILTER_PASS
	add_child(progress)
	progress.position = Vector2(0,116)
	progress.size = Vector2(108,23)
	for node in [effect,mark,taken]:
		add_child(node)
		node.mouse_filter = MOUSE_FILTER_IGNORE
	effect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	effect.position = preview.position-Vector2(9,9)
	effect.size = preview.size+Vector2(18,18)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.position = preview.position
	mark.size = preview.size
	taken.position = preview.position+Vector2(-3,17)
	taken.size = Vector2(63,20)
	taken.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	taken.add_theme_font_size_override("font_size",12)
	taken.add_theme_constant_override("outline_size",3)
	taken.text = "Đã nhận"
	taken.pivot_offset = taken.size/2
	taken.rotation = -PI/4
	visibility_changed.connect(func():
		# The slot prefab stops its simulation when its tab deactivates.
		# Server award timing is independent of the animation.
		if not is_visible_in_tree():
			halt()
		elif state!=-1:
			frame = 0
			elapsed = 0.0
			draw_effect()
		update_clock())
	set_process(false)

func setup(data:Dictionary,options:Array,caption:String,online:bool,textures:Dictionary):
	row = data
	prizes = options
	title.text = caption
	title.tooltip_text = caption
	progress.visible = online
	if not online:
		preview.position.y -= 18
		effect.position.y -= 18
		mark.position.y -= 18
		taken.position.y -= 18
		title.position.y = 101
	var sheet:Texture2D = textures.get("daily")
	if sheet and sheet.get_size()==Vector2(1024,492):
		mark.texture = Card.region(sheet,Rect2(342,400,90,90))
		for part in ["background","fill"]:
			var style := StyleBoxTexture.new()
			style.texture = Card.region(sheet,Rect2(200,400,128,26) if part=="background" else Rect2(330,400,9,22))
			progress.add_theme_stylebox_override(part,style)
	var atlas:Texture2D = textures.get("milestones")
	if atlas and atlas.get_size()==Vector2(1024,1520):
		effect.texture = Card.region(atlas,Rect2(0,800,80,80))
	for entry in prizes:
		var tile := Item.new()
		preview.add_child(tile)
		tile.mouse_filter = MOUSE_FILTER_IGNORE
		tile.custom_minimum_size = preview.size
		tile.size = preview.size
		tile.display(entry,textures,false)
		tiles.append(tile)
	draw_tiles()

func set_state(value:int):
	if state==value:
		return
	state = value
	frame = 0
	elapsed = 0.0
	mark.visible = value==2
	taken.visible = value==2
	title.add_theme_color_override("font_color",[Color("b2bac9"),Color("ffd869"),Color("88e8b2")][value])
	update_clock()
	draw_effect()

func draw_effect():
	if effect.texture:
		effect.texture.region = Rect2((frame%10)*80,800+state*240+int(frame/10)*80,80,80)

func update_clock():
	set_process(is_visible_in_tree() and (effect.texture!=null or passed<stop))

func play(prize:String):
	var target := prize.split(",")
	if target.size()<2 or not target[0].is_valid_int() or not target[1].is_valid_int():
		return
	for entry in prizes:
		if entry.id==target[0].to_int() and entry.count==target[1].to_int():
			play_entry(entry)
			return

func play_entry(entry:Dictionary,rearrange:=false):
	if not is_visible_in_tree():
		return
	for i in prizes.size():
		if not is_same(entry,prizes[i]):
			continue
		if rearrange:
			first = 0
		# The destination is an index in the original list, the visible reel is cyclic.
		stop = ROUNDS*prizes.size()+posmod(i-first,prizes.size())
		speed = 0
		passed = 0
		draw_tiles()
		update_clock()
		return

func halt():
	stop = -1
	update_clock()

func draw_tiles():
	for i in tiles.size():
		var distance := posmod(i-first,tiles.size())
		tiles[i].visible = distance<2
		tiles[i].position.y = (offset/HEIGHT-distance)*SIZE

func _process(delta:float):
	if effect.texture:
		elapsed += delta
		if elapsed>=2.0/30.0:
			elapsed = 0
			frame = (frame+1)%30
			draw_effect()
	if passed>=stop:
		return
	speed += ACCELERATION*delta*(1 if passed<=(stop>>1) else -1)
	offset += speed*delta
	if offset>HEIGHT:
		offset -= HEIGHT
		passed += 1
		first = (first+1)%tiles.size()
		if passed==stop:
			offset = 0
			update_clock()
	draw_tiles()
