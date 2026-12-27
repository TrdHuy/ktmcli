extends RefCounted

# Exercise the roster and creation callbacks through the actual UI and
# initialization protocol. The test transport never opens a connection.
# Tên bị từ chối thì máy chủ vẫn giữ kết nối: báo xong ở lại màn tạo, giữ giới tính và tên để sửa (KiemTheMobile#355).
static func refuse_names(session,form,flow,Words):
	form.choose_body(1)
	form.nickname.text = "Pfull130"
	for reply in ["-1:$$$$$","-4:$$$$$"]:
		session.driver.replies[102] = reply.to_utf8_buffer()
		form.submit()
		var action:Dictionary = form.drain().pop_front()
		assert(flow.decide(action)=="create" and action.nickname=="Pfull130" and action.sex==1)
		await session.perform(action.op,action)
		assert(session.phase=="creation" and session.driver.identity=="12:fixture" and session.driver.villages==[6,7])
		var dialog:Dictionary = Words.session(session.phase,session.driver.failure,session.driver.failure_title)
		assert(dialog.title=="Lỗi thao tác" and dialog.content.contains("đã tồn tại") and dialog.ok=={})
		flow.phase = session.phase
		form.display(session.phase,session.driver.choices(),[{"id":6,"label":"A"},{"id":7,"label":"B"}])
	form.choose_body(0)

# Máy chủ đầy hoặc mất kết nối trong lúc tạo thì vẫn báo rồi rời màn nhân vật.
static func leave_creation(root,Session,Transport):
	for reply in ["-2:$$$$$",""]:
		var session = Session.new()
		session.driver.free()
		var driver = Transport.new()
		session.driver = driver
		root.add_child(session)
		session.phase = "creation"
		driver.identity = "12:fixture"
		driver.villages = [6]
		driver.replies[102] = reply.to_utf8_buffer()
		await session.perform("create",{"nickname":"NewRole","sex":0,"village":6})
		assert(session.phase==("role_error" if reply else "guest"))
		assert(driver.gate.message.contains("đã đầy") if reply else driver.failure==session.LOST)
		session.free()

static func run(root,Session,Transport,Form,Flow,Proto,Words):
	for creating in [false,true]:
		var session = Session.new()
		session.driver.free()
		var driver = Transport.new()
		session.driver = driver
		root.add_child(session)
		var form = Form.new()
		root.add_child(form)
		var flow = Flow.new()
		session.phase = "roster"
		flow.phase = "roster"
		driver.identity = "12:fixture"
		var roster := "1:10$0$0$First$5$0$|20$1$0$Second$4$0$"
		assert(driver.receive_roster(roster))
		form.display(session.phase,driver.choices())
		assert(form.picker.selected==0)
		var id := 30 if creating else 20
		if creating:
			form.picker.slots[2].button.pressed.emit()
			var vacancy:Dictionary = form.drain().pop_front()
			assert(flow.decide(vacancy)=="new_role")
			driver.replies[40000] = "6:7".to_utf8_buffer()
			await session.perform(vacancy.op,vacancy)
			assert(session.phase=="creation" and driver.requests==[[40000,"12:fixture"]])
			flow.phase = session.phase
			form.display(session.phase,driver.choices(),[{"id":6,"label":"A"},{"id":7,"label":"B"}])
			assert(not form.picker.visible and form.village.get_selected_id()==6)
			await refuse_names(session,form,flow,Words)
			form.nickname.text = "NewRole"
			driver.replies[102] = (roster+"|30$0$0$NewRole$1$0$").to_utf8_buffer()
		else:
			form.picker.slots[1].button.pressed.emit()
			assert(form.picker.selected==1)
		form.submit()
		var action:Dictionary = form.drain().pop_front()
		assert(flow.decide(action)==("create" if creating else "select"))
		assert(flow.decide(action)=="")
		driver.replies[104] = Proto.encode("role_data",{1:id,2:"NewRole" if creating else "Second",12:6,13:18,14:27})
		driver.replies[105] = ("%d:1"%id).to_utf8_buffer()
		await session.perform(action.op,action)
		assert(session.phase=="loading_region" and driver.role_id==id and driver.map_id==6)
		assert(driver.spawn==Vector2(18,27) and driver.role_name==("NewRole" if creating else "Second"))
		var commands:Array = driver.requests.map(func(entry): return entry[0])
		assert(commands==([40000,102,102,102,104,105] if creating else [104,105]))
		assert(driver.requests[-2][1].get_slice(":",1)==str(id))
		assert(driver.requests[-1][1].get_slice(":",0)==str(id))
		form.free()
		session.free()
	await leave_creation(root,Session,Transport)
	print("PASS role manager selects existing and newly created roles before clock sync")
