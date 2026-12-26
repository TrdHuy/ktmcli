extends SceneTree

func _initialize():
	start.call_deferred()

func start():
	var ui := preload("res://src/ui/view.gd").new()
	root.add_child(ui)
	ui.open({})
	for width in [1280,1440,1560]:
		var view := Vector2(width,720)
		for margin in [0,42]:
			ui.layout(view,margin)
			ui.team.mini_active(margin,false)
			disjoint(ui,width,margin)
	ui.free()
	print("PASS player name, team button, target, buffs and radar spacing")
	quit()

func disjoint(ui,width:int,margin:int):
	var team:Rect2 = ui.team.launcher.get_global_rect()
	assert(not team.intersects(Rect2(3+margin,131,138,30)),"team covers name")
	assert(not team.intersects(Rect2(141+margin,106,46,46)),"team covers level")
	assert(not team.intersects(Rect2(202+margin,96,136,20)),"team covers stamina")
	for face in [ui.nearby.target,ui.monster_face]:
		var bounds:Rect2 = face.get_global_rect().merge(face.border.get_global_rect())
		assert(not bounds.intersects(team),"target covers team")
		assert(not bounds.intersects(Rect2(width/2.0-119,6,116,148)),"target covers radar")
		assert(bounds.position.y>116 and bounds.end.y<230)
