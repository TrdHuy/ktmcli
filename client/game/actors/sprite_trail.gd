extends RefCounted

const PERIOD := 0.1
const DURATION := 0.3

var frames := []
var remaining := 0.0

func advance(dt:float):
	for frame in frames:
		frame.age += dt
	while frames and frames.front().age>=DURATION-0.000001:
		frames.pop_front()
	remaining -= dt

func due() -> bool:
	if remaining>0.000001:
		return false
	# WaitForSeconds resumes once, even on a long frame.
	remaining = PERIOD
	return true

func capture(point:Vector2,tint:Color,parts:Array):
	# Retain atlas references, never the live equipment or animation arrays.
	var layers := []
	for part in parts:
		var r:Array = part[2]
		layers.append([part[1],Vector2(r[4],r[5]),Rect2(r[0],r[1],r[2],r[3])])
	frames.append({"point":point,"tint":tint,"layers":layers,"age":0.0})

static func faded(frame:Dictionary) -> Color:
	var color:Color = frame.tint
	color.a *= 1.0-frame.age/DURATION
	return color
