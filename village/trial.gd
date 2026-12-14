extends RefCounted

var actors := 0
var window := 0
var start := 0
var previous := 0
var samples := PackedInt64Array()

func begin(count:int):
	actors = count
	window = 0
	start = Time.get_ticks_usec()
	previous = start
	samples.clear()
	print("WARMUP actors=",actors)

func frame():
	if not actors:
		return
	var now := Time.get_ticks_usec()
	if window:
		samples.append(now-previous)
	previous = now
	var span := now-start
	if span < (60000000 if window else 30000000):
		return
	if window:
		samples.sort()
		var n := samples.size()
		print("BENCH actors=%d window=%d fps=%.2f p50=%.2f p95=%.2f p99=%.2f" % [actors,window,n*1e6/span,samples[ceili(n*.50)-1]/1000.0,samples[ceili(n*.95)-1]/1000.0,samples[ceili(n*.99)-1]/1000.0])
		samples.clear()
	window += 1
	start = now
	if window>3:
		if actors==1:
			begin(50)
		else:
			actors = 0
			print("BENCH_DONE")
