extends SceneTree

const Tip = preload("res://src/ui/item_details.gd")
const View = preload("res://src/ui/view.gd")
const SIZE := Vector2(1280,720)

func _initialize():
	verify.call_deferred()

func tap(position:Vector2):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.pressed = down
		root.push_input(event,true)

func verify():
	var initial := Vector2(120,65)
	var target := Vector2(800,1100)
	assert(Tip.fit_target(initial,target,Vector2(130,0),false,true)==Vector2(120,1100))
	assert(Tip.fit_target(initial,target,Vector2(130,1000),true,true)==Vector2(130,1000))
	assert(Tip.fit_target(initial,target,Vector2(-1,10),true,false)==Vector2(800,65))
	assert(Tip.fit_target(initial,target,Vector2.ZERO,false,false)==initial)
	var ui := View.new()
	root.add_child(ui)
	ui.startup.hide()
	ui.show_session({"phase":"playing","enabled":true,"name":"Test","role":9})
	ui.layout(SIZE)
	var tip:Tip = ui.item_details
	var textures := {"items1":ImageTexture.create_from_image(Image.create(128,128,false,Image.FORMAT_RGBA8))}
	var path := OS.get_environment("TIP_ART")
	if path:
		textures.tooltip = ImageTexture.create_from_image(Image.load_from_file(path+"/tooltip.webp"))
	var icons := {"Icon/EquipIcon1.unity3d/hoicham":[1,0,0,64,64],"item":[1,0,0,80,80]}
	var row := {"name":"Test","icon":"item","color":Color.YELLOW,"quality":"blue","units":7,
		"author":"Creator","price":"Price","lines":[["Item","abcdef"]]}
	var card := {"main":row,"other":{},"actions":[]}
	var a = tip.cards[0]
	var b = tip.cards[1]
	tip.display(card,icons,textures)
	await process_frame
	assert(not b.box.visible and not tip.actions.visible)
	assert(a.icon.size==Vector2(80,80) and a.backing.visible)
	assert(a.stars.style=="blue" and a.stars.full==3 and a.stars.half)
	assert(a.author.text=="Creator" and a.price.text=="Price")
	assert(absf(a.box.get_global_rect().get_center().x-SIZE.x/2)<0.1)
	assert(a.body.size.y>=a.body.bottom)
	var first_height:float = a.box.size.y
	var other:Dictionary = row.duplicate(true)
	other.icon = "unknown"
	other.quality = "orange"
	other.units = 4
	card.other = other
	for i in 42:
		row.lines.append(["Text","ffffff"])
	card.actions = [{"label":"Chọn","intent":{"op":"pick"}},{"label":"Xem","intent":{"op":"view"}}]
	tip.display(card,icons,textures)
	await process_frame
	assert(b.box.visible and b.box.get_global_rect().end.x<a.box.get_global_rect().position.x)
	assert(a.box.size.y>first_height and Rect2(Vector2.ZERO,SIZE).encloses(a.box.get_global_rect()) and a.body.size.y in a.body.stops and a.body.bottom>a.body.size.y)
	assert(b.stars.style=="orange" and b.stars.full==2 and not b.stars.half)
	assert(b.icon.size==Vector2(64,64))
	assert(tip.actions.get_child_count()==2 and tip.actions.visible)
	var main_size:Vector2 = a.box.size
	assert(tip.actions.size==Vector2(120,main_size.y))
	assert(is_equal_approx(tip.rail.size.y,2*Tip.STEP+70))
	var action:Control = tip.actions.get_child(0)
	assert(action.get_global_rect().position.x>a.box.get_global_rect().end.x)
	assert(action.get_global_rect().end.y<tip.actions.get_child(1).get_global_rect().position.y)
	var marker:Vector2 = tip.close_icon.get_global_rect().get_center()
	var corner:Vector2 = (marker-a.box.get_global_rect().position)/tip.group.scale
	assert(absf(marker.x-1573/1.5)<2 and corner.distance_to(Vector2(761.8,39.5))<2)
	assert(action.get_global_rect().get_center().distance_to(marker+Vector2(98.2,107.44)*tip.group.scale)<1)
	tap(action.get_global_rect().get_center())
	assert(not tip.visible and ui.drain()==[{"op":"pick"}])
	var skill := {"name":"Skill","skill":true,"short":"Brief","author":"","price":"","icon":"missing",
		"fallback_icon":[1,0,0,64,64],"color":Color.WHITE,"quality":"","units":0,"lines":[["Effect","ffffff"]]}
	tip.display({"main":skill,"other":{},"actions":[]},{},textures)
	await process_frame
	assert(a.icon.texture and a.icon.size==Vector2(100,100) and not a.backing.visible)
	assert(a.short.text=="Brief" and not a.stars.visible and not b.box.visible)
	assert(a.box.size.y<=first_height and tip.actions.get_child_count()==0)
	assert(a.body.get_parsed_text().strip_edges()=="Effect")
	tap(tip.close.get_global_rect().get_center())
	assert(not tip.visible and ui.drain().is_empty())
	ui.free()
	print("PASS tooltip geometry, comparison, star reset, native icon, fallback, scrolling, actions and skill")
	quit()
