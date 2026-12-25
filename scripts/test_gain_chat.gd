extends SceneTree

# PlayZone_Network.cs 141: what the small chat says about experience and level.
const Frames = preload("res://tests/social_wire.gd")
const Driver = preload("res://src/infra/network/driver/session.gd")
const Wallet = preload("res://src/game/wallet.gd")
const Chat = preload("res://src/ui/chat.gd")

func _initialize():
	verify.call_deferred()

func line(driver,body:String) -> Array:
	driver.ingest(Frames.frame(141,body.to_utf8_buffer()))
	var texts:Array = driver.chat.map(func(row): return row[3])
	driver.chat = []
	return texts

func verify():
	var driver := Driver.new()
	driver.active = true
	driver.role_id = 7
	driver.character = {1:7,5:9,9:100,44:500}
	assert(line(driver,"7:9:100:500").is_empty())
	assert(line(driver,"7:9:130:500")==["<color=red>Nhận được <color=yellow>30 Kinh nghiệm</color></color>"])
	assert(driver.take_levels().is_empty())
	assert(line(driver,"7:10:5:900:75")==["<color=red>Nhận được <color=yellow>75 Kinh nghiệm</color></color>",
		"<color=red>Thăng cấp thành công lên <color=yellow>10</color></color>"])
	assert(driver.take_levels()==[86])
	assert(line(driver,"8:11:5:900:75").is_empty())
	assert(line(driver,"7:11:0:900:0")==["<color=red>Thăng cấp thành công lên <color=yellow>11</color></color>"])
	var ui := Chat.new()
	root.add_child(ui)
	ui.append(Driver.report("Thăng cấp thành công lên <color=yellow>10</color>"))
	var row = ui.preview.rows.back()
	assert(row.get_parsed_text()=="[Hệ thống]: Thăng cấp thành công lên 10",row.get_parsed_text())
	ui.append(Wallet.messages([{"currency":2,"amount":5}])[0].chat)
	assert(ui.preview.rows.back().get_parsed_text()=="[Hệ thống]: Nhận được 5 Đồng")
	ui.free()
	driver.free()
	print("PASS experience and level chat lines")
	quit()
