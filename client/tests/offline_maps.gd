extends RefCounted

class Cache:
	var paths := {}
	var cached := {}

	func path(item:Dictionary) -> String:
		return paths[item.sha256]

	func verified(_file:String,item:Dictionary) -> bool:
		return cached.has(item.sha256)

class Content:
	var store := Cache.new()
	var settings := {"origin":"https://example.invalid/"}
	var rows := []
	var calls := []
	var interrupt
	var failure := false

	func fetch(url:String,limit:int) -> Array:
		assert(url==settings.origin+"regions/offline.json" and limit>=82965)
		if interrupt:
			interrupt.clear()
		return [JSON.stringify(rows).to_utf8_buffer()]

	func ensure(item:Dictionary,_progress:Dictionary) -> bool:
		calls.append(item.sha256)
		if interrupt:
			interrupt.clear()
		return not failure

static func pack(path:String,data:Dictionary) -> Dictionary:
	var out := ZIPPacker.new()
	assert(out.open(path)==OK)
	for key in data:
		assert(out.start_file(key)==OK)
		assert(out.write_file(data[key])==OK)
		assert(out.close_file()==OK)
	out.close()
	var digest := FileAccess.get_sha256(path)
	return {"sha256":digest,"size":FileAccess.get_file_as_bytes(path).size(),"url":"regions/"+digest+".zip"}

static func check(Model):
	var model = Model.new()
	var content := Content.new()
	var base := "user://offline-check-%d-"%Time.get_ticks_usec()
	var mask := PackedByteArray()
	mask.resize(128*128)
	var marks := {"npc":[],"monster":[],"portal":[],"gather":[]}
	var grid := pack(base+"grid.zip",{"land.bin":mask,"zones.bin":mask,"points.json":JSON.stringify(marks).to_utf8_buffer()})
	var images := pack(base+"images.zip",{"t1.webp":PackedByteArray([1])})
	content.store.paths = {grid.sha256:base+"grid.zip",images.sha256:base+"images.zip"}
	var first := {"map":1,"side":128,"bounds":[100,100,5,5],"grid":grid,"images":images}
	var second := first.duplicate(true)
	second.map = 2
	var definition := {"Name":"Map","HorizontalCount":1,"VerticalCount":1}
	var maps := {"1":definition,"2":definition}
	var progress := {}
	for invalid in [[],[first],[first,first],[first,{"map":3}], [first,null]]:
		content.rows = invalid
		assert((await model.listing(content,maps)).is_empty())
		assert(await model.download(content,1,progress)=="download")
	content.rows = [first,second]
	content.interrupt = model
	assert((await model.listing(content,maps)).is_empty())
	content.interrupt = null
	var result:Dictionary = await model.listing(content,maps)
	assert(result.missing==[{"name":"Map","id":1,"size":grid.size+images.size}])
	assert(content.calls.is_empty())
	content.failure = true
	assert(await model.download(content,1,progress)=="download" and progress.done==0)
	content.failure = false
	assert(await model.download(content,1,progress)=="ok")
	assert(progress.done==grid.size+images.size and progress.done==progress.total)
	assert(content.calls==[grid.sha256,grid.sha256,images.sha256])
	assert(await model.download(content,1,progress)=="download")
	content.store.cached[grid.sha256] = true
	result = await model.listing(content,maps)
	assert(result.missing[0].size==images.size)
	content.interrupt = model
	assert(await model.download(content,1,progress)=="download" and progress.done==0)
	assert(model.pending.is_empty())
	content.interrupt = null
	content.store.paths[images.sha256] = base+"grid.zip"
	await model.listing(content,maps)
	assert(await model.download(content,1,progress)=="unpack")
	# Existing bytes can match the index while the image archive is
	# incomplete. A second launch must not count that map as installed.
	var broken := pack(base+"broken.zip",{"other.webp":PackedByteArray([2])})
	content.store.paths[broken.sha256] = base+"broken.zip"
	for row in content.rows:
		row.images = broken
	await model.listing(content,maps)
	assert(await model.download(content,1,progress)=="unpack")
	content.store.cached[broken.sha256] = true
	result = await Model.new().listing(content,maps)
	assert(result.missing==[{"name":"Map","id":1,"size":broken.size}])
	DirAccess.remove_absolute(base+"broken.zip")
	for row in content.rows:
		row.images = images
	content.store.paths[images.sha256] = base+"images.zip"
	content.store.cached[images.sha256] = true
	assert(await model.listing(content,maps)=={"missing":[]})
	# A single shared hash cannot represent two different map layouts.
	var mismatch := maps.duplicate(true)
	mismatch["2"].HorizontalCount = 2
	assert((await model.listing(content,mismatch)).is_empty())
	second.side = 256
	assert((await model.listing(content,maps)).is_empty())
	second.side = first.side
	var altered := pack(base+"altered.zip",{"land.bin":mask,"zones.bin":mask,"points.json":"{}".to_utf8_buffer()})
	content.store.paths[altered.sha256] = base+"altered.zip"
	content.store.cached[altered.sha256] = true
	for row in content.rows:
		row.grid = altered
	result = await model.listing(content,maps)
	assert(result.missing==[{"name":"Map","id":1,"size":altered.size}])
	DirAccess.remove_absolute(base+"altered.zip")
	DirAccess.remove_absolute(base+"images.zip")
	DirAccess.remove_absolute(base+"grid.zip")
