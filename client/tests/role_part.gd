extends RefCounted

static func run(root,Profile,Meters,Nearby):
	var panel = Profile.new()
	root.add_child(panel)
	panel.show()
	panel.update_mode(0,0,{},18.0)
	var hit:Rect2 = panel.portrait_hit.get_rect()
	var view:Vector2 = panel.get_viewport_rect().size
	var factor := minf(view.x/2230,view.y/1080)
	assert(hit.is_equal_approx(Rect2(Meters.FACE.position*factor+Vector2(18,0),Meters.FACE.size*factor)) and not hit.intersects(panel.mode.get_rect()))
	for on in [true,false]:
		panel.portrait_hit.button_pressed = on
		assert(panel.events==[{"op":"profile"}] and not panel.panel.visible)
		panel.events.clear()
	var sprites := {"A":GradientTexture1D.new(),"B":GradientTexture1D.new()}
	var table := {"1":{"SpriteName":"A"},"2":{"SpriteName":"B"}}
	panel.update_face(75,1,table,sprites)
	assert(panel.face.texture_normal==sprites.A)
	panel.update_face(75,555,table,sprites)
	assert(panel.avatar.portrait==555 and panel.face.texture_normal==sprites.A)
	panel.update_face(75,2,table,sprites)
	assert(panel.face.texture_normal==sprites.B)
	panel.update_face(9,555,table,sprites)
	assert(panel.face.texture_normal==null)
	panel.free()
	var target = Nearby.new()
	root.add_child(target)
	target.target.display(9,{9:{1:9,2:"Test",5:12,16:6,17:7,24:1}},{},{},table,{},sprites,true,true)
	target.portrait(75,table["2"],sprites)
	assert(target.target.icon.texture==sprites.A)
	target.portrait(9,table["2"],sprites)
	assert(target.target.icon.texture==sprites.B)
	target.target.clear()
	assert(target.target.icon.texture==null)
	target.free()
	var elements := {2:{"icons":["S","N","L"]}}
	var schools := {"0":{"ID":0,"Elemental":2},"4":{"ID":4,"Elemental":2}}
	assert(Meters.element_icon(4,schools,elements)=="N")
	assert(Meters.element_icon(0,schools,elements)=="" and Meters.element_icon(-1,schools,elements)=="")
	var meters = Meters.new()
	meters.refresh({"level":9,"limits":[8,8,8,1<<40],"values":[4,9,-2,1<<38]})
	assert(meters.bars==[0.5,1.0,0.0,0.25] and meters.labels==["4/8","9/8","-2/8"])
	assert(meters.numbers==["4 / 8","9 / 8","-2 / 8"] and Meters.grouped(23609)=="23.609" and Meters.grouped(-1234567)=="-1.234.567" and Meters.grouped(999)=="999")
	meters.refresh({"level":10,"limits":[0,0,0,0],"values":[0,0,0,0]})
	assert(meters.level==10 and meters.bars==[0.5,1.0,0.0,0.25] and meters.labels==["4/8","9/8","-2/8"])
	meters.refresh({})
	assert(not meters.connected and meters.level==1)
	print("PASS role HUD, avatar identity, toggle, elemental sprite and vitals")
