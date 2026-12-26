extends "role_panel_capture.gd"
# Chụp một bảng trong chính client. Chạy như role_panel_capture.gd, thêm --panel=<tên trong OPENERS>.

const OPENERS := {"tiem-nang":"points","nhiem-vu":"quests","hop-thu":"letters","hao-huu":"friends","tan-gau":"chat","phuc-loi":"welfare"}

func run():
	var panel := option("panel")
	if not OPENERS.has(panel):
		push_error("SCRIPT ERROR chọn --panel trong "+str(OPENERS.keys()))
		quit(1)
		return
	if not await enter():
		return
	await call(OPENERS[panel])
	print("PASS captured ",panel)
	quit()

func points():
	var profile = ui.profile
	profile.events.append({"op":"profile"})
	if not await until(func(): return profile.panel.visible,"bảng Nhân Vật"):
		return
	await step(60)
	await click(profile.points)
	await shoot("tiem-nang")
	for row in [0,0,2]:
		await click(profile.allocation.rows[row][2])
	await shoot("tiem-nang-da-cong")

# Nhiệm vụ đang làm của nhân vật giả: số nhiệm vụ của ba món thưởng, có tiến độ.
const QUEST := 113

func more_role() -> Dictionary:
	return {26:[{1:81,2:QUEST,3:0,4:0}],61:[{1:0,2:112}]} if option("panel")=="nhiem-vu" else {}

func quests():
	var book = ui.book
	book.request(0)
	if not await until(func(): return book.panel.visible,"bảng Nhiệm Vụ"):
		return
	await step(20)
	await shoot("nhiem-vu-dau")
	# Đang ở chế độ xem nên không hỏi máy chủ được, lấy thẳng phần chi tiết client tự dựng.
	book.show_detail(client.game.field.book_detail(QUEST))
	book.render_categories()
	await step(10)
	await shoot("nhiem-vu")

# Thư giả đi qua đúng đường của thư máy chủ gửi, sau khi dịch gói tin.
func letters():
	var mail = ui.mail
	var state := {"open":true,"selected":0,"letters":[]}
	mail.receive(state.duplicate(true))
	await shoot("hop-thu-trong")
	var words := ["Thưởng đăng nhập mỗi ngày dành cho nhân sĩ giang hồ","Đấu giá thành công","Thông báo bảo trì","Quà bang hội","Hoàn trả vật phẩm","Lễ vật Tống Kim","Thư cảm ơn"]
	for i in words.size():
		state.letters.append({1:i+1,2:0,3:"Hệ thống" if i%2==0 else "Tst8d72ba10",4:"2026-12-%02d 08:30:00"%(25-i),8:int(i>2),10:0,11:words[i],12:"",13:0,14:0,15:[]})
	state.selected = 1
	state.letters[0].merge({8:1,10:1,12:"Chào nhân sĩ,\n<color=yellow>Quà đăng nhập</color> hôm nay gồm vật phẩm đính kèm bên dưới. "+"Nhớ nhận trước khi thư hết hạn. ".repeat(12),
		13:123456,14:250012003,15:range(8).map(func(i): return {1:i+1,2:GOODS[i%GOODS.size()][1],4:0,9:i+1,10:i%2})},true)
	mail.receive(client.game.field.letter(state))
	await shoot("hop-thu")

func friends():
	var box = ui.friends
	var state := {"open":true,"contacts":[],"requests":[]}
	box.receive(state.duplicate(true),client.ui.state.factions(),client.ui.state.portraits(),ui.hud.textures)
	await shoot("hao-huu-trong")
	for i in 14:
		state.contacts.append({1:i+1,2:1000+i,3:"Tên Dài Nhất Có Thể %d"%(i+1) if i%3==0 else "Tst8d72ba%d"%i,4:180-i*9,5:1+i%5,6:int(i%2==0),10:0,14:i%4})
		state.requests.append({2:2000+i,3:"NguoiMoi%d"%(i+1),5:1+i%5,7:12+i})
	box.receive(state.duplicate(true),client.ui.state.factions(),client.ui.state.portraits(),ui.hud.textures)
	await shoot("hao-huu")
	await click(box.window.press(box.window.slots[1]) if box.window else box.lines.get_child(1).get_child(0))
	await shoot("hao-huu-menu")
	box.popup.hide()
	await click(box.window.press(box.window.QUICK) if box.window else box.tabs[3])
	await shoot("ket-ban-nhanh")

func chat():
	var box = ui.chat
	box.open()
	await shoot("tan-gau-trong")
	for i in 14:
		box.append({1:"Tst8d72ba%d"%i,2:"",3:["Chào cả nhà","Ai đi Bạch Hổ Đường không? #12 #30","Mình đang đứng ở đây, tới nhanh nhé, còn thiếu hai người nữa là đủ đội rồi "+"nhanh lên ".repeat(10)][i%3],4:[5,4,8,3,2,6,0][i%7]})
	await shoot("tan-gau")
	box.target.text = "Tên Dài Nhất Có Thể"
	box.select_channel(7)
	box.toggle_picker()
	await shoot("tan-gau-kenh")
	box.picker.hide()
	box.stickers.show()
	if box.window:
		box.voice.panel.show()
	await shoot("tan-gau-bieu-tuong")

# Gói tin giả của sáu tab Phúc Lợi, dùng chung với test_welfare_window.gd.
static func welfare_packets(ids:Array) -> Dictionary:
	var goods := "|".join(ids.map(func(id): return "%d,%d"%[id,1+id%5]))
	var rewards := ids.map(func(id): return {1:id,2:1+id%5})
	var gifts := {1:range(6).map(func(i): return {1:i+1,2:50000*(i+1),3:goods}),2:"1,2,0,0,0,0:123450000"}
	return {
		637:["rechage_acitivty",{1:gifts,2:gifts,3:{1:rewards,4:"1:0"},4:gifts}],
		541:["every_day_on_line_event",{2:true,3:range(6).map(func(i): return {1:i+1,2:600*(i+1),3:rewards}),4:1300}],
		543:["seven_days_login",{1:range(7).map(func(i): return {1:rewards,2:14,3:i+1}),3:true,4:3}],
		553:["total_day_login_series",{1:range(6).map(func(i): return {1:i+1,2:5*(i+1),3:goods}),3:true,4:12}],
		634:["level_up_gift_config",{1:range(6).map(func(i): return {1:i+1,2:10*(i+1),3:goods}),2:[0]}],
		850:["yue_ka_data",{1:true,2:3,3:"1,2",4:27,5:{1:range(30).map(func(i): return {1:i+1,2:"%d,%d"%[ids[i%ids.size()],i+1]})}}]}

# Gói tin đi qua đúng phần dịch gói của client, như scripts/test_events_checks.gd.
func welfare():
	var box = ui.welfare
	var driver = load("res://src/infra/network/welfare_tabs.gd").new()
	var packets := welfare_packets(GOODS.map(func(row): return row[1]))
	box.open_window(false,ui.hud.textures)
	for code in packets:
		box.choose(code)
		driver.request({"action":"open","kind":code},ROLE)
		driver.receive(code,Proto.encode(packets[code][0],packets[code][1]),12,[],Time.get_ticks_msec())
		box.receive(driver.snapshot(Time.get_ticks_msec()),client.ui.state.items,client.ui.state.icons,ui.hud.textures)
		if code==850 and not box.monthly.cells.is_empty():
			box.choose_day(0)
		await step(10)
		await shoot("phuc-loi-%d"%code)
	box.choose(637)
	for activity in [1,38]:
		box.open_bonus(activity)
		await shoot("phuc-loi-nap-%d"%activity)
