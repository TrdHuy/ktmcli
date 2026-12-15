extends Control

const Marker = preload("res://ui/quest_marker.gd")
const SIZE := 116.0
const SCALE := SIZE/1200.0
var generation := -1
var active := {}
var rows := []
var center := Vector2.ZERO
var tiles := {}
var positions := {}
var textures := {}
var clock_ms := 0
var allowed := false

func _ready():
	hide()
	size = Vector2.ONE*SIZE
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE

func contains(point:Vector2) -> bool:
	return is_visible_in_tree() and get_global_rect().grow(4).has_point(point)

func refresh(data:Dictionary,images:Dictionary,boxes:Dictionary,icons:Dictionary,scene:int,now:int):
	visible = not data.is_empty()
	if visible:
		position = Vector2(data.get("anchor",data.focus).x-119,6)
	allowed = visible and data.allowed
	if generation!=scene or not allowed:
		active.clear()
		generation = scene
	rows.clear()
	if not allowed:
		tiles = {}
		positions = {}
		textures = {}
		if visible:
			queue_redraw()
		return
	center = data.focus
	tiles = images
	positions = boxes
	textures = icons
	clock_ms = now
	var current := {}
	for row in data.rows:
		var life:Dictionary = active.get(row.key,{})
		if not life:
			life = {"start":now,"state":row.task,"change":now}
		elif life.state!=row.task:
			life.state = row.task
			life.change = now
		current[row.key] = life
		if now-life.start>=100:
			rows.append(row)
	active = current
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("121c22"))
	if not allowed:
		draw_line(Vector2(20,20),size-Vector2(20,20),Color("805754"),3)
		return
	for id in tiles:
		if positions.has(id):
			var box:Rect2 = positions[id]
			draw_texture_rect(tiles[id],Rect2(size/2+(box.position-center)*SCALE,box.size*SCALE),false)
	var font := ThemeDB.fallback_font
	for row in rows:
		var point:Vector2 = size/2+row.offset*SCALE
		if row.sprite:
			var span:Vector2 = Vector2.ONE*row.width*SCALE
			if textures.get(row.sprite):
				draw_texture_rect(textures[row.sprite],Rect2(point-span/2,span),false)
			else:
				draw_circle(point,span.x*0.5,row.color)
		if row.name:
			var at := point-Vector2(100,50*SCALE)
			draw_string_outline(font,at,row.name,HORIZONTAL_ALIGNMENT_CENTER,200,12,3,Color.BLACK)
			draw_string(font,at,row.name,HORIZONTAL_ALIGNMENT_CENTER,200,12,row.color)
		if row.task:
			var image = textures.get(Marker.frame(row.task,clock_ms-active[row.key].change))
			if image:
				var span:Vector2 = image.get_size()*10*SCALE
				draw_texture_rect(image,Rect2(point-span/2,span),false)
	draw_rect(Rect2(Vector2.ZERO,size),Color("bc9d69"),false,2)
