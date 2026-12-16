extends RefCounted

var mode := str(ProjectSettings.get_setting("ktmcore/groups","script"))
var bridge:RefCounted
var marker:String
var received := false
var announced := false

func _init(type:StringName,label:String):
	marker = "KTM_"+label
	if mode in ["native","compare"]:
		if ClassDB.class_exists(type):
			bridge = ClassDB.instantiate(type)
		if not bridge:
			push_error(marker+" missing extension")

func clear():
	if bridge:
		bridge.clear()
	received = false

func check(ok:bool,operation:String):
	if not ok:
		push_error(marker+" mismatch "+operation)

func publish(view:Dictionary) -> Dictionary:
	if not announced and received and view:
		print(marker," ",mode," SNAPSHOT")
		announced = true
	return view
