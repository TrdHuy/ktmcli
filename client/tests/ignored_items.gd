extends RefCounted

static func check(panel,prefs):
	# This dormant selector is tested in isolation. The active pickup page has
	# exactly ten wire fields and must not silently gain a new exclusion rule.
	var before = prefs.encode()
	assert(prefs.data[2].size()==10 and not panel.visible)
	var items := {"1":{"Name":"Đá đỏ","IsEquip":false},"2":{"Name":"Đá xanh","IsEquip":true},
		"3":{"Name":"ĐÁ ĐỎ","IsEquip":false},"4":{"Name":"Đá tím","IsEquip":false},"5":{"Name":"ĐÁ TÍM","IsEquip":false}}
	for i in range(6,26):
		items[str(i)] = {"Name":"Đá %d"%i,"IsEquip":false}
	var ids := [1,404]
	panel.open(items,ids)
	assert(panel.output.item_count==1 and panel.add.disabled and panel.remove.disabled)
	panel.input.text = "<b> </b>"
	panel.search.pressed.emit()
	assert(panel.notice.text.contains("Nhập tên"))
	panel.input.text = "  <i>ĐÁ</i>\t  TÍM "
	panel.find_items()
	assert(panel.matches.item_count==1 and panel.matches.get_item_metadata(0)==4)
	panel.input.text = "đá"
	panel.find_items()
	assert(panel.matches.item_count==10 and panel.matches.get_item_metadata(1)==6)
	for pair in [[panel.matches,panel.add],[panel.output,panel.remove]]:
		pair[0].select(0)
		pair[0].item_selected.emit(0)
		assert(not pair[1].disabled)
		pair[1].pressed.emit()
		assert(panel.notice.text=="Chưa có vật phẩm nào được chọn!")
		assert(panel.output.item_count==1 and panel.matches.item_count==10)
	panel.input.text = "xanh"
	panel.find_items()
	assert(panel.notice.text.contains("Không tìm thấy") and panel.matches.item_count==0)
	assert(not panel.add.disabled and not panel.matches.is_anything_selected())
	panel.add.pressed.emit()
	assert(panel.output.item_count==1)
	panel.close.pressed.emit()
	assert(not panel.visible and ids==[1,404] and prefs.encode()==before)
	panel.open(items)
	assert(panel.output.item_count==0 and panel.input.text.is_empty() and panel.remove.disabled and panel.add.disabled)
	print("PASS dormant pickup selector normalization, duplicate names, limit and unchanged settings")
