extends SceneTree
# Số bay, vòng sáng và rìa màn của chính nhân vật (KiemTheMobile#430). Server không gửi tin hồi máu nên phần suy ra từ máu hiện tại được thử kỹ ở đây.
const OwnHits = preload("res://src/game/own_hits.gd")
const Edge = preload("res://src/ui/hurt_edge.gd")
const Field = preload("res://src/game/field.gd")
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		push_error("FAIL "+text)

func hit(amount:int,hp:int,kind:=4,change:={}) -> Dictionary:
	return {"target":7,"show":true,"monster":false,"leader":true,"taken":true,"kind":kind,"amount":amount,"hp":hp}.merged(change,true)

func vitals(hp:int,limit:=23609,level:=180) -> Dictionary:
	return {"level":level,"values":[hp,1,1,1],"limits":[limit,1,1,1]}

# steps: [mốc, tin sát thương, máu]. Trả mọi chữ đã hiện.
func texts(steps:Array,limit:=23609) -> Array:
	var own := OwnHits.new()
	var seen := []
	for step in steps:
		var before := own.flying.duplicate()
		own.advance(step[0],step[1],step[2] if step[2] is Dictionary else vitals(step[2],limit))
		seen.append_array(own.flying.filter(func(row): return not before.has(row)).map(func(row): return row.text))
	return seen

func potion(gain:int,limit:int) -> Array:
	var steps := [[0,[],int(limit*0.3)]]
	for i in 10:
		steps.append([500*(i+1),[],int(limit*0.3)+gain*(i+1)])
	return texts(steps,limit)

func run():
	check(texts([[0,[],20000],[10,[hit(3200,16800)],16800]])==["−3.200"],"trúng đòn")
	check(texts([[0,[],20000],[10,[hit(8500,11500,5)],11500]])==["−8.500"],"bị bạo kích")
	check(texts([[0,[],5000],[500,[],10500]])==["+5.500"],"hồi một lần")
	check(texts([[0,[],20000],[10,[hit(100,19900),hit(200,19700)],19700],[100,[hit(300,19400)],19400],[320,[],19400]])==["−300","−300"],"nhiều quái đánh thì gộp theo nhịp")
	check(texts([[0,[],20000],[10,[hit(900,19800)],19800]])==["−900"],"khiên đỡ một phần không thành hồi máu")
	check(texts([[0,[],10000],[10,[hit(4000,6000)],8000]])==["−4.000","+2.000"],"vừa trúng đòn vừa hồi trong một khung")
	check(texts([[0,[],10000],[5000,[],10480],[10000,[],10960],[15000,[],11440]]).is_empty(),"hồi tự nhiên của trang bị mỗi 5 giây")
	check(texts(range(20).map(func(i): return [i*500,[],100+i*10]),350).is_empty(),"ngồi thiền")
	check(texts([[0,[],0],[500,[],23609]]).is_empty(),"hồi sinh")
	check(texts([[0,[],vitals(9000,23000,179)],[500,[],vitals(23609)]]).is_empty(),"lên cấp")
	check(texts([[0,[],9000],[10,[],{}],[20,[],20000]]).is_empty(),"vào lại game")
	for case in [[650,23609],[400,14000],[60,350]]:
		var shown := potion(case[0],case[1])
		var total := 0
		for text in shown:
			total += int(text.replace(".",""))
		check(shown.size() in range(4,7) and total>=case[0]*8,"bình thuốc hồi %d mỗi nửa giây: %s"%[case[0],shown])
	check(OwnHits.grouped(12)=="12" and OwnHits.grouped(1234567)=="1.234.567","dấu chấm hàng nghìn")
	numbers()
	labels()
	jolts()
	for other in [hit(0,9,1,{"leader":false}),hit(0,9,2,{"leader":false,"monster":true}),hit(9,9,4,{"leader":false}),hit(9,9,4,{"taken":false})]:
		check(not OwnHits.owns(other),"chữ trên quái, trên người khác và sát thương mình gây ra vẫn đi đường cũ")
	words()
	edge()
	calmed()
	var field = Field.new()
	root.add_child(field)
	var before := field.get_child_count()
	check(before==4,"chưa hồi máu thì chưa có vòng sáng")
	field.receive_casts({"hits":[],"vitals":vitals(9000),"casts":[],"rate":60,"now":0})
	field.receive_casts({"hits":[],"vitals":vitals(14500),"casts":[],"rate":60,"now":0})
	var wave:Dictionary = field.heal_ring.waves[0] if field.heal_ring.waves else {}
	check(wave and wave.ring.visible and wave.ring.get_index()<field.stage.get_index() and wave.glow.get_index()>field.stage.get_index(),"vòng sáng dưới chân, đốm sáng đè lên người")
	field.heal_ring.follow(wave.start+800,Vector2(50,60))
	check(wave.glow.visible and wave.glow.position==Vector2(50,60),"hiệu ứng theo chân nhân vật")
	field.heal_ring.play(wave.start+1000,field,field.stage)
	field.heal_ring.play(wave.start+2000,field,field.stage)
	check(field.heal_ring.waves.size()==2 and field.get_child_count()==before+4,"uống bình liên tục dùng lại hai lượt")
	var under:int = field.heal_ring.waves[1].ring.get_index()
	check(wave.start>field.heal_ring.waves[1].start and wave.ring.get_index()==under+1 and wave.ring.get_index()==field.stage.get_index()-1,"vòng mới nằm trên vòng cũ, vẫn sau lưng nhân vật")
	field.heal_ring.follow(wave.start+9000,Vector2.ZERO)
	check(field.heal_ring.waves.all(func(row): return not row.ring.visible and not row.glow.visible) and not field.heal_ring.busy,"hết hiệu ứng thì ẩn")
	# Giảm chuyển động (KiemTheMobile#439): giữ số và vòng dưới chân, bỏ đốm bay.
	field.own_hits.clear()
	field.own_hits.calm = true
	field.receive_casts({"hits":[],"vitals":vitals(9000),"casts":[],"rate":60,"now":0})
	field.receive_casts({"hits":[],"vitals":vitals(14500),"casts":[],"rate":60,"now":0})
	check(field.heal_ring.waves.any(func(row): return row.ring.visible) and not field.heal_ring.waves.any(func(row): return row.glow.visible),"giảm chuyển động mà đốm sáng hồi máu còn bay")
	check(field.own_hits.flying.map(func(row): return row.text)==["+5.500"],"giảm chuyển động mà mất số hồi máu")
	field.own_hits.calm = false
	field.own_hits.clear()
	field.receive_casts({"hits":[],"vitals":vitals(9000),"casts":[],"rate":60,"now":0})
	field.receive_casts({"hits":[],"vitals":vitals(14500),"casts":[],"rate":60,"now":0})
	field.receive_casts({"hits":[hit(700,13800)],"vitals":vitals(13800),"casts":[],"rate":60,"now":0})
	check(field.hits.waiting().is_empty() and field.own_hits.rows(Time.get_ticks_msec(),Vector2.ZERO,Vector2.ZERO).size()==2,"mỗi đòn chỉ hiện một số")
	var dodges := range(8).map(func(_i): return hit(0,13800,1))
	field.receive_casts({"hits":dodges+[hit(0,1,1,{"target":80,"leader":false,"monster":true,"taken":false,"point":Vector2.ZERO})],"vitals":vitals(13800),"casts":[],"rate":60,"now":0})
	check(field.hits.waiting()==[80],"chữ của mình không vào hàng đợi cũ, chữ trên quái vẫn vào")
	field.free()
	print("PASS own hits: sát thương, bạo kích, hồi máu, gộp nhịp, rìa màn" if failures==0 else "FAILED %d"%failures)
	quit(mini(failures,1))

func numbers():
	var own := OwnHits.new()
	own.advance(0,[],vitals(20000))
	own.advance(10,[hit(8000,12000,5)],vitals(12000))
	own.advance(40,[],vitals(18000))
	own.advance(400,[hit(3000,15000)],vitals(15000))
	var rows := own.rows(500,Vector2(10,20),Vector2(5,5))
	check(rows.size()==3 and rows.all(func(row): return row.has_all(["number","text","size","color","screen","rise"])),"đủ khóa cho lớp vẽ")
	check(own.rows(700,Vector2.ZERO,Vector2.ZERO).map(func(row): return row.text)==["−3.000","+6.000","−8.000"],"số mới nằm dưới")
	check(rows[2].size>rows[1].size and rows[2].size>rows[0].size*1.3,"bạo kích to hơn hẳn")
	for now in range(500,1100,20):
		rows = own.rows(now,Vector2.ZERO,Vector2.ZERO)
		for i in range(1,rows.size()):
			check(rows[i].rise-rows[i-1].rise>=minf(rows[i].size,rows[i-1].size)*0.8,"các số không đè nhau lúc %d"%now)
	check(own.rows(600,Vector2.ZERO,Vector2.ZERO)[2].color.a>0.95 and own.rows(1100,Vector2.ZERO,Vector2.ZERO)[-1].color.a<0.3,"đứng rõ gần hết đời rồi mờ")
	own = OwnHits.new()
	own.advance(0,[],vitals(1000))
	own.advance(500,[],vitals(9000))
	var scales := range(500,1000,33).map(func(now): return own.rows(now,Vector2.ZERO,Vector2.ZERO)[0].scale)
	check(scales.max()>1.1 and scales[-1]==1.0,"số hồi máu bật to rồi thu lại")
	own = OwnHits.new()
	for t in range(0,3000,50):
		own.advance(t,[hit(100,9000),hit(200,9000,5)],vitals(9000))
		check(own.flying.size()<=2*OwnHits.STACK,"dồn dập thì cột số không dài mãi")

func jolts():
	var own := OwnHits.new()
	own.advance(1000,[],vitals(10000))
	own.advance(1500,[],vitals(16000))
	check(own.jolt(1510)==Vector2.ZERO and own.flush(1510)==0,"hồi máu không rung")
	own.advance(2000,[hit(60,15940)],vitals(15940))
	check(own.jolt(2000)==Vector2.ZERO,"đòn rất nhỏ không rung")
	own = OwnHits.new()
	own.advance(2000,[hit(3000,12000)],vitals(12000))
	var light := range(2000,2200,5).map(func(now): return own.jolt(now).length())
	check(light.max()>0.0008 and light.max()<0.002 and own.jolt(2110)==Vector2.ZERO,"đòn thường rung nhẹ khoảng 0,1 giây")
	own.advance(2400,[hit(8000,4000,5)],vitals(4000))
	var heavy := range(2400,2700,5).map(func(now): return own.jolt(now))
	check(heavy.map(func(v): return v.length()).max()<0.0055 and heavy[0].length()>0.004 and heavy.any(func(v): return v.x>0.001) and own.jolt(2570)==Vector2.ZERO,"bạo kích giật mạnh, bật ngược rồi tắt")
	own.advance(2450,[hit(3000,1000)],vitals(1000))
	check(own.struck_kind==OwnHits.CRIT,"đòn thường không chen vào lần rung của bạo kích")
	own = OwnHits.new()
	var still := 0
	var top := 0.0
	for t in range(1000,4000,10):
		own.advance(t,[hit(900,9000)] if t%50==0 else [],vitals(9000))
		still += int(own.jolt(t)==Vector2.ZERO)
		top = maxf(top,own.jolt(t).length())
	check(still>150 and top<0.002,"mười quái đánh dồn thì phần lớn thời gian đứng yên, không cộng dồn: %d %.4f"%[still,top])
	own.calm = true
	check(range(3900,4100,10).all(func(t): return own.jolt(t)==Vector2.ZERO and own.flush(t)==0),"giảm chuyển động thì không rung")

# Lựa chọn giảm chuyển động đi từ Surface tới phần rung, đổi lúc nào theo lúc đó (KiemTheMobile#439).
func calmed():
	var game = preload("res://src/game/module.gd").make()
	root.add_child(game)
	var surface = preload("res://src/game/module.gd").Surface.new()
	game.simulation().desk.read(preload("res://libs/gamedata/src/module.gd").Frame.new())
	for calm in [true,false,true]:
		surface.calm = calm
		game.simulation().receive(surface)
		check(game.simulation().field.own_hits.calm==calm,"Surface.calm %s mà phần rung không theo"%calm)
	game.free()

# Sát thương mình gây lên quái đứng sát phải nằm ngoài cột số của mình.
func labels():
	var layer = preload("res://src/ui/hit_labels.gd").new()
	root.add_child(layer)
	layer.anchor = Vector2(1000,500)
	layer.hero = Vector2(300,300)
	var widest := OwnHits.CRIT.size*0.5*3.7
	for shift in [Vector2.ZERO,Vector2(-50,10),Vector2(30,150),Vector2(120,-40)]:
		var row := {"number":true,"text":"25819","size":46,"point":layer.hero+shift,"leader":false}
		var at := Vector2(1000+shift.x,300)
		var moved:float = at.x+layer.aside(row,at,1.0)-1000
		check(absf(moved)-46*5*0.28>=widest and (moved<0)==(shift.x<0),"số vàng dạt khỏi giữa về phía quái %s"%shift)
	for shift in [Vector2(400,0),Vector2(0,-90),Vector2(0,260)]:
		check(layer.aside({"number":true,"text":"25819","size":46,"point":layer.hero+shift,"leader":false},Vector2(1000+shift.x,300),1.0)==0,"quái ở xa thì số vàng giữ chỗ %s"%shift)
	layer.free()

# Mười quái đánh hụt mỗi 50 ms một lần, đủ ba loại chữ, lẫn bạo kích.
func words():
	var own := OwnHits.new()
	var shown := {}
	for t in range(0,3000,10):
		var before := own.flying.duplicate()
		var hits := [hit(0,9000,1),hit(0,9000,2),hit(0,9000,3)] if t%50==0 else []
		if t%500==0:
			hits.append(hit(900,9000,5))
		own.advance(t,hits,vitals(9000))
		for row in own.flying:
			if row not in before:
				shown.get_or_add(row.text,[]).append(t)
		var rows := own.rows(t,Vector2.ZERO,Vector2.ZERO)
		for row in rows.filter(func(row): return not row.number):
			check(absf(row.aside)>=160 and row.screen.y>=-110,"chữ ở hai bên người, thấp hơn nhãn đầu")
			for other in rows:
				check(other==row or other.number or other.aside!=row.aside or absf(other.screen.y-row.screen.y)>25,"hai chữ cùng bên không chồng nhau")
	for text in ["Né","Hóa giải","Miễn dịch"]:
		var times:Array = shown.get(text,[])
		check(times.size()>=6 and range(1,times.size()).all(func(i): return times[i]-times[i-1]>=OwnHits.BEAT),"mỗi nhịp nhiều nhất một chữ \"%s\": %s"%[text,times])
	check(texts([[0,[],9000],[10,[hit(0,9000,1),hit(0,9000,1),hit(0,9000,1)],9000],[400,[],9000],[900,[],9000]])==["Né"],"nhiều chữ cùng nhịp gộp làm một, không hiện trễ")
	check(texts([[0,[],9000],[10,[hit(0,0,1)],9000]])==["Né"],"né không thành hồi máu")

func edge():
	var rim := Edge.new()
	root.add_child(rim)
	rim.refresh([],vitals(9000),0)
	check(not rim.visible,"không trúng đòn thì không có lớp phủ")
	rim.refresh([hit(20,20000)],vitals(20000),10)
	check(not rim.visible,"đòn rất nhỏ thì không ửng")
	var peak := func(kind:int) -> float:
		var top := 0.0
		for i in 80:
			rim.refresh([hit(3200,9000,kind)] if i==0 else [],vitals(9000),1000+i*16+kind*5000)
			top = maxf(top,rim.power)
		return top
	var normal:float = peak.call(4)
	check(normal>0.1 and normal<=0.51 and not rim.visible,"trúng đòn ửng nhẹ rồi tắt hẳn")
	check(peak.call(5)>normal*1.7,"bạo kích đỏ đậm hơn")
	# Mười quái, mỗi 80 ms một đòn: sau lúc lên màu phải đứng yên.
	var low := 1.0
	for i in 200:
		rim.refresh([hit(600,9000)] if i%5==0 else [],vitals(9000),60000+i*16)
		if i>10:
			low = minf(low,rim.power)
	check(low>=rim.power-0.01 and low>0.1,"bị đánh dồn dập thì giữ đều, không chớp")
	rim.refresh([hit(5000,9000,5)],vitals(9000),63200)
	var strong := rim.power
	for i in 60:
		rim.refresh([hit(600,9000)] if i%5==0 else [],vitals(9000),63216+i*16)
	check(strong>0.5 and rim.power<strong*0.6,"sau bạo kích, đòn thường không giữ mức đỏ đậm")
	rim.calm = true
	for i in 100:
		rim.refresh([],vitals(9000),70000+i*16)
	rim.refresh([hit(9000,1,5)],vitals(9000),80000)
	check(not rim.visible,"giảm chuyển động thì không ửng")
	rim.calm = false
	rim.refresh([],vitals(7000),90000)
	check(not rim.visible,"30% máu chưa phải máu thấp")
	var levels := range(200).map(func(i):
		rim.refresh([],vitals(3000),90000+i*16)
		return rim.power)
	check(rim.visible and levels.min()>0.1 and levels.max()<0.45 and levels.max()-levels.min()>0.1,"máu thấp thì đỏ nhẹ theo nhịp thở")
	rim.refresh([],vitals(6500),94000)
	check(not rim.visible,"hồi qua ngưỡng thì tắt ngay")
	rim.refresh([],vitals(3000),95000)
	rim.refresh([],vitals(0),95016)
	check(not rim.visible,"chết thì tắt")
	rim.refresh([],vitals(3000),96000)
	rim.refresh([],{},96016)
	check(not rim.visible,"chưa vào map thì tắt")
	rim.free()
