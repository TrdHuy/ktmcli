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

func _initialize():
	verify.call_deferred()

func verify():
	var base := Color.WHITE
	assert(Spans.read(ELITE,base)==[["Tinh Anh - Nghĩa Quân Phản Đồ",Color("001eff")]])
	assert(Spans.read(QUEST,base)==[["Vô Ưu Tử",Color(0,1,0)]])
	assert(Spans.read("<color=yellow>A</color>",base)==[["A",Color(1,0.92156863,0.015686275)]])
	assert(Spans.read("Gấu <b>[5]",base)==[["Gấu <b>[5]",base]])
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
	print("PASS coloured monster names above the head and in the target panel")
	quit()
