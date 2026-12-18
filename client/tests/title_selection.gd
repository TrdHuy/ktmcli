extends RefCounted

static func run(root,tab,identity):
	var ui = tab.new()
	root.add_child(ui)
	var role := {1:9,64:22}
	var records := {
		"11":{"Text":"A","Description":"First"},
		"22":{"Text":"B","Description":"Second"},
		"33":{"Text":"C","Description":"Third"}
	}
	var driver = identity.new()
	driver.catalog = records
	ui.update_list(null,22,records)
	assert(not ui.apply.visible and ui.detail.text.is_empty())
	ui.update_list([99],22,records)
	assert(ui.apply.visible and ui.apply.disabled and ui.list.item_count==0)
	ui.send()
	assert(ui.events.is_empty() and ui.detail.text=="Hãy chọn một danh hiệu!")
	role[63] = [99,11,22]
	ui.update_list(role[63],22,records)
	assert(ui.selected==11 and ui.detail.text=="First" and not ui.apply.disabled)
	assert(ui.list.is_selected(0) and ui.list.get_item_text(1)=="✓ B")
	ui.select(1)
	assert(ui.detail.text=="Second" and ui.apply.disabled)
	ui.select(0)
	ui.apply.pressed.emit()
	for id in [33,33,999]:
		driver.apply(50131,("1:%d"%id).to_utf8_buffer(),role,{},{})
		ui.update_list(role[63],role[64],records)
	assert(ui.list.item_count==3 and ui.selected==11 and ui.apply.disabled)
	ui.send()
	assert(ui.events==[{"op":"title","id":11}] and role[64]==22)
	driver.apply(50130,"9:11".to_utf8_buffer(),role,{},{})
	ui.update_list(role[63],role[64],records)
	assert(ui.list.get_item_text(0)=="✓ A" and ui.list.get_item_text(1)=="B" and ui.apply.disabled)
	ui.select(2)
	driver.apply(50131,"-1:22".to_utf8_buffer(),role,{},{})
	ui.update_list(role[63],role[64],records)
	assert(ui.selected==33 and ui.list.is_selected(1) and ui.detail.text=="Third")
	ui.reset()
	ui.update_list(role[63],role[64],records)
	assert(ui.selected==11 and ui.apply.disabled)
	driver.apply(50131,"-1:11".to_utf8_buffer(),role,{},{})
	ui.update_list(role[63],role[64],records)
	assert(ui.selected==33 and not ui.apply.disabled)
	ui.free()
	print("PASS title defaults, current marker, 50130 confirmation, 50131 add/remove and profile reopen")
