extends RefCounted

# Interpret legacy manifests. Never use a reconstructed URI as an HTTP destination.
var platform:String
var saved:String
var assets:String
var data:String
var resolved := {}

func _init(target:String,storage:String,streaming:String,application:String):
	platform = target
	saved = storage
	assets = streaming
	data = application

func persistent(relative:String) -> String:
	return saved+"/"+relative

func location(path:String) -> String:
	for scheme in ["http://","https://","ftp://","file://","jar:file://"]:
		if path.begins_with(scheme):
			return path
	return "file://"+path if platform in ["Android","IPhonePlayer"] else path

func disk(relative:="") -> String:
	if platform in ["Editor","WindowsPlayer"]:
		return data+"/StreamingAssets/"+relative
	return assets+"/"+relative

func packaged(relative:="") -> String:
	if platform=="WebGLPlayer":
		var base := assets
		while base.ends_with("/"):
			base = base.trim_suffix("/")
		return base+"/"+relative
	return disk(relative) if platform=="Android" else "file:///"+disk(relative)

func resolve(relative:String,folder:=false) -> String:
	var path := persistent(relative)
	# The pinned lookup reads by input and records by absolute name.
	if resolved.has(relative):
		return location(path)
	if DirAccess.dir_exists_absolute(path) if folder else FileAccess.file_exists(path):
		resolved[path] = true
		return location(path)
	return packaged(relative)
