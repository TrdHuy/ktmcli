extends Node

var live := {}

func sync(cues:Dictionary,level:int):
	for id in live.keys():
		if not cues.has(id):
			live[id].source.stop()
			live[id].source.queue_free()
			live.erase(id)
	for id in cues:
		var cue:Dictionary = cues[id]
		if not live.has(id):
			var source := AudioStreamPlayer.new()
			add_child(source)
			live[id] = {"source":source,"first":false,"action":""}
		var state:Dictionary = live[id]
		var player:AudioStreamPlayer = state.source
		player.volume_linear = clampf(level/100.0,0,1)
		if state.action!=cue.action:
			player.stop()
			state.first = false
			state.action = cue.action
		if cue.first and not state.first:
			player.stop()
			player.stream = cue.clip
			player.play()
		state.first = cue.first
