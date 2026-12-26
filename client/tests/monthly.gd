extends RefCounted

static func check(panel):
	panel.show()
	panel.panel.show()
	panel.choose(850)
	panel.events.clear()
	var monthly = panel.monthly
	var rows := []
	for i in 30:
		rows.append({"id":i+1,"state":2 if i==0 else 0,"available":i==1,"goods":"37,%d"%(i+1)})
	var view := {"kind":850,"owned":false,"rows":rows,"credit":100020030,"remaining":27,"slogan":"Test","refresh":true}
	var items := {"37":{"Name":"Food","IconBundleDir":"Food","Icon":"Meal"}}
	var icons := {"Food/Meal":[0,0,0,48,48]}
	var sheet := ImageTexture.create_from_image(Image.create(1024,744,false,Image.FORMAT_RGBA8))
	var textures := {"monthly":sheet,"items0":ImageTexture.create_from_image(Image.create(48,48,false,Image.FORMAT_RGBA8))}
	panel.receive(view,items,icons,textures)
	assert(monthly.selected==-1 and monthly.day.text=="" and not panel.claim.visible)
	assert(monthly.cells.size()==30 and monthly.cells[29].box.position==Vector2(5,4)*monthly.step)
	assert(monthly.credit.text=="1 Ức 2 Vạn 30" and monthly.slogan.text=="Test")
	assert(monthly.cells[1].available and not monthly.cells[2].available)
	assert(monthly.is_processing() and monthly.frame==0)
	monthly._process(1)
	assert(monthly.frame==1)
	for i in 14:
		monthly._process(2.0/30.0)
	assert(monthly.frame==15 and monthly.glow.region==Rect2(510,534,102,102))
	for i in 15:
		monthly._process(2.0/30.0)
	assert(monthly.frame==0)
	monthly.cells[1].box.pressed.emit()
	assert(monthly.day.text=="Ngày 2" and monthly.preview.entry.count==2)
	assert(monthly.preview.icon is AtlasTexture and not monthly.preview.entry.unbound)
	assert(not panel.claim.visible and panel.buy.visible and not panel.buy.disabled)
	panel.buy.pressed.emit()
	assert(panel.events.pop_front()=={"op":"welfare","action":"buy","kind":850})
	view.owned = true
	rows[1].state = 1
	panel.receive(view,items,icons,textures)
	assert(monthly.selected==-1 and panel.buy.visible and panel.buy.disabled)
	panel.buy.pressed.emit()
	monthly.cells[0].box.pressed.emit()
	assert(monthly.stamp.visible and not panel.claim.visible and panel.events.is_empty())
	monthly.cells[29].box.pressed.emit()
	assert(monthly.selected==30 and not panel.claim.visible and not monthly.stamp.visible)
	monthly.cells[1].box.pressed.emit()
	assert(panel.claim.visible and not panel.claim.disabled)
	panel.claim.pressed.emit()
	panel.claim.pressed.emit()
	assert(panel.events.pop_front()=={"op":"welfare","action":"claim","kind":850,"id":2})
	assert(panel.events.is_empty() and panel.claim.disabled)
	view.refresh = false
	panel.receive(view,items,icons,textures)
	assert(monthly.selected==2 and panel.claim.visible and not panel.claim.disabled)
	rows[1].state = 2
	rows[1].available = false
	panel.receive(view,items,icons,textures)
	assert(monthly.selected==2 and not panel.claim.visible and monthly.stamp.visible)
	assert(not monthly.is_processing())
	panel.choose(541)
	assert(not monthly.is_visible_in_tree() and monthly.cells.size()==30 and panel.claim.visible)
	assert(not panel.claim.icon and not panel.claim.flat and not panel.slots.visible)
