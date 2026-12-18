extends RefCounted

static func check(panel):
	panel.show()
	panel.panel.show()
	var sheet := ImageTexture.create_from_image(Image.create(1024,1520,false,Image.FORMAT_RGBA8))
	var textures := {"milestones":sheet}
	var items := {"7":{"Name":"Food"}}
	for kind in [634,553]:
		panel.choose(kind)
		var rewards = panel.milestones
		panel.events.clear()
		var data := {"kind":kind,"rows":[],"record":12,"refresh":true,"hint":true,"open":false}
		if kind==553:
			panel.receive(data,items,{},textures)
			assert(rewards.cards.is_empty() and rewards.footer.text.contains("chưa được mở"))
			data.open = true
		for i in [1,0,2,1]:
			data.rows.append({"id":15+data.rows.size(),"threshold":5,"state":i,"goods":"7,1|bad|7,2|99,3"})
		panel.receive(data,items,{},textures)
		assert(not panel.slots and not panel.claim)
		assert(rewards.cards.size()==4 and rewards.is_processing())
		assert(rewards.banner.texture.region.position.y==(0 if kind==634 else 200))
		assert(rewards.footer.text.contains("12" if kind==634 else "12 ngày"))
		assert(rewards.footer.text.contains("Nhấn"))
		for card in rewards.cards:
			assert(card.goods.size()==2 and not card.goods[0].unbound)
			assert(card.claim.visible==(card.state==1))
			assert(card.marker.visible==(card.state!=1))
			assert(card.animation.region.position.y==800+card.state*240)
		rewards._process(1)
		var first = rewards.cards[0]
		var last = rewards.cards[3]
		assert(first.frame==1)
		first.claim.pressed.emit()
		first.claim.pressed.emit()
		last.claim.pressed.emit()
		assert(panel.events.size()==2 and panel.events.pop_front().id==15 and panel.events.pop_front().id==18)
		data.refresh = false
		data.rows[0].state = 2
		panel.receive(data,items,{},textures)
		assert(first.state==2 and first.frame==0 and first.marker.visible)
		assert(last.frame==1 and last.claim.disabled)
		# The full refresh unlocks a still-eligible row after a rejected claim.
		data.refresh = true
		panel.receive(data,items,{},textures)
		assert(not rewards.cards[3].claim.disabled)
	panel.choose(0)
	for rewards in panel.award_pages.values():
		assert(not rewards.is_processing() and rewards.cards.is_empty())
