extends SceneTree

# UIPlayerShop_Sell.prefab: khung túi rộng 676,68, mỗi ô 120, cách nhau 20, vừa năm cột. Không lộ mép cột thứ sáu.

func _init():
	verify.call_deferred()

func verify():
	var form := preload("res://src/ui/stalls.gd").new()
	root.add_child(form)
	form.show()
	form.inventory.display([],{},40)
	await process_frame
	await process_frame
	var view:Rect2 = form.inventory.get_global_rect()
	var widths := []
	for column in 6:
		var cell:Control = form.inventory.grid.get_child(column*4)
		var full := cell.get_global_rect()
		widths.append(snappedf(view.intersection(full).size.x/full.size.x,0.01))
	var good:bool = widths==[1.0,1.0,1.0,1.0,1.0,0.0]
	print("PASS stall grid shows five columns" if good else "FAIL phần nhìn thấy của sáu cột đầu: %s"%[widths])
	form.free()
	quit(0 if good else 1)
