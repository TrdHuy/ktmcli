extends SceneTree
# Vệt đỏ báo đòn của boss (KiemTheMobile#517): gói 50050 có bán kính và giờ nổ. Gói cũ phải y như trước.
const Driver = preload("res://src/infra/network/driver.gd")
const Codec = preload("res://src/infra/network/proto.gd")
const Frames = preload("res://tests/social_wire.gd")
const Field = preload("res://src/game/field.gd")
const Warning = preload("res://src/game/strike_warning.gd")
const AREA := Rect2(0,0,2000,1000)
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		push_error("FAIL "+text)

func area(row:Dictionary) -> PackedByteArray:
	return Frames.frame(50050,Codec.encode("dynamic_area",row))

func run():
	var driver := Driver.new()
	driver.active = true
	driver.map_id = 55
	driver.role_id = 9
	driver.character = {1:9}
	var population = driver.population
	# Gói cũ: bốn số và tên, đúng từng byte như server đang gửi.
	driver.ingest(Frames.frame(50050,PackedByteArray([8,34,16,75,24,85,32,56,42,4])+"Camp".to_utf8_buffer()))
	check(population.zones.is_empty(),"gói cũ vẫn chờ tới lượt theo khung")
	population.advance_objects(5)
	check(not population.zones[34].has("born") and population.drain().units.map(func(unit): return unit.slice(0,7))==[[0x7F410000+34,56,"Camp",75,85,0,false]],"gói cũ vẫn vẽ hình và tên")

	# Gói mới: có ngay, không thành vật thể trong cảnh.
	var before := Time.get_ticks_msec()
	driver.ingest(area({1:7,2:300,3:200,4:56,5:"Boss",6:180,7:1500}))
	var row:Dictionary = population.zones[7]
	check(row[6]==180 and row[7]==1500 and row.born>=before and row.born<=Time.get_ticks_msec(),"đọc đúng bán kính, giờ nổ")
	population.changed = true
	check(population.drain().units.size()==1,"không vẽ hình và tên của vệt báo đòn")

	# Gói thật của server, không có trường 4. Tọa độ hoặc giờ nổ bằng 0 cũng bị bỏ khỏi gói.
	driver.ingest(Frames.frame(50050,"080110880E1880052A0F5472E1BB8D6E6720717579E1BB816E307838C90B".hex_decode()))
	var real:Dictionary = population.zones.get(1,{})
	check(real.has("born") and [real[2],real[3],real[4],real[5],real[6],real[7]]==[1800,640,0,"Trọng quyền",120,1481],"gói thật của server: %s"%real)
	driver.ingest(Frames.frame(50050,PackedByteArray([8,1,48,120])))
	real = population.zones[1]
	check([real[2],real[3],real[6],real[7]]==[0,0,120,0],"tọa độ 0")
	driver.ingest(Frames.frame(50050,PackedByteArray([8,1,16,75])))
	check(population.zones[1].get(6)==120,"không có bán kính thì vẫn đòi trường 4")
	driver.ingest(Frames.frame(50051,"1:55"))
	population.changed = false

	var mark := Warning.new()
	root.add_child(mark)
	mark.zones = population.zones
	var origin := Vector2(50,900)
	mark.follow(row.born,origin,AREA,true)
	check(mark.rings==[[Vector2(350,700),180.0,0.0,1.0]],"đúng tâm, đúng bán kính, vòng trong bắt đầu từ không: %s"%[mark.rings])
	mark.follow(row.born+750,origin,AREA,true)
	check(mark.rings[0][2]==0.5,"nửa đường lúc nửa giờ")
	mark.follow(row.born+1499,origin,AREA,true)
	check(mark.rings[0][2]<1,"chưa nổ thì chưa chạm mép")
	for late in [1500,9000]:
		mark.follow(row.born+late,origin,AREA,true)
		check(mark.rings==[[Vector2(350,700),180.0,1.0,1.0]],"chạm mép đúng lúc nổ rồi giữ tới khi có 50051")
	var seen := {}
	for calm in [false,true]:
		mark.calm = calm
		seen[calm] = {}
		for i in 60:
			mark.follow(row.born+i*25,origin,AREA,true)
			seen[calm][mark.rings[0][3]] = true
	check(seen[false].size()==2 and seen[true].size()==1,"giảm chuyển động thì không nhấp nháy")
	mark.follow(row.born,Vector2(5000,0),AREA,true)
	check(mark.rings.is_empty(),"ngoài màn hình thì không vẽ")
	mark.follow(row.born,origin,Rect2(520,690,10,10),true)
	check(mark.rings.size()==1,"tâm ngoài khung nhìn mà mép còn trong thì vẫn vẽ")
	mark.follow(row.born,origin,AREA,false)
	check(mark.rings.is_empty(),"chưa vào map thì không vẽ")

	# Xóa: sai map thì bỏ qua, đúng map thì mất ngay. Vùng cũ không bị đụng.
	driver.ingest(Frames.frame(50051,"7:4"))
	check(population.zones.has(7),"50051 của map khác")
	driver.ingest(Frames.frame(50051,"7:55"))
	mark.follow(row.born,origin,AREA,true)
	check(not population.zones.has(7) and mark.rings.is_empty() and population.zones.has(34),"50051 xóa vệt")

	# Dùng lại mã: vùng thường thành vệt thì bỏ hình cũ, vệt thành vùng thường thì hết vệt.
	driver.ingest(area({1:34,2:1,3:2,4:56,6:90,7:800}))
	check(population.zones[34].has("born") and population.drain().units.is_empty(),"vùng thường thành vệt")
	driver.ingest(area({1:34,2:1,3:2,4:56,5:"Camp"}))
	check(not population.zones.has(34),"vệt thành vùng thường")
	population.advance_objects(10)
	check(population.drain().units.size()==1,"vùng thường hiện lại")
	driver.ingest(area({1:8,2:1,3:2,4:56,6:90}))
	mark.follow(Time.get_ticks_msec(),origin,AREA,true)
	check(mark.rings[0][2]==1.0,"không có giờ nổ thì đầy ngay")

	# Đổi map.
	population.clear()
	check(population.zones.is_empty(),"đổi map thì hết")
	driver.free()
	mark.free()

	var field := Field.new()
	root.add_child(field)
	check(field.terrain.get_index()<field.warnings.get_index() and field.warnings.get_index()<field.stage.get_index(),"trên nền map, dưới nhân vật và quái")
	field.free()
	print("FAIL vệt báo đòn %d"%failures if failures else "PASS vệt báo đòn của boss")
	quit(int(failures>0))
