extends RefCounted

static func check(root,status,hud):
	var skills := {"8":{"Name":"A","Icon":"a","ShortDesc":"Old","FullDesc":"","IsArua":false}}
	var icons := {"a":[1,2,24,25]}
	var event := {2:8,3:0,4:0,5:5000,6:1,7:1,8:""}
	status.reset()
	status.receive(skills,icons,event,0)
	var effect:Dictionary = status.visible(0)[0]
	assert(effect.timer=="0:04" and effect.attributes=="Old")
	assert(status.visible(1000)[0].timer=="0:03")
	skills["8"].Name = "B"
	skills["8"].ShortDesc = "New"
	event = event.duplicate()
	event[6] = 9
	event[4] = 1000
	event[5] = 9000
	status.receive(skills,icons,event,1000)
	# The old slot keeps its first level. Its data source, timer and details change.
	assert(status.visible(1000).size()==1 and effect.timer=="0:08")
	assert(effect.name=="B" and effect.level==1 and effect.source[6]==9 and effect.attributes=="New")
	event[5] = -1
	status.receive(skills,icons,event,1100)
	# Permanent renewal stops the coroutine without clearing the timer label.
	assert(status.visible(99000)[0].timer=="0:08")
	event[7] = 0
	status.receive(skills,icons,event,99001)
	assert(status.visible(99002).is_empty())
	event[7] = 1
	status.receive(skills,icons,event,99003)
	assert(status.visible(99004)[0].timer=="15:20" and status.active[8].level==9)
	root.add_child(hud)
	hud.textures.skill_icons = ImageTexture.create_from_image(Image.create(32,32,false,Image.FORMAT_RGBA8))
	var rows := []
	for i in 12:
		rows.append(effect.duplicate())
	hud.refresh_effects(rows,0)
	assert(hud.strip.slots.size()==12 and hud.strip.visible)
	var slot:Dictionary = hud.strip.slots[0]
	assert(slot.label.text=="0:08" and slot.picture.texture.region==Rect2(1,2,24,25))
	slot.button.pressed.emit()
	var popup = hud.popup
	assert(popup.visible and popup.title.text=="B" and popup.level.text=="Cấp 1")
	assert(popup.details.get_parsed_text()=="New" and popup.icon.texture==slot.picture.texture)
	var anchor:Vector2 = slot.button.global_position+Vector2(slot.button.get_global_rect().size.x/2,0)
	assert(popup.position.is_equal_approx(anchor+Vector2(-250,100)*popup.scale))
	var long_name := "Tên trạng thái có hai dòng chữ"
	popup.title.text = long_name
	assert(popup.title.get_line_count()>=2)
	assert(popup.title.get_visible_line_count()==popup.title.get_line_count())
	popup.close.pressed.emit()
	assert(not popup.visible)
	# Replace the same icon's source. A malformed duplicate must neither
	# hide the valid line nor leave the previous popup content on screen.
	status.symbols = {"ids":{"7":{"Description":"<color=#ff0000>{0}</color> giây"}},
		"rules":{"7":["7",["0/18"]]},"states":{}}
	event[8] = "7_8_27_0_0|7_8_18446744073709551616_0_0"
	status.receive(skills,icons,event,99005)
	hud.refresh_effects(status.visible(99005),0)
	hud.strip.slots[0].button.pressed.emit()
	assert(popup.level.text=="Cấp 9" and popup.details.get_parsed_text().strip_edges()=="1.5 giây")
	popup.close.pressed.emit()
	hud.refresh_effects([],0)
	assert(hud.strip.slots.is_empty() and not hud.strip.visible)
	hud.free()
	print("PASS buff renewal, timer persistence, icons, selection and detail")
