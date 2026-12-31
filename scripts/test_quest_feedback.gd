extends "test_hud_effects.gd"
# Phản hồi của nhiệm vụ, phần thưởng, câu báo và chat (KiemTheMobile#416). Tin nhiệm vụ đi từ driver qua đúng đường của client.
const PanelView = preload("res://src/ui/contract/panel_view.gd")
var mini
var bloom

func quest(done:bool,extra:={}) -> Dictionary:
	return {"id":100,"db":8,"title":"[Chính] Tìm người","detail":"Gặp Bạch Thu Lâm","progress":"1/1" if done else "0/1","done":done,"goal":{}}.merged(extra,true)

func tell(command:int,data):
	scene.link.driver.task_events.append({"command":command,"data":data})
	scene.paint()

func show(panel:String,data:Dictionary):
	var next := PanelView.new()
	next.panel = panel
	next.data = data
	scene.ui.panels().show(next)

func run():
	DirAccess.make_dir_recursive_absolute(base)
	var art := main_art()
	art.merge(fresh("chuyen-dong",["vet_muc","dau_an"]))
	begin(art,["jade_click","paper_touch","wooden_knock","silk_whoosh","brush_stroke","seal_impact","jade_chime","golden_shimmer"])
	mini = scene.view.team.mini
	bloom = scene.view.clicks.bloom
	scene.paint()
	await wait(0.1)
	heard()
	await check_quests()
	await check_covered()
	await check_quick()
	await check_tracker()
	check_rewards()
	await check_notice()
	await check_chat()
	check_watching()
	finish("quest feedback","accept, seal, covered seal, cancel, login, ready, rewards, notice, chat, spectator")

func check_quests():
	scene.link.driver.task_events.append({"command":104,"tasks":[],"history":[]})
	scene.paint()
	check(heard()==[[],0],"danh sách nhiệm vụ lúc vào game không được kêu")
	tell(125,{1:8,2:100,3:0})
	check(heard()==[["brush_stroke"],0],"nhận nhiệm vụ phải có tiếng bút, không rung")
	tell(125,{1:-5,2:0,3:0})
	check(heard()==[[],0],"server từ chối nhiệm vụ thì phải im")
	tell(156,{1:8,2:100,3:0})
	tell(139,[8,100,-1,0,0])
	tell(139,[8,100,3,0,0])
	check(heard()==[[],0] and not mini.seal.visible,"hủy hoặc đổi tiến độ không được báo xong")
	scene.data.tasks = [quest(true)]
	scene.paint()
	mini.track(mini.tracked[0])
	check(scene.view.team.mini.events.size()==1,"bấm thẻ nhiệm vụ phải mở chi tiết")
	mini.events.clear()
	scene.data.tasks = [quest(false,{"db":9,"id":101,"title":"[Chính] Kế tiếp"})]
	tell(139,[8,100,-2,0,0])
	check(mini.tracked[0].id==100,"dấu phải nằm trên nhiệm vụ vừa xong, không phải nhiệm vụ kế tiếp")
	mini.track(mini.tracked[0])
	check(mini.events.is_empty(),"nhiệm vụ đã trả không được mở chi tiết nữa")
	check(mini.seal.visible and heard()==[[],0],"trả xong phải có dấu, tiếng chờ tới lúc dấu chạm")
	await wait(0.4)
	check(heard()==[["seal_impact"],0] and mini.seal.modulate.a==1,"dấu chạm giấy phải kêu một lần")
	await wait(2.3)
	check(not mini.seal.visible and not mini.frame.offset_transform_enabled,"dấu đóng xong mà chưa ẩn hoặc bảng chưa về chỗ")
	scene.paint()
	check(mini.tracked[0].id==101 and heard()==[[],0],"dấu tan rồi phải tới nhiệm vụ kế tiếp")
	mini.tab.button_pressed = true
	scene.paint()
	tell(139,[8,100,-2,0,0])
	check(heard()==[["seal_impact"],0] and not mini.seal.visible,"đang xem tổ đội thì chỉ kêu, không đóng dấu lên bảng khác")
	mini.quests.button_pressed = true
	scene.paint()
	scene.ui.feel(true,true)
	tell(139,[8,100,-2,0,0])
	await wait(0.05)
	check(mini.seal.visible and mini.seal.offset_transform_scale.x<=1 and mini.frame.offset_transform_position==Vector2.ZERO,"giảm chuyển động mà dấu còn rơi hoặc bảng còn nảy")
	await wait(0.4)
	tell(139,[9,101,-2,0,0])
	await wait(0.4)
	check(heard()==[["seal_impact","seal_impact"],0],"xong hai nhiệm vụ liền nhau phải kêu đủ")
	scene.ui.feel(true,false)
	await wait(2.3)

	tell(139,[9,101,-2,0,0])
	mini.reset()
	check(not mini.seal.visible and mini.tracked.is_empty(),"rời game lúc đang đóng dấu mà nhiệm vụ cũ còn lại")
	heard()

func talk(open:bool):
	scene.view.show_dialog(talks[0].duplicate(true) if open else {"close":true})
	scene.paint()

# Trả nhiệm vụ mà NPC nói tiếp ngay: dấu chờ hội thoại đóng rồi mới đóng (KiemTheMobile#440).
func check_covered():
	scene.data.tasks = [quest(true)]
	scene.paint()
	scene.data.tasks = [quest(false,{"db":9,"id":101,"title":"[Chính] Kế tiếp"})]
	tell(139,[8,100,-2,0,0])
	await wait(0.05)
	talk(true)
	check(scene.view.dialogue.is_visible_in_tree() and not mini.seal.visible,"hội thoại mở đè lên bảng mà dấu vẫn đóng bên dưới")
	for i in 3:                                              # nhiệm vụ thứ hai trả xong lúc còn nói chuyện
		tell(139,[9,101,-2,0,0]) if i==1 else scene.paint()
		await wait(0.2)
	check(not mini.seal.visible and heard()[0].count("seal_impact")==0 and mini.tracked[0].id==101,"còn nói chuyện thì chưa đóng dấu, chưa kêu, bảng ghi nhiệm vụ vừa trả")
	talk(false)
	for i in 5:
		await wait(0.1)
		scene.paint()
	check(mini.seal.visible and mini.tracked[0].id==101,"đóng hội thoại rồi phải thấy dấu trên nhiệm vụ vừa xong")
	await wait(0.4)
	check(heard()[0].count("seal_impact")==1 and mini.seal.modulate.a==1,"hai nhiệm vụ xong trong lúc nói chuyện chỉ đóng một dấu")
	await wait(2.0)
	scene.paint()
	check(not mini.seal.visible and mini.tracked[0].id==101,"dấu tan rồi phải tới nhiệm vụ kế tiếp")
	# Nói chuyện quá lâu thì bỏ dấu, bảng nhiệm vụ cập nhật bình thường.
	talk(true)
	tell(139,[9,101,-2,0,0])
	scene.data.tasks = [quest(false,{"db":10,"id":102})]
	mini.due = Time.get_ticks_msec()-1
	scene.paint()
	talk(false)
	await wait(0.5)
	scene.paint()
	check(not mini.seal.visible and heard()[0].count("seal_impact")==0 and mini.tracked[0].id==102,"dấu cũ quá hạn mà còn hiện")
	scene.data.tasks = []
	scene.paint()
	heard()

func turn_in(row:Dictionary,next:Dictionary):
	scene.data.tasks = [row.merged({"done":true},true)]
	scene.paint()
	scene.data.tasks = [next]
	tell(139,[row.db,row.id,-2,0,0])

# Trả ba nhiệm vụ liền nhau, mở lại hội thoại khi dấu trước chưa tan: dấu nào nằm trên tên nhiệm vụ đó (KiemTheMobile#440).
func check_quick():
	var rows := range(4).map(func(i): return quest(false,{"db":20+i,"id":200+i,"title":"[Chính] Việc %d"%i}))
	for covered in [true,false]:
		scene.data.tasks = [rows[0]]
		scene.paint()
		heard()
		for i in 3:
			if covered:
				talk(true)
				await wait(0.1)
				scene.paint()
			turn_in(rows[i],rows[i+1])
			check(mini.tracked[0].id==200+i,"nhiệm vụ %d vừa trả mà bảng ghi nhiệm vụ %d"%[i,mini.tracked[0].id-200])
			if covered:
				check(not mini.seal.visible,"dấu của nhiệm vụ trước còn nằm trên tên nhiệm vụ %d"%i)
				talk(false)
			for j in 6:
				await wait(0.1)
				scene.paint()
			check(mini.seal.visible and mini.tracked[0].id==200+i,"dấu thứ %d không nằm trên đúng nhiệm vụ"%i)
		check(heard()[0].count("seal_impact")==3,"ba nhiệm vụ trả liền nhau phải đủ ba dấu")
		await wait(2.3)
		scene.paint()
		check(not mini.seal.visible and mini.tracked[0].id==203,"dấu cuối tan rồi phải tới nhiệm vụ kế tiếp")
	scene.data.tasks = []
	scene.paint()
	heard()

func check_tracker():
	scene.data.tasks = [quest(false),quest(true,{"db":9,"id":101})]
	scene.paint()
	check(heard()==[[],0],"nhiệm vụ vừa hiện ra đã đủ điều kiện thì không kêu")
	scene.data.tasks = [quest(true),quest(true,{"db":9,"id":101})]
	scene.paint()
	check(heard()==[["jade_chime"],0],"vừa đủ điều kiện phải kêu một lần")
	scene.data.tasks = [quest(true,{"detail":"Gặp Bạch Thu Lâm ở Giang Tân"})]
	scene.paint()
	scene.data.tasks = [quest(false)]
	scene.paint()
	scene.data.tasks = [quest(true,{"id":102})]
	scene.paint()
	check(heard()==[[],0],"đổi chữ, lùi tiến độ hoặc sang nhiệm vụ khác không được kêu")
	scene.data.tasks = []
	scene.paint()
	await process_frame

func give(id:int):
	var item := {"id":id,"name":"Món %d"%id,"count":1,"color":Color.WHITE,"icon":[]}
	show("reward",{"item":item})

func check_rewards():
	var rewards = scene.view.rewards
	for id in 5:
		give(id)
	check(heard()==[["golden_shimmer"],0],"nhiều món một đợt chỉ được một tiếng")
	for i in 5:
		rewards._process(rewards.EACH)
	check(rewards.queue.is_empty() and rewards.get_child_count()>0,"món cuối phải còn đang bay")
	give(9)
	check(heard()==[[],0],"món tới khi đợt còn chạy thì không kêu thêm")
	rewards.clear_pending()
	for child in rewards.get_children():
		child.free()
	give(3)
	check(heard()==[["golden_shimmer"],0],"đợt sau phải kêu lại")
	rewards.clear()
	show("gain",{"row":{"text":"Kinh nghiệm +5","money":false}})
	check(heard()==[[],0],"kinh nghiệm tới theo từng con quái nên phải im")

func check_notice():
	var notices = scene.view.notifications
	scene.view.notice("Một câu báo")
	notices._process(0.0)
	var board = notices.board
	check(board.visible and board.material and board.material.get_shader_parameter("quet")==1.0 and not board.offset_transform_enabled,"bảng báo không hiện như mực quét")
	check(heard()==[[],0],"câu báo phải im")
	await wait(0.7)
	check(not board.material and board.modulate.a==1 and bloom.spare.size()==4,"hiện xong bảng báo còn giữ vật liệu")
	scene.view.notice("Câu thứ hai")
	notices._process(0.0)
	check(not board.material,"thêm câu vào bảng đang mở thì không hiện lại từ đầu")
	notices.reset()

func check_chat():
	var chat = scene.view.chat
	await wait(0.3)
	heard()
	chat.open()
	await process_frame
	await process_frame
	check(heard()==[["silk_whoosh"],0],"mở chat phải có tiếng lụa")
	chat.append({1:"Một",3:"Chào",4:5})
	check(heard()==[[],0],"tin chat mới phải im")
	await wait(0.6)
	chat.draft.text = "xin chào"
	chat.change(chat.draft.text)
	var point:Vector2 = chat.send.get_global_transform_with_canvas()*(chat.send.size/2)
	send(point,true)
	send(point,false)
	var told := heard()
	check(chat.draft.text.is_empty() and told[0].size()==1 and told[1]==12,"gửi chat phải có đúng một tiếng, nhận được %s"%[told])
	chat.request_close()
	await process_frame
	await process_frame
	check(heard()==[["silk_whoosh"],0],"đóng chat phải có tiếng lụa")
	await wait(0.4)

func check_watching():
	scene.ui.state.watching = true
	scene.view.clicks.take()
	give(4)
	scene.view.rewards.clear()
	mini.update_tasks([quest(false)])
	mini.update_tasks([quest(true)])
	check(heard()==[[],0],"đang xem bot thì phần thưởng và nhiệm vụ của bot phải im")
	scene.ui.read_only()
	tell(139,[8,100,-2,0,0])
	tell(125,{1:8,2:100,3:0})
	check(scene.ui.state.watching and heard()==[[],0] and not mini.seal.visible,"đang xem bot thì không đóng dấu, không kêu")
