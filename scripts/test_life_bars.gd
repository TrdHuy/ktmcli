extends SceneTree
# Thanh máu góc trái và trên đầu mình lúc máu đổi (KiemTheMobile#430): đoạn kem, số chạy dần, ánh ngọc, viền đỏ khi máu thấp.
const LifeTrail = preload("res://src/ui/life_trail.gd")
const Trail = preload("res://src/ui/thanh_tre.gd")
const Overlay = preload("res://src/ui/overlay.gd")
const Plates = preload("res://src/ui/name_plates.gd")
const Meters = preload("res://src/ui/meters.gd")
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		push_error("FAIL "+text)

func vitals(hp:int,top:=20000) -> Dictionary:
	return {"level":180,"values":[hp,1,1,1],"limits":[top,1,1,1]}

func run():
	trail()
	shape()
	gauge()
	print("PASS life bars: đoạn kem, số chạy, ánh ngọc, máu thấp" if failures==0 else "FAILED %d"%failures)
	quit(mini(failures,1))

func gauge():
	var hud := Overlay.new()
	var bar := Trail.new()
	bar.nap(preload("res://src/ui/thanh.gdshader"),null,{"chung":{"giam_chuyen_dong":false,"do_sang":1.0,"cuong_do":1.0},"thanh":Overlay.RHYTHM})
	root.add_child(bar)
	bar.set_process(false)
	hud.trails.append(bar)
	var feed := func(hp:int,top:=20000):
		var running:bool = hud.meters.connected
		hud.meters.refresh(vitals(hp,top))
		hud.follow_meters(running)
	var pass_time := func(ms:int):
		for i in ms/10:
			if bar.visible:
				bar._process(0.01)
	feed.call(16000)
	pass_time.call(20)
	check(not bar.visible and bar.hien==0.8,"vừa vào map thì đặt thẳng, không chạy")
	feed.call(8000)
	check(bar.visible and bar.hien==0.8 and bar.tre==0.8,"vừa mất máu")
	pass_time.call(30)
	check(bar.hien<0.6 and bar.hien>0.4 and hud.meters.number(0,bar.hien).ends_with(" / 20.000"),"số chạy dần")
	pass_time.call(100)
	check(bar.tre==0.8,"đoạn kem nán lại")
	pass_time.call(220)
	check(bar.hien==0.4 and bar.tre>0.4 and bar.tre<0.8,"số dừng sau khoảng 0,35 giây, đoạn kem đang rút")
	pass_time.call(300)
	check(not bar.visible and hud.meters.numbers[0]=="8.000 / 20.000","đoạn kem hết trong 0,5 tới 0,7 giây")
	feed.call(14000)
	pass_time.call(10)
	check(bar.hoi>0.9 and is_equal_approx(bar.tre,0.7) and bar.hien<0.7,"hồi máu có ánh ngọc")
	pass_time.call(620)
	check(not bar.visible,"về đỏ sau khoảng 0,6 giây")
	feed.call(4000)
	pass_time.call(2000)
	check(bar.visible and bar.nhip>0,"máu thấp thì viền đỏ ở lại")
	feed.call(5400)
	pass_time.call(10)
	check(bar.material.get_shader_parameter("nguy")==0.0,"hồi qua ngưỡng thì viền tắt ngay")
	feed.call(20000)
	pass_time.call(2000)
	feed.call(20000,25000)
	check(not bar.visible or bar.hien==0.8 and bar.tre==0.8,"lên ngựa, máu tối đa tăng: không phải mất máu")
	pass_time.call(20)
	check(not bar.visible and hud.meters.numbers[0]=="20.000 / 25.000","thanh đứng ngay ở mức mới")
	feed.call(20000)
	feed.call(3000)
	feed.call(0)
	pass_time.call(1000)
	check(not bar.visible,"chết thì tắt viền")
	check(Meters.low(vitals(4900)) and not Meters.low(vitals(5000)) and not Meters.low(vitals(0)) and not Meters.low({}),"ngưỡng máu thấp")
	# Giảm chuyển động (KiemTheMobile#439): thanh và số nhảy thẳng, máu thấp thì viền vẫn báo.
	feed.call(20000)
	pass_time.call(2000)
	bar.so.chung.giam_chuyen_dong = true
	for hp in [8000,14000]:
		feed.call(hp)
		check(bar.hien==hp/20000.0 and bar.tre==bar.hien and bar.hoi==0,"giảm chuyển động mà thanh còn chạy tới %d"%hp)
		check(hud.meters.numbers[0]=="%d.000 / 20.000"%(hp/1000),"giảm chuyển động mà số sai: "+hud.meters.numbers[0])
		pass_time.call(10)
		check(not bar.visible,"giảm chuyển động mà lớp phủ chưa ẩn")
		feed.call(hp)
		check(not bar.visible,"máu đứng yên thì không bật lại lớp phủ")
	feed.call(4000)
	pass_time.call(2000)
	check(bar.visible and bar.hien==0.2 and bar.material.get_shader_parameter("nguy")==0.55,"giảm chuyển động, máu thấp thì viền đỏ đứng yên")
	hud.free()
	bar.free()

# Mọi lớp nằm trong hình của thanh, ở mọi mức máu (KiemTheMobile#456). Khung giả nhọn hai đầu, cắt lòng bằng đúng đường của gói thật.
func shape():
	var sheet := Image.create_empty(256,40,false,Image.FORMAT_RGBA8)
	for x in 64:
		for y in 40:
			var deep := minf(x+0.5,63.5-x)-absf(y-19.5)          # lùi vào trong từ hai cạnh vát
			var inner := deep>7 and y>5 and y<34
			sheet.set_pixel(x,y,Color(0.08,0.08,0.08) if inner else Color(1,0.9,0.5) if deep>=0 else Color(1,1,1,0))
	sheet.fill_rect(Rect2i(100,0,40,16),Color.WHITE)
	var skin := {"le":0,"trai":20,"phai":20,"chu":[0,0],"tam":20.0,"lan":[14.4,6,14.4,34],"cao":20.0,"o":[0,0,64,40]}
	var frames := {"thanh_hp":skin,"ruot":{"le":0,"o":[100,0,16,16]},"bong":{"le":0,"o":[120,0,16,16]}}
	Plates.Layer.duc_ruot(sheet,frames)
	check(skin.has("duc"),"khung giả phải cắt được lòng")
	skin.duc[0].edge = Plates.Reader.outline(sheet,skin.duc[0])
	check(skin.duc[0].edge.size()<=8,"đường viền thừa cột: %d"%skin.duc[0].edge.size())
	var plates := Plates.new()
	plates.layer = Plates.Layer.new()
	root.add_child(plates)
	plates.add_child(plates.layer)
	var line := LifeTrail.new()
	line.layer = Control.new()
	plates.add_child(line.layer)
	for scale in [0.6,1.0,1.7]:
		var factor:float = scale*0.5
		var frame := Rect2(30,40,170*scale,20*scale)
		var inner := Rect2(frame.position+Vector2(skin.long[0]*factor,6*factor),Vector2(frame.size.x-(skin.long[0]+skin.long[1])*factor,28*factor))
		plates.layer.ty = scale
		plates.layer.song["q1"] = {"goc":Vector2.ZERO,"o":{},"thanh":[[inner,Color.RED,[skin.duc,frame,factor]]]}
		var inside := func(at:Vector2,depth:float) -> bool:      # cách mép ngoài của khung ít nhất depth điểm hình
			var spot := (at-frame.position)/factor
			spot.x = minf(spot.x,frame.size.x/factor-spot.x)
			return spot.x-absf(spot.y-20)>=depth-1.0 and spot.y>=minf(depth,5)-0.5 and spot.y<=40.5-minf(depth,5)
		for level in range(0,101,4):
			for case in [[level,minf(100,level+20),0,-10000,7.0],[minf(100,level+20),level,0,1000,7.0],[level,level,2000,-10000,0.0]]:
				line.rows = [{"life":case[0],"trail":case[1],"last":1000,"healed":case[3],"flash":case[2],"box":plates.life_box("q1"),
					"rim":minf(line.RIM,plates.life_rim("q1")),"edge":plates.life_edge("q1")}]
				line.paint()
				check(level in [0,100] or not line.corners.is_empty(),"không vẽ gì ở mức %d"%level)
				for at in line.points:
					if not inside.call(at,case[4]):
						check(false,"cỡ %s, mức %s: điểm %s lòi ra ngoài thanh"%[scale,case,at-frame.position])
						break
	# Gói thiếu hình, hoặc nhãn cũ: lòng là hình chữ nhật, viền lóe không rộng hơn viền của khung.
	plates.layer.song["q1"].thanh[0][2] = []
	check(plates.life_edge("q1").is_empty() and plates.life_edge("q9").is_empty() and plates.life_rim("q9")>0,"thanh không có hình thì không có đường viền")
	line.tracks["q"] = {"life":50.0,"trail":80.0,"gap":30.0,"since":0,"last":0,"healed":-10000,"flash":100,"seen":0,"box":Rect2(),"busy":true}
	line.place("q",Rect2(10,10,98,6),1,1.0)
	line.rows = line.moving
	line.paint()
	check(Array(line.points).all(func(at): return Rect2(9,9,100.01,8.01).has_point(at)),"thanh kiểu cũ: có lớp lòi ra ngoài khung")
	plates.free()

func trail():
	var line := LifeTrail.new()
	var labels := Control.new()
	root.add_child(labels)
	var below := labels.get_index()
	var box := Rect2(100,50,100,8)
	var clock := [0]
	# rows: [khóa, vật giữ, phần trăm, chí mạng]. Trả các thanh đang chạy.
	var frame := func(rows:Array,ms:int) -> Array:
		clock[0] += ms
		var busy := []
		for row in rows:
			if line.touch(row[0],row[1],row[2],row.size()>3,clock[0]):
				line.place(row[0],box,clock[0],1.0)
				busy.append(row[0])
		line.settle(labels)
		return busy
	var mine := func(hp:float,ms:int,times:=1):
		for i in times:
			frame.call([[7,null,hp]],ms)
	mine.call(80,0)
	check(line.layer==null,"thanh vừa hiện ra thì không có hoạt ảnh")
	mine.call(50,16)
	check(not line.rows.is_empty() and line.tracks[7].trail==80,"đoạn vừa mất hiện ngay")
	mine.call(50,16,8)
	check(line.tracks[7].trail==80,"đoạn kem nán lại")
	mine.call(50,16,12)
	check(line.tracks[7].trail<80 and line.tracks[7].trail>50,"rồi rút dần")
	mine.call(50,16,20)
	check(line.rows.is_empty() and line.tracks[7].trail==50,"hết trong 0,5 tới 0,7 giây thì ẩn")
	mine.call(70,16)
	check(not line.rows.is_empty() and line.tracks[7].trail<60 and line.tracks[7].healed==clock[0],"hồi máu: đoạn kem được lấp, thanh ngả ngọc")
	mine.call(70,16,40)
	check(line.rows.is_empty(),"về màu cũ sau khoảng 0,6 giây")
	mine.call(71,16)
	check(line.rows.is_empty(),"hồi từng giọt thì không có hoạt ảnh")
	check(frame.call([[7,null,71.0,true]],16)==[7],"bị chí mạng thì viền lóe")
	mine.call(71,16,9)
	check(line.rows.is_empty(),"viền tắt sau khoảng bốn khung")
	frame.call([[7,20000,80.0]],16)
	check(frame.call([[7,25000,64.0]],16)==[] and line.tracks[7].trail==64,"máu tối đa của mình đổi thì không có đoạn kem")
	check(frame.call([[7,25000,50.0]],16)==[7],"mất máu thật thì vẫn chạy")
	mine.call(50,16,40)
	frame.call([[7,25000,40.0]],16)
	line.calm = true
	check(frame.call([[7,25000,40.0]],16)==[] and line.rows.is_empty() and line.tracks[7].trail==40,"bật giảm chuyển động giữa chừng thì thanh đứng ngay")
	for row in [[7,25000,20.0],[7,25000,60.0],[7,25000,50.0,true]]:
		check(frame.call([row],16)==[] and line.tracks[7].life==row[2] and line.tracks[7].trail==row[2],"giảm chuyển động mà thanh trên đầu còn chạy")
	line.calm = false
	check(frame.call([[7,25000,50.0]],16)==[] and frame.call([[7,25000,30.0]],16)==[7],"tắt giảm chuyển động thì chạy lại từ mức hiện tại")
	# Quái: chỉ con vừa mất máu chạy, con khác dùng lại khóa cũ thì bắt đầu từ máu của nó.
	var owners := range(40).map(func(i): return {"i":i})
	var pack := func(lost:float) -> Array:
		return range(40).map(func(i): return ["q%d"%i,owners[i],100.0-(lost if i<10 else 0.0)])
	check(frame.call(pack.call(0.0),16)==[] and line.tracks.size()==40,"bốn mươi quái vừa hiện ra thì đứng yên")
	check(frame.call(pack.call(30.0),16).size()==10 and line.rows.size()==10 and line.layer.get_child_count()==0 and line.layer.get_index()==below+1,"chỉ mười con vừa mất máu chạy, không thêm node")
	owners[0] = {"i":0}
	check("q0" not in frame.call(pack.call(60.0),16),"khóa cũ mà con khác thì không chạy theo máu con trước")
	frame.call(pack.call(60.0).slice(1),16)
	check(line.tracks.size()==39 and "q0" not in line.tracks,"một con khuất thì bỏ đúng con đó")
	frame.call([],16)
	check(line.rows.is_empty() and line.tracks.is_empty(),"quái mất khỏi màn thì không giữ gì")
	check(frame.call(pack.call(90.0),16)==[],"hiện lại thì bắt đầu từ máu hiện tại")
	check(not line.layer.visible,"không có thanh chạy thì node ẩn")
	line.layer.free()
	labels.free()
