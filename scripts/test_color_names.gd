extends SceneTree

# Tên quái do server gửi có thể kèm thẻ màu, dạng mã hex hoặc tên màu (#244).
const Spans = preload("res://src/ui/name_spans.gd")
const Headers = preload("res://src/ui/monster_headers.gd")
const Face = preload("res://src/ui/monster_face.gd")
const ELITE := "<color=#001eff>Tinh Anh - Nghĩa Quân Phản Đồ</color>"
const QUEST := "<color=green>Vô Ưu Tử</color>"

class Recorder extends Headers:
	var runs := []
	func draw_run(part:Array,at:Vector2,align:HorizontalAlignment,width:float,size_px:int):
		runs.append([part[0],part[1],at])
		super.draw_run(part,at,align,width,size_px)

class PlayerRecorder extends "res://src/ui/role_headers.gd":
	var runs := []
	func draw_run(part:Array,at:Vector2,align:HorizontalAlignment,width:float,size_px:int):
		runs.append([part[0],part[1],at])
		super.draw_run(part,at,align,width,size_px)

func _initialize():
	verify.call_deferred()

func verify():
	var base := Color.WHITE
	assert(Spans.read(ELITE,base)==[["Tinh Anh - Nghĩa Quân Phản Đồ",Color("001eff")]])
	assert(Spans.read(QUEST,base)==[["Vô Ưu Tử",Color(0,1,0)]])
	assert(Spans.read("<color=yellow>A</color>",base)==[["A",Color(1,0.92156863,0.015686275)]])
	assert(Spans.read("Gấu <x>[5]",base)==[["Gấu <x>[5]",base]])
	# GrowTreeManager.cs đặt danh hiệu trên đầu người chơi kèm thẻ in đậm.
	assert(Spans.read("<b><color=#109de8>Hiệu úy</color></b>",base)==[["Hiệu úy",Color("109de8")]])
	assert(Spans.read("A<b>B</B>",Color.RED)==[["A",Color.RED],["B",Color.RED]])
	assert(Spans.read("A<color=red>B<color=#00ff0080>C</color>D</color>E</color>",base)==
		[["A",base],["B",Color.RED],["C",Color("00ff0080")],["D",Color.RED],["E",base]])
	assert(Spans.read("<color=unknown>A",base)==[["A",base]] and Spans.read("",base)==[])
	root.size = Vector2i(1280,720)
	var panel := Recorder.new()
	root.add_child(panel)
	var state := {"trial":{"actors":0},"focus":Vector2(200,200),"zoom":1.0,"display":[0,0,0,0,0,0,0,1]}
	var monsters := {}
	var entries := []
	var names := [ELITE,QUEST,"Nghĩa Quân","Sói <color=#e100ff>Xám</color>"]
	for i in names.size():
		monsters[i+1] = {3:"",4:0,9:50,10:100,17:[1,0,0,0][i]}
		entries.append({"actor":[i+1,1,true],"pos":Vector2(200,300),"phase":0.0,"key":"a","portal":false,"hostile":true,"title":names[i]})
	panel.update_rows(state,entries,{},monsters,{},{},{},1,0)
	panel.update_rows(state,entries,{},monsters,{},{},{},1,100)
	assert(panel.rows.size()==4)
	await process_frame
	await process_frame
	var shown := panel.runs.map(func(run): return [run[0],run[1]])
	assert(shown==[["Tinh Anh - Nghĩa Quân Phản Đồ",Color("001eff")],["Vô Ưu Tử",Color(0,1,0)],
		["Nghĩa Quân",Color.WHITE],["Sói ",Color.WHITE],["Xám",Color("e100ff")]],str(shown))
	assert(panel.runs[3][2].x<panel.runs[4][2].x and panel.runs[3][2].y==panel.runs[4][2].y)
	var face := Face.new()
	root.add_child(face)
	var data := {7:{1:7,2:ELITE,4:0,5:12,9:5,10:10},8:{1:8,2:"Gấu",4:0,5:12,9:5,10:10}}
	face.display(7,data,{},{},0,true,true)
	assert(face.title.text=="Tinh Anh - Nghĩa Quân Phản Đồ" and face.title.get_theme_color("font_color")==Color("001eff"))
	face.display(8,data,{},{},300,true,true)
	assert(face.title.text=="Gấu" and face.title.get_theme_color("font_color")==Color("ffdf92"))
	panel.free()
	face.free()
	await player_titles()
	print("PASS coloured names and titles above monsters, players and in the target panel")
	quit()

# Battle_SongJin.cs và GrowTreeManager.cs đặt danh hiệu tạm (trường 57) kèm thẻ màu và thẻ in đậm.
func player_titles():
	const Model = preload("res://src/game/role_headers.gd")
	var peers := {}
	var players := []
	var texts := ["<color=#ff8800>Tống Tiên Phong</color>","<b><color=#109de8>Hiệu úy</color></b>","Thường"]
	for i in texts.size():
		peers[12+i] = {1:12+i,2:"Người %d"%i,10:3,11:0,16:45,17:90,34:8,35:-1,54:false,57:texts[i],58:"",64:-1}
		players.append({"id":12+i,"pos":Vector2(300+100*i,390)})
	var state := {"title":"QA","focus":Vector2(410,350),"zoom":1.0,"trial":{"actors":0},"display":[0,0,0,0,0,0,0],
		"vitals":{"values":[1,2],"limits":[3,3]},"players":players}
	var session := {"phase":"playing","local_id":11,"role_extra":{34:8,35:-1,57:"","58":"",62:-1},"nearby":peers,"bot_headers":{},
		"members":{},"relation":{},"duel_id":-1,"hostile":{},"pk_value":0,"wealth":0,"chosen":-1,"riding":false}
	var panel := PlayerRecorder.new()
	root.add_child(panel)
	var entries:Array = Model.project(state,session,{},true)
	for i in 3:
		panel.update_rows(entries,{},1,i*200)
	assert(panel.rows.size()==3)
	await process_frame
	await process_frame
	var base:Color = panel.TEXT_COLORS.title
	var shown := panel.runs.map(func(run): return [run[0],run[1]])
	for wanted in [["Tống Tiên Phong",Color("ff8800")],["Hiệu úy",Color("109de8")],["Thường",base]]:
		assert(wanted in shown,str(shown))
	panel.free()
