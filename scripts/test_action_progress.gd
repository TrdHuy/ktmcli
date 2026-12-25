extends SceneTree

const TimerBar = preload("res://src/game/gathering.gd")
const Overlay = preload("res://src/ui/hud/overlay.gd")

func _initialize():
	var bar := TimerBar.new()
	assert(bar.update({1:1,2:4.0,3:1.0,4:"Collect"},1)=={"text":"Collect","percent":25})
	assert(bar.update({},2).percent==50)
	assert(bar.update({},0.01).percent==100)
	assert(bar.update({},0).is_empty())
	assert(bar.duration==0 and bar.current==0 and bar.text=="")
	bar.approach = 99
	assert(bar.update({},1).is_empty() and bar.approach==99)
	bar.update({1:1,2:3,3:1,4:"Open"},0)
	assert(bar.update({1:2},0).is_empty() and bar.text=="" and bar.current==0)
	assert(bar.update({1:1,2:0,3:0,4:"Old"},0).is_empty() and bar.text=="")
	for view in [Vector2(2230,1080),Vector2(1280,720),Vector2(2600,1080)]:
		var factor := minf(view.x/2230,view.y/1080)
		var frame := Overlay.progress_frame(view)
		assert(frame.size.is_equal_approx(Vector2(433,35)*factor))
		assert(frame.get_center().is_equal_approx(Vector2(view.x/2,view.y-284*factor)))
	print("PASS action progress, offset, completion and cancellation")
	quit()
