extends Node

var live := {}

func play(cues:Dictionary,level:int,rate:float):
	if rate<=20:
		return
	for key in cues:
		if live.has(key):
			continue
		var source := AudioStreamPlayer.new()
		add_child(source)
		live[key] = source
		source.stream = cues[key]
		source.volume_linear = clampf(level/100.0,0,1)
		source.finished.connect(release.bind(key),CONNECT_ONE_SHOT)
		source.play()

func release(key:String):
	if live.has(key):
		live[key].queue_free()
		live.erase(key)

func clear():
	for key in live.keys():
		live[key].stop()
		release(key)
