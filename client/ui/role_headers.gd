extends Control

const Timing = preload("res://ui/sprite_timing.gd")
const REFERENCE := Vector2(2230,1080)
const OUTLINE := Color("16120f")
const TEXT_COLORS := {"title":Color("58ff7a"),"guild":Color("00d3ff"),"personal":Color("ff58eb")}
var font := ThemeDB.fallback_font
var generation := -1
var active := {}
var rows := []
var textures := {}
var bubbles := {}

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE

# The pooled chat view has no automatic subscription to the channel feed.
func show_chat(id:int,content:String,now:int):
	if not active.has(id):
		return
	bubbles[id] = {"text":content,"start":now,"alpha":1.0}
	queue_redraw()

func hide_chat(id:int):
	bubbles.erase(id)
	queue_redraw()

func update_rows(entries:Array,images:Dictionary,scene:int,now:int):
	if generation!=scene:
		generation = scene
		active.clear()
		bubbles.clear()
	textures = images
	rows.clear()
	var current := {}
	for row in entries:
		var life:Dictionary = active.get(row.id,{})
		if not life:
			life = {"start":now,"leader":row.leader,"mounted":row.mounted,"frames":0,"bubble_frames":0}
		current[row.id] = life
		if row.leader and life.mounted!=row.mounted:
			life.mounted = row.mounted
			life.frames = 61
		if now-life.start>=200:
			life.frames += 1
		if now-life.start>=1000:
			life.bubble_frames += 1
		var chat:Dictionary = bubbles.get(row.id,{})
		if chat:
			var elapsed:int = now-chat.start
			if elapsed>=11000:
				bubbles.erase(row.id)
			else:
				chat.alpha = clampf((11000-elapsed)/1000.0,0.0,1.0)
		if life.frames<=(60 if row.leader else 0):
			continue
		for key in ["mantle","office"]:
			row[key+"_image"] = frame(life,key,row[key],now)
		rows.append(row)
	for id in bubbles.keys():
		if not current.has(id):
			bubbles.erase(id)
	active = current
	queue_redraw()

func frame(life:Dictionary,key:String,rank:Dictionary,now:int):
	if not rank:
		life.erase(key)
		return null
	var track = life.get(key)
	if not track or not is_same(track.rank,rank):
		var timing := Timing.new()
		timing.start(rank.SpriteNames.size(),rank.AnimationSpeed)
		track = {"rank":rank,"timing":timing,"at":now}
		life[key] = track
	else:
		track.timing.advance((now-track.at)/1000.0)
		track.at = now
	if not track.timing.playing:
		return null
	return textures.get(rank.SpriteNames[track.timing.index])

func label(text:String,anchor:Vector2,size_px:int,color:Color):
	if not text:
		return
	var at := (anchor-Vector2(300,0)).round()
	draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_CENTER,600,size_px,4,Color(OUTLINE,color.a))
	draw_string(font,at,text,HORIZONTAL_ALIGNMENT_CENTER,600,size_px,color)

func meter(anchor:Vector2,dimensions:Vector2,value:int,color:Color,key:String):
	var box := Rect2((anchor-Vector2(dimensions.x*0.5,dimensions.y)).round(),dimensions.round())
	draw_rect(box,OUTLINE)
	var fill := box.grow(-1)
	fill.size.x *= value/100.0
	if fill.has_area():
		if textures.get(key):
			draw_texture_rect(textures[key],fill,false,color)
		else:
			draw_rect(fill,color)

func _draw():
	var ratio := get_viewport_rect().size/REFERENCE
	var factor := minf(ratio.x,ratio.y)
	var px := maxi(1,roundi(24*factor))
	for row in rows:
		var anchor:Vector2 = row.point
		if row.mp>=0:
			meter(anchor,Vector2(120,5)*factor,row.mp,Color.WHITE if textures.get("Scene_MPThumb") else Color("2192ff"),"Scene_MPThumb")
			anchor.y -= 6*factor
		if row.hp>=0:
			meter(anchor,Vector2(120,10)*factor,row.hp,row.hp_color,"Background_TheLuc")
			anchor.y -= 11*factor
		var right:float = anchor.x+font.get_string_size(row.name,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*0.5+factor*4
		for key in [row.team,row.pk]:
			if textures.get(key):
				var span := (Vector2(25,28) if key==row.pk else Vector2(20,25))*factor
				draw_texture_rect(textures[key],Rect2(Vector2(right,anchor.y-span.y),span),false)
				right += span.x
		for key in ["name","title","guild","personal"]:
			if row[key]:
				var tint:Color = TEXT_COLORS.get(key,row.color)
				label(row[key],anchor-Vector2(0,5*factor),px,tint)
				anchor.y -= 28*factor
		var width := 0.0
		for key in ["mantle","office"]:
			var image = row[key+"_image"]
			if image:
				width += image.get_width()*row[key].Scale*factor
		var x := anchor.x-width*0.5
		for key in ["mantle","office"]:
			var image = row[key+"_image"]
			if image:
				var span:Vector2 = image.get_size()*row[key].Scale*factor
				draw_texture_rect(image,Rect2(Vector2(x,anchor.y-span.y),span),false)
				x += span.x
		if bubbles.has(row.id) and active[row.id].bubble_frames>(5 if row.leader else 0):
			var chat:Dictionary = bubbles[row.id]
			var span := font.get_string_size(chat.text,HORIZONTAL_ALIGNMENT_LEFT,580,px)+Vector2(12,8)
			draw_rect(Rect2(row.bubble-Vector2(span.x/2,span.y),span),Color(OUTLINE,chat.alpha))
			label(chat.text,row.bubble-Vector2(0,6),px,Color(Color.WHITE,chat.alpha))
