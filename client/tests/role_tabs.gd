extends RefCounted

static func run(profile,codec):
	var tabs = profile.tabs
	var symbols := {"ids":{"5":{"Description":" <color=#fff>Kháng</color>: {10}%  "},"2":{"Description":"<b>Điểm</b>: {0}"}}}
	var stats := {1:23,2:907,3:12,17:{5:-10,2:0,909:2147483647}}
	var packet = codec.decode("role_attributes",codec.encode("role_attributes",stats))
	profile.show()
	profile.receive({1:packet,2:true})
	profile.update_resources({"values":[50,75,9],"limits":[100,100,10]},[27,36],symbols)
	assert(tabs.repair.visible)
	tabs.repair.pressed.emit()
	assert(profile.events.is_empty())
	assert(profile.values.text.contains("Sát thương  907"))
	assert(profile.values.text.contains("Điểm còn lại  23"))
	assert(tabs.balance.text=="Tinh lực  36     Hoạt lực  27")
	assert(is_equal_approx(tabs.bars[0].value,0.5))
	assert(is_equal_approx(tabs.bars[1].value,0.75))
	assert(tabs.bars[2].get_child(0).text=="Thể lực   9/10")
	profile.update_resources({"values":[11,33,18],"limits":[0,100,10]},[27,36],symbols)
	assert(tabs.bars[0].get_child(0).text=="Sinh lực   50/100")
	assert(tabs.bars[2].value==1.0)
	assert(tabs.bars[2].get_child(0).text=="Thể lực   18/10")
	tabs.switch_tab.pressed.emit()
	assert(tabs.extra.visible and not profile.values.visible and not tabs.repair.visible)
	assert(profile.events.is_empty() and tabs.entries.get_child_count()==3)
	var expected := [["Kháng %","-10"],["Điểm","0"],["Symbol '909' not found","2147483647"]]
	for i in 3:
		var row = tabs.entries.get_child(i)
		assert(row.get_child(0).text==expected[i][0])
		assert(row.get_child(1).text==expected[i][1])
	tabs.switch_tab.pressed.emit()
	assert(profile.events.pop_front()=={"op":"profile"} and profile.values.visible)
	profile.receive({1:codec.decode("role_attributes",PackedByteArray([8,2])),2:false})
	tabs.switch_tab.pressed.emit()
	assert(tabs.entries.get_child_count()==0)
	profile.panel.hide()
	assert(not tabs.extra.visible and profile.values.text.is_empty())
	profile.hide()
	print("PASS profile vitals, energy, detail names, protocol values and tab refresh")
