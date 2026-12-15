extends Node2D
var textures := {}
var effect_hits := []
var popup = preload("res://ui/hud/effect_popup.gd").new()
var quick_hits := []
var task_hits := []
var state := {}
var meters = preload("res://ui/hud/meters.gd").new()
var bag_center := Vector2(-100,-100)

func update_state(data:Dictionary):
	if data.get("effects",[]).size()!=state.get("effects",[]).size():
		print("STATUS_COUNT ",data.get("effects",[]).size())
	if state.get("progress",{}).is_empty()!=data.get("progress",{}).is_empty():
		print("PROGRESS ",not data.get("progress",{}).is_empty())
	state = data
	meters.refresh(data.get("vitals",{}))
	queue_redraw()

var font := ThemeDB.fallback_font
const GOLD := Color("ffdf92")
const INK := Color("14191ce8")

func label(s:String,p:Vector2,sz:int,c:Color=Color.WHITE):
	var at := (p-Vector2(300,0)).round()
	draw_string_outline(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,600,sz,5,Color("16120f"))
	draw_string(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,600,sz,c)

func sprite(key:String,p:Vector2,diameter:float):
	draw_texture_rect(textures[key],Rect2(p-Vector2.ONE*diameter/2,Vector2.ONE*diameter),false)

func disc(p:Vector2,r:float):
	draw_circle(p,r,INK,true,-1,true)
	draw_arc(p,r,0,TAU,96,GOLD,2,true)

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
	draw_set_transform(Vector2(pad_margin,0))
	var face := Vector2(100,78)
	draw_rect(Rect2(100,38,220,108 if meters.connected else 83),INK)
	var colors := [Color("a43b31"),Color("3076ad"),Color("457f59"),GOLD]
	for j in (4 if meters.connected else 2):
		var y := 77+20*j
		var h := 4 if j==3 else 14
		draw_rect(Rect2(146,y,164,h),INK)
		draw_rect(Rect2(146,y,164*meters.bars[j],h),colors[j])
		if meters.connected and j<3:
			label(meters.labels[j],Vector2(231,y+12),14)
	label(title,Vector2(231,66),20,GOLD)
	disc(face,56)
	sprite("Avarta_Class",face,111)
	var avatar:String = state.get("portrait","Male_1")
	if textures.has(avatar):
		sprite(avatar,face,106)
	sprite("Background_Level",face+Vector2(33,37),39)
	label(str(meters.level),face+Vector2(33,43),17)
	draw_set_transform(Vector2.ZERO)
	var middle := Vector2(view.x/2,0)
	var compact:bool = meters.connected and not trial.actors
	var map_center := middle+Vector2(71 if compact else 0,0)
	if compact:
		draw_rect(Rect2(middle+Vector2(1,16),Vector2(140,68)),INK)
		draw_string(font,map_center+Vector2(-68,45),town_name,HORIZONTAL_ALIGNMENT_CENTER,136,16,GOLD)
	else:
		draw_rect(Rect2(middle+Vector2(-119,16),Vector2(238,68)),INK)
		label(town_name if not trial.actors else "Đo %d · %d/3"%[trial.actors,trial.window],middle+Vector2(0,45),22,GOLD)
	label("%d  ·  %d"%[int(hero.x/20),int(hero.y/20)],map_center+Vector2(0,71),17)
	var stick:Dictionary = state.stick
	sprite("Joytick",stick.center,stick.diameter)
	sprite("Joytick_Click",stick.center+stick.offset,stick.handle)
	var gear := Vector2(view.x-118-pad_margin,75)
	disc(gear,48)
	if meters.connected:
		bag_center = gear
		sprite("Bottom_Icon_TuiDo",gear,76)
	else:
		bag_center = Vector2(-100,-100)
		sprite("Bottom_Icon_NhanVat",gear,76)
		label("Cất kiếm" if armed else "Rút kiếm",gear+Vector2(0,72),18,GOLD)
	var attack := view-Vector2(160+pad_margin,147)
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
	var origin := Vector2(pad_margin+342,48)
	effect_hits.clear()
	for effect in state.get("effects",[]):
		var box:Array = effect.icon
		if box.is_empty():
			continue
		effect_hits.append([Rect2(origin,Vector2(42,42)),effect])
		draw_rect(Rect2(origin-Vector2.ONE*2,Vector2(46,46)),GOLD)
		draw_texture_rect_region(textures.skill_icons,Rect2(origin,Vector2(42,42)),Rect2(box[0],box[1],box[2],box[3]))
		if not effect.timer.is_empty():
			label(effect.timer,origin+Vector2(21,54),15)
		origin.x += 52
		if origin.x+46>middle.x-124:
			origin = Vector2(pad_margin+342,origin.y+62)
	var progress:Dictionary = state.get("progress",{})
	if not progress.is_empty():
		var corner := middle+Vector2(-180,126)
		draw_rect(Rect2(corner,Vector2(360,56)),INK)
		draw_rect(Rect2(corner+Vector2(3,32),Vector2(354*clampf(progress.percent/100.0,0,1),21)),Color("457f59"))
		label(progress.text,corner+Vector2(180,23),20,GOLD)
		label("%d%%"%progress.percent,corner+Vector2(180,49),16)
	for drop in state.get("loot",[]):
		var box:Array = drop.icon
		if box.size()==5:
			draw_texture_rect_region(textures["items%d"%int(box[0])],Rect2(drop.point-Vector2(16,16),Vector2(32,32)),Rect2(box[1],box[2],box[3],box[4]))
		if drop.title:
			label(drop.title,drop.header,17,drop.color)
	for hit in state.get("hits",[]):
		var anchor:Vector2 = state.get("focus",Vector2.ZERO)
		label(hit.text,anchor+(hit.screen-anchor)*state.get("zoom",1.0),hit.size,hit.color)
	show_tasks(state.get("tasks",[]),Vector2(pad_margin+26+state.get("task_shift",0.0),174),view.y*0.55)

func show_tasks(items:Array,corner:Vector2,limit:float):
	task_hits.clear()
	for item in items:
		var height := 44 if item.progress.is_empty() else 72
		if corner.y+height>limit:
			break
		task_hits.append([Rect2(corner,Vector2(420,height)),item.id])
		draw_rect(Rect2(corner,Vector2(420,height)),INK)
		var color := Color("85e49e") if item.done else GOLD
		draw_rect(Rect2(corner,Vector2(3,height)),color)
		draw_string(font,corner+Vector2(14,28),item.title,HORIZONTAL_ALIGNMENT_LEFT,390,20,color)
		if not item.progress.is_empty():
			draw_string(font,corner+Vector2(14,55),"Tiến độ: "+item.progress,HORIZONTAL_ALIGNMENT_LEFT,390,18)
		corner.y += height+4

func _ready():
	add_child(popup)
	visibility_changed.connect(popup.hide)

func inspect_effect(point:Vector2) -> bool:
	for hit in effect_hits:
		if hit[0].has_point(point):
			popup.display(hit[1],hit[0].position,textures.skill_icons)
			return true
	return false
