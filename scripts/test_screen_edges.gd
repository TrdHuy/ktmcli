extends "test_interface_kit.gd"
# HUD sát hai mép màn, chỉ mảnh nào bị lỗ camera che mới lui vào (KiemTheMobile#427). Máy giả theo điểm ảnh của S23: 2340x1080,
# lỗ ở giữa cạnh ngắn. Vị trí lỗ trên máy thật do Android trả về.
const Services = preload("res://src/infra/services.gd")
const Hole = preload("res://src/ui/camera_hole.gd")
const Pad = preload("res://src/game/pad.gd")
const SCREEN_SIZE := Vector2(2340,1080)
const LEFT_HOLE := Rect2(0,500,85,80)
const RIGHT_HOLE := Rect2(2255,500,85,80)
const EXTENTS := [Vector2(1560,720),Vector2(1280,720),Vector2(1600,720),Vector2(1280,800),Vector2(1280,1066)]
var ui

func run():
	root.size = Vector2i(1560,720)
	DirAccess.make_dir_recursive_absolute(base)
	check_margin()
	ui = await main_screen(main_art())
	for extent in EXTENTS:
		await check_sides(extent)
	check_clear_band()
	Hole.pretend = []
	ui.free()
	for name in DirAccess.get_files_at(base):
		DirAccess.remove_absolute(base+"/"+name)
	DirAccess.remove_absolute(base)
	print("FAIL screen edges %d"%failures if failures else "PASS screen edges: no hole, left, right, flipped while playing, wide notch, touch areas")
	quit(mini(failures,1))

# Lề chung mà infra tính từ những gì hệ điều hành trả về.
func check_margin():
	var left := Rect2(85,0,2255,1080)
	var right := Rect2(0,0,2255,1080)
	check(Services.inset(SCREEN_SIZE,left,[LEFT_HOLE])==0,"lỗ trái ở giữa cạnh mà cả HUD vẫn thụt")
	check(Services.inset(SCREEN_SIZE,right,[RIGHT_HOLE])==0,"lỗ phải ở giữa cạnh mà cả HUD vẫn thụt")
	check(Services.inset(SCREEN_SIZE,left,[Rect2(0,240,85,600)])==85,"tai thỏ rộng che các cụm ở góc thì phải thụt")
	check(Services.inset(SCREEN_SIZE,left,[Rect2(0,40,85,80)])==85,"lỗ ở góc che chân dung thì phải thụt")
	check(Services.inset(SCREEN_SIZE,left,[LEFT_HOLE,Rect2(0,40,85,80)])==85,"có thêm lỗ ở góc thì phải thụt")
	check(Services.inset(SCREEN_SIZE,right,[Rect2(1100,0,80,60)])==85,"lỗ ở cạnh trên không giải thích được lề phải")
	check(Services.inset(SCREEN_SIZE,left.intersection(right),[])==85,"iOS không báo vị trí lỗ thì giữ lề như trước")

func seat(extent:Vector2,holes:Array):
	Hole.pretend = Hole.to_view(holes,SCREEN_SIZE,extent)
	ui.layout(extent,0.0)
	ui.draw_state(SCREEN.duplicate(true))

func places() -> Dictionary:
	var bottom = ui.bottom
	var result := around_edges(ui,0.0)
	result.merge({"nhiệm vụ":ui.team.mini.frame.get_global_rect(),"mục tiêu":ui.nearby.target.get_global_rect(),"quái":ui.monster_face.get_global_rect(),
		"theo dõi sự kiện":ui.board.panel.get_global_rect(),"danh sách lân cận":ui.nearby.panel.get_global_rect(),"bản đồ":ui.radar.get_global_rect(),
		"mục tiêu quái":Rect2(ui.monster_face.position,Vector2(400,130)*ui.monster_face.scale)})
	for index in ui.top_functions.buttons.size():
		result["chức năng %d"%index] = ui.top_functions.buttons[index].get_global_rect()
	if bottom.showing_menu():
		for key in bottom.SLOTS:
			result["menu "+key] = bottom.cells[key]
	return result

func moved(before:Dictionary,after:Dictionary) -> Array:
	return before.keys().filter(func(key): return not before[key].is_equal_approx(after[key]))

# Không lỗ, lỗ trái, lật máy giữa chừng thành lỗ phải, rồi lật về: mỗi lần chỉ mảnh bị che đổi chỗ, và ra hẳn khỏi lỗ.
func check_sides(extent:Vector2):
	root.size = extent
	var factor := minf(extent.x/2230,extent.y/1080)
	for menu in [false,true]:
		ui.bottom.select(menu,true)
		seat(extent,[])
		await process_frame
		var plain := places()
		check(is_equal_approx(plain["nhiệm vụ"].position.x,48*factor) and is_equal_approx(extent.x-plain.menu.end.x,24*factor),"không có lỗ mà HUD thụt vào ở %s"%extent)
		for turn in ["trái","phải","trái"]:
			seat(extent,[LEFT_HOLE if turn=="trái" else RIGHT_HOLE])
			await process_frame
			var hole:Rect2 = Hole.pretend[0]
			var now := places()
			var told := "%s, lỗ %s, menu=%s"%[extent,turn,menu]
			for key in now:
				if key not in ["danh sách lân cận","theo dõi sự kiện"] or turn=="trái":
					check(not now[key].grow(-0.5).intersects(hole),"%s bị lỗ che: %s"%[key,told])
				check(Rect2(Vector2.ZERO,extent).grow(0.5).encloses(now[key]) or not Rect2(Vector2.ZERO,extent).grow(0.5).encloses(plain[key]),"%s ra ngoài màn: %s"%[key,told])
			var allowed:Array = ["nhiệm vụ","mục tiêu","quái","mục tiêu quái","theo dõi sự kiện","danh sách lân cận"] if turn=="trái" else ["menu"]+ui.bottom.SLOTS.keys().map(func(key): return "menu "+key)
			var others := moved(plain,now).filter(func(key): return key not in allowed)
			if extent==EXTENTS[0]:                                  # tỉ lệ của S23
				var need:String = "nhiệm vụ" if turn=="trái" else "menu"
				check(plain[need].intersects(hole) and now[need]!=plain[need],"%s phải né lỗ: %s"%[need,told])
				if turn=="trái":
					check(is_equal_approx(now[need].position.x,hole.end.x),"bảng nhiệm vụ lui quá tay: "+told)
				elif menu:
					check(now["menu skills"].end.x<=hole.position.x+0.01,"cột ngoài của menu còn bị che: "+told)
			check(others.is_empty(),"%s đổi chỗ dù không bị che: %s"%[others,told])
			check(not now["nhiệm vụ"].merge(ui.team.mini.quests.get_global_rect()).intersects(now["mục tiêu"]),"bảng nhiệm vụ đè khung mục tiêu: "+told)
			for key in moved(plain,now).filter(func(key): return key.begins_with("menu")):
				for other in now:
					if not other.begins_with("menu") and other!="nhiệm vụ" and not plain[key].intersects(plain[other]):
						check(not now[key].grow(-1).intersects(now[other]),"%s lui vào thì đè %s: %s"%[key,other,told])
			check_touch(extent,told,menu)
		seat(extent,[])
		await process_frame
		check(moved(plain,places()).is_empty(),"lật về máy không lỗ mà HUD không về chỗ cũ ở %s"%extent)
	ui.bottom.select(false,true)

# Chỗ chạm do game giữ phải trùng chỗ ui vẽ.
func check_touch(extent:Vector2,told:String,menu:bool):
	var pad := Pad.new()
	var hub:Vector2 = ui.hud.skill_bar.hub(extent,0.0)
	check(pad.on_attack(hub,extent,0.0) and not pad.on_attack(hub+Vector2(pad.ATTACK_REACH+1,0)*pad.canvas_scale(extent),extent,0.0),"nút đánh vẽ một nơi, chạm một nẻo: "+told)
	if not menu:
		check(ui.hud.skill_bar.cells[0][0].is_equal_approx(hub),"nút đánh lệch: "+told)
	var stick:Dictionary = pad.presentation(extent,0.0)
	var press := InputEventScreenTouch.new()
	press.pressed = true
	press.position = stick.center
	pad.accept(press,extent,0.0)
	check(pad.owner_finger==0,"chạm giữa cần điều khiển không ăn: "+told)
	press.position = ui.bottom.toggle.get_global_rect().get_center()
	check(not pad.over_controls(press.position,extent,0.0),"nút menu nằm trong vùng của cần điều khiển: "+told)

# Trong khoảng Services.CLEAR, lỗ sâu 100 điểm ở đâu cũng chỉ chạm các mảnh biết tự né.
func check_clear_band():
	for extent in EXTENTS:
		root.size = extent
		for menu in [false,true]:
			ui.bottom.select(menu,true)
			seat(extent,[])
			var plain := places()
			for y in range(roundi(Services.CLEAR.x*1080),roundi(Services.CLEAR.y*1080)-80,10):
				for x in [0,2240]:
					var row := Hole.to_view([Rect2(x,y,100,80)],SCREEN_SIZE,extent)
					for key in plain:
						if key in ["nhiệm vụ","theo dõi sự kiện","danh sách lân cận"] or key.begins_with("menu"):
							continue
						check(not plain[key].intersects(row[0]),"lỗ ở %s che %s mà HUD không thụt, màn %s"%[Vector2(x,y),key,extent])
	ui.bottom.select(false,true)
