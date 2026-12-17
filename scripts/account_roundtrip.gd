extends SceneTree

# Keep HTTP, request encoding and protobuf parsing. Replace only SDK discovery.
class LocalDriver extends "res://infra/network/driver/session.gd":
	func configure() -> bool:
		var port := int(OS.get_cmdline_user_args()[0])
		settings = {"sdk_port":port,"sdk":"http://127.0.0.1:%d/"%port}
		return true

func _initialize():
	call_deferred("check")

func check():
	var driver := LocalDriver.new()
	root.add_child(driver)
	var data := {"user":"sample01","email":"qa+form@example.org","phone":"+123456789","password":"test & only"}
	var reply := await driver.account_request("register",data)
	assert(reply.code==0 and reply.message=="OK")
	reply = await driver.account_request("recover",data)
	assert(reply.code==200 and reply.expiry==60 and not reply.has("ticket"))
	data.answer = "123456"
	reply = await driver.account_request("email",data)
	assert(reply.code==200)
	reply = await driver.account_request("replace",data)
	assert(reply.code==200 and driver.recovery_ticket==null)
	reply = await driver.account_request("replace",data)
	assert(reply.code==403)
	await process_frame
	driver.free()
	print("PASS account HTTP round trip")
	quit()
