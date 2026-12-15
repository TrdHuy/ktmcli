extends AudioStreamPlayer

var clips := {}
var pose := ""
var cycle := -1

func bind(sounds:Dictionary):
	stop()
	stream = null
	clips = sounds
	pose = ""
	cycle = -1

func advance(action:String,iteration:int,cue:String):
	if pose==action and cycle==iteration and stream==clips.get(cue):
		return
	pose = action
	cycle = iteration
	stop()
	stream = clips.get(cue)
	if stream:
		play()
