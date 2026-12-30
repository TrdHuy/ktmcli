extends Node2D
# Một nút của thanh kỹ năng theo bộ Thủy Mặc: hình, vòng khung và phản hồi khi chạm (KiemTheMobile#409).
# Hình chỉ vẽ lại khi nội dung đổi. Lún, sáng, quét hồi chiêu đổi scale và tham số shader nên không vẽ lại gì, đứng yên thì lớp sáng ẩn hẳn.
const SINK := 0.88                                           # cỡ nút lúc đang giữ
const DIP := 0.94                                            # cỡ nút lúc nhát đánh vừa ra
const LONG := 2.0                                            # hồi chiêu ngắn hơn mức này (giây) thì không hiện số, kẻo nháy liên tục
const LIGHT := Color(1.4,1.35,1.2)                           # nút chữ nhật lúc đang giữ
const SCARCE := Color(0.42,0.46,0.56)                        # hình lúc thiếu nội lực
var kit = null
var look := {}
var extent := 0.0                                            # đường kính đĩa hình
var body := Node2D.new()                                     # phần lún và lắc, chỗ của nút vẫn đứng yên
var rim := Node2D.new()
var light := ColorRect.new()
var count := Node2D.new()
var seconds := 0
var left := 0.0                                              # giây còn phải chờ ở khung trước, và chiêu của nó
var known := -1
var held := false
var cooling := false
var pulse:Tween
var moves := {}                                              # tham số shader -> tween đang chạy

func _init():
	hide()
	add_child(body)
	body.draw.connect(paint)
	body.add_child(rim)
	rim.draw.connect(paint_rim)
	var material := ShaderMaterial.new()
	material.shader = preload("skill_light.gdshader")
	light.material = material
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light.hide()
	body.add_child(light)
	count.draw.connect(write)
	body.add_child(count)

# next: {picture, extent, ring, words, dim, chosen, plate, badge}, từ khóa thứ ba trở đi có thể thiếu. Giống lần trước thì không vẽ lại.
# Có plate là nút chữ nhật: nền, hình rộng badge ở đầu trái, chữ ở phần còn lại.
func show_look(next:Dictionary):
	show()
	if next==look:
		return
	var chosen:bool = next.get("chosen",false)
	if chosen!=look.get("chosen",false):
		breathe(chosen)
	look = next
	extent = next.extent
	light.size = Vector2.ONE*extent*2
	light.position = -light.size/2
	for part in [body,rim,count]:
		part.queue_redraw()

func paint():
	if not look:
		return
	if look.has("plate"):
		return paint_plate()
	var disc := Rect2(-Vector2.ONE*extent/2,Vector2.ONE*extent)
	if look.get("picture"):
		body.draw_texture_rect(look.picture,disc,false,SCARCE if look.get("dim",false) else Color.WHITE)

const WIDE := 146.0
func paint_plate():
	var badge:float = look.badge
	var whole := Rect2(-WIDE/2,-extent/2,WIDE,extent)
	var seat := Vector2(whole.position.x+8+badge/2,0)
	if badge>extent:                                         # hình to hơn nền thì ngồi đè lên đầu trái
		seat.x = whole.position.x+badge/2-8
		whole = whole.grow_individual(-badge*0.4,-9,0,-9)
	body.draw_style_box(look.plate,whole)
	body.draw_texture_rect(look.picture,Rect2(seat-Vector2.ONE*badge/2,Vector2.ONE*badge),false)
	var words:PackedStringArray = look.words
	var left := seat.x+badge/2-4
	var room := whole.end.x-left-20                          # chừa hoa văn ở đầu phải của nền
	for j in words.size():
		var points:int = kit.Fit.points(kit.font(kit.TITLE),words[j],Vector2(room,INF),26,16,false)
		kit.inscribe(body,words[j],Vector2(left,9+(j-(words.size()-1)/2.0)*28),room,points)

func paint_rim():
	if look.get("ring",""):
		rim.draw_texture_rect(kit.image(look.ring),kit.around(look.ring,Vector2.ZERO,extent),false)

func write():
	if seconds>0:
		var points := roundi(extent*0.42)
		kit.inscribe(count,str(seconds),Vector2(-extent/2,points*0.36),extent,points,Color.WHITE)

func set_light(value:float,key:String):
	light.material.set_shader_parameter(key,value)
	light.show()

func value(key:String) -> float:
	var current = light.material.get_shader_parameter(key)
	return current if current!=null else (1.0 if key=="wave" else 0.0)

func glide(key:String,from:float,to:float,span:float):
	if moves.has(key):
		moves[key].kill()
	set_light(from,key)
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(set_light.bind(key),from,to,span)
	tween.tween_callback(end.bind(key))
	moves[key] = tween

func end(key:String):
	moves.erase(key)
	rest()

# Mọi hiệu ứng đã tắt thì ẩn lớp sáng.
func rest():
	light.visible = held or cooling or not moves.keys().all(func(key): return key in ["scale","shake"])

# usable là false thì nút vẫn lún nhưng ửng đỏ và lắc thay vì sáng.
func press(usable:bool):
	held = true
	sink(SINK,Tween.TRANS_CUBIC,0.05)
	if look.has("plate"):
		return
	if usable:
		glide("glow",maxf(0.55,value("glow")),1.0,0.05)
	else:
		refuse()

func release():
	if held:
		held = false
		sink(1.0,Tween.TRANS_ELASTIC,0.36)
		if look.has("plate"):
			return
		glide("glow",value("glow"),0.0,0.25)

func sink(to:float,curve:Tween.TransitionType,span:float):
	if moves.has("scale"):
		moves.scale.kill()
	var tween := create_tween().set_trans(curve).set_ease(Tween.EASE_OUT)
	tween.tween_property(body,"scale",Vector2.ONE*to,span)
	if look.has("plate"):                                    # lớp sáng hình đĩa không hợp nút chữ nhật
		tween.parallel().tween_property(body,"modulate",LIGHT if held else Color.WHITE,span)
	moves.scale = tween

func cast():
	glide("wave",0.0,1.0,0.45)

# Một nhát của chiêu không hồi: vòng lan, ô nháy sáng và nhún. Đang giữ nút thì nút đã lún và sáng sẵn.
func strike():
	cast()
	if not held:
		glide("glow",0.8,0.0,0.35)
		body.scale = Vector2.ONE*DIP
		sink(1.0,Tween.TRANS_CUBIC,0.25)

# Lắc ngang hai nhịp và ửng đỏ.
func refuse():
	glide("refuse",1.0,0.0,0.4)
	if moves.has("shake"):
		moves.shake.kill()
	var tween := create_tween()
	tween.tween_method(func(t:float): body.position.x = sin(t*TAU*2)*(1-t)*extent*0.07,0.0,1.0,0.3)
	moves.shake = tween

# Đổi sang chiêu khác thì đồng hồ đang chạy là của chiêu mới, không phải vừa ra chiêu hay vừa hồi xong.
func know(id:int):
	if known!=id:
		known = id
		left = INF
		cooling = false
		light.material.set_shader_parameter("left",0.0)
		rest()

# next_left: số giây còn lại trên whole. 0 là dùng được.
func cool(next_left:float,whole:float):
	left = next_left
	var waiting := left>0 and whole>0
	if waiting:
		set_light(clampf(left/whole,0,1),"left")
	elif cooling:
		set_light(0,"left")
		glide("flash",1.0,0.0,0.45)
	cooling = waiting
	var next := ceili(left) if waiting and whole>=LONG else 0
	if seconds!=next:
		seconds = next
		count.queue_redraw()

func breathe(on:bool):
	if pulse:
		pulse.kill()
	rim.self_modulate.a = 1.0
	if on:
		pulse = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		pulse.tween_property(rim,"self_modulate:a",0.6,0.9)
		pulse.tween_property(rim,"self_modulate:a",1.0,0.9)

func reset():
	held = false
	cooling = false
	seconds = 0
	left = 0.0
	known = -1
	look = {}
	for key in moves:
		moves[key].kill()
	moves.clear()
	breathe(false)
	body.scale = Vector2.ONE
	body.modulate = Color.WHITE
	body.position = Vector2.ZERO
	for key in ["left","glow","flash","refuse"]:
		light.material.set_shader_parameter(key,0.0)
	light.material.set_shader_parameter("wave",1.0)
	light.hide()
	hide()
