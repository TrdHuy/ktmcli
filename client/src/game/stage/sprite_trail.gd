extends "contract/trail.gd"

# A scene shares one slot per afterimage layer across heroes and monsters.
# Recycle the draw records, never a character's current outfit or sprites.
class Slots:
	const LIMIT := 300
	var idle:Array[Array] = []
	var count := 20

	func _init():
		for i in count:
			idle.append([])

	func take():
		if idle:
			return idle.pop_front()
		if count>=LIMIT:
			return null
		count += 1
		return []

	func retire(layers:Array):
		for layer in layers:
			layer.clear()
			idle.append(layer)
		layers.clear()

var period:float
var duration:float

var frames := []
var remaining := 0.0

func _init(interval:=0.1,lifetime:=0.3):
	super()
	period = interval
	duration = lifetime

func _notification(what:int):
	if what==NOTIFICATION_PREDELETE:
		for frame in frames:
			if frame.slots:
				frame.slots.retire(frame.layers)

func retire(frame:Dictionary):
	if frame.slots:
		frame.slots.retire(frame.layers)

func clear() -> void:
	for frame in frames:
		retire(frame)
	frames.clear()
	remaining = 0.0

func advance(dt:float) -> void:
	for frame in frames:
		frame.age += dt
	while frames and frames.front().age>=duration-0.000001:
		retire(frames.pop_front())
	remaining -= dt

func due() -> bool:
	if remaining>0.000001:
		return false
	# WaitForSeconds resumes once, even on a long frame.
	remaining = period
	return true

func capture(point:Vector2,tint:Color,parts:Array,slots:Slots=null):
	# Retain atlas references, never the live equipment or animation arrays.
	var layers := []
	for part in parts:
		var layer = slots.take() if slots else []
		if layer==null:
			break
		var r:Array = part[2]
		layer.append(part[1])
		layer.append(Vector2(r[4],r[5]))
		layer.append(Rect2(r[0],r[1],r[2],r[3]))
		layers.append(layer)
	if layers:
		frames.append({"point":point,"tint":tint,"layers":layers,"age":0.0,"slots":slots})

func faded(frame:Dictionary) -> Color:
	var color:Color = frame.tint
	color.a *= 1.0-frame.age/duration
	return color
