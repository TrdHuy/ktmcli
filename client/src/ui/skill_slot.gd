extends Node2D
# Một nút của thanh kỹ năng theo bộ Thủy Mặc: hình, vòng khung và phản hồi khi chạm (KiemTheMobile#409, #416).
# Hình chỉ vẽ lại khi nội dung đổi. Nút tròn có lớp phủ o_ky_nang.gd, nút chữ nhật dùng hiệu ứng nút chung. Đứng yên thì lớp phủ ẩn hẳn.
const Effect = preload("o_ky_nang.gd")
const LONG := 2.0                                            # hồi chiêu ngắn hơn mức này (giây) thì không hiện số, không kêu, kẻo nháy liên tục
const FLASH := 0.85                                          # nhát đánh làm ô sáng và lún bằng từng này so với lúc giữ
const SCARCE := Color(0.42,0.46,0.56)                        # hình lúc thiếu nội lực
const WIDE := 146.0                                          # bề rộng nút chữ nhật
var kit
var clicks                                                   # button_audio.gd
var primary := false                                         # nút đánh, vòng khí nhạt và có thêm vệt kiếm
var look := {}
var extent := 0.0                                            # đường kính đĩa hình
var body := Node2D.new()                                     # phần lún và lắc, chỗ của nút vẫn đứng yên
var rim := Node2D.new()
var light := Effect.new()
var count := Node2D.new()
var base:Node2D                                              # khung thoi dưới hình tròn nhỏ
var plate:TextureButton                                      # nút chữ nhật. Chạm đi qua skill_bar.gd nên nút này không nhận chuột
var seconds := 0
var left := 0.0                                              # giây còn phải chờ ở khung trước, và chiêu của nó
var known := -1
var held := false
var asked := false                                           # lần hồi chiêu này do ngón tay bấm, hồi xong thì kêu
var pulse:Tween

func _init(next_kit,next_clicks,index:int):
	kit = next_kit
	clicks = next_clicks
	primary = index==0
	hide()
	add_child(body)
	body.draw.connect(paint)
	body.add_child(rim)
	rim.draw.connect(paint_rim)
	body.add_child(light)
	light.nap(preload("ky-nang.gdshader"),clicks.grain,clicks.table,0.0,body,primary)
	light.phat = speak
	clicks.stain(light.material)
	clicks.calmed.connect(func(): breathe(look.get("chosen",false)))
	count.draw.connect(write)
	body.add_child(count)

# next: {picture, extent, ring, words, dim, chosen, plate, badge, frame}, từ khóa thứ ba trở đi có thể thiếu. Giống lần trước thì không vẽ lại.
# frame là cạnh của khung thoi nằm dưới hình, lấy từ nút thoi có sẵn.
# Có plate là nút chữ nhật: nền, hình rộng badge ở đầu trái, chữ ở phần còn lại.
func show_look(next:Dictionary):
	show()
	if next==look:
		return
	var chosen:bool = next.get("chosen",false)
	var turned:bool = chosen!=look.get("chosen",false)
	look = next
	if extent!=next.extent:
		extent = next.extent
		light.size = Vector2.ONE*extent*2
		light.position = -light.size/2
	if look.has("plate"):
		if not plate:
			add_plate()
		plate.queue_redraw()
	if look.has("frame") and not base:
		add_base()
	if turned:
		breathe(chosen)
	for part in [body,rim,count]:
		part.queue_redraw()

func add_base():
	base = Node2D.new()
	base.show_behind_parent = true
	base.material = ShaderMaterial.new()
	base.material.shader = preload("cut_glyph.gdshader")
	base.material.set_shader_parameter("glyph",false)
	base.draw.connect(func():
		base.draw_texture_rect(kit.image("hud/nut_khinh_cong"),Rect2(-Vector2.ONE*look.frame/2,Vector2.ONE*look.frame),false))
	body.add_child(base)

func add_plate():
	plate = TextureButton.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.focus_mode = Control.FOCUS_NONE
	plate.size = Vector2(WIDE,extent)
	plate.position = -plate.size/2
	plate.set_meta("loai","bat")
	plate.draw.connect(paint_plate)
	body.add_child(plate)

func paint():
	if look and not look.has("plate") and look.get("picture"):
		body.draw_texture_rect(look.picture,Rect2(-Vector2.ONE*extent/2,Vector2.ONE*extent),false,SCARCE if look.get("dim",false) else Color.WHITE)

func paint_plate():
	if not look:
		return
	var badge:float = look.badge
	var whole := Rect2(0,0,WIDE,extent)
	var seat := Vector2(8+badge/2,extent/2)
	if badge>extent:                                         # hình to hơn nền thì ngồi đè lên đầu trái
		seat.x = badge/2-8
		whole = whole.grow_individual(-badge*0.4,-9,0,-9)
	plate.draw_style_box(look.plate,whole)
	plate.draw_texture_rect(look.picture,Rect2(seat-Vector2.ONE*badge/2,Vector2.ONE*badge),false)
	var words:PackedStringArray = look.words
	var left := seat.x+badge/2-4
	var room := whole.end.x-left-20                          # chừa hoa văn ở đầu phải của nền
	for j in words.size():
		var points:int = kit.Fit.points(kit.font(kit.TITLE),words[j],Vector2(room,INF),26,16,false)
		kit.inscribe(plate,words[j],Vector2(left,extent/2+9+(j-(words.size()-1)/2.0)*28),room,points)

func paint_rim():
	if look.get("ring",""):
		rim.draw_texture_rect(kit.image(look.ring),kit.around(look.ring,Vector2.ZERO,extent),false)

func write():
	if seconds>0:
		var points := roundi(extent*0.42)
		kit.inscribe(count,str(seconds),Vector2(-extent/2,points*0.36),extent,points,Color.WHITE)

# Hồi xong chỉ kêu cho lần ra chiêu do ngón tay bấm.
func speak(sound:String):
	if sound!=clicks.table.ky_nang.am_hoi_xong or asked:
		clicks.say(sound)

# usable là false thì nút vẫn lún nhưng thấm đỏ, lắc và gõ gỗ thay vì sáng. point theo tọa độ của màn.
func press(usable:bool,point:Vector2):
	held = true
	if plate:
		clicks.tapped = [plate,plate.get_global_transform().affine_inverse()*point]
		clicks.press(plate)
	else:
		light.bam(usable)

# inside: nhấc ngón tay ngay trên nút.
func release(inside:bool):
	held = false
	if plate:
		clicks.finish(plate,inside)
	else:
		light.nha()

func cast():
	light.ra_chieu(primary,false)

# Một nhát của chiêu không hồi: vòng khí, ô nháy sáng và nhún (KiemTheMobile#432). Đang giữ nút thì nút đã lún và sáng sẵn.
func strike():
	cast()
	if not held:
		light.ung = true
		light.lun = maxf(light.lun,FLASH)
		light.thuc()

# Đổi sang chiêu khác thì đồng hồ đang chạy là của chiêu mới, không phải vừa ra chiêu hay vừa hồi xong.
func know(id:int):
	if known!=id:
		known = id
		left = INF
		asked = false
		light.quen()
		light.thuc()

# next_left: số giây còn lại trên whole. 0 là dùng được.
func cool(next_left:float,whole:float):
	left = next_left
	var next := ceili(left) if left>0 and whole>=LONG else 0
	if left>0 and whole<LONG:
		asked = false
	light.hoi(left,whole)
	if seconds!=next:
		if not next:
			asked = false
		seconds = next
		count.queue_redraw()

# Thanh nút trượt đi thì viền sáng của nút đang bật đi theo.
func moved():
	if plate:
		clicks.motion.follow(plate)

func breathe(on:bool):
	if plate:
		clicks.glow(plate,on)
		return
	if pulse:
		pulse.kill()
	rim.self_modulate.a = 1.0
	if on and not clicks.table.chung.giam_chuyen_dong:
		pulse = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		pulse.tween_property(rim,"self_modulate:a",0.6,0.9)
		pulse.tween_property(rim,"self_modulate:a",1.0,0.9)

# Màn chưa có thanh nút thì gọi mỗi khung.
func reset():
	if not visible:
		return
	held = false
	asked = false
	seconds = 0
	left = 0.0
	known = -1
	look = {}
	breathe(false)
	light.nghi()
	hide()
