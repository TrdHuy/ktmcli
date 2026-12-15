extends RefCounted

# Only the browser player splits uncached local sprite loads across frames.
# Downloads remain asynchronous on every platform.
var deferred:bool

func _init(web:=OS.has_feature("web"),editor:=OS.has_feature("editor")):
	deferred = web and not editor

func action(table:Dictionary,weapon:String,pose:String,mounted:bool) -> String:
	var row = table.get(weapon)
	if not row is Dictionary:
		return ""
	var mode = row.get("ride" if mounted else "normal")
	if not mode is Dictionary:
		return ""
	var name = mode.get(pose)
	if not name is String or not name.is_valid_identifier() or name.length()>64:
		return ""
	return name
