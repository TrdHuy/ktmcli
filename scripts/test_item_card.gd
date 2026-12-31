extends SceneTree
# Bố cục thẻ chi tiết (KiemTheMobile#447): các mục, giá trị căn phải, chênh lệch, nhãn và tên dài không tràn, thiếu hình vẫn vẽ được.
# Bài kiểm chỉ nhìn chữ và chỗ của chữ trên màn, không dựa vào tên biến của thẻ.
const VIEWS := [Vector2(2230,1080),Vector2(1920,1200),Vector2(2340,1080),Vector2(1280,720)]
var failures := 0

func check(ok:bool,label:String):
	if not ok:
		failures += 1
		push_error(label)

func row(text:String,value:="",tint:="ffffff",change:=0) -> Dictionary:
	return {"text":text,"value":value,"tint":tint,"change":change}

func part(kind:String,title:String,rows:=[],value:="") -> Dictionary:
	return {"kind":kind,"title":title,"value":value,"rows":rows}

func card(title:String,more:=[],forge:=14) -> Dictionary:
	var sections := [part("wealth","Tài phú",[],"32247.3600"),part("require","Yêu cầu trang bị",[row("Yêu cầu cấp độ","110")]),
		part("suited","Dùng cho",[],"<color=#ffd84d>Môn phái hệ Kim</color>"),part("attributes","Thuộc tính",[row("Né tránh","+250 điểm"),row("May mắn","+20 điểm")])]
	return {"name":title+" +14","title":title,"forge":forge,"icon":"","color":Color.YELLOW,"quality":"yellow","units":18,"author":"","unmet":false,
		"price":"Giá bán: 12 Vạn Bạc khóa","coin":1,"lines":[["Né tránh: +250 điểm","ffffff"]],
		"tags":["Hạng Liên","Đã khóa","Có thể bán","Không thể phân giải"].map(func(text): return {"text":text,"is_type":text=="Hạng Liên"}),"sections":sections+more}

func shown(node:Node) -> Array:
	var found := []
	for child in node.get_children():
		if child is Control and not child.visible:
			continue
		if child is Label or child is RichTextLabel:
			var text:String = child.text if child is Label else child.get_parsed_text()
			if text:
				found.append([text,child])
		found += shown(child)
	return found

func spot(panel:Control,text:String,box:Control=null) -> Control:
	for pair in shown(box if box else panel):
		if pair[0]==text:
			return pair[1]
	return null

func at(node:Control) -> Rect2:
	return node.get_global_transform()*Rect2(Vector2.ZERO,node.size)

func open(view:Vector2,data:Dictionary) -> Control:
	var panel:Control = preload("res://src/ui/item_details.gd").new()
	root.add_child(panel)
	panel.layout(view)
	panel.display(data,{},{})
	await process_frame
	await process_frame
	return panel

func _initialize():
	run.call_deferred()

func run():
	var compare := part("compare","So sánh chênh lệch",[row("Né tránh","+44 điểm","ffffff",1),row("May mắn","-20 điểm","ffffff",-1)],"(so với trang bị đang dùng)")
	var long := "Thủy Hoàng Chiến Thần Minh Nguyệt Hương Nang - Chí mạng - Chưa cường hóa"
	for view in VIEWS:
		var panel:Control = await open(view,{"main":card("Quần Điểu Liên",[compare]),"other":card("Kim Long Băng Thạch Liên - Chí mạng"),"actions":[{"label":"Trang bị","intent":{}}]})
		var main:Control = panel.cards[0].box
		var other:Control = panel.cards[1].box
		var screen := Rect2(Vector2(-1,-1),view+Vector2(2,2))
		for box in [main,other]:
			check(screen.encloses(at(box)),"%s: thẻ ra ngoài màn"%view)
			for text in ["Tài phú","Yêu cầu trang bị","Dùng cho","Thuộc tính","32247.3600","Môn phái hệ Kim","Hạng Liên","Không thể phân giải","+14"]:
				var node := spot(panel,text,box)
				check(node!=null,"%s: không có khối chữ riêng \"%s\""%[view,text])
				if node:
					check(at(box).encloses(at(node)),"%s: \"%s\" tràn khung"%[view,text])
		var name := spot(panel,"Né tránh:",main)
		var value := spot(panel,"+250 điểm",main)
		var second := spot(panel,"+20 điểm",main)
		check(name!=null and value!=null and second!=null,"%s: tên và giá trị thuộc tính không tách riêng"%view)
		if name and value and second:
			check(absf(at(name).position.y-at(value).position.y)<1,"giá trị không cùng hàng với tên")
			check(absf(at(value).end.x-at(second).end.x)<1 and at(value).position.x>at(main).get_center().x,"giá trị không căn phải")
		var up := spot(panel,"+44 điểm",main)
		var down := spot(panel,"-20 điểm",main)
		check(up!=null and down!=null and spot(panel,"+44 điểm",other)==null,"%s: mục so sánh phải ở thẻ đang xem, chỉ ở đó"%view)
		if up and down:
			var good:Color = up.get_theme_color("default_color")
			var bad:Color = down.get_theme_color("default_color")
			check(good.g>good.r and bad.r>bad.g,"tăng phải xanh, giảm phải đỏ")
		check(spot(panel,"Hiện tại",other)!=null and spot(panel,"Hiện tại",main)==null,"dải \"Hiện tại\" chỉ ở thẻ đang mặc")
		panel.free()
		panel = await open(view,{"main":card(long),"other":{},"actions":[]})
		var title := spot(panel,long)
		check(title!=null and at(panel.cards[0].box).encloses(at(title)) and title.get_line_count()*title.get_line_height()<=title.size.y+60 and not title.clip_text,"%s: tên dài bị cắt"%view)
		check(title==null or not at(title).intersects(at(spot(panel,"+14"))),"%s: tên dài đè lên mức cường hóa"%view)
		panel.free()
	# Thẻ chỉ có dãy dòng phẳng (vật ở nơi khác gửi tới) vẫn hiện chữ.
	var flat := card("Thư")
	flat.erase("sections")
	flat.erase("tags")
	var panel:Control = await open(VIEWS[0],{"main":flat,"other":{},"actions":[]})
	check(spot(panel,"Né tránh: +250 điểm")!=null,"thẻ không có mục thì mất chữ")
	panel.free()
	if failures==0:
		print("PASS item card: mục, giá trị căn phải, chênh lệch, nhãn, tên dài ở %d cỡ màn"%VIEWS.size())
	quit(mini(failures,1))
