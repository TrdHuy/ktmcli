extends Control

const Timing = preload("sprite_timing.gd")
const Spans = preload("name_spans.gd")
const REFERENCE := Vector2(2230,1080)
const OUTLINE := Color("16120f")
const TEXT_COLORS := {"title":Color("58ff7a"),"guild":Color("00d3ff"),"personal":Color("ff58eb")}
var font := ThemeDB.fallback_font
var life_sheets := preload("life_sheets.gd").new()
var canvas:RID                                               # chỗ _draw() đang vẽ
var generation := -1
var slots := preload("header_slots.gd").new()
var admitted := []
var active := {}
var rows := []
var textures := {}
var bubbles := {}
var viewport_size := Vector2.ZERO
var tick := 0

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE

# The pooled chat view has no automatic subscription to the channel feed.
func show_chat(id:int,content:String,now:int,keep_seconds:=10.0):
	if not active.has(id):
		return
	bubbles[id] = {"text":content,"fade":now+maxi(0,roundi(keep_seconds*1000.0)),
		"alpha":1.0,"point":Vector2.ZERO,"paragraph":null,"ready":false,"sample":now}
	queue_redraw()

func hide_chat(id:int):
	if bubbles.erase(id):
		queue_redraw()

func update_chat(row:Dictionary,now:int,ready:bool) -> bool:
	var chat:Dictionary = bubbles[row.id]
	var alpha := clampf(1.0-(now-chat.fade)/1000.0,0.0,1.0)
	if alpha<=0:
		bubbles.erase(row.id)
		return chat.ready
	if not ready:
		return false
	var changed:bool = not chat.ready or chat.alpha!=alpha
	chat.alpha = alpha
	if not chat.ready or (not row.leader and now-chat.sample>=100):
		if chat.point!=row.bubble:
			changed = true
		chat.point = row.bubble
		chat.sample = now
	chat.ready = true
	return changed

# covered: the loading screen still hides the scene.
func update_rows(entries:Array,images:Dictionary,scene:int,now:int,covered:=false) -> bool:
	admitted = entries
	if not entries and not active and not rows:
		slots.declined.clear()
		return false
	var view := get_viewport_rect().size
	var changed := view!=viewport_size or not is_same(images,textures)
	viewport_size = view
	if generation!=scene:
		generation = scene
		active.clear()
		slots.declined.clear()
		bubbles.clear()
		changed = true
	tick += 1
	textures = images
	var count := 0
	if slots.crowded(entries.size()):
		var sources := {}
		for row in entries:
			sources[row.id] = row.get("serial",0)
		slots.reserve(sources,active,"serial")
		admitted = entries.filter(func(row): return not slots.declined.has(row.id))
	for row in admitted:
		var life = active.get(row.id)
		var serial:int = row.get("serial",0)
		if life==null or life.leader!=row.leader or life.serial!=serial:
			if bubbles.erase(row.id):
				changed = true
			life = {"serial":serial,"start":now,"leader":row.leader,"mounted":row.mounted,"frames":0,"bubble_frames":0}
			active[row.id] = life
			if covered:
				# Unity waits for the camera to settle on a new character. Behind the
				# loading screen that wait would outlast it by a second (#282).
				life.frames = 61
		# A zero maximum skips the slider update. A hidden slider still accepts
		# valid samples while the role is present, even during the initial delay.
		if row.has("hp_sample"):
			if row.hp_sample>=0:
				life.hp = row.hp_sample
			if row.mp_sample>=0:
				life.mp = row.mp_sample
			if row.hp>=0:
				row.hp = life.get("hp",0)
			if row.mp>=0:
				row.mp = life.get("mp",0)
		life.seen = tick
		if row.leader and life.mounted!=row.mounted:
			life.mounted = row.mounted
			life.frames = 61
		var skip := 60 if row.leader else 0
		if life.frames<=skip and now-life.start>=200:
			life.frames += 1
		if row.leader and life.bubble_frames<=5 and now-life.start>=1000:
			life.bubble_frames += 1
		if bubbles.has(row.id):
			var ready:bool = life.bubble_frames>5 if row.leader else now-life.start>=1100
			if update_chat(row,now,ready):
				changed = true
		if life.frames<=skip:
			continue
		row.mantle_image = frame(life,"mantle",row.mantle,now) if row.mantle or life.has("mantle") else null
		row.office_image = frame(life,"office",row.office,now) if row.office or life.has("office") else null
		# Hold a visual snapshot even when a caller updates the same row in place.
		if count==rows.size():
			rows.append(row.duplicate())
			changed = true
		elif rows[count]!=row:
			rows[count] = row.duplicate()
			changed = true
		count += 1
	if count<rows.size():
		rows.resize(count)
		changed = true
	if admitted.size()<active.size():
		for id in active.keys():
			if active[id].seen!=tick:
				active.erase(id)
				if bubbles.erase(id):
					changed = true
	if changed:
		queue_redraw()
	return changed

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
	var parts := Spans.read(text,color)
	if parts.size()==1:
		draw_run(parts[0],(anchor-Vector2(300,0)).round(),HORIZONTAL_ALIGNMENT_CENTER,600,size_px)
		return
	var widths := parts.map(func(part): return font.get_string_size(part[0],HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x)
	var x:float = -widths.reduce(func(sum,width): return sum+width,0.0)/2
	for i in parts.size():
		draw_run(parts[i],(anchor+Vector2(x,0)).round(),HORIZONTAL_ALIGNMENT_LEFT,-1,size_px)
		x += widths[i]

func draw_run(part:Array,at:Vector2,align:HorizontalAlignment,width:float,size_px:int):
	font.draw_string_outline(canvas,at,part[0],align,width,size_px,4,Color(OUTLINE,part[1].a))
	font.draw_string(canvas,at,part[0],align,width,size_px,part[1])

func scaling() -> float:
	var view := get_viewport_rect().size
	return minf(view.x/REFERENCE.x,view.y/REFERENCE.y)

# Từ chỗ đặt nhãn lên mép trên của dòng cao nhất, tính như _draw().
func height(row:Dictionary) -> float:
	var tall := 63.0
	for key in ["name","guild","title","personal"]:
		if row[key]:
			tall += 34
	if row.office_image:
		tall += row.office_image.get_size().y*row.office.Scale
	return tall*scaling()

# Chỗ các nhãn của một hàng chiếm trên màn, tính như _draw().
func area(row:Dictionary) -> Rect2:
	var factor := scaling()
	var px := maxi(1,roundi(24*factor))
	var half := 50.0*factor
	for key in ["name","guild","title","personal"]:
		if row[key]:
			var plain := "".join(Spans.read(row[key],Color.WHITE).map(func(part): return part[0]))
			half = maxf(half,font.get_string_size(plain,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x/2)
	if row.office_image:
		half = maxf(half,row.office_image.get_size().x*row.office.Scale*factor/2)
	var left := half
	if row.mantle_image:
		left = maxf(left,143*factor+row.mantle_image.get_size().x*row.mantle.Scale*factor/2)
	var tall := height(row)
	return Rect2(row.point-Vector2(left,tall),Vector2(left+half,tall))

# Lòng thanh máu khi đầy, tính như bars().
func life_box(row:Dictionary) -> Rect2:
	var factor := minf(viewport_size.x/REFERENCE.x,viewport_size.y/REFERENCE.y)
	return Rect2(row.point-Vector2(49,43.10898+(16 if row.mp>=0 else 9))*factor,Vector2(98,9)*factor)

# Tờ vẽ hoạt ảnh máu, ngay trên hàng này và dưới các hàng sau.
func life_sheet(row:Dictionary) -> RID:
	if not life_sheets.sheets.has(row.id):
		queue_redraw()
	return life_sheets.take(row.id,get_canvas_item())

# Bề dày viền của khung thanh máu.
func life_rim() -> float:
	return minf(viewport_size.x/REFERENCE.x,viewport_size.y/REFERENCE.y)

func bars(row:Dictionary,anchor:Vector2,factor:float) -> float:
	var height := (10 if row.hp>=0 else 0)+(5 if row.mp>=0 else 0)+(2 if row.hp>=0 and row.mp>=0 else 0)
	if height:
		var box := Rect2(anchor-Vector2(50,height)*factor,Vector2(100,height)*factor)
		if textures.get("Background_TheLuc"):
			textures.Background_TheLuc.draw_rect(canvas,box,false)
		else:
			RenderingServer.canvas_item_add_rect(canvas,box,OUTLINE)
		if row.hp>0:
			RenderingServer.canvas_item_add_rect(canvas,Rect2(box.position+Vector2.ONE*factor,Vector2(98*row.hp/100.0,9)*factor),row.hp_color)
		if row.mp>0:
			var fill := Rect2(anchor-Vector2(49,5)*factor,Vector2(98*row.mp/100.0,4)*factor)
			if textures.get("Scene_MPThumb"):
				textures.Scene_MPThumb.draw_rect(canvas,fill,false)
			else:
				RenderingServer.canvas_item_add_rect(canvas,fill,Color("2192ff"))
	var middle := anchor-Vector2(0,9.7838)*factor
	if textures.get(row.team):
		textures[row.team].draw_rect(canvas,Rect2(middle+Vector2(61.2,-12.5)*factor,Vector2(20,25)*factor),false)
	if textures.get(row.pk):
		textures[row.pk].draw_rect(canvas,Rect2(middle+Vector2(-86.1,-14)*factor,Vector2(25,28)*factor),false)
	return 19.5676 if height or row.team or row.pk else 0.0

func chat_layout(chat:Dictionary,factor:float) -> Rect2:
	if not chat.paragraph or chat.factor!=factor:
		var paragraph := TextParagraph.new()
		paragraph.width = 330*factor
		paragraph.break_flags = TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
		paragraph.add_string(chat.text,font,maxi(1,roundi(26*factor)))
		chat.paragraph = paragraph
		chat.factor = factor
	var span := Vector2(350*factor,chat.paragraph.get_size().y+20*factor)
	return Rect2(chat.point-Vector2(span.x/2,span.y),span)

func _draw():
	var ratio := get_viewport_rect().size/REFERENCE
	var factor := minf(ratio.x,ratio.y)
	var px := maxi(1,roundi(24*factor))
	canvas = life_sheets.begin(get_canvas_item())
	for row in rows:
		var anchor:Vector2 = row.point
		if row.mantle_image:
			var span:Vector2 = row.mantle_image.get_size()*row.mantle.Scale*factor
			var origin:Vector2 = anchor-Vector2(143,20)*factor-Vector2(span.x/2,span.y)
			row.mantle_image.draw_rect(canvas,Rect2(origin,span),false)
		# The right column sits above the mantle and has its own bottom pivot.
		anchor.y -= 43.10898*factor
		anchor.y -= bars(row,anchor,factor)*factor
		for key in ["name","guild","title","personal"]:
			if row[key]:
				var tint:Color = TEXT_COLORS.get(key,row.color)
				label(row[key],anchor-Vector2(0,10*factor),px,tint)
				anchor.y -= 34*factor
		if row.office_image:
			var span:Vector2 = row.office_image.get_size()*row.office.Scale*factor
			row.office_image.draw_rect(canvas,Rect2(anchor-Vector2(span.x/2,span.y),span),false)
		canvas = life_sheets.after(row.id,canvas)
	for id in bubbles:
		var chat:Dictionary = bubbles[id]
		if not chat.ready:
			continue
		var area := chat_layout(chat,factor)
		var color := Color(Color.WHITE,chat.alpha)
		if textures.get("Background_Chat"):
			textures.Background_Chat.draw_rect(canvas,area,false,color)
		else:
			RenderingServer.canvas_item_add_rect(canvas,area,Color(OUTLINE,chat.alpha))
		chat.paragraph.draw(canvas,area.position+Vector2.ONE*10*factor,color)
