extends SceneTree

const Calendar = preload("res://game/calendar.gd")

func _initialize():
	await process_frame
	assert((Calendar.bridge()!=null)==(Calendar.mode!="script"))
	preload("res://tests/agenda.gd").run(root,preload("res://ui/agenda.gd"),preload("res://game/field.gd"),Calendar)
	var now := 63800000000000
	var row := {"ID":5,"LevelJoin":50,"State":2,"Time":null,"MsgTips":"Lịch mở","MapCode":12,
		"NPCID":7,"ActivityName":"A","DayOfWeek":[2,3,4,5,6,7,8],"ItemReward":[21,21,99]}
	assert(Calendar.warning(row,49,true)=="Bạch Hổ Đường yêu cầu cấp 50!")
	assert(Calendar.warning(row,50,false)==row.MsgTips)
	assert(Calendar.listing(row,now)=={"state":2,"all":"Toàn ngày","next":"Toàn ngày"})
	var item := {"Name":"Vật phẩm","Series":3.0}
	var entry := Calendar.preview(21,item,{},{"fallback_icon":[9]})
	assert(entry.icon==[9] and entry.source[13]==3)
	var schedule:Dictionary = JSON.parse_string(JSON.stringify({"5":row}))
	var days := Calendar.day(schedule,0,now,49,{"21":item},{},{"fallback_icon":[9]})
	assert(days.day==2+floori(now/86400000.0)%7)
	assert(days.entries[0].rewards==[entry,entry])
	row.Time = []
	assert(Calendar.listing(row,0)=={"state":0,"all":"","next":""})
	assert(Calendar.mismatches==0)
	print("PASS calendar ",Calendar.mode)
	quit()
