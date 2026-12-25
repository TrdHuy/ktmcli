extends Node

const Link = preload("res://src/infra/network/driver/browser_link.gd")

func _ready():
	var window = JavaScriptBridge.get_interface("window")
	var cases := []
	for test in int(window.caseCount):
		var link := Link.new()
		assert(link.configure(23001,{"127.0.0.1:23001":"ws://127.0.0.1:23002/fixture"},null))
		assert(link.open(23001,Time.get_ticks_msec()))
		while link.state==Link.State.OPENING:
			await get_tree().process_frame
			assert(link.poll(Time.get_ticks_msec()))
		var steps := []
		for frame in 7:
			window.feedTest(test,frame)
			await get_tree().process_frame
			var live := link.poll(Time.get_ticks_msec())
			var data := link.read()
			steps.append([data.size(),link.state==Link.State.CLOSED])
			if not live or link.state==Link.State.CLOSED:
				break
		cases.append(steps)
		link.close()
	window.queueResult = JSON.stringify(cases)
