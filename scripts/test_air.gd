extends SceneTree
# Khói, quầng đèn, cánh hoa (KiemTheMobile#368): mức 120 hình, bỏ hình ngoài màn, không nháy lúc sinh và tắt, tô hình ở luồng nền.
const Stage = preload("res://src/game/stage/module.gd")
const Sheet = preload("res://src/game/stage/air_sheet.gd")
const AREA := Rect2(-100,-100,1480,1000)
# Điểm (0,0) của map ở đây trên màn hình, nên chỗ (x, y) của map hiện tại (x, 800-y).
const ORIGIN := Vector2(0,800)

func _initialize():
	run.call_deferred()

func places(smoke:int,lamps:int,petals:int) -> Dictionary:
	var result := {"smoke":PackedVector2Array(),"lamps":PackedVector2Array(),"petals":PackedVector3Array()}
	for i in smoke:
		result.smoke.append(Vector2(300+i*40,300))
	for i in lamps:
		result.lamps.append(Vector2(200+i*10,400))
	for i in petals:
		result.petals.append(Vector3(200+i*50,600,70))
	return result

func count(air,region:Array) -> int:
	return air.items.filter(func(item): return item[0] in region).size()

func shown(air,data:Dictionary,seconds:=3.0) -> Array:
	air.open(data)
	while not air.sheet.ready():
		OS.delay_msec(1)
	air.render(ORIGIN,AREA,seconds)
	assert(air.items.size()<=air.MAX_DRAWN)
	return [count(air,[Sheet.LAMP]),count(air,Sheet.SMOKE),count(air,[Sheet.LEAF])]

func run():
	var air = Stage.make_air()
	root.add_child(air)
	assert(shown(air,places(1,3,2))==[3,22,10])
	# Hết chỗ thì bớt hoa trước, rồi khói, đèn giữ lại.
	assert(shown(air,places(3,20,20))==[20,66,34])
	assert(shown(air,places(8,30,20))==[30,90,0])
	assert(shown(air,places(8,200,20))[0]==120)
	# Ngoài màn hình thì không vẽ.
	air.open(places(2,2,2))
	while not air.sheet.ready():
		OS.delay_msec(1)
	air.render(ORIGIN+Vector2(5000,0),AREA,3.0)
	assert(air.items.is_empty())
	air.render(ORIGIN,AREA,3.0)
	assert(air.items[0][1].origin==Vector2(200,400),"đèn đúng chỗ trên màn hình")
	# Hình trôi liền mạch: giữa hai khung không hình nào nhảy khi còn thấy rõ, và chỗ sinh ra trùng chỗ tắt đi đều mờ hẳn.
	for data in [places(1,0,0),places(0,0,1)]:
		shown(air,data,0.0)
		var before:Array = air.items.duplicate()
		for frame in range(1,900):
			air.render(ORIGIN,AREA,frame/60.0)
			assert(air.items.size()==before.size())
			for i in before.size():
				var old:Array = before[i]
				var new:Array = air.items[i]
				assert(old[1].origin.distance_to(new[1].origin)<8.0 or minf(old[2],new[2])<0.02 and maxf(old[2],new[2])<0.16,"hình nhảy: %s %s"%[old,new])
				assert(absf(old[2]-new[2])<0.16)
			before = air.items.duplicate()
	# Khói bốc lên và ngả sang phải.
	shown(air,places(1,0,0))
	var faint := func(item): return item[3]>50.0
	for item in air.items.filter(faint):
		assert(item[1].origin.y<400 and item[1].origin.x>300)

	# Ảnh: giữa đậm, mép mỗi ô trong suốt để không lem sang ô bên.
	var picture:Image = air.sheet.texture.get_image()
	assert(picture.has_mipmaps())
	for region:Rect2 in Sheet.SMOKE+[Sheet.LAMP]:
		assert(picture.get_pixelv(region.get_center()).a>0.6)
		for i in 128:
			assert(picture.get_pixel(int(region.position.x)+i,0).a<0.01 and picture.get_pixel(int(region.position.x),i).a<0.01)
		# Loang dần, không có vành gắt.
		for at in range(1,128*128):
			var x := int(region.position.x)+at%128
			assert(at%128==0 or absf(picture.get_pixel(x,at/128).a-picture.get_pixel(x-1,at/128).a)<0.09)
	var petal := picture.get_pixelv(Sheet.LEAF.get_center())
	assert(petal.a==1.0 and petal.r>petal.b and petal.b>petal.g and picture.get_pixelv(Sheet.LEAF.position).a==0.0)

	# Rời map: hết hình, trả ảnh. Đóng lúc đang tô cũng không sao.
	picture = null
	var held:WeakRef = weakref(air.sheet.texture)
	air.close()
	assert(air.items.is_empty() and air.places.is_empty())
	await process_frame
	await process_frame
	assert(held.get_ref()==null,"còn giữ ảnh")
	air.render(ORIGIN,AREA,4.0)
	assert(air.items.is_empty())
	for i in 20:
		air.open(places(1,1,1))
		air.render(ORIGIN,AREA,4.0)
		air.close()
	air.open({"smoke":PackedVector2Array(),"lamps":PackedVector2Array(),"petals":PackedVector3Array()})
	assert(air.sheet==null,"map không có gì thì không tô ảnh")
	air.free()
	print("PASS khói, đèn, cánh hoa: mức 120 hình, ngoài màn, trôi liền mạch, ảnh, trả bộ nhớ")
	quit()
