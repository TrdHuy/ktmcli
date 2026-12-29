extends SceneTree

# Dải biểu tượng hiệu ứng nằm giữa thanh máu và cụm nút hoạt động.
# Tới sáu hiệu ứng thì ô nào cũng phải hiện trọn và bấm được, không đè cụm nút hay khung mục tiêu.

const Strip = preload("res://src/ui/effect_strip.gd")
const Menu = preload("res://src/ui/top_functions.gd")
const TARGET := 390.0 # target_face.gd: mép trên khung mục tiêu, khung 2230x1080

func _init():
	verify.call_deferred()

func verify():
	var failures := 0
	var strip := Strip.new()
	root.add_child(strip)
	# Chiều ngang màn vẽ ở hệ 1280x720: màn trong 1252x1128, màn ngoài 1260x540.
	for screen in [Vector2(1280,1152),Vector2(1680,720),Vector2(1280,720)]:
		var width:float = screen.x
		var factor := minf(screen.x/2230,screen.y/1080)
		var menu := Menu.new()
		root.add_child(menu)
		menu.layout(screen)
		var icons:float = menu.buttons.map(func(button): return button.get_global_rect().position.x).min()
		menu.free()
		for count in [1,3,4,6,7,12]:
			strip.scroll_horizontal = 0
			# HUD gọi refresh() mỗi khung hình.
			for frame in 3:
				strip.refresh(range(count).map(func(i): return {"icon":[],"timer":"0:%02d"%i,"id":i}),{},0,screen)
				await process_frame
			var whole := strip.hits().filter(func(hit): return hit[0].size.is_equal_approx(Vector2(Strip.EDGE,Strip.EDGE)*factor)).size()
			var area := strip.get_global_rect()
			if (count<=6 and whole<count) or area.end.x>icons or area.end.y>TARGET*factor or area.position.y<0 or not is_equal_approx(area.size.y,Strip.HEIGHT*factor*(2 if count*Strip.WIDTH*factor>area.size.x else 1)):
				failures += 1
				print("FAIL màn rộng %d, %d hiệu ứng: hiện trọn %d ô, khung %s"%[width,count,whole,area])
	# Nhiều hơn thì cuộn ngang tới được ô cuối.
	strip.refresh(range(12).map(func(i): return {"icon":[],"timer":"","id":i}),{},0,Vector2(1280,720))
	await process_frame
	strip.scroll_horizontal = 1000
	await process_frame
	await process_frame
	if not strip.hits().any(func(hit): return is_same(hit[1],strip.slots[11]) and hit[0].size.is_equal_approx(Vector2(Strip.EDGE,Strip.EDGE)*1280/2230)):
		failures += 1
		print("FAIL không cuộn tới được hiệu ứng cuối")
	strip.free()
	print("FAILED %d"%failures if failures else "PASS effect strip on both Fold screens")
	quit(mini(failures,1))
