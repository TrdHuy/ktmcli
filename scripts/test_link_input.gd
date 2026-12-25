extends SceneTree

const Report = preload("res://src/ui/player_location.gd")
const Text = preload("res://src/ui/rich_text.gd")
var hits := []

func _initialize():
	verify.call_deferred()

func tap(point:Vector2):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		root.push_input(event,true)

func verify():
	var report = Report.new()
	root.add_child(report)
	report.link.meta_clicked.connect(hits.append)
	var peer := {2:10,3:"Peer",7:8,8:20,9:37,24:5,36:"",39:""}
	report.display(peer,{},Color.WHITE,{"Name":"Village"})
	await process_frame
	var origin:Vector2 = report.link.get_global_rect().position
	tap(origin+Vector2(6,12))
	tap(origin+Vector2(105,12))
	assert(hits==["GoToTarget","GoToTarget"])
	hits.clear()
	report.display(peer,{},Color.WHITE,{})
	await process_frame
	tap(origin+Vector2(6,12))
	assert(not hits and report.target.is_empty())
	report.display(peer,{},Color.WHITE,{"Name":"[url=Fake]A[/url]"})
	await process_frame
	assert(report.link.get_parsed_text()=="[url=Fake]A[/url] (20, 37)")
	tap(origin+Vector2(6,12))
	assert(hits==["GoToTarget"])
	report.free()
	hits.clear()
	var line = Text.new()
	root.add_child(line)
	line.position = Vector2(64,64)
	line.size = Vector2(420,58)
	line.meta_clicked.connect(hits.append)
	line.write('<link="ITEM_2">Coin</link>   <link="ITEM_1">Unknown</link>',{"ITEM_2":42})
	await process_frame
	tap(line.position+Vector2(7,10))
	tap(line.position+Vector2(75,10))
	assert(hits==[{"id":"ITEM_2","label":"Coin","payload":42}])
	line.free()
	print("PASS link input across colors, literal names, stale target and unknown item")
	quit()
