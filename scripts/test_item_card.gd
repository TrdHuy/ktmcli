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

# Mọi chữ đang hiện: của nhãn, và của phần chia mục tự vẽ (page.texts trong item_sheet.gd).
func shown(node:Node) -> Array:
	var found := []
	for child in node.get_children():
		if child is Control and not child.visible:
			continue
		if child is Label or child is RichTextLabel:
			var text:String = child.text if child is Label else child.get_parsed_text()
			if text:
				found.append({"text":text,"rect":at(child),"color":child.get_theme_color("font_color" if child is Label else "default_color"),"node":child})
		if child.get("texts") is Array:
			for row in child.texts:
				found.append({"text":row.text,"rect":child.get_global_transform()*Rect2(row.at,row.line.get_size()),"color":row.color})
		found += shown(child)
	return found

func spot(panel:Control,text:String,box:Control=null):
	for row in shown(box if box else panel):
		if row.text==text:
			return row
	return null

func at(node:Control) -> Rect2:
	return node.get_global_transform()*Rect2(Vector2.ZERO,node.size)

# Phần nhìn thấy của một dòng chữ tự vẽ, trên và dưới, đo từ nét của font.
func ink(row:Dictionary) -> Vector2:
	var server := TextServerManager.get_primary_interface()
	var base:float = row.at.y+row.line.get_line_ascent()
	var span := Vector2(INF,-INF)
	for glyph in server.shaped_text_get_glyphs(row.line.get_rid()):
		if glyph.font_rid.is_valid():
			for point in server.font_get_glyph_contours(glyph.font_rid,glyph.font_size,glyph.index).get("points",[]):
				span = Vector2(minf(span.x,base+point.y),maxf(span.y,base+point.y))
	return span

# Khung cuộn chỉ dừng ở stops, nên không mép nào trong đó được cắt qua dấu trên cao hay chân chữ.
func check_stops(sheet:Control,label:String):
	var count := 0
	for page in sheet.pages.filter(func(node): return node.visible):
		for row in page.texts:
			var span:Vector2 = ink(row)+Vector2.ONE*page.position.y
			count += 1
			var place := Rect2(row.at,row.line.get_size())       # khung của mục không ôm lấy chữ thì cuộn tới là Godot bỏ vẽ cả mục
			check(Rect2(Vector2.ZERO,page.size).grow(12).encloses(place),"%s: \"%s\" nằm ngoài khung của mục, cuộn tới sẽ mất"%[label,row.text])
			for y in sheet.stops:
				check(y<=span.x or y>=span.y,"%s: mép dừng cuộn %.1f cắt qua \"%s\" (%.1f tới %.1f)"%[label,y,row.text,span.x,span.y])
	check(count>10,"%s: không đo được chữ nào"%label)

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
	var compare := part("compare","So sánh chênh lệch",[row("Né tránh","+44 điểm","ffffff",1),row("May mắn","-20 điểm","ffffff",-1),
		row("Thời gian bị bỏng","-109","ffffff",1),row("Xác suất bị bỏng","+30","ffffff",-1)],"(so với trang bị đang dùng)")
	var long := "Thủy Hoàng Chiến Thần Minh Nguyệt Hương Nang - Chí mạng - Chưa cường hóa"
	for view in VIEWS:
		var panel:Control = await open(view,{"main":card("Quần Điểu Liên",[compare]),"other":card("Kim Long Băng Thạch Liên - Chí mạng"),"actions":[{"label":"Trang bị","intent":{}}]})
		var main:Control = panel.cards[0].box
		var other:Control = panel.cards[1].box
		var screen := Rect2(Vector2(-1,-1),view+Vector2(2,2))
		for box in [main,other]:
			check(screen.encloses(at(box)),"%s: thẻ ra ngoài màn"%view)
			for text in ["Tài phú","Yêu cầu trang bị","Dùng cho","Thuộc tính","32247.3600","Môn phái hệ Kim","Hạng Liên","Không thể phân giải","+14"]:
				var node = spot(panel,text,box)
				check(node!=null,"%s: không có khối chữ riêng \"%s\""%[view,text])
				if node:
					check(at(box).encloses(node.rect),"%s: \"%s\" tràn khung"%[view,text])
		var name = spot(panel,"Né tránh:",main)
		var value = spot(panel,"+250 điểm",main)
		var second = spot(panel,"+20 điểm",main)
		check(name!=null and value!=null and second!=null,"%s: tên và giá trị thuộc tính không tách riêng"%view)
		if name and value and second:
			check(absf(name.rect.position.y-value.rect.position.y)<1,"giá trị không cùng hàng với tên")
			check(absf(value.rect.end.x-second.rect.end.x)<1 and value.rect.position.x>at(main).get_center().x,"giá trị không căn phải")
		var up = spot(panel,"+44 điểm",main)
		var down = spot(panel,"-20 điểm",main)
		check(up!=null and down!=null and spot(panel,"+44 điểm",other)==null,"%s: mục so sánh phải ở thẻ đang xem, chỉ ở đó"%view)
		if up and down:
			var good:Color = up.color
			var bad:Color = down.color
			check(good.g>good.r and bad.r>bad.g,"tăng phải xanh, giảm phải đỏ")
		# Chỉ số càng thấp càng tốt: màu theo change (hơn hay kém), không theo dấu của con số.
		var burn = spot(panel,"-109",main)
		var chance = spot(panel,"+30",main)
		check(burn!=null and chance!=null,"%s: thiếu dòng chỉ số càng thấp càng tốt"%view)
		if up and down and burn and chance:
			check(burn.color==up.color and chance.color==down.color,"màu chênh lệch theo dấu chứ không theo lợi hại")
		check(spot(panel,"Hiện tại",other)!=null and spot(panel,"Hiện tại",main)==null,"dải \"Hiện tại\" chỉ ở thẻ đang mặc")
		panel.free()
		panel = await open(view,{"main":card(long),"other":{},"actions":[]})
		var title = spot(panel,long)
		check(title!=null and at(panel.cards[0].box).encloses(title.rect) and title.node.get_line_count()*title.node.get_line_height()<=title.node.size.y+60 and not title.node.clip_text,"%s: tên dài bị cắt"%view)
		check(title==null or not title.rect.intersects(spot(panel,"+14").rect),"%s: tên dài đè lên mức cường hóa"%view)
		panel.free()
	# Dấu trên cao và chân chữ ở mọi loại dòng: hàng đơn, câu xuống dòng, tên với giá trị, tiêu đề, nhãn.
	var tall := "ỂỖẮỰ gỵjặ (ỗ,ể) "
	var deep := card(tall,[part("compare",tall,[row(tall,"gỵ"+tall,"ffffff",1)],tall),part("intro",tall,[row(tall.repeat(9)),row(tall,tall.repeat(5))]),part("set",tall,[],tall.repeat(6))])
	deep.tags = range(9).map(func(i): return {"text":tall,"is_type":i==0})
	var cut:Control = await open(VIEWS[3],{"main":deep,"other":{},"actions":[]})
	check_stops(cut.cards[0].body,"chữ có dấu")
	cut.free()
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
