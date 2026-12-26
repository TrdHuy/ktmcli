extends SceneTree
const Buffers = preload("res://src/infra/content/browser_buffers.gd")

func _initialize():
	assert(not Buffers.enabled)
	Buffers.response(9000)
	assert(Buffers.snapshot().peakManagedBundleBytes==0)
	Buffers.enabled = true
	Buffers.response(9000)
	Buffers.record(5000,4000,1024,"first")
	Buffers.record(7000,2000,2048,"second")
	Buffers.record(8000,1000,1200,"third")
	var state := Buffers.snapshot()
	assert(state.peakManagedBundleBytes==9000 and state.resourceBufferPeak.downloadBodyBytes==9000)
	assert(state.resourceZipPeak.archiveFileBytes==2048 and state.resourceZipPeak.totalBytes==9000)
	assert(state.resourceMapPeak.mapBundle=="third" and state.resourceMapPeak.totalBytes==9000)
	Buffers.record(6000,5000,2000,"")
	state = Buffers.snapshot()
	assert(state.peakManagedBundleBytes==9000 and state.resourceBufferPeak.totalBytes==11000)
	assert(state.resourceMapPeak.totalBytes==9000)
	print("PASS observed browser buffers, tie rules and distinct single-entry peak")
	quit()
