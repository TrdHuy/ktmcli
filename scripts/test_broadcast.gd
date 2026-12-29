extends SceneTree

func _initialize():
	verify.call_deferred()

func said(panel) -> Array:
	return panel.messages.map(func(entry): return entry.node.get_parsed_text())

# Một bảng cho mọi câu (KiemTheMobile#405).
func check_board(panel):
	panel.reset()
	panel.layout(Vector2(2230,1080))
	assert(not panel.board.visible)
	# Câu trùng liền nhau thì gộp và sống lại từ đầu; khác nhau thì xuống dòng mới.
	panel.push("A")
	panel._process(4)
	panel.push("A")
	panel.push("A")
	assert(said(panel)==["A x3"] and panel.messages[0].age==0)
	panel._process(0)
	var short:float = panel.board.size.y
	panel.push("B")
	panel.push("A")
	assert(said(panel)==["A x3","B","A"])
	panel._process(0)
	assert(is_equal_approx(panel.board.size.y,short*3) and panel.get_children().count(panel.board)==1)
	# Đầy thì câu khác chờ, không câu nào mất, câu trùng trong hàng chờ cũng gộp.
	for text in ["C","D","C"]:
		panel.push(text)
	assert(said(panel)==["A x3","B","A"])
	panel._process(1.4)
	assert(said(panel).size()==3 and said(panel)[2]=="A")
	panel._process(0.2)
	assert(said(panel)==["A","C x2","D"],str(said(panel)))
	# Dòng cũ mờ trước, dòng mới còn rõ; hết dòng thì bảng ẩn.
	panel.reset()
	panel.push("Cũ")
	panel._process(3)
	panel.push("Mới")
	panel._process(3)
	assert(is_equal_approx(panel.messages[0].node.modulate.a,0.5) and panel.messages[1].node.modulate.a==1 and panel.board.modulate.a==1)
	panel._process(2.5)
	assert(said(panel)==["Mới"] and is_equal_approx(panel.board.size.y,short) and panel.board.modulate.a<1)
	panel._process(3)
	assert(not panel.board.visible and panel.board.get_child_count()==0)
	# Vướng chỗ không được che thì xuống ngay dưới, hết vướng thì đứng yên, lần sau lại ở mép trên.
	panel.push("Cao")
	panel._process(0)
	assert(panel.board.position.y==panel.GAP)
	panel.avoid = [Rect2(900,20,400,80),Rect2(0,110,2230,200),Rect2(0,340,300,300)]
	panel._process(0)
	assert(panel.board.position.y==310+panel.GAP)
	panel.avoid = []
	panel._process(0)
	assert(panel.board.position.y==310+panel.GAP)
	panel.reset()
	panel.push("Cao")
	panel._process(0)
	assert(panel.board.position.y==panel.GAP)
	panel.reset()
	# Dải chạy ngang cũng là chỗ phải tránh.
	panel.broadcast("Dải")
	panel._process(0)
	for i in 3:
		panel.push("Rất dài nên phải xuống dòng để bảng cao tới dải chạy ngang, %d. "%i+"Thử ".repeat(20))
	panel._process(0)
	assert(not panel.board.get_rect().intersects(panel.marquee.get_rect()))

func verify():
	var panel = preload("res://src/ui/notifications.gd").new()
	root.add_child(panel)
	panel.layout(Vector2(2230,1080))
	panel.push("<color=#ffcc00>Mở</color> [b]")
	panel.push("Thử nghiệm ".repeat(11))
	await process_frame
	panel._process(0)
	var first:RichTextLabel = panel.messages[0].node
	var last:RichTextLabel = panel.messages[1].node
	assert(first.get_parsed_text()=="Mở [b]" and first.text.contains("[color=#ffcc00]"))
	assert(first.size.x==700 and first.get_theme_font_size("normal_font_size")==30)
	assert(last.size.y==last.get_content_height() and first.size.y==first.get_content_height())
	assert(last.size.y>first.size.y and first.get_rect().end.y==last.position.y)
	assert(first.get_parent()==panel.board and last.get_parent()==panel.board)
	assert(panel.board.get_rect().get_center().x==1115 and panel.board.size.y==first.size.y+last.size.y)
	panel.layout(Vector2(1115,540))
	await process_frame
	panel._process(0)
	assert(last.size.x==350)
	check_board(panel)
	panel.reset()
	panel.layout(Vector2(2230,1080))
	assert(panel.marquee.position.is_equal_approx(Vector2(527.5,222.566895)))
	panel.broadcast("<color=red>Test</color> [b]")
	panel.broadcast("Next")
	panel._process(0.5)
	assert(panel.marquee.visible and panel.caption.get_parsed_text()=="Test [b]")
	assert(panel.caption.text.contains("[color=red]") and panel.distance==1037)
	assert(panel.caption.get_content_width()>0)
	panel.layout(Vector2(1115,540))
	assert(panel.marquee.scale==Vector2(0.5,0.5))
	panel._process(10)
	assert(panel.gap==2 and panel.distance==1137)
	panel._process(1.99)
	assert(panel.waiting.size()==1)
	panel._process(0.02)
	assert(panel.caption.get_parsed_text()=="Next")
	panel._process(10)
	panel._process(2)
	assert(not panel.marquee.visible and not panel.is_processing())
	panel.free()
	print("PASS scrolling broadcast")
	quit()
