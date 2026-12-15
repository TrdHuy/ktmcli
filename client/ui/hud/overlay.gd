extends Node2D
var textures := {}
var strip = preload("res://ui/hud/effect_strip.gd").new()
var effect_hits:Array:
	get:
		return strip.hits()
var popup = preload("res://ui/hud/effect_popup.gd").new()
var quick_hits := []
var state := {}
var meters = preload("res://ui/hud/meters.gd").new()

func update_state(data:Dictionary):
	if data.get("effects",[]).size()!=state.get("effects",[]).size():
		print("STATUS_COUNT ",data.get("effects",[]).size())
	if state.get("progress",{}).is_empty()!=data.get("progress",{}).is_empty():
		print("PROGRESS ",not data.get("progress",{}).is_empty())
	state = data
	refresh_effects(data.get("effects",[]),data.get("margin",0.0))
	meters.refresh(data.get("vitals",{}))
	queue_redraw()

var font := ThemeDB.fallback_font
const GOLD := Color("ffdf92")
const INK := Color("14191ce8")

func label(s:String,p:Vector2,sz:int,c:Color=Color.WHITE):
	var at := (p-Vector2(300,0)).round()
	draw_string_outline(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,600,sz,5,Color("16120f"))
	draw_string(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,600,sz,c)

func sprite(key:String,p:Vector2,diameter:float,alpha:=1.0):
	draw_texture_rect(textures[key],Rect2(p-Vector2.ONE*diameter/2,Vector2.ONE*diameter),false,Color(1,1,1,alpha))

func disc(p:Vector2,r:float):
	draw_circle(p,r,INK,true,-1,true)
	draw_arc(p,r,0,TAU,96,GOLD,2,true)

func plate(key:String,box:Rect2,fallback:Color):
	if textures.has(key):
		draw_texture_rect(textures[key],box,false)
	else:
		draw_rect(box,fallback)

func draw_role(title:String,view:Vector2,pad_margin:float):
	draw_set_transform(Vector2(pad_margin,0))
	var face:Vector2 = meters.FACE.get_center()
	sprite("Avarta_Class",face,123.33)
	var avatar:String = state.get("portrait","Male_1")
	if textures.has(avatar):
		sprite(avatar,face,meters.FACE.size.x)
	plate("Background_name",Rect2(3,131.33,138,29.33),INK)
	label(title,Vector2(72,152),16,GOLD)
	sprite("Background_Level",Vector2(164,128.67),45.33)
	label(str(meters.level),Vector2(164,135),17)
	var element:String = state.get("element_icon","")
	if element and textures.has(element):
		sprite(element,Vector2(150.67,28.67),33.33)
	for j in (3 if meters.connected else 2):
		var y := 42+27*j
		plate("Background_TheLuc",Rect2(202,y,136,20),INK)
		if meters.bars[j]>0:
			plate(meters.FILLS[j],Rect2(205,y+3,130*meters.bars[j],14),meters.COLORS[j])
		if meters.connected:
			label(meters.labels[j],Vector2(270,y+15),14)
	draw_set_transform(Vector2.ZERO)
	if meters.connected:
		var exp_bar := Rect2(0,view.y-10,view.x,6.67)
		plate("ExpBar",exp_bar,INK)
		exp_bar.size.x *= meters.bars[3]
		if exp_bar.has_area():
			plate("ExpBar_Thumb",exp_bar,GOLD)

func _draw():
	if state.is_empty():
		return
	var view := get_viewport_rect().size
	var pad_margin:float = state.margin
	var title:String = state.title
	var town_name:String = state.town
	var hero:Vector2 = state.hero
	var trial:Dictionary = state.trial
	var armed:bool = state.armed
	var striking:bool = state.striking
	draw_role(title,view,pad_margin)
	var middle := Vector2(view.x/2,0)
	var compact:bool = meters.connected and not trial.actors
	var map_center := middle+Vector2(71 if compact else 0,state.get("radar_shift",0.0))
	if compact:
		draw_rect(Rect2(map_center+Vector2(-70,16),Vector2(140,68)),INK)
		draw_string(font,map_center+Vector2(-68,45),town_name,HORIZONTAL_ALIGNMENT_CENTER,136,16,GOLD)
	else:
		draw_rect(Rect2(middle+Vector2(-119,16),Vector2(238,68)),INK)
		label(town_name if not trial.actors else "Đo %d · %d/3"%[trial.actors,trial.window],middle+Vector2(0,45),22,GOLD)
	label("%d,%d"%[int(hero.x/20),int(hero.y/20)],map_center+Vector2(0,71),17)
	if state.get("radar_debug",""):
		label(state.radar_debug,map_center+Vector2(0,93),17)
	var stick:Dictionary = state.stick
	sprite("Joytick",stick.center,stick.diameter,stick.alpha)
	sprite("Joytick_Click",stick.center+stick.offset,stick.handle,stick.alpha)
	var gear := Vector2(view.x-118-pad_margin,75)
	if meters.connected:
		var slot:Rect2 = state.get("bag_slot",Rect2())
		if slot.has_area():
			sprite("Bottom_Icon_TuiDo",slot.get_center(),slot.size.x)
	else:
		disc(gear,48)
		sprite("Bottom_Icon_NhanVat",gear,76)
		label("Cất kiếm" if armed else "Rút kiếm",gear+Vector2(0,72),18,GOLD)
	var attack:Vector2 = view-Vector2(160+pad_margin,147)+state.get("skill_shift",Vector2.ZERO)
	disc(attack,68)
	quick_hits.clear()
	var bar:Array = state.get("bar",[])
	if bar.is_empty():
		sprite("Bottom_Icon_KyNang",attack,106)
	else:
		for i in bar.size():
			var center:Vector2 = attack if i==0 else attack+Vector2.LEFT.rotated((i-1)*0.53)*154
			var width := 94.0 if i==0 else 58.0
			if i>0:
				quick_hits.append([center,i])
				disc(center,36)
			if bar[i].is_empty():
				label("+",center+Vector2(0,7),22,GOLD)
				continue
			var box:Array = bar[i].icon
			var tile := Rect2(center-Vector2.ONE*width/2,Vector2.ONE*width)
			if not box.is_empty():
				draw_texture_rect_region(textures.skill_icons,tile,Rect2(box[0],box[1],box[2],box[3]))
			var timer:Dictionary = bar[i].timer
			if timer.left>0 and timer.duration>0:
				draw_rect(tile,Color("0c1116af"))
				draw_arc(center,width*0.65,-PI/2,TAU*clampf(timer.left/timer.duration,0,1)-PI/2,48,GOLD,4,true)
				label("%d"%ceili(timer.left),center+Vector2(0,8),24)
		var aura:Dictionary = state.get("aura",{})
		var point := attack+Vector2(99,-108)
		quick_hits.append([point,5])
		disc(point,36)
		if aura and aura.icon:
			var region:Array = aura.icon
			draw_texture_rect_region(textures.skill_icons,Rect2(point-Vector2(29,29),Vector2(58,58)),Rect2(region[0],region[1],region[2],region[3]))
		else:
			label("+" if not aura else "◉",point+Vector2(0,7),22,GOLD)
		if aura and aura.active:
			draw_arc(point,37,0,TAU,48,GOLD,4,true)
	if striking:
		draw_arc(attack,72,-PI/2,TAU*state.fraction-PI/2,64,Color.WHITE,5,true)
	var progress:Dictionary = state.get("progress",{})
	if not progress.is_empty():
		draw_progress(view,progress)
	for drop in state.get("loot",[]):
		if drop.title:
			label(drop.title,drop.header,17,drop.color)
	for hit in state.get("hits",[]):
		var anchor:Vector2 = state.get("focus",Vector2.ZERO)
		label(hit.text,anchor+(hit.screen-anchor)*state.get("zoom",1.0),hit.size,hit.color)

static func progress_frame(view:Vector2) -> Rect2:
	var factor := minf(view.x/2230,view.y/1080)
	return Rect2(Vector2(view.x/2,view.y)-Vector2(216.5,301.5)*factor,Vector2(433,35)*factor)

func draw_progress(view:Vector2,progress:Dictionary):
	var frame := progress_frame(view)
	var factor := frame.size.y/35
	var fill := frame.grow(-3*factor)
	fill.size.x *= clampf(progress.percent/100.0,0,1)
	if textures.has("Loading_NhatDo") and textures.has("Loading_NhatDo_Load"):
		draw_texture_rect(textures.Loading_NhatDo,frame,false)
		if fill.has_area():
			draw_texture_rect(textures.Loading_NhatDo_Load,fill,false)
	else:
		draw_rect(frame,INK)
		draw_rect(fill,Color("457f59"))
	var font_size := maxi(1,roundi(26*factor))
	label(progress.text,frame.get_center()+Vector2(0,46.7)*factor,font_size,Color("00ff7c"))
	label("%d%%"%progress.percent,frame.get_center()+Vector2(0,9)*factor,font_size)

func _ready():
	add_child(strip)
	add_child(popup)
	visibility_changed.connect(popup.hide)

func refresh_effects(entries:Array,margin:float):
	for slot in strip.refresh(entries,textures.get("skill_icons"),margin,get_viewport_rect().size.x):
		slot.button.pressed.connect(open_effect.bind(slot))

func open_effect(slot:Dictionary):
	var rect:Rect2 = slot.button.get_global_rect()
	popup.display(slot.effect,rect.position+Vector2(rect.size.x/2,0),slot.picture.texture)

func inspect_effect(point:Vector2) -> bool:
	for hit in effect_hits:
		if hit[0].has_point(point):
			open_effect(hit[1])
			return true
	return false
