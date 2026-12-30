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
const Trail = preload("thanh_tre.gd")
# Nhịp của lớp phủ thanh máu, đo từ video mẫu của KiemTheMobile#430.
const RHYTHM := {"chung":{"giam_chuyen_dong":false,"do_sang":1.0,"cuong_do":1.0},
	"thanh":{"chay_ms":32,"cho_ms":170,"tut_ms":420,"hoi_ms":600,"nguy":preload("meters.gd").LOW,"nhip_ms":1800}}
var trails := []                                             # lớp phủ của thanh máu, chỉ hiện khi vừa đổi hoặc máu thấp

func update_state(data:Dictionary):
	if data.get("effects",[]).size()!=state.get("effects",[]).size():
		print("STATUS_COUNT ",data.get("effects",[]).size())
	if state.get("progress",{}).is_empty()!=data.get("progress",{}).is_empty():
		print("PROGRESS ",not data.get("progress",{}).is_empty())
	state = data
	if data.get("loot") or drops.rows:
		drops.refresh(data.get("loot",[]))
	refresh_effects(data.get("effects",[]),data.get("margin",0.0))
	var running:bool = meters.connected
	meters.refresh(data.get("vitals",{}))
	follow_meters(running)
	seat(get_viewport_rect().size,data.get("margin",0.0))
	if pad:
		pad.refresh(data.stick,textures)
	skill_bar.refresh(data,textures,get_viewport_rect().size,Time.get_ticks_msec())
	queue_redraw()

# Hình cũ kéo giãn -> món có lề của bộ Thủy Mặc.
const PLATES := {"Background_name":"hud/bien_ten","Background_TheLuc":"hud/thanh_khung","ExpBar":"hud/thanh_khung","town":"hud/bien_ban_do"}
const FILLS := {"Background_HP":"hud/ruot_mau","Background_MP":"hud/ruot_noi","Background_Physical":"hud/ruot_the","ExpBar_Thumb":"hud/ruot_exp"}
const ART := ["chung/nen","chung/dau_muc","chung/nhan_nho","hud/bang_muc_chat","hud/bien_ten","hud/thanh_khung","hud/bien_ban_do","hud/ruot_mau","hud/ruot_noi","hud/ruot_the","hud/ruot_exp"]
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
	paper = sheet(kit,"hud/nen_vai",Rect2(0.42,0.0,0.58,0.27))
	add_child(paper)
	move_child(paper,0)
	town_paper = sheet(kit,"hud/nen_ten_ban_do",Rect2(0.03,0.7,0.94,0.3))
	add_child(town_paper)
	skins.brush = kit.image("hud/bang_muc_chat")
	skins.stroke = kit.image("chung/dau_muc")
	skins.level = kit.box("chung/nhan_nho")
	for key in ICONS:
		icons.append(kit.image(key))
	for key in PLATES:
		skins[key] = kit.box(PLATES[key])
	for key in FILLS:
		skins[key] = kit.filling(FILLS[key],136)
	var trail := Trail.new()
	trail.nap(preload("thanh.gdshader"),null,RHYTHM)
	add_child(trail)
	move_child(trail,0)
	trails.append(trail)
	trail.size = GAUGE.size
	skins.Background_HP.full = GAUGE.size.x
	trail.cot = skins.Background_HP.columns(Rect2(Vector2.ZERO,GAUGE.size))
	follow_meters(false)

const Fit = preload("fit_text.gd")
var font := ThemeDB.fallback_font
const GOLD := Color("ffdf92")
const INK := Color("14191ce8")
const TOWN_ROOM := Vector2(136,37)
# Tờ giấy tên bản đồ của radar.gd, khung 2230x1080: bề ngang của tên một dòng, của dòng trên và dòng dưới khi tên có hai dòng.
const PLAQUE := [236.0,220.0,220.0]
const BASELINES := {1:[42.0],2:[29.0,54.0]}                  # chân chữ, tính từ mép trên của giấy
func fit_town(town:String) -> Dictionary:
	if kit:
		return Fit.plaque(font,town,PLAQUE[0],PLAQUE[1],PLAQUE[2],31)
	return Fit.block(font,town,TOWN_ROOM,16)

func label(s:String,p:Vector2,sz:int,c:Color=Color.WHITE):
	var at := (p-Vector2(300,0)).round()
	sz = roundi(sz*zoom)
	draw_string_outline(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,600,sz,5,Color("16120f"))
	draw_string(font,at,s,HORIZONTAL_ALIGNMENT_CENTER,600,sz,c)

var town_fit := {}                                           # đo một lần cho mỗi tên
func draw_town(plaque:Rect2,town:String,cell:String):
	if town_fit.get("text")!=town:
		town_fit = fit_town(town)
		town_fit.text = town
	var fitted := town_fit
	var middle := Vector2(plaque.get_center().x,plaque.position.y)
	if kit:
		town_paper.position = plaque.position
		town_paper.size = plaque.size
		draw_set_transform(middle,0,Vector2.ONE*plaque.size.y/104)
		draw_texture_rect(skins.brush,Rect2(-152,6,304,50 if fitted.lines.size()==1 else 60),false)
		for i in fitted.lines.size():
			kit.inscribe(self,fitted.lines[i],Vector2(-150,BASELINES[fitted.lines.size()][i]),300,fitted.points)
		draw_string(font,Vector2(-150,88),"(%s)"%cell,HORIZONTAL_ALIGNMENT_CENTER,300,29,kit.INK)
		draw_set_transform(Vector2.ZERO)
		return
	draw_rect(plaque,INK)
	label(cell,middle+Vector2(0,plaque.size.y-6),17)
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

# Cụm nhân vật, đo theo khung 2230x1080 từ góc trên trái: chân dung, tên, ba thanh, biển cấp.
const PAPER := Rect2(186,16,634,254)
const NAME := Rect2(272,22,380,60)
const LEVEL := Rect2(70,231,184,56)
const GAUGE := Rect2(338,111,398,18)                         # thanh thứ nhất, hai thanh sau cách nhau STEP
const STEP := 48.0
const ZOOMED := ["Background_TheLuc","Background_HP","Background_MP","Background_Physical","level"]     # khung 9 mảnh vẽ trong cụm này
const WORDS := ["Sinh lực","Nội lực","Thể lực"]
const ICONS := ["hud/bt_mau","hud/bt_noi","hud/bt_the"]      # có trong gói thì hiện, không thì chỉ có chữ
var icons := []
var paper:TextureRect
var town_paper:TextureRect
var portrait := Control.new()                                # một node riêng để co lại khi chạm, xem profile.gd
var face := TextureRect.new()
var ring := TextureRect.new()
var name_fit := {}

# Tờ giấy mép loang sau một cụm chữ. Gói có hình vẽ riêng thì dùng hình đó, chưa có thì cắt một mảnh của tờ giấy chung.
static func sheet(kit,key:String,part:Rect2) -> TextureRect:
	var ready:bool = kit.ready([key])
	var node:TextureRect = kit.picture(key if ready else "chung/nen",Rect2(),TextureRect.STRETCH_SCALE)
	if not ready:
		var look := ShaderMaterial.new()
		look.shader = preload("paper_edge.gdshader")
		look.set_shader_parameter("part",Vector4(part.position.x,part.position.y,part.size.x,part.size.y))
		node.material = look
	node.show_behind_parent = true
	return node

# Chân dung, tên và ba thanh, theo điểm của màn.
func cluster() -> Rect2:
	var view := get_viewport_rect().size
	var factor := minf(view.x/2230,view.y/1080)
	var box := PAPER.merge(meters.FACE)
	return Rect2(box.position*factor+Vector2(state.get("margin",0.0),0),box.size*factor)

# running là false khi vừa có số: đặt thẳng, không coi là vừa mất hay vừa hồi máu.
func follow_meters(running:bool):
	for j in trails.size():
		if running and meters.connected:
			trails[j].dat(meters.bars[j])
		else:
			trails[j].day = meters.bars[j]
			trails[j].yen()
			if meters.connected:                               # máu đang thấp sẵn thì viền đỏ hiện luôn, không thì tự ẩn
				trails[j].show()
				trails[j].set_process(true)

func seat(view:Vector2,margin:float):
	var factor := minf(view.x/2230,view.y/1080)
	for j in trails.size():
		trails[j].position = (GAUGE.position+Vector2(0,STEP*j))*factor+Vector2(margin,0)
		trails[j].scale = Vector2.ONE*factor
	var center:Vector2 = meters.FACE.size/2
	portrait.position = meters.FACE.position*factor+Vector2(margin,0)
	portrait.scale = Vector2.ONE*factor
	face.texture = textures.get(state.get("portrait","Male_1"))
	ring.texture = textures.get("Avarta_Class")
	if kit:
		var box:Rect2 = kit.around("hud/khung_chan_dung",center,meters.FACE.size.x)
		ring.position = box.position
		ring.size = box.size
		paper.position = PAPER.position*factor+Vector2(margin,0)
		paper.size = PAPER.size*factor

# Chữ trên giấy màu mực. Màn chưa mặc bộ mới thì không có giấy, chữ trắng viền tối.
func write(text:String,left:Vector2,width:float,points:int,align:=HORIZONTAL_ALIGNMENT_LEFT):
	if kit:
		draw_string(font,left,text,align,width,points,kit.INK)
	else:
		draw_string_outline(font,left,text,align,width,points,6,Color("16120f"))
		draw_string(font,left,text,align,width,points)

func draw_role(title:String,view:Vector2,pad_margin:float):
	var factor := minf(view.x/2230,view.y/1080)
	var zoom := Transform2D(0,Vector2.ONE*factor,0,Vector2(pad_margin,0))
	draw_set_transform_matrix(zoom)
	for key in ZOOMED if kit else []:
		skins[key].base = zoom
	if name_fit.get("title")!=title:
		var text := Spans.plain(title)
		name_fit = {"title":title,"text":text,"points":Fit.points(font,text,NAME.size-Vector2(20,0),40,18,false)}
		name_fit.width = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,name_fit.points).x
	var line := NAME.position+Vector2(0,NAME.size.y/2+name_fit.points*0.36)
	if kit:
		draw_texture_rect(skins.stroke,Rect2(NAME.position-Vector2(52,0),Vector2(maxf(240,name_fit.width)+150,NAME.size.y)),false)
	draw_string_outline(font,line,name_fit.text,HORIZONTAL_ALIGNMENT_LEFT,-1,name_fit.points,6,Color("16120f"))
	draw_string(font,line,name_fit.text,HORIZONTAL_ALIGNMENT_LEFT,-1,name_fit.points)
	for j in (3 if meters.connected else 2):
		var box := Rect2(GAUGE.position+Vector2(0,STEP*j),GAUGE.size)
		var picture = icons[j] if icons else null
		if picture:
			draw_texture_rect(picture,Rect2(box.position+Vector2(-50,-26),Vector2(46,46)),false)
		var shown:float = trails[j].hien if j<trails.size() else meters.bars[j]
		gauge("Background_TheLuc",meters.FILLS[j],box,2,shown,meters.COLORS[j])
		write(WORDS[j],box.position+Vector2(4,-6),180,26)
		if meters.connected:
			write(meters.numbers[j] if shown==meters.bars[j] else meters.number(j,shown),box.position+Vector2(150,-6),box.size.x-156,26,HORIZONTAL_ALIGNMENT_RIGHT)
	if kit:
		draw_style_box(skins.level,LEVEL)
	else:
		draw_rect(LEVEL,INK)
	label("Cấp %d"%meters.level,LEVEL.get_center()+Vector2(0,11),28,GOLD)
	var element:String = state.get("element_icon","")
	if element and textures.has(element):
		sprite(element,Vector2(82,66),52)
	draw_set_transform(Vector2.ZERO)
	for key in ZOOMED if kit else []:
		skins[key].base = Transform2D.IDENTITY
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
	var plaque:Rect2 = state.get("plaque",Rect2()) if compact else Rect2(middle+Vector2(-119,16),Vector2(238,68))
	var top := Vector2(plaque.get_center().x,plaque.position.y)
	var cell := "%d,%d"%[int(hero.x/20),int(hero.y/20)]
	if kit:
		town_paper.visible = compact and plaque.has_area()
	if compact:
		if plaque.has_area():
			draw_town(plaque,town_name,cell)
	else:
		draw_header(plaque)
		label(town_name if not trial.actors else "Đo %d · %d/3"%[trial.actors,trial.window],middle+Vector2(0,45),22,GOLD)
		label(cell,top+Vector2(0,55),17)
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
	var attack:Vector2 = skill_bar.hub(view,pad_margin)+state.get("skill_shift",Vector2.ZERO)
	if state.get("bar",[]).is_empty():
		disc(attack,68)
		sprite("Bottom_Icon_KyNang",attack,106)
	if striking:
		draw_arc(attack,107*minf(view.x/2230,view.y/1080),-PI/2,TAU*state.fraction-PI/2,64,Color.WHITE,5,true)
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
	portrait.size = meters.FACE.size
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.show_behind_parent = true
	add_child(portrait)
	for part in [face,ring]:
		part.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.size = portrait.size
		portrait.add_child(part)
	add_child(drops)
	add_child(skill_bar)
	add_child(strip)
	add_child(popup)
	visibility_changed.connect(popup.hide)

func refresh_effects(entries:Array,margin:float):
	for slot in strip.refresh(entries,textures,margin,get_viewport_rect().size):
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
