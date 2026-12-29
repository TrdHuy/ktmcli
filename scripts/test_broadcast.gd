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
	# Đếm ngược thì đổi số giây ngay trên dòng cũ, kể cả khi đang chờ lượt hay có câu khác xen giữa (#409).
	var ride := "Không thể thay đổi trạng thái cưỡi ngựa lúc này, hãy chờ %d giây rồi thử lại!"
	for left in [5,4]:
		panel.push(ride%left)
	panel.push("Khác")
	panel._process(1)
	panel.push(ride%3)
	assert(said(panel)==[ride%3,"Khác"] and panel.messages[0].age==0 and panel.messages[0].count==1,str(said(panel)))
	panel.reset()
	for text in ["A","B","C","Đợt tiếp theo sẽ bắt đầu sau 9 giây.","Đợt tiếp theo sẽ bắt đầu sau 8 giây."]:
		panel.push(text)
	assert(panel.pending.size()==1 and panel.pending[0].text.contains("8 giây"))
	panel.reset()
	for text in ["Nhận 10 vàng","Nhận 20 vàng"]:
		panel.push(text)
	assert(said(panel).size()==2)
	panel.reset()
	for text in ["Hiệu lực thêm 10 giây","Hiệu lực thêm 20 giây"]:
		panel.push(text)
	assert(said(panel).size()==2)
	panel.reset()
	for text in ["Đợt thứ 1 sẽ bắt đầu sau 5 giây","Đợt thứ 2 sẽ bắt đầu sau 5 giây"]:
		panel.push(text)
	assert(said(panel).size()==2)
	panel.reset()
	# Câu đếm ngược mới lại mỗi giây không giữ chỗ của câu đang chờ.
	for text in [ride%5,"B","C","D"]:
		panel.push(text)
	panel._process(1)
	panel.push(ride%4)
	panel._process(1)
	assert(said(panel)==["B","C","D"],str(said(panel)))
	panel.reset()
	# Đỉnh màn hẹp thì thu bề rộng, hẹp quá thì nằm ngay trên khung chat.
	panel.avoid = [Rect2(0,0,800,300),Rect2(1430,0,800,300)]
	panel.bed = Rect2(800,900,600,140)
	panel.push("Câu dài phải xuống dòng cho vừa khoảng trống. ".repeat(3))
	panel._process(0)
	assert(panel.board.position.y==panel.GAP and panel.board.position.x>=800 and panel.board.get_rect().end.x<=1430,str(panel.board.get_rect()))
	panel.reset()
	panel.avoid = [Rect2(0,0,950,300),Rect2(1280,0,950,300)]
	panel.push("Câu dài phải xuống dòng cho vừa khoảng trống. ".repeat(3))
	panel._process(0)
	assert(is_equal_approx(panel.board.get_rect().end.y,900-panel.GAP),str(panel.board.get_rect()))
	# Dòng "Tự động đánh" thì chừa khi còn chỗ, hết chỗ mới che.
	panel.faint = [Rect2(900,700,400,60)]
	panel._process(0)
	assert(is_equal_approx(panel.board.get_rect().end.y,900-panel.GAP) and not panel.board.get_rect().intersects(panel.faint[0]),str(panel.board.get_rect()))
	panel.faint = [Rect2(900,20,400,60),Rect2(900,850,400,40)]
	panel._process(0)
	assert(is_equal_approx(panel.board.get_rect().end.y,900-panel.GAP) and panel.board.get_rect().intersects(panel.faint[1]),str(panel.board.get_rect()))
	panel.reset()
	panel.avoid = []
	panel.push("Ngắn")
	panel.faint = [Rect2(900,0,400,60)]
	panel._process(0)
	assert(is_equal_approx(panel.board.get_rect().end.y,900-panel.GAP),str(panel.board.get_rect()))
	panel.faint = []
	panel.avoid = []
	panel.bed = Rect2()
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
