extends RefCounted

static func run(root,Players):
	var sounds = Players.new()
	root.add_child(sounds)
	var wave := AudioStreamWAV.new()
	wave.data = PackedByteArray([0,1,2,3])
	for i in range(20):
		sounds.play({"one":wave},60,60)
		assert(sounds.get_child_count()==i+1)
		sounds.live.one.finished.emit()
	sounds.play({"one":wave},60,60)
	assert(sounds.get_child_count()==20 and sounds.live.one==sounds.get_child(0))
	sounds.clear()
	var requests := {}
	for i in range(51):
		requests[str(i)] = wave
	sounds.play(requests,80,20)
	assert(not sounds.live)
	sounds.play(requests,80,21)
	assert(sounds.live.size()==50 and not sounds.live.has("50"))
	var first = sounds.live["0"]
	var second = sounds.live["1"]
	var third = sounds.live["2"]
	first.finished.emit()
	second.finished.emit()
	assert(first.stream==null and not first.playing and not sounds.live.has("0"))
	sounds.play({"50":wave,"51":wave},25,60)
	assert(sounds.live["50"]==first and sounds.live["51"]==second)
	assert(is_equal_approx(first.volume_linear,0.25))
	sounds.clear()
	sounds.clear()
	assert(not sounds.live and third.stream==null)
	sounds.play({"new":wave,"2":wave},60,30)
	assert(sounds.live.new==third and sounds.live["2"]!=third)
	third.finished.emit()
	assert(not sounds.live.has("new") and sounds.live.has("2"))
	sounds.free()
	print("PASS standalone clip FIFO, 50 simultaneous sounds, cancellation and reuse")
