extends Node

# Reserve FIFO positions at startup. A slot needs an actual stream player
# only when its first clip arrives.
const INITIAL := 20
const LIMIT := 50
var idle:Array[AudioStreamPlayer] = []
var live := {}
var completion := {}

func _init():
	idle.resize(INITIAL)

func play(cues:Dictionary,level:int,rate:float):
	if rate<=20:
		return
	for key in cues:
		if live.has(key) or not cues[key]:
			continue
		if live.size()>=LIMIT:
			break
		var source:AudioStreamPlayer = idle.pop_front() if idle else null
		if not source:
			source = AudioStreamPlayer.new()
			add_child(source)
		live[key] = source
		source.stream = cues[key]
		source.volume_linear = clampf(level/100.0,0,1)
		completion[key] = release.bind(key)
		source.finished.connect(completion[key],CONNECT_ONE_SHOT)
		source.play()

func release(key:String):
	if not live.has(key):
		return
	var source:AudioStreamPlayer = live[key]
	if source.finished.is_connected(completion[key]):
		source.finished.disconnect(completion[key])
	completion.erase(key)
	live.erase(key)
	source.stop()
	source.stream = null
	idle.append(source)

func clear():
	for key in live.keys():
		release(key)
