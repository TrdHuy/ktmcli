extends "role_panel_capture.gd"
# Chụp một bảng trong chính client. Chạy như role_panel_capture.gd, thêm --panel=<tên trong OPENERS>.

const OPENERS := {"tiem-nang":"points","nhiem-vu":"quests","hop-thu":"letters"}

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
