extends RefCounted

var level := 1
var labels := ["","",""]
var bars := [1.0,1.0,0.0,0.0]
var connected := false

func refresh(data:Dictionary):
	if data.is_empty():
		if connected:
			level = 1
			bars = [1.0,1.0,0.0,0.0]
			labels = ["","",""]
			connected = false
		return
	if not connected:
		bars.fill(0.0)
	connected = true
	level = data.level
	for i in 4:
		var limit:int = data.limits[i]
		if limit==0:
			continue
		var current:int = data.values[i]
		bars[i] = clampf(float(current)/limit,0,1)
		if i<3:
			labels[i] = "%d/%d"%[current,limit]
