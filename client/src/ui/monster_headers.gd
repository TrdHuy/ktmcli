extends Control

const Spans = preload("name_spans.gd")
const NORMAL := [0,5,6,8,9]
const NPC := Color("f5ff2e")
const ELITE := Color("ae52ff")
const GATHER := Color("8fff2e")
const ZONE := Color("1aff05")
const PORTAL := Color("60ff38")
const TITLE := Color("00ff29")
const OUTLINE := Color("16120f")
const REFERENCE := Vector2(2230,1080)
var generation := -1
var tick := 0
var viewport_size := Vector2.ZERO
var track:Texture2D
var hp:Texture2D
var slots := preload("header_slots.gd").new()
var active := {}
var rows := []
var font := ThemeDB.fallback_font
var life_sheets := preload("life_sheets.gd").new()
var canvas:RID                                               # chỗ _draw() đang vẽ

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE

func update_rows(state:Dictionary,entries:Array,clips:Dictionary,monsters:Dictionary,residents:Dictionary,elements:Dictionary,textures:Dictionary,scene:int,now:int,zones:Dictionary={}) -> bool:
	if (not entries or state.trial.actors) and not rows and not active and not slots.declined:
		return false
	var view := get_viewport_rect().size
	var redraw:bool = view!=viewport_size or track!=textures.get("Background_TheLuc") or hp!=textures.get("Scene_HPThumb")
	track = textures.get("Background_TheLuc")
	hp = textures.get("Scene_HPThumb")
	viewport_size = view
	tick += 1
	var seen := 0
	var count := 0
	if generation!=scene or state.trial.actors:
		active.clear()
		slots.declined.clear()
		generation = scene
	if not state.trial.actors:
		# Teleports share the monster header pool. The minimap is independent.
		if slots.crowded(entries.size()):
			var sources := {}
			for entry in entries:
				var owner = monsters.get(entry.actor[0]) if entry.hostile else null
				if entry.hostile and (not owner or owner[9]<=0):
					continue
				if not entry.portal and entry.get("prefs",state.display)[7]==0 and not active.has(entry.actor):
					if not clips.has(entry.key) or entry.get("slot",0)<0:
						continue
				sources[entry.actor] = owner
			slots.reserve(sources,active,"owner")
		for entry in entries:
			if slots.declined.has(entry.actor):
				continue
			var id:int = entry.actor[0]
			var monster:Dictionary = monsters.get(id,{}) if entry.hostile else {}
			if entry.hostile and (not monster or monster[9]<=0):
				continue
			var npc:Dictionary = residents.get(id,{}) if not entry.hostile and not entry.portal else {}
			var prefs:Array = entry.get("prefs",state.display)
			var hidden:bool = not entry.portal and prefs[7]!=0
			var key:Array = entry.actor
			var row = active.get(key)
			# Reusing an ID must not carry the previous actor's slider into a new header.
			if row!=null and entry.hostile and not is_same(row.owner,monster):
				row = null
			if row==null or row.hidden!=hidden:
				if not entry.portal and not hidden and (not clips.has(entry.key) or entry.get("slot",0)<0):
					continue
				# The first animated frame starts a 500 ms height measurement.
				# Headers wait another 100 ms after being enabled.
				row = {"id":str(key),"owner":monster if entry.hostile else null,"sample":row.sample if row else 0,
					"hidden":hidden,"ready":now+(100 if entry.portal or hidden else 600),
					"height":50 if entry.portal else (100 if hidden else 0)}
				active[key] = row
			# Record HP even while the header waits for the first sprite and its
			# offset. A zero maximum leaves the most recent slider value intact.
			if entry.hostile and monster.get(10,0)!=0:
				@warning_ignore("integer_division")
				row.sample = clampi(monster[9]*100/monster[10],0,100)
			row.seen = tick
			seen += 1
			if row.height==0 and now>=row.ready-100:
				var clip:Dictionary = clips.get(entry.key,{})
				var frame:Array = entry.held.rect if entry.has("held") else []
				if clip and clip.frames and entry.get("slot",0)>=0:
					var phase:float = entry.phase if entry.phase>=0 else fposmod(state.elapsed,1.0)
					frame = clip.frames[entry.get("slot",mini(floori(phase*clip.frames.size()),clip.frames.size()-1))]
				if frame:
					var height := int(frame[3])
					@warning_ignore("integer_division")
					row.height = height*3/4 if npc else height*5/6
			if now<row.ready or row.height==0:
				continue
			var show:bool = entry.portal or prefs[3]==0
			var kind:int = monster.get(17,10)
			# Unity's setting setter reapplies the bar variant even when the flag is off.
			var bar := kind!=10
			if not show and not bar:
				continue
			var boss := bar and kind not in NORMAL
			var point:Vector2 = state.focus+(entry.pos-Vector2(0,row.height)-state.focus)*state.zoom
			var text:String = entry.title if show else ""
			var title = monster.get(3,npc.get(4))
			var subtitle:String = title if show and title is String else ""
			var icon:Texture2D
			var tint:Color
			var percent:int = row.sample if bar else 0
			if bar:
				tint = ELITE if boss else Color.WHITE
				if show and elements.has(monster[4]) and elements[monster[4]].icons:
					icon = textures.get(elements[monster[4]].icons[0])
			elif entry.portal:
				tint = PORTAL
			elif entry.hostile or npc:
				tint = NPC
			else:
				var zone:bool = key[3]=="zone" if key.size()>3 else zones.has(id)
				tint = ZONE if zone else GATHER
			if count==rows.size():
				rows.append(row)
				redraw = true
			elif not is_same(rows[count],row):
				rows[count] = row
				redraw = true
			count += 1
			if row.get("point")==point and row.bar==bar and row.boss==boss and row.name==text and row.title==subtitle and row.icon==icon and row.percent==percent and row.color==tint:
				continue
			row.point = point
			row.bar = bar
			row.boss = boss
			row.name = text
			row.title = subtitle
			row.icon = icon
			row.color = tint
			row.percent = percent
			redraw = true
	if seen<active.size():
		for key in active.keys():
			if active[key].seen!=tick:
				active.erase(key)
	if count<rows.size():
		rows.resize(count)
		redraw = true
	if redraw:
		queue_redraw()
	return redraw

# Lòng thanh máu khi đầy của một hàng, theo đúng chỗ _draw() vẽ.
func life_box(row:Dictionary) -> Rect2:
	var factor := minf(viewport_size.x/REFERENCE.x,viewport_size.y/REFERENCE.y)
	var dimensions := (Vector2(120,15) if row.boss else Vector2(100,8))*factor
	return Rect2((row.point-Vector2(dimensions.x*0.5,dimensions.y)).round(),dimensions.round()).grow(-factor)

# Tờ vẽ hoạt ảnh máu, ngay trên hàng này và dưới các hàng sau.
func life_sheet(row:Dictionary) -> RID:
	if not life_sheets.sheets.has(row.id):
		queue_redraw()
	return life_sheets.take(row.id,get_canvas_item())

# Bề dày viền của khung thanh máu.
func life_rim() -> float:
	return minf(viewport_size.x/REFERENCE.x,viewport_size.y/REFERENCE.y)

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
	font.draw_string_outline(canvas,at,part[0],align,width,size_px,4,OUTLINE)
	font.draw_string(canvas,at,part[0],align,width,size_px,part[1])

func _draw():
	var ratio := get_viewport_rect().size/REFERENCE
	var factor := minf(ratio.x,ratio.y)
	var text_size := maxi(1,roundi(26*factor))
	canvas = life_sheets.begin(get_canvas_item())
	for row in rows:
		var anchor:Vector2 = row.point
		if row.bar:
			var dimensions := (Vector2(120,15) if row.boss else Vector2(100,8))*factor
			var frame := Rect2((anchor-Vector2(dimensions.x*0.5,dimensions.y)).round(),dimensions.round())
			if track:
				track.draw_rect(canvas,frame,false)
			else:
				RenderingServer.canvas_item_add_rect(canvas,frame,OUTLINE)
			var fill := frame.grow(-factor)
			fill.size.x *= row.percent/100.0
			if fill.has_area():
				if hp and not row.boss:
					hp.draw_rect(canvas,fill,false)
				else:
					RenderingServer.canvas_item_add_rect(canvas,fill,Color("f5ff00") if row.boss else Color("d73337"))
			if row.icon:
				var side := 22*factor
				var center := anchor+Vector2(dimensions.x*0.5+19.7*factor,-7.5*factor)
				row.icon.draw_rect(canvas,Rect2(center-Vector2.ONE*side*0.5,Vector2.ONE*side),false)
			anchor.y -= dimensions.y+10*factor
		if row.name:
			label(row.name,anchor-Vector2(0,4*factor),text_size,row.color)
		if row.title:
			label(row.title,anchor-Vector2(0,(45 if row.name else 4)*factor),text_size,TITLE)
		canvas = life_sheets.after(row.id,canvas)
