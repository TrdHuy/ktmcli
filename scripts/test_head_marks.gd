extends SceneTree
# Hình trên đầu không bị nhãn che (KiemTheMobile#445). Không cần gói hình: khung hình lấy theo số đo thật của gói.
const Magic = preload("res://src/game/magic.gd")
const Sprites = preload("res://src/game/stage/sprites.gd")
const Headers = preload("res://src/ui/role_headers.gd")
const Low = preload("res://src/infra/content/visible_low.gd")
const View = preload("res://src/ui/view.gd")
const FOCUS := Vector2(960,644)
const ORIGIN := Vector2(-6840,4044)
const HERO := Vector2(7800,3400)
const HAMMER := [[1,1,48,46,-24,-169],[50,1,48,44,-24,-167]]  # 483, đáy cách chân 143
const TRADE := [[1,1,161,78,-78,-151]]                       # 90, đáy 93
const REMADE := [[2,76,68,68,-30,-184],[210,71,68,69,-30,-177]]  # 483 dựng lại, đáy khung 128 nhưng đáy hai cây búa là 142
const FLAME := [[1,1,60,65,-30,-19]]                         # 99, quấn chân mà gói vẫn xếp là "head"
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		push_error("FAIL "+text)

func magic(kinds:Dictionary,owner:=7):
	var result = Magic.new()
	for id in kinds:
		result.aura({1:owner,3:id,4:0,5:-1,7:1},0,60.0)
		result.complete(result.take(),{"frames":kinds[id],"image":null,"loop":true,"ground":false,"head":id!=5})
	return result

func layers(source,point:=HERO) -> Array:
	return source.overlays({7:point,8:point},false,0.0)

func row(id:int,seat:=70.0,zoom:=1.0) -> Dictionary:
	return {"id":id,"point":FOCUS-Vector2(0,seat*zoom)}

# Đáy hình trên màn hình.
func bottom(layer:Dictionary,zoom:=1.0) -> float:
	var local:float = Sprites.effect_position(layer,ORIGIN).y+layer.rect[3]
	return FOCUS.y+(local-FOCUS.y)*zoom

func check_marks():
	for zoom in [1.0,1.3,0.7]:
		for seat in [70.0,90.0]:                                # đi bộ, cưỡi ngựa
			for tall in [30.0,60.0,120.0,200.0]:
				var top:float = FOCUS.y-seat*zoom-tall
				var free:float = FOCUS.y-143*zoom
				for step in 2:
					var source = magic({483:[HAMMER[step]]})
					var shown := layers(source)
					Magic.clear_labels(shown,[row(7,seat,zoom)],{7:tall},ORIGIN,FOCUS,zoom)
					check(absf(bottom(shown[0],zoom)-minf(free,top))<0.01,"zoom %s, chỗ nhãn %s, nhãn cao %s: đáy %s, cần %s"%[zoom,seat,tall,bottom(shown[0],zoom),minf(free,top)])
	var source = magic({483:HAMMER})
	var shown := layers(source)
	Magic.clear_labels(shown,[row(7)],{},ORIGIN,FOCUS,1.0)
	check(bottom(shown[0])==FOCUS.y-143,"chưa có nhãn thì giữ chỗ cũ")
	Magic.clear_labels(shown,[row(8)],{8:200.0},ORIGIN,FOCUS,1.0)
	check(bottom(shown[0])==FOCUS.y-143,"nhãn của người khác không đẩy hình của mình")
	# Hai hình cùng lúc: khỏi nhãn cả hai, khoảng cách giữa chúng giữ nguyên.
	shown = layers(magic({483:HAMMER,90:TRADE}))
	var gap := bottom(shown[1])-bottom(shown[0])
	Magic.clear_labels(shown,[row(7)],{7:120.0},ORIGIN,FOCUS,1.0)
	check(shown.all(func(layer): return bottom(layer)<=FOCUS.y-190+0.01),"hai hình đều phải khỏi nhãn")
	check(is_equal_approx(bottom(shown[1])-bottom(shown[0]),gap),"hai hình giữ khoảng cách")
	# Hình có quầng sáng nhạt: chỉ có tên thì đứng yên, thêm dòng bang thì phần nhìn thấy vừa khỏi nhãn.
	for one in [[66.0,0.0],[86.7,14.7]]:
		source = Magic.new()
		source.aura({1:7,3:483,4:0,5:-1,7:1},0,60.0)
		source.complete(source.take(),{"frames":REMADE,"image":null,"loop":true,"ground":false,"head":true,"low":-122})
		shown = layers(source)
		Magic.clear_labels(shown,[row(7)],{7:one[0]},ORIGIN,FOCUS,1.0)
		check(absf(shown[0].get("rise",0.0)-one[1])<0.01,"hình có quầng sáng, nhãn cao %s: nâng %s, cần %s"%[one[0],shown[0].get("rise",0.0),one[1]])
	# Hình quấn chân và hình trên thân không bay lên đầu.
	shown = layers(magic({99:FLAME,5:HAMMER}))
	var before := shown.map(bottom)
	Magic.clear_labels(shown,[row(7)],{7:200.0},ORIGIN,FOCUS,1.0)
	check(shown.map(bottom)==before,"hình không nằm trên đầu thì đứng yên")

# Hai khung 8x12, đậm tới hàng 4 và 8, dưới đó là quầng sáng nhạt tới đáy.
func check_low():
	var image := Image.create_empty(16,12,false,Image.FORMAT_RGBA8)
	image.fill(Color(1,1,1,0.1))
	image.fill_rect(Rect2i(0,0,8,4),Color.WHITE)
	image.fill_rect(Rect2i(8,0,8,8),Color.WHITE)
	var blocks:Image = image.duplicate()
	blocks.compress(Image.COMPRESS_ASTC,Image.COMPRESS_SOURCE_GENERIC,Image.ASTC_FORMAT_4x4)
	var head := PackedByteArray([0x13,0xAB,0xA1,0x5C,4,4,1,16,0,0,12,0,0,1,0,0])
	var manager := Low.Jobs.new()
	for pack in [["clip.png",image.save_png_to_buffer()],["clip.astc",head+blocks.get_data()]]:
		var zip := ZIPPacker.new()
		zip.open("user://head-marks.zip")
		zip.start_file(pack[0])
		zip.write_file(pack[1])
		zip.close_file()
		zip.close()
		var low = await Low.measure("user://head-marks.zip",[[0,0,8,12,-4,-100],[8,0,8,12,-4,-102]])
		check(low==-94,"%s: đáy nhìn thấy %s, cần -94"%[pack[0],low])
		# Nhiều hình cùng tải một lúc.
		var works := range(40).map(func(_i):
			var work := Low.new()
			work.path = "user://head-marks.zip"
			work.boxes = [Rect2i(0,0,8,12),Rect2i(8,0,8,12)] as Array[Rect2i]
			work.tops = PackedInt32Array([-100,-102])
			manager.submit(work)
			return work)
		while manager.jobs:
			manager.update()
			await process_frame
		check(works.all(func(work): return work.low==-94),"40 hình cùng lúc")
	DirAccess.remove_absolute("user://head-marks.zip")
	check(await Low.measure("user://head-marks.zip",[])==null,"không có gói thì không đo")

func label(id:int,extra:={}) -> Dictionary:
	return {"id":id,"leader":id==7,"mounted":false,"point":Vector2(400,330),"bubble":Vector2(400,280),"name":"Lam","color":Color.WHITE,"hp":75,
		"hp_color":Color.GREEN,"mp":-1,"team":"","pk":"","title":"","guild":"","personal":"","mantle":{},"office":{},"mantle_image":null,"office_image":null}.merged(extra,true)

func check_heights():
	var view = View.new()
	root.add_child(view)
	await process_frame
	var heads = view.role_headers
	heads.rows = [label(7),label(8,{"guild":"[Bang hội] A","title":"B"})]
	view.measure_labels(true)
	var table:Dictionary = view.label_heights
	check(table.keys()==[7,8] and table[8]>table[7],"nhãn nhiều dòng thì cao hơn")
	for one in heads.rows:
		check(is_equal_approx(table[one.id],heads.area(one).size.y),"chiều cao khớp vùng nhãn")
	heads.rows[0].point += Vector2(50,0)
	view.measure_labels(true)
	check(is_same(table,view.label_heights) and table.size()==2,"nhân vật chạy thì dùng tiếp bảng cũ")
	heads.rows = [label(7,{"guild":"[Bang hội] A"})]
	view.measure_labels(false)
	check(table.size()==2,"nhãn không đổi thì không đo lại")
	view.measure_labels(true)
	check(table.keys()==[7],"người đi khuất phải ra khỏi bảng")
	heads.rows = []
	view.measure_labels(true)
	check(table.is_empty(),"đổi map thì bảng rỗng")
	view.free()

func run():
	check_marks()
	await check_low()
	await check_heights()
	print("PASS head marks: khỏi nhãn, cưỡi ngựa, người khác, hai hình, hình quanh thân, quầng sáng nhạt, đo nhãn" if not failures else "FAIL %d"%failures)
	quit(int(failures>0))
