extends RefCounted

# Web receives the response in memory. Native transfers stream through
# HTTPRequest.download_file. Both leave length and digest checks to the installer.
var _file:FileAccess
var received := 0
var declared := 0

func _init(path:String):
	_file = FileAccess.open(path,FileAccess.WRITE)

func append(buffer:Variant,count:int) -> bool:
	if not _file or not buffer is PackedByteArray or buffer.is_empty():
		return false
	var data:PackedByteArray = buffer
	if count<0 or count>data.size():
		return false
	if count>0 and not _file.store_buffer(data if count==data.size() else data.slice(0,count)):
		return false
	received += count
	return true

func progress() -> float:
	return float(received)/declared if declared>0 else 0.0

func finish() -> bool:
	if not _file:
		return false
	_file.close()
	_file = null
	return true
