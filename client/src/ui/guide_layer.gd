extends Control
# Lời dẫn cho người chơi mới (KiemTheMobile#437): khung lời có chân dung, vùng sáng, mũi tên và tay trỏ. game chọn lời (Data.Cue), ở đây
# chỉ vẽ. Không node nào chặn chạm, trừ các nút của khung lời.
const Data = preload("../../libs/gamedata/src/module.gd")
const Spots = preload("guide_spots.gd")
const Markup = preload("markup.gd")
# Hai thứ đổi theo ý thích; chân dung nằm trong tutorial.json.
const ROOMS := ["item","bag","shop","skills","profile","crafting"]      # xong việc trong bảng này thì chỉ nút đóng
const ARROW := "huong-dan/hd_mui_ten"
const DIM := 0.5                                             # độ tối ngoài vùng sáng

const HANDS := {"tap":["huong-dan/hd_tay","huong-dan/hd_tay_nhan"],"hold":["huong-dan/hd_tay_mo","huong-dan/hd_tay_nhan"],
	"drag":["huong-dan/hd_tay_nhan","huong-dan/hd_tay_keo"]}
const TIPS := {"huong-dan/hd_tay":Vector2(0.04,0.03),"huong-dan/hd_tay_nhan":Vector2(0.14,0.1),"huong-dan/hd_tay_keo":Vector2(0.17,0.2),
	"huong-dan/hd_tay_mo":Vector2(0.05,0.08)}                 # đầu ngón tay, theo cạnh của hình
const RING := "huong-dan/hd_vong"
const FRAME := "huong-dan/hd_khung_sang"
const ART := [ARROW,RING,FRAME,"huong-dan/hd_tay","huong-dan/hd_tay_nhan","huong-dan/hd_tay_keo","huong-dan/hd_tay_mo",
	"chung/khung_sang","chung/nut_chinh","chung/nut_phu"]
const FACES := "nguoi-dan/"
# Theo khung 2230x1080.
const HAND := 150.0
const POINTER := Vector2(94,122)
const ROOM := 10.0                                           # vùng sáng rộng hơn nút
const CORNER := 22.0
const WIDE := 940.0
const PLAIN := 740.0                                         # khung không có chân dung
const PAD := 28.0
const FACE := 168.0
const KEY := Vector2(190,74)
const POINTS := 38
const LOOK := 150                                            # mili giây giữa hai lần tìm chỗ
const PERIOD := 1.3                                          # một nhịp của tay trỏ
const DRAG := Vector2(120,-70)

var view
var kit = null
var spots:Spots
var events := []
var cue:Data.Cue = null
var area := Vector2.ZERO
var margin := 0.0
var factor := 1.0
var target := ""                                             # tên đang chỉ, rỗng thì chỉ có lời
var lit := Rect2()
var circle := false
var look_at := 0
var placed := []                                             # những thứ quyết định chỗ của khung lời
var near := []                                               # chỗ bấm được mà bảng đang mở khai qua picks(), cần hơn đứng đầu
var clock := 0.0
var calm := false                                            # giảm chuyển động: tay và mũi tên đứng yên
var choice := false                                         # chỗ đang chỉ có nhiều nút để chọn
var asking := false                                          # đang hỏi có bỏ qua cả hướng dẫn không
var aim := Rect2()                                           # nút được gọi tên trong vùng nhiều nút: tay chỉ thẳng vào đó, không cần mũi tên
var rolled := ""                                             # thứ đã cuộn tới, mỗi lần mở bảng hay hội thoại một lần
var led := {}                                                 # bảng lời dẫn đã đưa người chơi vào
var ring:TextureRect
var sought := ""                                             # bước đã thấy dòng nhiệm vụ chính, từ đó để người chơi tự kéo
var frame:Panel
var arrow:TextureRect
var hand:TextureRect
var box := Panel.new()
var face:TextureRect
var title := Label.new()
var words := RichTextLabel.new()
var next := Button.new()
var skip := Button.new()

func _init(shared):
	view = shared
	spots = Spots.new(shared,self)
	for node in [title,words,skip,next]:                  # gắn ngay, gói không có hình thì vẫn được dọn cùng lớp này
		box.add_child(node)
	add_child(box)

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

func dress(images):
	if kit or not images.ready(ART):
		return
	kit = images
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ring = kit.picture(RING,Rect2(),TextureRect.STRETCH_SCALE)
	frame = kit.panel(FRAME,Rect2())
	frame.get_theme_stylebox("panel").sides = [92,58,92,58]     # hai góc mây
	arrow = kit.picture(ARROW,Rect2())
	hand = kit.picture(HANDS.tap[0],Rect2())
	face = kit.picture(ARROW,Rect2(PAD,PAD,FACE,FACE))
	box.add_child(face)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel",kit.box("chung/khung_sang",0.5))
	words.bbcode_enabled = true
	words.scroll_active = false
	words.fit_content = true
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.get_v_scroll_bar().mouse_filter = MOUSE_FILTER_IGNORE
	kit.write(title,kit.TITLE,44,kit.ACCENT)
	kit.write(words,kit.TEXT,POINTS)
	kit.button(next,"chung/nut_chinh",34)
	kit.button(skip,"chung/nut_phu",32,kit.INK)
	for button in [next,skip]:
		button.focus_mode = FOCUS_NONE
		button.size = KEY
	next.pressed.connect(forward)
	skip.pressed.connect(back)
	for node in [ring,frame,arrow,hand]:
		add_child(node)
	move_child(box,arrow.get_index())                          # trên mũi tên, dưới bàn tay

func drain() -> Array:
	var result := events
	events = []
	return result

# Nút chính: "Tiếp" của một câu chỉ để đọc, hoặc "Chơi tiếp" khi đang hỏi.
func forward():
	if asking:
		ask(false)
	elif cue:
		events.append({"op":"guide_next","id":cue.id})

# Nút phụ: hỏi trước, đồng ý rồi mới bỏ cả hướng dẫn. Lượt người chơi tự gọi thì dừng ngay.
func back():
	if asking or cue and cue.called:
		events.append({"op":"guide_skip"})
	if cue and cue.called:
		return
	ask(not asking)

func ask(on:bool):
	asking = on
	write()

# Hộp hỏi của server và của client nằm một mình trên màn.
func quiet() -> bool:
	return [view.message_box,view.client_dialog,view.cover,view.offline,view.revival,view.challenge,view.pin_box].any(
		func(window): return window.visible)

func opened() -> Array:
	return view.layers.opened.filter(func(window): return is_instance_valid(window) and window.is_visible_in_tree())

# Mỗi khung hình, sau khi HUD và các bảng đã đứng vào chỗ.
func refresh(following:Data.Cue,extent:Vector2,inset:float):
	if not kit or not following or quiet():
		visible = false
		if not following:
			cue = null
			asking = false
		return
	area = extent
	margin = inset
	factor = minf(area.x/2230.0,area.y/1080.0)
	var fresh := not cue or cue.id!=following.id
	cue = following
	if opened().is_empty():
		led.clear()
	if fresh:
		asking = false
		clock = 0.0
		look_at = 0
		write()
		queue_redraw()                                        # vùng sáng đứng yên nhưng bước mới có thể không làm tối
	visible = true
	var now := Time.get_ticks_msec()
	if now>=look_at:
		look_at = now+LOOK
		seek()
	visible = asking or target!="" or cue.targets.is_empty() or opened().is_empty() or shelved()   # bảng đang mở không liên quan thì nhường chỗ
	follow()
	place()
	animate(get_process_delta_time())

# Món cần mua có trong tiệm nhưng người chơi kéo kệ cho khuất: giữ lời, không chỉ đâu cả.
func shelved() -> bool:
	return "shop.goal" in cue.targets and spots.on_shelf()

func seek():
	near = []
	for window in opened():
		if window.has_method("picks"):
			near.append_array(window.picks())
	var found := ""
	for name in cue.targets if not asking else []:
		if spots.spot(name):
			found = name
			break
	if found=="quest.main":
		if target==found:                                     # thấy hai lần liền: lần đầu danh sách có thể chưa xếp xong
			sought = cue.id
	elif not found and not asking and "quest.main" in cue.targets and sought!=cue.id:
		spots.show_quest()
	var room := found.get_slice(".",0)
	if room in ROOMS:
		led[room] = true
	for name in ROOMS if not found and not asking and cue.targets else []:
		if led.has(name) and spots.spot(name+".close") and not shelved():
			found = name+".close"
			break
	# Cuộn lại tới khi thấy, vì bảng vừa mở chưa xếp xong. Thấy rồi thì để người chơi tự kéo.
	var goal := ""
	if found=="dialogue.answers":
		var line := spots.named(found,cue.text)
		goal = str(line.get_instance_id()) if line else ""
	elif found=="crafting.list":
		# Đổi nghề hay bộ lọc thì danh sách dựng lại từ đầu, phải cuộn lại.
		goal = "%s %s"%[cue.id,spots.roster()]
	if found!=target or not goal:
		rolled = ""
	elif goal!=rolled:
		rolled = goal if spots.roll(found,cue.text)>0 else ""
	if found!=target:
		target = found
		clock = 0.0

# Nút đang trượt thì vùng sáng trượt theo. Bị bảng khác che hay chưa thì seek() dò theo nhịp, vì phải đi qua mọi node của màn.
func follow():
	var spot := spots.spot(target,false) if target else {}
	var next_lit:Rect2 = spot.rect.grow(ROOM*factor) if spot else Rect2()
	next_lit = Rect2(next_lit.position.round(),next_lit.size.round())
	var pointing := next_lit.has_area()
	circle = spot.get("round",false)
	choice = spot.get("choice",false)
	ring.visible = pointing and circle
	frame.visible = pointing and not circle
	var line := spots.named(target,cue.text) if pointing else null
	aim = line.get_global_rect().intersection(next_lit) if line else Rect2()
	arrow.visible = pointing and not aim.has_area()
	hand.visible = pointing and HANDS.has(cue.gesture)
	if next_lit==lit:
		return
	lit = next_lit
	queue_redraw()
	if not pointing:
		return
	ring.position = lit.position-lit.size*0.06
	ring.size = lit.size*1.12
	frame.position = lit.position
	frame.size = lit.size
	frame.get_theme_stylebox("panel").ratio = minf(0.62*factor,minf(lit.size.x/190,lit.size.y/122))
	frame.queue_redraw()
	arrow.size = POINTER*factor
	arrow.flip_v = lit.position.y<arrow.size.y*1.25            # sát mép trên thì chỉ từ dưới lên
	hand.size = Vector2.ONE*HAND*factor
	hand.flip_h = lit.get_center().x+hand.size.x>area.x

func write():
	var picture:Texture2D = kit.image(FACES+cue.portrait) if cue.portrait and not asking else null
	face.visible = picture!=null
	face.texture = picture
	title.visible = cue.speaker!="" and not asking
	title.text = cue.speaker
	var left := PAD+(FACE+24 if picture else 0.0)
	var wide := WIDE if picture else PLAIN
	var y := PAD-6
	if title.visible:
		title.position = Vector2(left,y)
		title.size = Vector2(wide-left-PAD,54)
		y += 58
	words.position = Vector2(left,y)
	words.size = Vector2(wide-left-PAD,0)
	words.text = kit.on_paper(Markup.colors("Bỏ qua toàn bộ hướng dẫn? Muốn xem lại thì vào Cài Đặt." if asking else cue.text))
	y += maxf(words.get_content_height(),POINTS*1.2)+14
	next.visible = cue.next or asking
	next.text = "Chơi tiếp" if asking else "Tiếp"
	skip.text = "Dừng" if cue.called else "Bỏ qua"
	skip.position = Vector2(wide-PAD-KEY.x*(2 if next.visible else 1)-(16 if next.visible else 0),y)
	next.position = Vector2(wide-PAD-KEY.x,y)
	y += KEY.y+PAD
	box.size = Vector2(wide,maxf(y,FACE+PAD*2 if picture else 0.0))
	placed = []

# Chỗ ít che nhất: không đè lên chỗ đang chỉ, rồi tới nhân vật, nút của HUD và bảng đang mở. Bảng khai chỗ bấm được thì tránh các chỗ đó. Chỉ tính lại khi có gì đổi, để khung đứng yên.
func place():
	var open := opened()
	var state := [cue.id,target,area,(lit.position/60).round(),open,box.size,near]
	if state==placed:
		return
	placed = state
	box.scale = Vector2.ONE*factor
	var extent := box.size*factor
	var keep := []
	if lit.has_area():
		keep.append([lit.grow(12*factor),1000.0])
		keep.append([Rect2(arrow_spot(0.0),arrow.size).merge(Rect2(lit.get_center(),hand.size*Vector2(-1 if hand.flip_h else 1,1)).abs()),40.0])
	for name in cue.targets:
		var spot := spots.spot(name)
		if spot:
			keep.append([spot.rect,200.0])
	for i in near.size():                                       # không tránh được hết thì ưu tiên chỗ đứng đầu
		keep.append([near[i],maxf(1000.0/(i+1),500.0)])
	for window in open:
		keep.append([view.drawn(window,area),2.0])
	keep.append([view.own_figure(),6.0])
	for piece in view.hud_pieces():
		keep.append([piece,3.0])
	for key in view.bottom.cells if view.bottom.controls else {}:
		keep.append([view.bottom.cells[key],5.0])
	for button in view.top_functions.buttons if view.top_functions.strip.is_visible_in_tree() else []:
		if button.visible:
			keep.append([button.get_global_rect(),5.0])
	for name in ["hud.stick","hud.attack"]:
		var spot := spots.spot(name)
		if spot:
			keep.append([spot.rect,5.0])
	var room := Rect2(Vector2(margin+16*factor,16*factor),area-Vector2(margin*2+32*factor,32*factor)-extent)
	var middle := room.position+room.size*Vector2(0.5,0.3)
	var best := INF
	for column in 9:
		for row in 9:
			var corner := room.position+room.size*Vector2(column,row)/8.0
			var body := Rect2(corner,extent)
			var cost := corner.distance_to(middle)*factor*20
			for part in keep:
				cost += body.intersection(part[0]).get_area()*part[1]
			if cost<best:
				best = cost
				box.position = corner.round()

func arrow_spot(bounce:float) -> Vector2:
	var gap := (6+bounce)*factor
	var y := lit.end.y+gap if arrow.flip_v else lit.position.y-arrow.size.y-gap
	return Vector2(clampf(lit.get_center().x-arrow.size.x/2,0,area.x-arrow.size.x),y)

func animate(delta:float):
	clock += delta
	box.modulate.a = minf(1.0,clock/0.2)
	if not lit.has_area():
		return
	var beat := 0.0 if calm else 0.5+0.5*sin(clock*TAU/PERIOD)
	ring.modulate.a = 1.0 if calm else 0.65+0.35*beat
	frame.modulate.a = ring.modulate.a
	arrow.position = arrow_spot(beat*18)
	if not hand.visible:
		return
	var phase := 0.6 if calm else fmod(clock,PERIOD)/PERIOD   # 0.6: ngón tay đang ở trên nút
	var spot := aim if aim.has_area() else lit
	var tip := spot.get_center()
	if choice:                                                  # nhiều nút để chọn: tay đứng bên phải, không che chữ, không chỉ vào khe giữa
		tip.x = spot.end.x-spot.size.x*0.14
	var key:String = HANDS[cue.gesture][1]
	hand.modulate.a = 1.0
	match cue.gesture:
		"tap":                                                  # đưa tay vào, nhấn, nhấc ra
			var away := clampf(absf(phase-0.6)/0.25-0.4,0,1)
			key = HANDS.tap[0 if away>0 else 1]
			tip += Vector2(-26 if hand.flip_h else 26,26)*factor*away
		"hold":
			key = HANDS.hold[0 if phase<0.25 else 1]
		"drag":
			var along := smoothstep(0.15,0.75,phase)
			key = HANDS.drag[0 if along==0 else 1]
			tip += DRAG*factor*along
			hand.modulate.a = 1.0-smoothstep(0.85,1.0,phase)
	hand.texture = kit.image(key)
	var finger:Vector2 = TIPS[key]
	if hand.flip_h:
		finger.x = 1.0-finger.x
	hand.position = tip-finger*hand.size

# Tối nhẹ quanh vùng sáng. Bốn dải và bốn góc bo, không chồng lên nhau nên chỗ nào cũng tối như nhau.
func _draw():
	if not cue or not cue.dim or not lit.has_area():
		return
	var shade := Color(0,0,0,DIM)
	for part in [Rect2(0,0,area.x,lit.position.y),Rect2(0,lit.end.y,area.x,area.y-lit.end.y),
			Rect2(0,lit.position.y,lit.position.x,lit.size.y),Rect2(lit.end.x,lit.position.y,area.x-lit.end.x,lit.size.y)]:
		if part.size.x>0 and part.size.y>0:
			draw_rect(part,shade)
	var bend := minf(lit.size.x,lit.size.y)/2 if circle else minf(CORNER*factor,minf(lit.size.x,lit.size.y)/2)
	for side:Vector2 in [Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)]:
		var corner := lit.get_center()-lit.size/2*side
		var center := corner+Vector2.ONE*bend*side
		var points := PackedVector2Array([corner])
		for i in 13:
			var angle := PI/2*i/12.0
			points.append(center-Vector2(cos(angle),sin(angle))*bend*side)
		draw_colored_polygon(points,shade)
