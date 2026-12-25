extends AudioStreamPlayer

var clips := {}
var pose := ""
var cycle := -1
var serial := 0

func bind(sounds:Dictionary):
	clips = sounds
	clear_playback()

func bind_actor(id:int):
	if serial==id:
		return
	serial = id
	clear_playback()

func clear_playback():
	stop()
	stream = null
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
