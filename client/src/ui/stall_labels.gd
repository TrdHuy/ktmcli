extends Control

const REFERENCE := Vector2(2230,1080)
const SIGN := Vector2(301.6803,42.82528)
var plate := StyleBoxTexture.new()
var active := {}
var pool := preload("element_pool.gd").new(preload("header_slots.gd").CAPACITY)
var selected := 0
var generation := -1
var tick := 0

const ART := ["hud/bien_ten"]
var order = null                                             # null: tự vẽ biển. Mảng id từ sau ra trước: nhãn mới vẽ, nút chỉ còn để bắt bấm
var kit = null

func dress(next):
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for sign in get_children():
		ink(sign)

func ink(sign:Button):
	kit.button(sign,"hud/bien_ten",28)
	sign.add_theme_constant_override("outline_size",4)
	sign.add_theme_color_override("font_outline_color",kit.EDGE)

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	# Five seller signs plus the five floating notices fit the initial
	# ten-Control budget. Other header styles are drawn directly.
	for i in 5:
		if pool.can_grow():
			add_sign()

func allocate() -> Button:
	if not pool.size() and pool.can_grow():
		add_sign()
	return pool.take()

func add_sign():
	var sign := Button.new()
	sign.focus_mode = FOCUS_NONE
	sign.clip_text = true
	sign.size = SIGN
	sign.add_theme_font_size_override("font_size",26)
	sign.add_theme_constant_override("outline_size",3)
	sign.add_theme_color_override("font_outline_color",Color.BLACK)
	for state in ["normal","pressed","hover","hover_pressed"]:
		sign.add_theme_stylebox_override(state,plate)
		sign.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color("f8ff00"))
	if kit:
		ink(sign)
	veil(sign)
	add_child(sign)
	pool.register(sign)

func release(id:int):
	var sign:Button = active[id].sign
	pool.release(sign,active[id].token)
	sign.pressed.disconnect(active[id].callback)
	sign.text = ""
	active.erase(id)
	if selected==id:
		selected = 0

# Nhãn mới vẽ thay thì nút trong suốt, vẫn quyết định ai có biển, lúc nào hiện và bấm vào đâu.
func lend(on:bool):
	order = [] if on else null
	for sign in get_children():
		veil(sign)

func veil(sign:Button):
	sign.self_modulate.a = 1.0 if order==null else 0.0
	sign.mouse_filter = MOUSE_FILTER_STOP
	if order==null:
		sign.size = SIGN

# Biển đang hiện: id -> [mép dưới giữa biển, chữ, biển của mình].
func shown() -> Dictionary:
	var result := {}
	for id in active:
		if active[id].sign.visible:
			result[id] = [active[id].foot,active[id].sign.text,active[id].leader]
	return result

# places: id -> vùng nhãn mới đã vẽ, xếp từ sau ra trước. Vùng rỗng là biển đang bị che hẳn, không bấm được.
func settle(places:Dictionary):
	var next := places.keys()
	for id in next:
		var sign:Button = active[id].sign
		var box:Rect2 = places[id]
		sign.mouse_filter = MOUSE_FILTER_STOP if box.has_area() else MOUSE_FILTER_IGNORE
		sign.position = box.position
		sign.size = box.size/sign.scale
	if order!=next:                                          # hai biển đè nhau thì nút của biển nằm trên nhận bấm
		order = next
		for id in next:
			active[id].sign.move_to_front()

func pick(id:int):
	var row:Dictionary = active.get(id,{})
	if row and not row.leader and row.sign.is_visible_in_tree():
		selected = id

func take() -> int:
	var id := selected
	selected = 0
	return id

func update_rows(rows:Array,vendors:Dictionary,own:String,zoom:float,scene:int,now:int,sheet:Texture2D=null):
	if not (active or vendors or own):
		return
	if plate.texture!=sheet:
		plate.texture = sheet
		plate.region_rect = Rect2(776,58,317,45)
	if generation!=scene:
		for id in active.keys():
			release(id)
		generation = scene
	# A busy scene can replace every seller during a single update.
	# Release retired signs before allocating the new ones at capacity.
	if active and active.size()+rows.size()>pool.capacity:
		var remaining := {}
		for row in rows:
			var title:String = own if row.leader else vendors.get(row.id,"")
			if title:
				remaining[row.id] = true
		for id in active.keys():
			if not remaining.has(id):
				release(id)
	tick += 1
	var ratio := get_viewport_rect().size/REFERENCE
	var scale_factor := minf(ratio.x,ratio.y)
	for row in rows:
		var text:String = own if row.leader else vendors.get(row.id,"")
		if not text:
			continue
		var id:int = row.id
		var serial:int = row.get("serial",0)
		if active.has(id) and (active[id].leader!=row.leader or active[id].serial!=serial):
			release(id)
		if not active.has(id):
			var sign := allocate()
			if not sign:
				continue
			sign.hide()
			var clicked := pick.bind(id)
			sign.pressed.connect(clicked)
			active[id] = {"sign":sign,"token":pool.busy[sign],"serial":serial,
				"leader":row.leader,"callback":clicked,"due":now+(1000 if row.leader else 100)}
		var entry:Dictionary = active[id]
		entry.seen = tick
		var label:Button = entry.sign
		if label.text!=text:
			label.text = text
			if kit:                                          # tên dài thì chữ nhỏ dần để đọc được cả tên
				label.add_theme_font_size_override("font_size",kit.Fit.points(kit.font(kit.TITLE),text,Vector2(SIGN.x-44,INF),28,18,false))
		if now<entry.due:
			continue
		var foot:Vector2 = row.point+Vector2(0,90 if row.mounted else 70)*zoom
		entry.foot = foot-Vector2(0,130)*zoom
		var pos:Vector2 = entry.foot-Vector2(SIGN.x*0.5,SIGN.y)*scale_factor
		if label.scale.x!=scale_factor:
			label.scale = Vector2.ONE*scale_factor
		if order==null and label.position!=pos:
			label.position = pos
		if not label.visible:
			label.show()
	if active.size()>0:
		for id in active.keys():
			if active[id].seen!=tick:
				release(id)
