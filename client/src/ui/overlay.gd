extends Node2D
const Spans = preload("name_spans.gd")
var textures := {}
var drops := preload("item_headers.gd").new()
var strip = preload("effect_strip.gd").new()
var effect_hits:Array:
	get:
		return strip.hits()
var popup = preload("effect_popup.gd").new()
var skill_bar = preload("skill_bar.gd").new()
var pad:Node2D                                                # stick.gd, chỉ có khi đủ bộ hình mới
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
	if pad:
		pad.refresh(data.stick,textures)
	skill_bar.refresh(data,textures,get_viewport_rect().size,Time.get_ticks_msec())
	queue_redraw()

# Hình cũ kéo giãn -> món có lề của bộ Thủy Mặc.
const PLATES := {"Background_name":"hud/bien_ten","Background_TheLuc":"hud/thanh_khung","ExpBar":"hud/thanh_khung","town":"hud/bien_ban_do"}
const FILLS := {"Background_HP":"hud/ruot_mau","Background_MP":"hud/ruot_noi","Background_Physical":"hud/ruot_the","ExpBar_Thumb":"hud/ruot_exp"}
const ART := ["hud/bien_ten","hud/thanh_khung","hud/bien_ban_do","hud/ruot_mau","hud/ruot_noi","hud/ruot_the","hud/ruot_exp"]
var kit = null
var skins := {}
var zoom := 1.0                                              # cỡ chữ so với font cũ

func dress(next):
	kit = next
	font = kit.font(kit.TEXT)
	town_fit = {}
	zoom = 1.2
	pad = preload("stick.gd").new()
	add_child(pad)
	move_child(pad,0)
	for key in PLATES:
		skins[key] = kit.box(PLATES[key])
	for key in FILLS:
		skins[key] = kit.filling(FILLS[key],136)

const Fit = preload("fit_text.gd")
const Radar = preload("radar.gd")
var font := ThemeDB.fallback_font
const GOLD := Color("ffdf92")
const INK := Color("14191ce8")
const TOWN_ROOM := Vector2(136,37)
# Lòng biển mới, đo trên hình: bề ngang của tên một dòng, của dòng trên và dòng dưới khi tên có hai dòng.
const PLAQUE := [88.0,60.0,88.0]
const BASELINES := {1:[30.0],2:[23.0,37.0]}                  # chân chữ, tính từ mép trên của biển
func fit_town(town:String) -> Dictionary:
	if kit:
		return Fit.plaque(font,town,PLAQUE[0],PLAQUE[1],PLAQUE[2],16)
	return Fit.block(font,town,TOWN_ROOM,16)

func label(s:String,p:Vector2,sz:int,c:Color=Color.WHITE):
	var at := (p-Vector2(300,0)).round()
	sz = roundi(sz*zoom)
	draw_string_outline(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,600,sz,5,Color("16120f"))
	draw_string(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,600,sz,c)

var town_fit := {}                                           # đo một lần cho mỗi tên
func draw_town(middle:Vector2,town:String):
	if town_fit.get("text")!=town:
		town_fit = fit_town(town)
		town_fit.text = town
	var fitted := town_fit
	if kit:
		for i in fitted.lines.size():
			draw_string(font,middle+Vector2(-60,BASELINES[fitted.lines.size()][i]),fitted.lines[i],HORIZONTAL_ALIGNMENT_CENTER,120,fitted.points,GOLD)
		return
	var room := TOWN_ROOM
	var corner := middle+Vector2(-room.x/2,2)
	draw_multiline_string(font,corner+Vector2(0,(room.y-fitted.height)/2+font.get_ascent(fitted.points)),town,
		HORIZONTAL_ALIGNMENT_CENTER,room.x,fitted.points,-1,GOLD)

func sprite(key:String,p:Vector2,diameter:float,alpha:=1.0):
	draw_texture_rect(textures[key],Rect2(p-Vector2.ONE*diameter/2,Vector2.ONE*diameter),false,Color(1,1,1,alpha))

func draw_header(box:Rect2):
	if kit:
		draw_style_box(skins.town,box)
	else:
		draw_rect(box,INK)

func disc(p:Vector2,r:float):
	draw_circle(p,r,INK,true,-1,true)
	draw_arc(p,r,0,TAU,96,GOLD,2,true)

func plate(key:String,box:Rect2,fallback:Color):
	if kit:
		draw_style_box(skins[key],box)
	elif textures.has(key):
		draw_texture_rect(textures[key],box,false)
	else:
		draw_rect(box,fallback)

# Một thanh đang đầy value phần. inset là viền của thanh cũ, thanh mới tự chừa viền.
func gauge(frame:String,fill:String,box:Rect2,inset:float,value:float,color:Color):
	plate(frame,box,INK)
	if not kit:
		box = box.grow(-inset)
	elif skins[fill].full!=box.size.x:
		skins[fill].full = box.size.x
	box.size.x *= value
	if box.has_area():
		plate(fill,box,color)

func draw_role(title:String,view:Vector2,pad_margin:float):
	draw_set_transform(Vector2(pad_margin,0))
	var face:Vector2 = meters.FACE.get_center()
	if not kit:
		sprite("Avarta_Class",face,123.33)
	var avatar:String = state.get("portrait","Male_1")
	if textures.has(avatar):
		sprite(avatar,face,92.0 if kit else meters.FACE.size.x)
	if kit:
		draw_texture_rect(textures.Avarta_Class,kit.around("hud/khung_chan_dung",face,92),false)
	plate("Background_name",Rect2(3,131.33,138,29.33),INK)
	label(Spans.plain(title),Vector2(72,152),16,GOLD)
	sprite("Background_Level",Vector2(164,128.67),45.33)
	label(str(meters.level),Vector2(164,135),17)
	var element:String = state.get("element_icon","")
	if element and textures.has(element):
		sprite(element,Vector2(150.67,28.67),33.33)
	for j in (3 if meters.connected else 2):
		var y := 42+27*j
		gauge("Background_TheLuc",meters.FILLS[j],Rect2(202,y,136,20),3,meters.bars[j],meters.COLORS[j])
		if meters.connected:
			label(meters.labels[j],Vector2(270,y+15),14)
	draw_set_transform(Vector2.ZERO)
	if meters.connected:
		gauge("ExpBar","ExpBar_Thumb",Rect2(0,view.y-10,view.x,6.67),0,meters.bars[3],GOLD)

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
	var plaque := Radar.plaque(Radar.middle(view,pad_margin),state.get("radar_shift",0.0)) if compact else Rect2(middle+Vector2(-119,16),Vector2(238,68))
	var top := Vector2(plaque.get_center().x,plaque.position.y)
	draw_header(plaque)
	if compact:
		draw_town(top,town_name)
	else:
		label(town_name if not trial.actors else "Đo %d · %d/3"%[trial.actors,trial.window],middle+Vector2(0,45),22,GOLD)
	label("%d,%d"%[int(hero.x/20),int(hero.y/20)],top+Vector2(0,55),17)
	if state.get("radar_debug",""):
		label(state.radar_debug,top+Vector2(0,plaque.size.y+52),17)
	if not pad:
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
	for slot in strip.refresh(entries,textures,margin,get_viewport_rect().size.x):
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
