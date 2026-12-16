extends RefCounted

const Jobs = preload("res://infra/content/background_jobs.gd")
const Region = preload("res://infra/content/region.gd")
var generation := 0
var pending := {}
var transferring := false

func clear():
	generation += 1
	pending = {}
	transferring = false

# Hash each distinct cached blob once, off the rendering thread. The task owns
# its result until it is joined and never mutates the active download queue.
static func scan(store,entries:Dictionary,cached:Dictionary):
	for digest in entries:
		var item:Dictionary = entries[digest]
		if store.verified(store.path(item),item):
			cached[digest] = true

func listing(content,maps:Dictionary) -> Dictionary:
	clear()
	var ticket := generation
	if maps.is_empty():
		return {}
	var answer:Array = await content.fetch(content.settings.origin+"regions/offline.json",1048576)
	if ticket!=generation or answer.is_empty():
		return {}
	var docs = JSON.parse_string(answer[0].get_string_from_utf8())
	if not docs is Array or docs.size()!=maps.size():
		return {}
	var seen := {}
	var entries := {}
	for doc in docs:
		if not doc is Dictionary or typeof(doc.get("map")) not in [TYPE_INT,TYPE_FLOAT]:
			return {}
		var id := int(doc.map)
		if id<=0 or seen.has(id) or not Region.valid(doc,id):
			return {}
		var definition:Dictionary = maps.get(str(id),{})
		var tiles := int(definition.get("HorizontalCount",0))*int(definition.get("VerticalCount",0))
		if tiles<=0:
			return {}
		seen[id] = tiles
		for item in [doc.grid,doc.images]:
			if entries.has(item.sha256) and entries[item.sha256]!=item:
				return {}
			entries[item.sha256] = item
	var cached := {}
	var task := WorkerThreadPool.add_task(scan.bind(content.store,entries,cached))
	while not WorkerThreadPool.is_task_completed(task):
		await Engine.get_main_loop().process_frame
	if WorkerThreadPool.wait_for_task_completion(task)!=OK or ticket!=generation:
		return {}
	var missing := []
	for doc in docs:
		var id := int(doc.map)
		var parts := []
		var size := 0
		for key in ["grid","images"]:
			var item:Dictionary = doc[key]
			if not cached.has(item.sha256):
				parts.append(key)
				size += int(item.size)
				cached[item.sha256] = true
		if not parts.is_empty():
			pending[id] = {"doc":doc,"parts":parts,"tiles":seen[id],"size":size}
			missing.append({"id":id,"name":maps[str(id)].get("Name",str(id)),"size":size})
	return {"missing":missing}

class Validation extends Jobs.Job:
	var path:String
	var tiles:int
	var images:bool
	var doc:Dictionary
	var valid := false

	func execute():
		valid = valid_images(path,tiles) if images else not Region.unpack(doc,path).is_empty()

	static func valid_images(path:String,count:int) -> bool:
		var archive := ZIPReader.new()
		if archive.open(path)!=OK:
			return false
		var valid := true
		for index in range(1,count+1):
			if not archive.file_exists("t%d.webp"%index):
				valid = false
				break
		archive.close()
		return valid

func download(content,id:int,progress:Dictionary) -> String:
	if transferring or not pending.has(id):
		return "download"
	var ticket := generation
	transferring = true
	var job:Dictionary = pending[id]
	progress.total = job.size
	progress.done = 0
	for part in job.parts:
		var item:Dictionary = job.doc[part]
		var ok:bool = await content.ensure(item,progress)
		if generation!=ticket:
			return "download"
		if not ok:
			transferring = false
			return "download"
		var path:String = content.store.path(item)
		# Inspect the archive separately. Never replace the loader's visible map.
		var check := Validation.new()
		check.path = path
		check.tiles = job.tiles
		check.images = part=="images"
		check.doc = job.doc
		# The request has already removed its byte counter. Keep received
		# bytes visible while checking the ZIP, but commit only on success.
		progress.verifying_bytes = int(item.size)
		var completed := await Jobs.run(check)
		progress.erase("verifying_bytes")
		if generation!=ticket:
			return "download"
		if not completed or not check.valid:
			transferring = false
			return "unpack"
		progress.done += int(item.size)
	transferring = false
	pending.erase(id)
	return "ok"
