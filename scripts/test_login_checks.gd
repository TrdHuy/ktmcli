# Danh bạ máy chủ, màn chọn máy chủ, màn đăng nhập, mất kết nối và màn khởi động.
extends "parts/suite.gd"

const Drivers = preload("parts/sign_in_drivers.gd")

func cases() -> Array[Callable]:
	return [check_directory,
		check_server_view,
		check_meter,
		check_interruption,
		check_login_view,
		check_toggle]

func check_directory():
	var servers = preload("res://src/infra/network/directory.gd").new()
	var codec = preload("res://src/infra/network/proto.gd")
	var rows := []
	for i in 21:
		rows.append({2:i+1,5:"Host %d"%i,7:i%4+1})
	var test := codec.encode("buff_server_list_data_ex",{1:rows,2:[rows[3]],3:{2:6,5:"stale"}})
	assert(servers.load_list(test))
	assert(servers.last==6 and servers.by_id[6][5]=="Host 5")
	assert(servers.groups.size()==4 and servers.groups[1].title=="Cụm 21 - 21")
	assert(servers.groups[2].rows.size()==10 and servers.groups[3].rows[0].id==1)
	assert(servers.groups[0].rows[0].status=="Tốt")
	assert(servers.select(1,{"1":1001}).error.contains("bảo trì"))
	assert(servers.select(6,{}).has("error"))
	assert(servers.select(6,{"6":65536}).has("error"))
	assert(servers.select(6,{"6":1200})=={"port":1200,"host":""})
	assert(servers.load_list(codec.encode("buff_server_list_data_ex",{1:rows.slice(0,10),2:[rows[1]],3:{2:11}})))
	assert(servers.last==-1 and servers.groups.size()==2 and servers.groups[1].title=="Cụm 1 - 10")
	assert(not servers.load_list(PackedByteArray()) and servers.by_id.is_empty())
	print("PASS server groups, recent, maintenance, empty and QA mapping")

func check_server_view():
	preload("res://tests/server_history.gd").check(preload("res://src/infra/network/server_history.gd"),preload("res://src/infra/network/proto.gd"))
	var servers = preload("res://src/ui/account/servers.gd").new()
	root.add_child(servers)
	var host := {"id":3,"name":"Sample","status":"Tốt","message":"Test"}
	servers.open({"recent":3,"servers":[{"title":"Test","rows":[host]},{"title":"Group","rows":[host]}]})
	assert(not servers.group.visible)
	servers.list.get_child(3).pressed.emit()
	assert(servers.group.visible and servers.list.get_child_count()==1)
	servers.list.get_child(0).pressed.emit()
	assert(servers.drain()==[{"op":"server","id":3}])
	servers.back.pressed.emit()
	assert(servers.drain()==[{"op":"back_login"}])
	servers.free()
	print("PASS server recent, select, group and back")

func check_login_view():
	preload("res://tests/server_switch.gd").run(root,preload("res://src/infra/network/session.gd"),
		Drivers.SwitchSession,preload("res://tests/social_wire.gd"))
	var form = preload("res://src/ui/account/form.gd").new()
	root.add_child(form)
	form.display("guest",[])
	form.user.text = "sample"
	form.password.text = "fixture"
	form.display("authenticating",[])
	assert(form.user.visible and form.password.visible and not form.password.editable)
	form.display("guest",[])
	assert(form.password.text=="fixture")
	for phase in ["servers","roster","entering","loading_region","playing"]:
		form.display(phase,[])
		assert(not form.user.visible and not form.password.visible)
		assert(form.password.text.is_empty() and form.user.text.is_empty())
	form.button.pressed.emit()
	assert(form.drain()==[{"op":"leave"}])
	form.display("guest",[])
	assert(form.user.visible and form.password.visible and form.password.secret)
	preload("res://tests/role_choices.gd").check(form)
	preload("res://tests/role_frame.gd").check(form)
	preload("res://tests/creation_skin.gd").check(form)
	preload("res://tests/role_selection.gd").check(form,preload("res://src/infra/network/roster.gd"))
	form.free()

func check_interruption():
	var screen = preload("res://src/ui/disconnected.gd").new()
	root.add_child(screen)
	screen.display("disconnected")
	assert(screen.timer.text.ends_with("1:00"))
	screen._process(1.0)
	assert(screen.timer.text.ends_with("0:59"))
	screen._process(59.5)
	assert(screen.timer.text.ends_with("0:00") and screen.events.is_empty())
	screen._process(0.51)
	assert(screen.events==[{"op":"exit_game"}])
	screen.display("disconnected")
	screen.choose("reconnect")
	screen._process(62)
	assert(screen.events==[{"op":"reconnect"}])
	screen.display("reconnecting")
	assert(not screen.again.visible and screen.events.is_empty())
	screen.display("playing")
	assert(not screen.visible)
	screen.free()
	var net = preload("res://src/infra/network/driver.gd").new()
	net.resume_state = {"user":"sample","ticket":"fixture"}
	net.server_id = 7
	net.role_id = 9
	net.pulse.sign_in("11")
	net.interrupted()
	assert(net.resume_state.server==7 and net.resume_state.role==9 and net.resume_state.token==11)
	net.drop()
	assert(net.resume_state.is_empty())
	net.free()
	print("PASS socket loss, restart, countdown, reconnect and quit")

func check_meter():
	var meter = preload("res://src/infra/content/download_meter.gd").new()
	var file := {"url":"one","size":10000}
	meter.plan([file,{"url":"two","size":2000}])
	meter.begin(file,0)
	assert(meter.measure(800,900).speed==0)
	var info:Dictionary = meter.measure(1200,6000)
	assert(info.speed==5000 and info.percent==60 and info.done==6000 and info.total==12000)
	meter.finish()
	meter.begin(meter.pending[1],1600)
	info = meter.measure(2000,1000)
	assert(info.speed==0 and info.complete==1 and info.done==11000 and info.percent==50)
	meter.finish()
	assert(meter.snapshot(2600).done==12000)
	meter.plan([])
	assert(meter.snapshot(0).total==0)
	const Screen = preload("res://src/ui/startup.gd")
	assert(Screen.amount(1024)=="1024B" and Screen.amount(1048576)=="1024KB")
	assert(Screen.amount(1536)=="1.5KB" and Screen.amount(1152)=="1.12KB")
	print("PASS download bytes, speed, files, rounding and reset")

func check_toggle():
	var save = preload("res://src/infra/network/hotkeys.gd").new()
	var role := {31:"-1_0"}
	assert(not save.toggle(role))
	save.change({"aura":"25_0"},role,100)
	assert(save.toggle(role)==[45003,"25_1"])
	assert(save.due(role,1100)==[[45003,"25_1"]])
	assert(save.toggle(role)==[45003,"25_0"])
	assert(not save.due(role,2100))
