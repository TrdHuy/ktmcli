extends SceneTree

const DeviceId = preload("res://src/infra/platform/device_id.gd")
const PATH := "user://device_id_test"

func _initialize():
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	# A system identifier is hashed and never stored or sent as is.
	var hashed := DeviceId.resolve("9774d56d682e549c",PATH)
	assert(hashed=="9774d56d682e549c".md5_text() and DeviceId.valid(hashed) and not FileAccess.file_exists(PATH))
	assert(DeviceId.resolve("other",PATH)!=hashed)
	# Without one, the same random value survives a restart of the client.
	var created := DeviceId.resolve("",PATH)
	assert(DeviceId.valid(created) and DeviceId.resolve("",PATH)==created)
	for bad in ["","abc","g".repeat(32),"A".repeat(32),"a:".repeat(16)]:
		assert(not DeviceId.valid(bad), bad)
		var file := FileAccess.open(PATH,FileAccess.WRITE)
		file.store_string(bad)
		file.close()
		var fresh := DeviceId.resolve("",PATH)
		assert(DeviceId.valid(fresh) and fresh!=created)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	var services = preload("res://src/infra/services.gd").new()
	root.add_child(services)
	await process_frame
	var sent:String = services.connection.driver.device
	assert(DeviceId.valid(sent) and sent==DeviceId.current())
	services.free()
	print("PASS device id")
	quit()
