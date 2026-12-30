extends Control
# Lớp phủ một thanh máu (KiemTheMobile#416, #430): phần vừa mất ở lại một nhịp rồi rút theo, ánh ngọc khi hồi, viền đỏ khi sắp cạn.
# Đặt trùng ruột thanh. Gọi dat() mỗi khi máu đổi. Không có gì để vẽ thì lớp ẩn. Hình chỉ vẽ lại khi đổi cỡ, còn lại đổi tham số shader.
const VIEN := 5.0                                            # viền đỏ cách mép thanh, theo điểm của khung 2230x1080
var so:Dictionary                                            # chuyen-dong.json
var day := 1.0
var hien := 1.0                                              # mức đang hiện, chạy nhanh tới day. Ruột thanh và số vẽ theo mức này
var tre := 1.0
var rut := 0.0                                               # độ dài đoạn kem lúc bắt đầu rút
var cho := 0.0
var hoi := 0.0
var nhip := 0.0
var co_nguy := true                                          # thanh nội lực thì tắt
var cot := []:                                               # lòng thanh khi đầy, từng cột (x, mép trên, mép dưới). Rỗng thì cả hình chữ nhật
	set(moi):
		if cot!=moi:
			cot = moi
			queue_redraw()

func nap(shader:Shader,vet:Texture2D,thong_so:Dictionary,bao_nguy:=true):
	so = thong_so
	co_nguy = bao_nguy
	material = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("vet",vet)
	material.set_shader_parameter("nhoe",0.7 if vet else 0.0)
	mouse_filter = MOUSE_FILTER_IGNORE
	yen()

func dat(muc:float):
	if muc==day:
		return
	if muc<day:
		cho = so.thanh.cho_ms if tre<=day else cho
		tre = maxf(tre,day)
		rut = tre-muc
		hoi = 0.0
	elif muc-day>0.02:                                           # hồi từng giọt thì không nháy
		hoi = 1.0
	day = muc
	tre = maxf(tre,day)
	show()
	set_process(true)

func yen():
	hien = day
	tre = day
	hoi = 0.0
	hide()
	set_process(false)

func _process(delta:float):
	var ms := delta*1000.0
	cho -= ms
	hien = lerpf(day,hien,exp(-ms/so.thanh.get("chay_ms",32.0)))
	if absf(hien-day)<0.0005:
		hien = day
	if cho<=0:
		tre = maxf(day,tre-rut*ms/so.thanh.tut_ms)
	hoi = maxf(0.0,hoi-ms/so.thanh.hoi_ms)
	var nguy := 0.0
	if co_nguy and day<so.thanh.nguy and day>0:
		nhip = fmod(nhip+ms/so.thanh.nhip_ms,1.0)
		nguy = 0.55 if so.chung.giam_chuyen_dong else 0.35+0.65*(0.5+0.5*cos(nhip*TAU))
	else:
		nhip = 0.0
		if tre<=day and hoi<=0 and hien==day:
			return yen()
	material.set_shader_parameter("co",size)
	material.set_shader_parameter("long",Vector2(cot[0].x,cot[-1].x) if cot else Vector2(0,size.x))      # như ruột thanh, xem ink_box.gd columns()
	material.set_shader_parameter("day",hien)
	material.set_shader_parameter("tre",tre)
	material.set_shader_parameter("hoi",(1-pow(1-hoi,3))*minf(1.0,so.chung.do_sang))
	material.set_shader_parameter("nguy",nguy*minf(1.0,so.chung.cuong_do))

func _draw():
	var diem := PackedVector2Array()
	var dau := PackedVector2Array()
	var goc := PackedInt32Array()
	for c in cot if cot else [Vector3(0,0,size.y),Vector3(size.x,0,size.y)]:
		var n := diem.size()
		diem.append_array([Vector2(c.x,c.y),Vector2(c.x,c.z)])
		if n:
			goc.append_array([n-2,n-1,n,n-1,n+1,n])
	for d in diem:
		dau.append(d/size)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),goc,diem,PackedColorArray([Color.BLACK]),dau)
	if co_nguy:
		draw_rect(Rect2(Vector2.ZERO,size).grow(VIEN),Color.RED,false,2.5)
