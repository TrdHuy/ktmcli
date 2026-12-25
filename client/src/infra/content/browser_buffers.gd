extends RefCounted

# Observe PackedByteArray sizes from staged packs and ZIPReader. Native inflater
# windows, GPU surfaces and MEMFS allocations are not exposed by that API.
static var enabled := OS.has_feature("web") and OS.is_debug_build() and not OS.has_feature("editor")
static var largest := 0
static var peak := {}
static var zip_peak := {}
static var map_peak := {}

static func open(zip:ZIPReader,path:String) -> Error:
	var result := zip.open(path)
	if result==OK and enabled:
		var file := FileAccess.open(path,FileAccess.READ)
		if file:
			zip.set_meta("archive_bytes",file.get_length())
			file.close()
	return result

static func read(zip:ZIPReader,entry:String,held:=0,map_entry:=false) -> PackedByteArray:
	var bytes := zip.read_file(entry)
	if enabled and not bytes.is_empty():
		record(bytes.size(),held,zip.get_meta("archive_bytes",0),entry.get_file() if map_entry else "")
	return bytes

static func record(size:int,held:int,archive:int,map_entry:String):
	# held counts distinct entries retained while this entry is unpacked.
	# The archive size is reported separately, never summed with the outputs.
	largest = maxi(largest,size)
	var total := size+held
	var sample := {"totalBytes":total,"zipOutputBytes":total,"archiveFileBytes":archive}
	if total>peak.get("totalBytes",0):
		peak = sample
	if total>zip_peak.get("totalBytes",0) or (total==zip_peak.get("totalBytes",0) and archive>zip_peak.get("archiveFileBytes",0)):
		zip_peak = sample
	if map_entry and total>=map_peak.get("totalBytes",0):
		map_peak = sample.merged({"mapBundle":map_entry})

static func response(size:int):
	if not enabled:
		return
	largest = maxi(largest,size)
	if size>peak.get("totalBytes",0):
		peak = {"totalBytes":size,"downloadBodyBytes":size}

static func snapshot() -> Dictionary:
	return {"peakManagedBundleBytes":largest,"resourceBufferPeak":peak,"resourceZipPeak":zip_peak,
		"resourceMapPeak":map_peak,"resourceBufferScope":"download body or ZIP entry outputs including held grid or tile entries"}
