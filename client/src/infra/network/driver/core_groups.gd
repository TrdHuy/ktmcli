extends RefCounted

var bridge:RefCounted
var marker:String
var received := false
var announced := false

func _init(type:StringName,label:String):
	marker = "KTM_"+label
	bridge = ClassDB.instantiate(type)

func clear():
	bridge.clear()
	received = false

func publish(view:Dictionary) -> Dictionary:
	if not announced and received and view:
		print(marker," native SNAPSHOT")
		announced = true
	return view
