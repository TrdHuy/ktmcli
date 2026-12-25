extends SceneTree

const Stalls = preload("res://src/ui/stalls.gd")
const Driver = preload("res://src/infra/network/driver/stalls.gd")
const Codec = preload("res://src/infra/network/driver/proto.gd")

func _init():
	call_deferred("verify")

func verify():
	var panel = Stalls.new()
	root.add_child(panel)
	var driver = Driver.new()
	var tips := []
	var mine := {1:7,2:9,4:"Mine",5:[],6:{}}
	driver.receive(176,Codec.encode("stall_data",mine),9,false,tips)
	driver.receive(175,"1:9:1".to_utf8_buffer(),9,false,tips)
	panel.display(driver.snapshot())
	assert(panel.visible and panel.naming)
	panel.name_input.text = "Bảo vật"
	driver.receive(175,"1:9:1".to_utf8_buffer(),9,false,tips)
	panel.display(driver.snapshot())
	assert(panel.name_input.text=="Bảo vật")
	var name_box = panel.name_input
	assert(name_box.max_length==20)
	assert(name_box.filtered("  bảo  vật-hIẾm#3:")=="Bảo Vật-HiẾm")
	assert(name_box.filtered("O'neil-'X")=="O'neil-X")
	assert(name_box.filtered("Bán ấm trà🍵")=="Bán Ấm Trà")
	assert(name_box.filtered("a".repeat(30)).length()==20)
	assert(name_box.normalize("\u00a0\u3000  Tiệm\t   Trà\u2002X  \u2009")=="Tiệm Trà\u2002X")
	panel.name_input.clear()
	panel.accept.pressed.emit()
	var warning:Dictionary = panel.events.pop_front()
	assert(warning.warning=="Hãy nhập tên cửa hàng!" and panel.visible)
	assert(driver.request(warning,9,false,tips).is_empty())
	panel.name_input.text = "\u2000\u2003"
	panel.accept.pressed.emit()
	assert(panel.events.is_empty() and panel.visible)
	panel.name_input.text = "tiệm trà"
	panel.name_input.caret_column = 8
	panel.name_input.text_changed.emit(panel.name_input.text)
	assert(panel.name_input.text=="Tiệm Trà" and panel.name_input.caret_column==8)
	panel.accept.pressed.emit()
	panel.accept.pressed.emit()
	assert(not panel.visible and panel.events.size()==1)
	assert(driver.request(panel.events.pop_front(),9,false,tips)==[175,"9:6:-1:Tiệm Trà"])
	assert(driver.receive(175,"1:9:6".to_utf8_buffer(),9,false,tips)==[175,"9:2:-1:"])
	panel.display({"mode":"name"})
	assert(not panel.name_input.text)
	panel.cancel.pressed.emit()
	assert(not panel.visible and driver.request(panel.events.pop_front(),9,false,tips)==[175,"9:3:-1:"])
	var old := {1:6,2:11,4:"Old",5:[],6:{}}
	driver.receive(176,Codec.encode("stall_data",old),9,false,tips)
	driver.receive(175,"1:9:7".to_utf8_buffer(),9,false,tips)
	# The confirmed visit opens the vendor's goods. Leaving drops the visit.
	var visit:Dictionary = driver.snapshot()
	assert(visit.mode=="buy" and visit.data[2]==11)
	driver.receive(176,Codec.encode("stall_data",old),9,false,tips)
	driver.request({"action":0},9,false,tips)
	assert(not driver.snapshot())
	driver.receive(175,"1:9:7".to_utf8_buffer(),9,false,tips)
	assert(not driver.snapshot())
	panel.free()
	print("PASS stall name")
	quit()
