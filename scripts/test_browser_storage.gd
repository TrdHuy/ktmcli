extends SceneTree

const Sync = preload("res://src/infra/content/browser_storage.gd")
const Notice = preload("res://src/ui/download_notice.gd")

class FakeUpdate extends "res://src/infra/content/updater.gd":
	var attempts := 0
	signal completed(ok:bool)
	func synchronize_storage():
		attempts += 1
		return await completed

func _initialize():
	assert(await Sync.flush(self))
	assert(Sync.result(0,29999)==0 and Sync.result(0,30000)==-1)
	assert(Sync.result(1.0,30000)==1 and Sync.result(1,30001)==1)
	for failure in [null,false,-1,2,"1"]:
		assert(Sync.result(failure,0)==-1)
	var update := FakeUpdate.new()
	var ready := {"phase":"ready","version":"v1","reason":"fallback"}
	update.pending_storage = ready
	for attempt in range(1,4):
		update.start({})
		assert(update.busy and update.status.phase=="config" and update.status.percent==100)
		update.start({})
		assert(update.attempts==attempt)
		update.completed.emit(attempt==3)
		assert(not update.busy)
		if attempt<3:
			assert(update.status.phase=="error" and update.status.reason=="browser_storage")
			var notice := Notice.describe(update.status)
			assert(notice.ok.op=="retry" and notice.cancel==null)
			assert(update.pending_storage==ready)
	assert(update.status==ready and update.pending_storage.is_empty())
	update.free()
	print("PASS storage deadline, native bypass, duplicate requests, error and retry without downloading")
	quit()
