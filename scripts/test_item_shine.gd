extends SceneTree
# Ánh sáng ở đầu thẻ chi tiết (KiemTheMobile#447): chạy khi nào, dừng khi nào, lúc nghỉ không tốn gì.
var failures := 0

func check(ok:bool,label:String):
	if not ok:
		failures += 1
		push_error(label)

func _initialize():
	run.call_deferred()

func run():
	var panel:Control = preload("res://src/ui/item_details.gd").new()
	root.add_child(panel)
	var row := {"name":"Liên +14","title":"Liên","forge":14,"icon":"","color":Color.YELLOW,"quality":"yellow","units":18,"author":"","price":"","tags":[],"sections":[]}
	var plain := row.merged({"forge":0,"units":0},true)
	var data := {"main":row,"other":row,"actions":[]}
	panel.display(data,{},{})
	check(panel.cards.all(func(card): return card.shine==null),"chưa có bộ hình thì không thêm gì")
	for card in panel.cards:
		card.shine = card.add(card.box,card.Shine.new(),Rect2())
		card.shine.stars = card.stars
	panel.display(data,{},{})
	var glow = panel.cards[0].shine
	expect(panel,[true,true],"mở hai thẻ")
	check(glow.spark!=Vector2.INF,"có mức cường hóa thì có chỗ chớp")
	glow.timer.stop()
	glow.timer.timeout.emit()
	check(glow.visible and glow.is_processing(),"tới giờ thì chạy")
	glow._process(glow.RUN/2)
	check(glow.visible,"nửa chừng chưa nghỉ")
	glow._process(glow.RUN)
	check(not glow.visible and not glow.is_processing(),"chạy xong thì ẩn, không _process")
	check(is_equal_approx(glow.timer.wait_time,glow.BEAT-glow.RUN),"nghỉ hết nhịp")
	glow.timer.timeout.emit()
	panel.calm = true
	expect(panel,[false,false],"giảm chuyển động")
	panel.display(data,{},{})
	expect(panel,[false,false],"mở món khác khi đang giảm chuyển động")
	panel.calm = false
	expect(panel,[true,true],"bỏ giảm chuyển động")
	panel.hide()
	expect(panel,[false,false],"đóng khung")
	panel.display({"main":plain,"other":{},"actions":[]},{},{})
	expect(panel,[false,false],"món không có sao và chưa cường hóa")
	panel.free()
	if not failures:
		print("PASS item shine: mở, chạy, nghỉ, giảm chuyển động, đóng, món thường")
	quit(mini(failures,1))

func expect(panel:Control,on:Array,label:String):
	for i in 2:
		var glow = panel.cards[i].shine
		check(glow.playing==on[i] and glow.timer.is_stopped()!=on[i],"%s: thẻ %d"%[label,i])
		check(not glow.visible and not glow.is_processing(),"%s: thẻ %d còn vẽ"%[label,i])
