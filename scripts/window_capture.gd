extends "role_panel_capture.gd"
# Chụp một bảng trong chính client. Chạy như role_panel_capture.gd, thêm --panel=<tên trong OPENERS>.

const OPENERS := {"tiem-nang":"points","nhiem-vu":"quests","hop-thu":"letters","hao-huu":"friends","tan-gau":"chat","phuc-loi":"welfare",
	"hanh-trang":"satchel","chan-dung-ky-nang":"pictures","man-chinh":"main_screen"}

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
	if option("panel")=="hanh-trang":
		return {7:9997646,32:9999793,25:100,40:10000000,41:10019200,27:belongings()}
	if option("panel")=="chan-dung-ky-nang":
		return fighter()
	if option("panel")=="man-chinh":
		return fighter().merged({16:130,18:60,20:210,9:700,44:1000,26:[{1:81,2:QUEST,3:0,4:0}],61:[{1:0,2:112}]})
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

# Túi đồ của nhân vật giả: mỗi bậc sao một trang bị, thêm vật phẩm thường, món khóa và món có hạn dùng.
func belongings() -> Array:
	var field = client.game.field
	var gear := {}
	var goods := []
	for id in field.items:
		var item:Dictionary = field.items[id]
		if not field.icons.has(item.IconBundleDir+"/"+item.Icon):
			continue
		if item.IsEquip:
			for level in [0,8,16]:
				var units:int = field.rating.calculate(item,level,{}).get("StarLevel",0)
				if units and not gear.has(units):
					gear[units] = [int(id),level]
		elif goods.size()<200 and (item.IsMedicine or item.IsScriptItem):
			goods.append([int(id),0])
	var picks := []
	for units in range(1,21):
		if gear.has(units):
			picks.append(gear[units])
	picks.append_array(range(20).map(func(i): return goods[i*7%goods.size()]))
	print("BAG_STARS ",gear.keys())
	return range(picks.size()).map(func(i): return {1:500+i,2:picks[i][0],3:-1,4:picks[i][1],
		6:"2027-06-01 08:30:00" if i%9==4 else "",7:0,9:1 if i<gear.size() else 1+i*37%250,10:i%3%2,11:i*3%53,12:100-i*9%90,13:1+i%5})

func satchel():
	var bag = ui.bag
	ui.wallet(["Bạc khóa  1001 Vạn 9200","Bạc  999 Vạn 9793","Đồng  999 Vạn 7646","Đồng khóa  1000 Vạn"])
	ui.open_bag(client.game.desk.bag_cells())
	await step(20)
	await shoot("hanh-trang")
	bag.scroll.scroll_horizontal = 100000
	await shoot("hanh-trang-cuoi")
	var popup = bag.prompt
	popup.ask({"action":"discard","item":{"count":1}},"Vô Hạn Truyền Tống Phù(7 Ngày)")
	await shoot("vut-bo")
	popup.hide()
	popup.ask({"action":"split","item":{"count":196}},"Nhập số lượng muốn tách")
	await shoot("tach")
	popup.hide()
	bag.hide()
	ui.message_box.present({1:0,2:0,3:"Thông báo",4:"<color=#24c1ff>[Thiên Hạ Đệ Nhất]</color> mời nhân sĩ gia nhập bang hội. Sau khi vào bang, <color=yellow>gia tộc cũ</color> sẽ được giữ nguyên chức vụ, "
		+"cống hiến cá nhân tính lại từ đầu và phải chờ <color=green>24 giờ</color> mới được nhận phúc lợi. Có đồng ý không?",5:["1"]})
	await shoot("cau-dai")
	ui.message_box.dismiss()
	ui.pin_box.present({1:0,2:2,3:"",4:"Nhập mật khẩu cấp 2",5:[],"pin":true})
	await shoot("mat-khau")
	ui.pin_box.dismiss()
	ui.message_box.present({1:0,2:0,3:"",4:"Không có tiêu đề và chỉ có một nút.",5:["0"]})
	await shoot("mot-nut")

# Nhân vật Thiên Vương cấp 120 cầm thương, bốn chiêu cuối chưa học. Hai trong bốn hiệu ứng là suy yếu và choáng, không phải
# kỹ năng môn phái nên luôn giữ hình cũ.
const SKILLS := [38,40,41,45,43,256,46,49,47,259,823,824]
const EFFECTS := [46,49,100001,100004]

func fighter() -> Dictionary:
	return {5:120,24:1,28:SKILLS.map(func(id): return {1:id,2:id,3:10 if SKILLS.find(id)<8 else 0,4:0,5:0,6:0,7:true}),
		30:"38|43|46|41|47|-1|-1|-1|-1|-1",31:"826_1"}

# Bốn hiệu ứng đang chạy và một chiêu đang hồi.
func busy():
	var hero = client.frame.hero
	var status = client.game.field.effects
	var skills:Dictionary = client.game.field.spells.data.skills
	for id in EFFECTS:
		status.receive(skills,client.game.field.effect_tables.icons,{2:id,3:0,4:client.game.desk.server_ms,5:900000,6:5,7:1,8:""},client.game.desk.server_ms)
	for row in hero.learned:
		if row[2]==43:
			row.merge({4:client.game.desk.server_ms,5:200000},true)
	await step(200)

func members(count:int) -> Dictionary:
	var faces:Array = client.ui.state.portraits().keys()
	var result := {}
	for i in count:
		result[ROLE+i] = {"name":"Tst8d72ba%d"%i,"level":120-i,"map":6,"x":7800,"y":3400,"hp":300-i*40,"max_hp":350,"portrait":int(faces[i*2]),
			"faction":1+i,"sex":0,"outfit":{1:-1,3:-1,0:-1,15:-1},"forge":0,"series":0}
	return result

func main_screen():
	var state = client.ui.state
	var art:Dictionary = ui.hud.textures
	await busy()
	for line in ["[Hệ thống] Chiến trường Tống Kim đã chính thức bắt đầu","Tst8d72ba3: ai đi Bạch Hổ Đường không?"]:
		ui.chat.preview.add_line(line).append_text(line)
	await shoot("man-chinh")
	# Chữ và nút trên cảnh sáng nhất và tối nhất.
	var scene := ColorRect.new()
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(scene)
	ui.move_child(scene,0)
	for ground in {"sang":Color("e9e4d2"),"toi":Color("0d1114")}:
		scene.color = {"sang":Color("e9e4d2"),"toi":Color("0d1114")}[ground]
		await shoot("nen-"+ground)
	scene.queue_free()
	await click(ui.bottom.toggle)
	await step(40)
	await shoot("menu")
	await click(ui.bottom.toggle)
	await step(40)
	ui.profile.modes.show()
	await shoot("pk")
	ui.profile.modes.hide()
	ui.top_functions.slide(false)
	ui.radar.toggle()
	ui.team.mini.slide(true)
	await step(40)
	await shoot("thu-gon")
	ui.top_functions.slide(true)
	ui.radar.toggle()
	ui.team.mini.slide(false)
	await step(40)
	ui.team.me = ROLE
	ui.team.receive({"id":1,"leader":ROLE,"members":members(2),"requests":{},"invite":{},"tip":""},state.factions(),state.portraits(),art,state.tables.get("maps",{}))
	ui.team.mini.tab.button_pressed = true
	await step(5)
	# Từ đây dựng tay những thứ cần trận đánh thật, nên dừng client lại.
	client.process_mode = Node.PROCESS_MODE_DISABLED
	ui.caption.display(ui.caption.size,art.get("decoration"),true,true)
	ui.monster_face.display(5000,{5000:{1:5000,2:"Hổ Vàng",4:2,5:12,9:210,10:350}},state.elements,art,0,true,true)
	ui.bottom.set_locked(true)
	var bar = ui.hud.skill_bar
	bar.mode = bar.keys.size()+2
	bar.directional = true
	bar.queue_redraw()
	await shoot("muc-tieu-quai")
	ui.monster_face.hide()
	ui.bottom.set_locked(false)
	bar.mode = bar.keys.size()+3
	bar.directional = false
	bar.queue_redraw()
	ui.nearby.target.display(4000,{4000:{1:4000,2:"Tên Dài Nhất Có Thể",3:0,4:3,5:118,16:260,17:350,18:0,19:0,24:1002}},{},state.factions(),state.portraits(),state.elements,art,true,true)
	await shoot("muc-tieu-nguoi")

func pictures():
	var state = client.ui.state
	var art:Dictionary = ui.hud.textures
	await busy()
	await shoot("man-chinh")
	await click(ui.hud.strip.slots[0].button)
	ui.hud.open_effect(ui.hud.strip.slots[0])
	await shoot("hieu-ung")
	ui.hud.popup.hide()
	var profile = ui.profile
	profile.events.append({"op":"profile"})
	if not await until(func(): return profile.panel.visible,"bảng Nhân Vật"):
		return
	profile.picker.open()
	await step(60)
	await shoot("chon-chan-dung")
	profile.picker.hide()
	await shoot("nhan-vat")
	profile.panel.hide()
	var tree = ui.skill_tree
	for tab in [0,1]:
		tree.emit("open" if tab==0 else "tab",tab)
		await step(20)
	await shoot("cay-ky-nang")
	tree.list.scroll_vertical = 100000
	await shoot("cay-ky-nang-chua-hoc")
	tree.emit("info",0)
	await step(10)
	await shoot("chi-tiet-ky-nang")
	ui.item_details.hide()
	tree.panel.hide()
	var context:Dictionary = client.game.desk.context
	ui.hotkeys.open(client.game.field.bindings(context))
	ui.hotkeys.show_group(0)
	await shoot("phim-tat")
	ui.hotkeys.hide()
	var options:Dictionary = client.game.desk.options.duplicate(true)
	options[3][4] = [38,43,46,41,-1]
	ui.auto_panel.open(options,client.game.field.auto_choices(context.learned,context.faction,context.route,client.game.desk.options))
	await step(10)
	await shoot("tu-danh")
	ui.auto_panel.panel.hide()
	var faces:Array = state.portraits().keys()
	var contacts:Array = range(11).map(func(i): return {1:i+1,2:1000+i,3:"Tst8d72ba%d"%i,4:120-i*9,5:1+i%5,6:int(i%2==0),10:0,14:int(faces[i])})
	var requests:Array = range(6).map(func(i): return {2:2000+i,3:"NguoiMoi%d"%(i+1),5:1+i%5,7:12+i})
	ui.friends.receive({"open":true,"contacts":contacts,"requests":requests},state.factions(),state.portraits(),art)
	await shoot("ban-be")
	ui.friends.panel.hide()
	var asking := {}
	for i in 4:
		asking[3000+i] = {"name":"NguoiMoi%d"%i,"level":90+i,"faction":1+i,"portrait":int(faces[i*2+1])}
	ui.team.me = ROLE
	ui.team.receive({"id":1,"leader":ROLE,"members":members(5),"requests":asking,"invite":{},"tip":""},state.factions(),state.portraits(),art,state.tables.get("maps",{}))
	ui.team.mini.tab.button_pressed = true
	await shoot("to-doi-nho")
	ui.team.open()
	ui.team.select_tab(1)
	await shoot("to-doi-xin-vao")
	ui.team.panel.hide()
	# Người đang được chọn: client không có mục tiêu thật nên dừng nó lại rồi mới dựng khung.
	client.process_mode = Node.PROCESS_MODE_DISABLED
	ui.nearby.target.display(4000,{4000:{1:4000,2:"MucTieu",3:0,4:3,5:118,16:260,17:350,18:0,19:0,24:1002}},{},state.factions(),state.portraits(),state.elements,art,true,true)
	await shoot("muc-tieu")
