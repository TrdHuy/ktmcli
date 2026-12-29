extends SceneTree

const Hud = preload("res://src/ui/overlay.gd")

func _initialize():
	start.call_deferred()

func start():
	var ui := preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.open({})
	for view in [Vector2(1280,720),Vector2(1280,800),Vector2(1440,720),Vector2(1560,720),Vector2(1600,720),Vector2(1280,1066)]:
		for margin in [0,42]:
			ui.layout(view,margin)
			ui.team.mini_active(margin,false)
			disjoint(ui,view,margin)
	ui.free()
	print("PASS player name, team button, target, buffs and radar spacing")
	quit()

func disjoint(ui,view:Vector2,margin:int):
	var team:Rect2 = ui.team.launcher.get_global_rect()
	var factor := minf(view.x/2230,view.y/1080)
	var place := func(box:Rect2): return Rect2(box.position*factor+Vector2(margin,0),box.size*factor)
	var gauges:Rect2 = Hud.GAUGE.expand(Hud.GAUGE.end+Vector2(0,Hud.STEP*2))
	for box in {"tên":Hud.NAME,"cấp":Hud.LEVEL,"ba thanh":gauges}.values():
		assert(not team.grow(-12*factor).intersects(place.call(box)),"nút đội đè %s"%box)     # hình thấp hơn vùng chạm 12 mỗi phía
	assert(not ui.profile.mode.get_global_rect().grow(-1).intersects(team),"nút PK đè nút đội")
	for face in [ui.nearby.target,ui.monster_face]:
		var bounds:Rect2 = face.get_global_rect().merge(face.border.get_global_rect())
		assert(not bounds.intersects(team),"target covers team")
		assert(not bounds.intersects(ui.radar.get_global_rect()),"target covers radar")
		assert(bounds.position.y>team.end.y and bounds.end.y<view.y*0.6,"khung mục tiêu %s"%bounds)
