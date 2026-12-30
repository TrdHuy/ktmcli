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
	check(texts([[0,[],20000],[10,[hit(3200,16800)],16800]])==["-3200"],"trúng đòn")
	check(texts([[0,[],20000],[10,[hit(8500,11500,5)],11500]])==["Bạo kích -8500"],"bị bạo kích có chữ riêng")
	check(texts([[0,[],5000],[500,[],10500]])==["+5500"],"hồi một lần")
	check(texts([[0,[],20000],[10,[hit(100,19900),hit(200,19700)],19700],[100,[hit(300,19400)],19400],[320,[],19400]])==["-300","-300"],"nhiều quái đánh thì gộp theo nhịp")
	check(texts([[0,[],20000],[10,[hit(900,19800)],19800]])==["-900"],"khiên đỡ một phần không thành hồi máu")
	check(texts([[0,[],10000],[10,[hit(4000,6000)],8000]])==["-4000","+2000"],"vừa trúng đòn vừa hồi trong một khung")
	check(texts([[0,[],10000],[5000,[],10480],[10000,[],10960],[15000,[],11440]]).is_empty(),"hồi tự nhiên của trang bị mỗi 5 giây")
	check(texts(range(20).map(func(i): return [i*500,[],100+i*10]),350).is_empty(),"ngồi thiền")
	check(texts([[0,[],0],[500,[],23609]]).is_empty(),"hồi sinh")
	check(texts([[0,[],vitals(9000,23000,179)],[500,[],vitals(23609)]]).is_empty(),"lên cấp")
	check(texts([[0,[],9000],[10,[],{}],[20,[],20000]]).is_empty(),"vào lại game")
	for case in [[650,23609],[400,14000],[60,350]]:
		var shown := potion(case[0],case[1])
		var total := 0
		for text in shown:
			total += int(text)
		check(shown.size() in range(4,7) and total>=case[0]*8,"bình thuốc hồi %d mỗi nửa giây: %s"%[case[0],shown])
	var own := OwnHits.new()
	own.advance(0,[hit(100,900,5)],vitals(900))
	var rows := own.rows(100,Vector2(10,20),Vector2(5,5))
	check(rows.size()==1 and rows[0].has_all(["number","text","size","color","screen"]) and rows[0].size>60,"đủ khóa cho lớp vẽ, bạo kích to hơn")
	check(own.rows(800,Vector2.ZERO,Vector2.ZERO)[0].color.a<0.5,"mờ dần")
	for kind in [OwnHits.HURT,OwnHits.CRIT,OwnHits.HEAL]:
		check(absf(kind.aside)>=170 and (kind.aside>0)==(kind==OwnHits.HEAL),"số của mình bay lệch bên, giữa đầu dành cho sát thương mình gây ra")
	for other in [hit(0,9,1,{"leader":false}),hit(0,9,2,{"leader":false,"monster":true}),hit(9,9,4,{"leader":false}),hit(9,9,4,{"taken":false})]:
		check(not OwnHits.owns(other),"chữ trên quái, trên người khác và sát thương mình gây ra vẫn đi đường cũ")
	words()
	edge()
	var field = Field.new()
	root.add_child(field)
	check(field.get_children().size()==4,"chưa hồi máu thì chưa có vòng sáng")
	field.receive_casts({"hits":[],"vitals":vitals(9000),"casts":[],"rate":60,"now":0})
	field.receive_casts({"hits":[],"vitals":vitals(14500),"casts":[],"rate":60,"now":0})
	check(field.heal_ring!=null and field.heal_ring.visible and field.heal_ring.get_index()<field.stage.get_index(),"vòng sáng nằm dưới chân nhân vật")
	field.receive_casts({"hits":[hit(700,13800)],"vitals":vitals(13800),"casts":[],"rate":60,"now":0})
	check(field.hits.waiting().is_empty() and field.own_hits.rows(Time.get_ticks_msec(),Vector2.ZERO,Vector2.ZERO).size()==2,"mỗi đòn chỉ hiện một số")
	var dodges := range(8).map(func(_i): return hit(0,13800,1))
	field.receive_casts({"hits":dodges+[hit(0,1,1,{"target":80,"leader":false,"monster":true,"taken":false,"point":Vector2.ZERO})],"vitals":vitals(13800),"casts":[],"rate":60,"now":0})
	check(field.hits.waiting()==[80],"chữ của mình không vào hàng đợi cũ, chữ trên quái vẫn vào")
	field.free()
	print("PASS own hits: sát thương, bạo kích, hồi máu, gộp nhịp, rìa màn" if failures==0 else "FAILED %d"%failures)
	quit(mini(failures,1))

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
		var numbers := rows.filter(func(row): return row.number).map(func(row): return row.screen.y)
		for row in rows.filter(func(row): return not row.number):
			check(numbers.is_empty() or row.screen.y>numbers.max()+35,"chữ luôn thấp hơn số")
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
	rim.refresh([],vitals(100),0)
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
	check(normal>0.1 and normal<=0.41 and not rim.visible,"trúng đòn ửng nhẹ rồi tắt hẳn")
	check(peak.call(5)>normal*1.8,"bạo kích đỏ đậm hơn")
	# Mười quái, mỗi 80 ms một đòn: sau lúc lên màu phải đứng yên.
	var low := 1.0
	for i in 200:
		rim.refresh([hit(600,9000)] if i%5==0 else [],vitals(9000),60000+i*16)
		if i>10:
			low = minf(low,rim.power)
	check(low>=rim.power-0.01 and low>0.1,"bị đánh dồn dập thì giữ đều, không chớp")
	rim.calm = true
	for i in 100:
		rim.refresh([],vitals(9000),70000+i*16)
	rim.refresh([hit(9000,1,5)],vitals(1),80000)
	check(not rim.visible,"giảm chuyển động thì không ửng")
	rim.free()
