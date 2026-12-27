extends SceneTree
# Bảng Nhiệm Vụ trên khung dựng từ prefab (KiemTheMobile#289).
const Window_ = preload("res://src/ui/quest_window.gd")
const Fixture = preload("prefab_fixture.gd")
const Book = preload("res://src/ui/quest_book.gd")
const ON := Rect2(8,0,8,8)
var failures := 0

func _initialize():
	run.call_deferred()

func check(value:bool,label:String):
	if not value:
		failures += 1
		push_error("SCRIPT ERROR quest window: "+label)

static func plan(without:="") -> Dictionary:
	var made := Fixture.new()
	made.picture("Frame",[321,40,1588,999],{"anchor":[0.5,0.5,0.5,0.5]})
	made.button(Window_.CLOSE,[1506,17,64,64])
	made.scroll(Window_.LIST,[52,122,370,809])
	made.toggle(Window_.GROUP,[0,0,370,80],"",{"hidden":true})
	made.words(Window_.GROUP+"/Category Name",[20,0,289,80],{"wrap":true})
	made.toggle(Window_.QUEST,[0,0,370,80],Window_.LIST,{"hidden":true})
	made.words(Window_.QUEST+"/Task Name",[20,0,274,80],{"wrap":true})
	made.picture(Window_.QUEST+"/Complete Icon",[294,8,76,64])
	made.put("Frame/Task Content",{"rect":[539,143,934,691]})
	made.words(Window_.NAME,[0,0,712,54],{"wrap":true,"style":["underline"]})
	made.picture(Window_.DONE,[782,0,152,128],{"hidden":true})
	made.words(Window_.STORY,[0,0,748,116],{"wrap":true,"align":["left","top"]})
	made.picture(Window_.TARGET,[16,226,896,229],{"button":{}})
	made.words(Window_.OBJECTIVE,[78,64,751,125],{"wrap":true})
	made.words(Window_.PROGRESS,[79,189,750,41],{"align":["right","top"]})
	made.put(Window_.AWARD_BOX,{"rect":[16,455,896,229]})
	made.words(Window_.AWARDS,[78,58,741,38],{"wrap":true})
	made.put(Window_.ITEMS,{"rect":[72,169,0,0],"hold":true,"flow":{"kind":"row","padding":[0,0,0,0],"gap":20.0}})
	made.picture(Window_.ITEM,[0,0,120,120],{"hidden":true})
	made.button(Window_.ABANDON,[843,18,200,65])
	made.words(Window_.LEVEL,[230,25,140,50])
	return made.layout(without)

func opened(layout:Dictionary) -> Control:
	var ui := Book.new()
	root.add_child(ui)
	ui.show()
	ui.dress(layout)
	ui.layout(Vector2(root.size))
	return ui

func rows(count:int,from:int,done:=0) -> Array:
	return range(count).map(func(i): return {"id":from+i,"name":"Nhiệm vụ %d"%(from+i),"done":i<done})

func detail(id:int,extra:={}) -> Dictionary:
	return {"id":id,"db":7,"title":"Tên %d"%id,"range":"3 - 150","eligible":true,"done":false,"text":"Gặp <color=#FFCC00>Lão</color>.",
		"progress":"1/5","rewards":"Kinh nghiệm: 1.200.000, Bạc: 3 Vạn","objective":{"text":"Tiêu diệt <color=#ff0000>[Sói]</color>","goal":{"id":1}},
		"items":[{"name":"Lá","quantity":3,"icon":[],"source":{2:12,9:3}},{"name":"Cỏ","quantity":1,"icon":[],"source":{2:13,9:1}}]}.merged(extra,true)

# Các dòng nhiệm vụ đang nằm trong khung nhìn, từ trên xuống: [tên, đã xong, đang chọn].
func seen(ui) -> Array:
	var window = ui.window
	var view:Rect2 = window.scroller(Window_.LIST).get_global_rect()
	var found:Array = window.lines.filter(func(line): return window.at(line.path).visible and view.intersects(window.at(line.path).get_global_rect()))
	found.sort_custom(func(a,b): return window.at(a.path).position.y<window.at(b.path).position.y)
	return found.map(func(line): return [window.at(line.path+"/Task Name").text,window.at(line.path+"/Complete Icon").visible,window.at(line.path).texture.region==ON])

func line_of(ui,id:int) -> Button:
	for line in ui.window.lines:
		if line.row and line.row.id==id and ui.window.at(line.path).visible:
			return ui.window.press(line.path)
	return null

func old_pack():
	for layout in [{},plan(Window_.QUEST),plan(Window_.ABANDON),plan(Window_.ITEM),plan(Window_.STORY)]:
		var ui = opened(layout)
		ui.show_list(rows(3,100),rows(1,200))
		ui.show_detail(detail(100))
		check(ui.window==null and ui.panel.size==Vector2(1010,594) and ui.list.is_visible_in_tree() and ui.list.item_count==5,"bảng cũ")
		check(ui.abandon.is_visible_in_tree() and ui.story.is_visible_in_tree() and ui.icons.get_child_count()==2,"nút và chữ của bảng cũ")
		ui.free()

func browse():
	var ui = opened(plan())
	var window = ui.window
	check(window!=null and not ui.panel.visible,"dựng khung mới, chưa mở")
	ui.show_list(rows(455,100,2),rows(3,900))
	await process_frame
	check(ui.panel.get_global_rect()==Rect2(Vector2.ZERO,root.size) and not ui.list.visible,"phủ cả màn hình, ẩn danh sách cũ")
	check(ui.events==[{"op":"quest_detail","id":100}],"mở bảng thì hỏi nhiệm vụ đầu %s"%[ui.events])
	ui.events.clear()
	ui.show_detail(detail(100))
	check(seen(ui)[0]==["Nhiệm vụ 100",true,true] and seen(ui)[2]==["Nhiệm vụ 102",false,false],"dòng đầu %s"%[seen(ui)])
	check(window.lines.size()<=11,"chỉ dựng %d dòng"%window.lines.size())
	await Fixture.tap(root,line_of(ui,103))
	check(ui.events==[{"op":"quest_detail","id":103}],"chọn nhiệm vụ")
	ui.events.clear()
	ui.show_detail(detail(103))
	check(seen(ui).filter(func(row): return row[2]).map(func(row): return row[0])==["Nhiệm vụ 103"],"chỉ một dòng sáng %s"%[seen(ui)])
	# Cuộn xuống cuối: dòng dùng lại phải mang đúng tên và đúng số.
	var scroll:ScrollContainer = window.scroller(Window_.LIST)
	scroll.scroll_vertical = 1000000
	await process_frame
	check(seen(ui)[-1][0]=="Nhiệm vụ 554" and not seen(ui).any(func(row): return row[1] or row[2]),"cuối danh sách %s"%[seen(ui)[-1]])
	check(window.at(window.heads[5]).get_global_rect().end.y<=scroll.get_global_rect().end.y+1,"nhóm Phụ tuyến ở cuối")
	await Fixture.tap(root,window.press(window.heads[5]))
	await process_frame
	scroll.scroll_vertical = 1000000
	await process_frame
	check(seen(ui)[-1][0]=="Nhiệm vụ 902","mở nhóm Phụ tuyến %s"%[seen(ui)[-1]])
	await Fixture.tap(root,line_of(ui,902))
	check(ui.events==[{"op":"quest_detail","id":902}],"chọn ở cuối danh sách")
	ui.events.clear()
	scroll.scroll_vertical = 0
	await process_frame
	check(seen(ui)[3]==["Nhiệm vụ 103",false,true],"cuộn về đầu còn dòng đang chọn %s"%[seen(ui)[3]])
	ui.refresh_status({100:true,101:true,103:true})
	check(seen(ui)[3][1] and not seen(ui)[2][1],"dấu hoàn thành đổi theo máy chủ")
	await Fixture.tap(root,window.press(window.heads[0]))
	await process_frame
	check(not ui.expanded[0] and seen(ui).map(func(row): return row[0])==["Nhiệm vụ 900","Nhiệm vụ 901","Nhiệm vụ 902"],"thu nhóm Chính tuyến %s"%[seen(ui)])
	ui.free()

func details():
	var ui = opened(plan())
	var window = ui.window
	ui.show_list(rows(3,100))
	ui.events.clear()
	ui.show_detail(detail(100))
	await process_frame
	var text := func(path): return window.at(path).get_parsed_text() if window.at(path) is RichTextLabel else window.at(path).text
	check(text.call(Window_.NAME)=="Tên 100" and text.call(Window_.LEVEL)=="3 - 150" and text.call(Window_.PROGRESS)=="Tiến độ: 1/5","tên, cấp, tiến độ")
	check(text.call(Window_.AWARDS)=="Kinh nghiệm: 1.200.000, Bạc: 3 Vạn","phần thưởng %s"%text.call(Window_.AWARDS))
	check(ui.story.is_visible_in_tree() and ui.story.get_parsed_text()=="Gặp Lão." and ui.objective.get_parsed_text()=="Tiêu diệt [Sói]","mô tả và mục tiêu")
	check(window.at(Window_.LEVEL).get_theme_color("font_color")==Window_.REACHED and not window.at(Window_.DONE).visible,"đủ cấp, chưa xong")
	await Fixture.tap(root,window.press(Window_.TARGET))
	check(ui.events==[{"op":"quest_detail","id":100,"follow":true}],"bấm mục tiêu thì đi tới %s"%[ui.events])
	ui.events.clear()
	check(ui.icons.get_child_count()==2 and ui.icons.get_child(0).size==Vector2(120,120) and ui.icons.get_child(0).quantity==3,"ô phần thưởng")
	await Fixture.tap(root,ui.icons.get_child(1))
	check(ui.events==[{"op":"inspect_item","row":{2:13,9:1}}],"xem phần thưởng %s"%[ui.events])
	ui.events.clear()
	await Fixture.tap(root,window.press(Window_.ABANDON))
	check(ui.events==[{"op":"abandon","id":100,"db":7}],"bỏ nhiệm vụ")
	ui.events.clear()
	ui.show_detail(detail(101,{"db":-1,"done":true,"eligible":false,"progress":"","rewards":"","items":[],"objective":{}}))
	await Fixture.tap(root,window.press(Window_.ABANDON))
	await Fixture.tap(root,window.press(Window_.TARGET))
	check(ui.events.is_empty() and window.at(Window_.DONE).visible and window.at(Window_.ABANDON).texture.region==Rect2(0,0,8,8),"đã xong thì không bỏ, không đi được")
	check(text.call(Window_.PROGRESS)=="" and text.call(Window_.AWARDS)=="" and ui.icons.get_child_count()==0,"không còn chữ của nhiệm vụ trước")
	# Chữ dài thu nhỏ cho vừa ô, không bị cắt.
	ui.show_detail(detail(102,{"title":"Nhiệm vụ thương hội Thu Thập 2 Lệnh Bài Thống Lĩnh Tống Kim và thêm vài chữ nữa","text":"Phương Trọng Sinh nhiều lần đắc tội Hàn Thác Trụ. ".repeat(5)}))
	await process_frame
	for pair in [[Window_.NAME,window.at(Window_.NAME)],[Window_.STORY,ui.story]]:
		check(pair[1].get_content_height()<=window.specs[pair[0]].rect[3]+2,"%s cao %d"%[pair[0],pair[1].get_content_height()])
	await Fixture.tap(root,window.press(Window_.CLOSE))
	check(not ui.panel.visible and ui.selected.is_empty() and text.call(Window_.NAME)=="","đóng thì xóa chi tiết")
	ui.show_list(rows(1,300))
	await process_frame
	check(ui.panel.visible and seen(ui)[0][0]=="Nhiệm vụ 300" and seen(ui).size()==1,"mở lại với danh sách khác")
	ui.free()

func screens():
	var ui = opened(plan())
	ui.show_list(rows(3,100))
	for screen in [Vector2(1280,1153),Vector2(1280,800),Vector2(1560,720),Vector2(1280,720)]:
		ui.layout(screen)
		await process_frame
		for path in ["Frame",Window_.CLOSE,Window_.ABANDON,Window_.TARGET]:
			check(Rect2(Vector2.ZERO,screen).encloses(ui.window.at(path).get_global_rect()),"%s nằm trong %s"%[path,screen])
	ui.free()

func real_pack():
	var layout := Fixture.real("quest_book")
	if layout.is_empty():
		print("SKIP real quest_book layout")
		return
	var window := Window_.new()
	check(window.build(layout),"prefab thật còn đủ node")
	window.free()
	print("PASS real quest_book layout")

func run():
	root.size = Vector2i(1280,720)
	await process_frame
	old_pack()
	await browse()
	await details()
	await screens()
	real_pack()
	if failures==0:
		print("PASS quest window: old packs, long list, categories, details, rewards, buttons and screen sizes")
	quit(failures)
