extends Control

const Marker = preload("quest_marker.gd")
const Spans = preload("name_spans.gd")
# Đo theo khung 2230x1080, node này có scale.
const SIZE := Vector2(252,204)
const SCALE := SIZE.x/1200.0
const BADGE := 40.0
const NAME_RISE := 50*SCALE                                   # chân chữ của tên cách chỗ đứng
const UNDER_NAME := 6.0                                      # chừa phần chữ có chân, như g và ạ
var generation := -1
var slots := preload("header_slots.gd").new()
var active := {}
var rows := []
var center := Vector2.ZERO
var tiles := {}
var positions := {}
var props := []
var textures := {}
var clock_ms := 0
var calm := false                                            # giảm chuyển động: huy hiệu đứng yên
var allowed := false

# Cụm ở góc trên phải, cùng một trục: bản đồ, biển tên bản đồ (overlay.gd vẽ), nút thu gọn.
const TOP := 28.0
const REACH := 171.0                                         # từ trục tới mép phải, đủ cho khung bản đồ và biển tên
const PLAQUE := Vector2(312,104)
const PLAQUE_TOP := SIZE.y+12
const FOLD := Vector2(156,56)
const FOLD_TOP := PLAQUE_TOP+PLAQUE.y+2
# Trượt hết cả cụm ra khỏi màn hình. Nút mở lại nằm ngoài vùng cắt của bản đồ.
const TRAVEL := FOLD_TOP+FOLD.y+TOP+2
const DURATION_MS := 200
var surface := Control.new()
var fold := Button.new()
var reveal := Button.new()
var folded := false
var started := -1
var shift := 0.0
var axis := 0.0

func _ready():
	hide()
	size = SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	surface.clip_contents = true
	surface.mouse_filter = MOUSE_FILTER_IGNORE
	surface.size = size
	surface.draw.connect(render)
	add_child(surface)
	for button in [fold,reveal]:
		button.focus_mode = FOCUS_NONE
		button.size = FOLD
		button.position.x = (SIZE.x-FOLD.x)/2
		button.pressed.connect(toggle)
		add_child(button)
	fold.position.y = FOLD_TOP
	fold.text = "Thu gọn"
	reveal.position.y = TRAVEL
	reveal.text = "Bản đồ"
	reveal.hide()

const ART := ["hud/khung_ban_do","chung/nhan_nho"]
var kit = null

func dress(next):
	kit = next
	add_child(kit.panel("hud/khung_ban_do",Rect2(Vector2.ZERO,size).grow(12),0.5))
	move_child(get_child(-1),1)
	for button in [fold,reveal]:
		kit.button(button,"chung/nhan_nho",26)
		for state in kit.STATES:                             # hình thấp hơn vùng chạm
			button.get_theme_stylebox(state).spread = [0,-6,0,-6]

func toggle():
	if started>=0 or not visible:
		return
	folded = not folded
	started = clock_ms
	fold.hide()
	reveal.hide()

func layout(view:Vector2,margin:=0.0):
	scale = Vector2.ONE*minf(view.x/2230,view.y/1080)
	axis = view.x-margin-REACH*scale.x
	position.x = axis-SIZE.x/2*scale.x

# Biển tên bản đồ, trượt cùng bản đồ. Theo điểm của màn, không phải của khung 2230x1080.
func plaque() -> Rect2:
	return Rect2(Vector2(axis-PLAQUE.x/2*scale.x,(TOP+PLAQUE_TOP+shift)*scale.y),PLAQUE*scale)

func place():
	var t := 1.0 if started<0 else clampf(float(clock_ms-started)/DURATION_MS,0,1)
	shift = -TRAVEL*(t if folded else 1.0-t)
	position = Vector2(axis-SIZE.x/2*scale.x,(TOP+shift)*scale.y)
	if t==1.0:
		started = -1
		fold.visible = not folded
		reveal.visible = folded

func hits_map(point:Vector2,view:Vector2) -> bool:
	if visible:
		return contains(point) or plaque().has_point(point)
	return point.distance_to(Vector2(view.x/2,48))<65        # sân thử: biển nằm giữa phía trên

func contains(point:Vector2) -> bool:
	return is_visible_in_tree() and get_global_rect().grow(4).has_point(point)

func refresh(data:Dictionary,images:Dictionary,boxes:Dictionary,icons:Dictionary,scene:int,now:int,scenery:=[]):
	visible = not data.is_empty()
	clock_ms = now
	if visible:
		place()
	else:
		folded = false
		started = -1
		shift = 0.0
	allowed = visible and data.allowed
	if generation!=scene or not allowed:
		active.clear()
		slots.declined.clear()
		generation = scene
	rows.clear()
	if not allowed:
		tiles = {}
		positions = {}
		props = []
		textures = {}
		if visible:
			surface.queue_redraw()
		return
	center = data.focus
	tiles = images
	positions = boxes
	props = scenery
	textures = icons
	# Visibility clips the drawing only. The actor owns the marker clock.
	var current := {}
	if slots.crowded(data.tasks.size()):
		var sources := {}
		for key in data.tasks:
			sources[key] = data.sources.get(key)
		slots.reserve(sources,active,"source")
	for key in data.tasks:
		if slots.declined.has(key):
			continue
		var task:int = data.tasks[key]
		var source = data.sources.get(key)
		var life:Dictionary = active.get(key,{})
		if not life or not is_same(life.source,source):
			life = {"start":now,"state":task,"change":now,"source":source}
		elif life.state!=task:
			life.state = task
			life.change = now
			life.erase("animation")
		if task:
			if not life.has("animation"):
				life.animation = Marker.new()
			else:
				life.animation.advance((now-life.last_tick)/1000.0)
			life.last_tick = now
		current[key] = life
	for row in data.rows:
		if current.has(row.key) and now-current[row.key].start>=100:
			rows.append(row)
	active = current
	surface.queue_redraw()

# Có tên thì huy hiệu nằm dưới tên, kể cả lúc phồng to nhất (KiemTheMobile#426).
static func under_name(point:Vector2) -> Vector2:
	return point+Vector2(0,UNDER_NAME-NAME_RISE+BADGE*(0.5+Marker.GROW+Marker.HOP))

func render():
	surface.draw_rect(Rect2(Vector2.ZERO,size),Color("121c22"))
	if not allowed:
		surface.draw_line(Vector2(20,20),size-Vector2(20,20),Color("805754"),3)
		return
	for id in tiles:
		if positions.has(id):
			var box:Rect2 = positions[id]
			surface.draw_texture_rect(tiles[id],Rect2(size/2+(box.position-center)*SCALE,box.size*SCALE),false)
	for prop in props:
		var box:Rect2 = prop[1]
		surface.draw_texture_rect(prop[0],Rect2(size/2+(box.position-center)*SCALE,box.size*SCALE),false)
	var font := ThemeDB.fallback_font
	var marks := []
	var names := []                                          # vẽ sau cùng để dấu của NPC đứng cạnh không đè chữ
	for row in rows:
		var point:Vector2 = size/2+row.offset*SCALE
		if row.sprite:
			var span:Vector2 = row.get("icon_size",Vector2.ONE*row.width)*SCALE
			if textures.get(row.sprite):
				surface.draw_texture_rect(textures[row.sprite],Rect2(point-span/2,span),false)
			else:
				surface.draw_circle(point,span.x*0.5,row.color)
		if row.name:
			names.append([row,point-Vector2(0,NAME_RISE)])
		if row.task:
			var life:Dictionary = active[row.key]
			if textures.has("quest_badges"):
				marks.append([row.task,under_name(point) if row.name else point,BADGE,hash(row.key)%100/100.0,maxi(life.change,life.start+100)])
				continue
			var image = textures.get(life.animation.sprite(row.task))
			if image:
				var span:Vector2 = image.get_size()*10*SCALE
				surface.draw_texture_rect(image,Rect2(point-span/2,span),false)
	if marks:
		Marker.paint(surface,textures,marks,clock_ms,calm)
	for entry in names:
		Spans.draw(surface,font,Spans.read(entry[0].name,entry[0].color),entry[1],20,5,Color.BLACK)
	if not kit:
		surface.draw_rect(Rect2(Vector2.ZERO,size),Color("bc9d69"),false,2)
