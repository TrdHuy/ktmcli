extends Node2D
var textures := {}
var drops := preload("item_headers.gd").new()
var strip = preload("effect_strip.gd").new()
var effect_hits:Array:
	get:
		return strip.hits()
var popup = preload("effect_popup.gd").new()
var skill_bar = preload("skill_bar.gd").new()
var state := {}
var meters = preload("meters.gd").new()

func update_state(data:Dictionary):
	if data.get("effects",[]).size()!=state.get("effects",[]).size():
		print("STATUS_COUNT ",data.get("effects",[]).size())
	if state.get("progress",{}).is_empty()!=data.get("progress",{}).is_empty():
		print("PROGRESS ",not data.get("progress",{}).is_empty())
	state = data
	if data.get("loot") or drops.rows:
		drops.refresh(data.get("loot",[]))
	refresh_effects(data.get("effects",[]),data.get("margin",0.0))
	meters.refresh(data.get("vitals",{}))
	skill_bar.refresh(data,textures,get_viewport_rect().size,Time.get_ticks_msec())
	queue_redraw()

var font := ThemeDB.fallback_font
const GOLD := Color("ffdf92")
const INK := Color("14191ce8")
const Fit = preload("../fit_text.gd")
var fitted_town := ""
var town_points := 16
var town_wraps := false

func label(s:String,p:Vector2,sz:int,c:Color=Color.WHITE):
	var at := (p-Vector2(300,0)).round()
	draw_string_outline(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,600,sz,5,Color("16120f"))
	draw_string(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,600,sz,c)

# Short names stay on one line. A longer one shrinks, then takes a second line.
func fit_town(town:String,room:Vector2):
	if fitted_town==town:
		return
	fitted_town = town
	town_points = Fit.points(font,town,room,16,12,false)
	town_wraps = font.get_string_size(town,HORIZONTAL_ALIGNMENT_LEFT,-1,town_points).x>room.x
	if town_wraps:
		town_points = Fit.points(font,town,room,14)

func draw_town(area:Rect2,town:String):
	fit_town(town,area.size)
	var width := area.size.x if town_wraps else -1.0
	var block := font.get_multiline_string_size(town,HORIZONTAL_ALIGNMENT_CENTER,width,town_points)
	draw_multiline_string(font,area.position+Vector2(0,(area.size.y-block.y)/2+font.get_ascent(town_points)),town,
		HORIZONTAL_ALIGNMENT_CENTER,area.size.x,town_points,-1,GOLD)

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
		draw_town(Rect2(map_center+Vector2(-68,18),Vector2(136,37)),town_name)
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
	if not meters.connected:
		disc(gear,48)
		sprite("Bottom_Icon_NhanVat",gear,76)
		label("Cất kiếm" if armed else "Rút kiếm",gear+Vector2(0,72),18,GOLD)
	var attack:Vector2 = view-Vector2(160+pad_margin,147)+state.get("skill_shift",Vector2.ZERO)
	if state.get("bar",[]).is_empty():
		disc(attack,68)
		sprite("Bottom_Icon_KyNang",attack,106)
	if striking:
		draw_arc(attack,72,-PI/2,TAU*state.fraction-PI/2,64,Color.WHITE,5,true)
	var progress:Dictionary = state.get("progress",{})
	if not progress.is_empty():
		draw_progress(view,progress)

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
	add_child(drops)
	add_child(skill_bar)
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
