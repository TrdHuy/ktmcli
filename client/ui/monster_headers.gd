extends Control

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
var active := {}
var rows := []
var font := ThemeDB.fallback_font

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE

func update_rows(state:Dictionary,entries:Array,clips:Dictionary,monsters:Dictionary,residents:Dictionary,elements:Dictionary,textures:Dictionary,scene:int,now:int,zones:Dictionary={}):
	var redraw := not rows.is_empty()
	rows.clear()
	if generation!=scene or state.trial.actors:
		active.clear()
		generation = scene
	if not state.trial.actors:
		for entry in entries:
			var id:int = entry.actor[0]
			var monster:Dictionary = monsters.get(id,{}) if entry.hostile else {}
			if entry.hostile and (not monster or monster[9]<=0):
				continue
			var npc:Dictionary = residents.get(id,{}) if not entry.hostile and not entry.portal else {}
			var prefs:Array = entry.get("prefs",state.display)
			var hidden:bool = not entry.portal and prefs[7]!=0
			var key:Array = entry.actor
			var row:Dictionary = active.get(key,{})
			if row.is_empty() or row.hidden!=hidden:
				if not entry.portal and not hidden and not clips.has(entry.key):
					continue
				# The first animated frame starts a 500 ms height measurement.
				# Headers wait another 100 ms after being enabled.
				row = {"hidden":hidden,"ready":now+(100 if entry.portal or hidden else 600),
					"height":50 if entry.portal else (100 if hidden else 0)}
				active[key] = row
			row.seen = now
			if row.height==0 and now>=row.ready-100:
				var clip:Dictionary = clips.get(entry.key,{})
				if clip and clip.frames:
					var phase:float = entry.phase if entry.phase>=0 else fposmod(state.elapsed,1.0)
					var frame:Array = clip.frames[mini(floori(phase*clip.frames.size()),clip.frames.size()-1)]
					row.height = floori(int(frame[3])*(0.75 if npc else 5.0/6))
			if now<row.ready or row.height==0:
				continue
			var show:bool = entry.portal or prefs[3]==0
			var kind:int = monster.get(17,10)
			# Unity's setting setter reapplies the bar variant even when the flag is off.
			row.bar = kind!=10
			if not show and not row.bar:
				continue
			row.boss = row.bar and kind not in NORMAL
			row.point = state.focus+(entry.pos-Vector2(0,row.height)-state.focus)*state.zoom
			row.name = entry.title if show else ""
			var title = monster.get(3,npc.get(4))
			row.title = title if show and title is String else ""
			row.icon = null
			if row.bar:
				row.color = ELITE if row.boss else Color.WHITE
				@warning_ignore("integer_division")
				row.percent = clampi(monster[9]*100/monster[10],0,100) if monster[10]>0 else 0
				if show and elements.has(monster[4]):
					row.icon = textures.get(elements[monster[4]].icons[0])
			elif entry.portal:
				row.color = PORTAL
			elif entry.hostile or npc:
				row.color = NPC
			else:
				row.color = ZONE if zones.has(id) else GATHER
			rows.append(row)
	for key in active.keys():
		if active[key].seen!=now:
			active.erase(key)
	if redraw or rows:
		queue_redraw()

func label(text:String,anchor:Vector2,size_px:int,color:Color):
	var at := (anchor-Vector2(300,0)).round()
	draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_CENTER,600,size_px,4,OUTLINE)
	draw_string(font,at,text,HORIZONTAL_ALIGNMENT_CENTER,600,size_px,color)

func _draw():
	var ratio := get_viewport_rect().size/REFERENCE
	var factor := minf(ratio.x,ratio.y)
	var text_size := maxi(1,roundi(26*factor))
	for row in rows:
		var anchor:Vector2 = row.point
		if row.bar:
			var dimensions := (Vector2(120,15) if row.boss else Vector2(100,8))*factor
			var frame := Rect2((anchor-Vector2(dimensions.x*0.5,dimensions.y)).round(),dimensions.round())
			draw_rect(frame,OUTLINE)
			var fill := frame.grow(-1)
			fill.size.x *= row.percent/100.0
			if fill.has_area():
				draw_rect(fill,Color("f5ff00") if row.boss else Color("d73337"))
			if row.icon:
				var side := 22*factor
				var center := anchor+Vector2(dimensions.x*0.5+19.7*factor,-7.5*factor)
				draw_texture_rect(row.icon,Rect2(center-Vector2.ONE*side*0.5,Vector2.ONE*side),false)
			anchor.y -= dimensions.y
		if row.name:
			label(row.name,anchor-Vector2(0,4*factor),text_size,row.color)
		if row.title:
			label(row.title,anchor-Vector2(0,34*factor),text_size,TITLE)
