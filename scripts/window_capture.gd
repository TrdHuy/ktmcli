extends "role_panel_capture.gd"
# Chụp một bảng trong chính client. Chạy như role_panel_capture.gd, thêm --panel=<tên trong OPENERS>.

const OPENERS := {"tiem-nang":"points","nhiem-vu":"quests","hop-thu":"letters","hao-huu":"friends","tan-gau":"chat","phuc-loi":"welfare",
	"hanh-trang":"satchel","chan-dung-ky-nang":"pictures","nhan-vat":"role","ky-nang":"arts","ren-duc":"smith","hoi-thoai":"talks","hop-chung":"prompts","chi-tiet":"tooltips",
	"man-chinh":"main_screen","mua-ban":"market","ky-tran-cac":"token_shop","thiet-lap":"options","hoat-dong":"agenda","quay-so":"lucky","xep-hang":"ranking","chuc-phuc":"blessing","ban-do":"maps",
	"to-doi":"party","nguoi-choi":"strangers","gia-toc":"clan","bang-hoi":"alliance","theo-doi":"watch","con-lai":"leftovers","sau-test":"after_test","ten-gm":"titled","goc-phai":"corner"}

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
	if option("panel") in ["chan-dung-ky-nang","nhan-vat","ky-nang","to-doi","nguoi-choi"]:
		return fighter()
	if option("panel")=="ren-duc":
		return {5:120,7:9997646,32:9999793,40:10000000,41:10019200,27:ores(),46:900,47:900,
			56:range(1,12).reduce(func(all,belong): return all.merged({belong:{1:belong,2:40+belong,3:1200}}),{})}
	if option("panel")=="chi-tiet":
		return fighter().merged({25:100,27:belongings()+GOODS.map(func(row): return {1:row[0],2:row[1],3:row[2],4:8,7:0,9:1,10:1,11:-1,12:row[3],13:1})})
	if option("panel") in ["mua-ban","ky-tran-cac"]:
		return {7:9997646,32:9999793,25:100,40:10000000,41:10019200,27:belongings()}
	if option("panel")=="thiet-lap":
		return fighter().merged({7:9997646,40:10000000,27:upgradable()})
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
		if code==541:
			var page = box.daily_pages[code]
			page.show_list(page.cells[0])
			await shoot("phuc-loi-ngau-nhien")
			page.popup.close_list()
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

# Bảng Nhân Vật: bốn tab, bộ dự phòng, cộng điểm và chọn chân dung.
func role():
	var profile = ui.profile
	profile.events.append({"op":"profile"})
	if not await until(func(): return profile.panel.visible and not profile.gear.frames.is_empty(),"hình nhân vật"):
		return
	await step(90)
	await shoot("nhan-vat")
	var window = profile.window
	for tab in [["standing","danh-vong",window.REPUTES],["titles","danh-hieu",window.TITLES],["details","thuoc-tinh",window.PROPERTIES]]:
		await click(window.tab_button(tab[0]))
		if tab[0]=="titles":
			await click(window.press(window.rows[window.TITLES][2]))
		await shoot(tab[1])
		window.scroller(tab[2]).scroll_vertical = 100000
		await shoot(tab[1]+"-cuoi")
	await click(window.tab_button("info"))
	await click(window.press(window.RESERVE))
	await step(60)
	await shoot("du-phong")
	await click(window.press(window.RESERVE))
	await click(profile.points)
	await shoot("tiem-nang")
	for row in [0,0,2]:
		await click(profile.allocation.rows[row][2])
	await shoot("tiem-nang-da-cong")
	profile.allocation.hide()
	profile.picker.open()
	await shoot("chon-chan-dung")
	profile.picker.scroll.scroll_vertical = 100000
	await shoot("chon-chan-dung-cuoi")

func arts():
	var tree = ui.skill_tree
	for tab in [0,1]:
		tree.emit("open" if tab==0 else "tab",tab)
		await step(20)
		await shoot("ky-nang-%d"%tab)
	tree.list.scroll_vertical = 100000
	await shoot("ky-nang-cuoi")
	var data:Dictionary = client.game.field.bindings(client.game.desk.context)
	data.groups[0] = data.slots.filter(func(row): return row!={})      # nhân vật giả không cầm đúng vũ khí nên danh sách trống
	tree.panel.hide()
	ui.hotkeys.open(data)
	await shoot("phim-tat")
	ui.hotkeys.show_group(0)
	await shoot("chon-ky-nang")

# Túi của nhân vật giả có trang bị, Huyền Tinh, Hồn Thạch và Ngũ Hành Ấn.
func ores() -> Array:
	var rows := belongings().filter(func(row): return row[9]==1).slice(0,18)
	for id in [184,186,188,189,190,193,194,385,506,3864]:
		rows.append({1:900+id,2:id,3:-1,4:0,7:0,9:1 if id!=506 else 200,10:id%2,11:rows.size()*2%53,12:100,13:1})
	for i in rows.size():
		rows[i][11] = i
	return rows

func smith():
	var field = client.game.field
	var desk = client.game.world.forge
	var session:Dictionary = client.game.desk.session
	var gear:int = session.goods.filter(func(row): return row[2]<183 or row[2]>506 and row[2]!=3864)[0][1]
	field.online = true                                      # chỉ xem thì bảng chế tạo không mở
	var held:Dictionary = field.inventory.slots.duplicate()  # không có server thật nên túi bị dọn giữa chừng
	ui.wallet(["Bạc khóa  1001 Vạn 9200","Bạc  999 Vạn 9793","Đồng  999 Vạn 7646","Đồng khóa  1000 Vạn"])
	desk.handle("production",{"action":"open"})
	await step(10)
	await shoot("che-tac")
	ui.crafting.menus[1].show_popup()
	await shoot("che-tac-danh-muc")
	ui.crafting.menus[1].get_popup().hide()
	desk.handle("production",{"action":"category","id":desk.crafting.choices().categories.keys()[0]})
	desk.handle("production",{"action":"kind","id":desk.crafting.choices().kinds.keys()[0]})
	desk.handle("production",{"action":"level","id":desk.crafting.choices().levels.keys()[0]})
	await step(10)
	ui.crafting.recipes.get_child(0).button_pressed = true
	desk.handle("production",{"action":"select","id":desk.crafting.choices().cards[0].recipe})
	await step(10)
	ui.crafting.progress.set_progress(62)
	await shoot("che-tac-cong-thuc")
	ui.crafting.panel.hide()
	for part in [["enhance","cuong-hoa",[gear,1088,1089,1090]],["signet","an",[4764,1406]]]:
		var model = desk[part[0]]
		model.sync(session.goods,field.items)
		for id in part[2]:
			print("FORGE_ADD ",part[0]," ",model.add(id,field.items))
		var prices:Dictionary = field.upgrades if part[0]=="enhance" else field.upgrades.levels
		desk.present(part[0],{"opening":true,"view":model.view(field.items,prices)})
		await step(10)
		await shoot(part[1])
		ui[part[0]].hide()
	for part in [["UICrystalStoneSynthesis",[],"ghep",[1088,1089,1090]],["UISplitCrystalStones",[1,100],"tach-huyen-tinh",[1093]],
			["UISplitEquipCrystalStones",[1,100],"tach-trang-bi",[]],["UIEquipRefineToFS",[],"luyen-hoa",[]]]:
		desk.crystals = desk.Crystals.new()
		desk.crystals.configure(part[0],part[1],field.items,field.upgrades.values)
		desk.crystals.sync(session)
		for id in part[3]:
			print("FORGE_ADD ",part[2]," ",desk.crystals.add(desk.crystals.stock[id]))
		desk.crystals.sync(session)
		field.inventory.slots = held
		field.capacity = 60
		desk.show_crystals(true)
		await step(10)
		await shoot(part[2])
		ui.crystals.hide()

# Lời NPC, danh sách điểm đến dài phải cuộn, và phần thưởng chọn một.
func talks():
	var box = ui.dialogue
	var data := {"id":1,"npc":7,"title":"<color=yellow>Dã Luyện Đại Sư</color>","body":"Chào <color=#24c1ff>Tst8d72ba10</color>, ta có thể giúp gì cho đại hiệp?\nPhí luyện hóa hôm nay là <color=yellow>12 Vạn 5000 Bạc</color>, "
		+"tỷ lệ thành công <color=green>85%</color>. <color=red>Trang bị khóa không thể tháo ngọc.</color>","items":[],"choices":{1:"Cường hóa trang bị",2:"<color=#00ff2a>Ghép Huyền Tinh</color>",3:"Kết thúc đối thoại"},"selectable":false}
	ui.show_dialog(data)
	await shoot("npc")
	var places := ["Vân Trung Trấn","Long Môn Trấn","Thạch Cổ Trấn","Long Tuyền Thôn","Ba Lăng Huyện","Giang Tân Thôn","Vĩnh Lạc Trấn","Đạo Hương Thôn","Biện Kinh Phủ","Phượng Tường Phủ","Lâm An Phủ, nơi có tên dài để thử xuống dòng trong khung chọn"]
	data.merge({"title":"Vô Hạn Truyền Tống Phù","body":"Chọn điểm đến:","choices":{}},true)
	for i in places.size():
		data.choices[i+1] = places[i]
	ui.show_dialog(data)
	await shoot("diem-den")
	box.scroll.scroll_vertical = 100000
	await shoot("diem-den-cuoi")
	var rewards := GOODS.map(func(row): return {2:row[1],9:1+row[0]%3,10:row[0]%2})
	data.merge({"title":"Lễ Quan","body":"Đại hiệp đã hoàn thành <color=yellow>Nhiệm vụ tân thủ</color>.","choices":{},"selectable":true,"items":range(rewards.size()).map(func(i):
		var item:Dictionary = client.game.field.items[str(rewards[i][2])]
		return {"index":i,"name":item.Name,"icon":client.game.field.icons.get(item.IconBundleDir+"/"+item.Icon,[]),"quantity":rewards[i][9],"bound":rewards[i][10]==1,"source":rewards[i]})},true)
	ui.show_dialog(data)
	await shoot("phan-thuong")
	box.pick(1)
	await shoot("phan-thuong-da-chon")

func prompts():
	var words = load("res://src/flow/client_dialog.gd")
	ui.settings.events.append({"op":"confirm_quit"})
	await step(10)
	if not ui.client_dialog.visible:
		ui.client_dialog.present(words.message("Xác nhận rời khỏi trò chơi?","Thoát Game",{"op":"exit_game"},{}))
	await shoot("thoat-game")
	ui.client_dialog.present(words.message("Tài khoản hoặc mật khẩu không đúng, vui lòng kiểm tra lại.","Lỗi đăng nhập",{}))
	await shoot("mot-nut")
	ui.client_dialog.present(words.message("Máy chủ đang bảo trì. "+"Nội dung dài phải cuộn được và không tràn khỏi khung. ".repeat(9),"Thông báo",{}))
	await shoot("mot-nut-dai")
	ui.client_dialog.present(words.waiting("server"))
	await shoot("dang-cho")
	ui.client_dialog.dismiss()
	ui.offline.display("disconnected")
	await shoot("mat-ket-noi")
	ui.offline.display("reconnecting")
	await shoot("dang-noi-lai")
	ui.offline.display("")
	ui.team.display_invitation({"from":9,"serial":1,"name":"Tst8d72ba7"})
	await shoot("moi-doi")
	ui.team.display_invitation({})
	ui.message_box.present({1:0,2:0,3:"Giao dịch",4:"Người chơi [Tst8d72ba7] muốn giao dịch với bạn, đồng ý không?",5:["1"],"highlights":[["[Tst8d72ba7]","66daf4"]],"trade":{}})
	await shoot("moi-giao-dich")
	ui.message_box.dismiss()
	ui.revival.update_prompt({"message":"Địa điểm trọng thương: <color=green>Phượng Tường Phủ</color>, vị trí <color=#42efff>(382, 175)</color>.\nĐối tượng đả thương: <color=yellow>Chưa rõ</color>.","allowed":false})
	await shoot("trong-thuong")
	ui.revival.update_prompt({"message":"Địa điểm trọng thương: <color=green>Phượng Tường Phủ</color>, vị trí <color=#42efff>(382, 175)</color>.\nĐối tượng đả thương: <color=yellow>Đao Khách Tên Rất Dài</color>.","allowed":true})
	await shoot("hoi-sinh")
	ui.revival.update_prompt({"close":true})
	for text in ["Cần 1 ô trống trong túi đồ!","<color=yellow>Bang hội</color> đã nhận cống hiến, thời gian chờ lượt sau là <color=green>24 giờ</color>, hãy quay lại lĩnh thưởng vào ngày mai nhé!","Thao tác quá nhanh."]:
		ui.notifications.push(text)
	ui.notifications.broadcast("Chúc mừng <color=#24c1ff>[Tst8d72ba7]</color> đã cường hóa thành công <color=yellow>Long Vân Kiếm</color> lên cấp 12!")
	for row in [{"text":"Kinh nghiệm +4200","money":false},{"text":"Bạc +12 Vạn 5000","money":true},{"text":"Hoạt lực +20","money":false}]:
		ui.gains.enqueue(row)
	await create_timer(2.6).timeout
	await shoot("thong-bao")
	ui.notifications.reset()
	ui.gains.clear()
	var item:Dictionary = client.game.field.items[str(GOODS[0][1])]
	for name in ["Phiếu Bạc Khóa - 1 Vạn",item.Name]:
		ui.rewards.push({"id":name.length(),"name":name,"count":196,"color":Color("ff8e3d") if name==item.Name else Color.WHITE,"icon":client.game.field.icons.get(item.IconBundleDir+"/"+item.Icon,[])})
		await create_timer(0.6).timeout
		await shoot("vua-nhan-%d"%name.length())
		ui.rewards.clear()

# Món thường, trang bị so với món đang mặc, và kỹ năng. Đi qua đúng đường bấm vào ô trong túi.
func tooltips():
	ui.open_bag(client.game.desk.bag_cells())
	await step(20)
	var cells:Array = ui.bag.grid.get_children().filter(func(cell): return not cell.entry.is_empty())
	var tip = ui.item_details
	var done := {}
	var worn := GOODS.map(func(row): return row[1])
	for cell in cells:
		var gear:bool = cell.entry.get("equip",false)
		tip.hide()
		ui.events.append({"op":"inspect_item","row":cell.entry.source,"actions":[]})
		await step(4)
		if not tip.visible:
			continue
		var kind := "mon-thuong" if not gear else ("so-sanh" if tip.cards[1].box.visible else "trang-bi")
		var units:int = cell.entry.get("units",0)
		if kind!="mon-thuong":
			kind += "-%d"%(clampi(ceili(units/4.0),1,5))
		if done.has(kind):
			continue
		done[kind] = true
		if done.size()<=3:
			for row in [["Trang bị","wear"],["Quảng bá","ad"],["Tách ra","split"],["Vứt bỏ","discard"]]:
				tip.button({"label":row[0],"intent":{"op":row[1]}},ui.hud.textures.get("tooltip"))
			tip.actions.show()
			tip.rail.visible = tip.rail.texture!=null
			tip.tassel.visible = tip.rail.visible
			tip.layout(tip.size)
		await shoot(kind)
		if tip.cards[0].body.get_v_scroll_bar().visible:
			tip.cards[0].body.get_v_scroll_bar().value = 100000
			await shoot(kind+"-cuoi")
	tip.hide()
	ui.bag.hide()
	var tree = ui.skill_tree
	for tab in [0,1]:
		tree.emit("open" if tab==0 else "tab",tab)
		await step(20)
	tree.emit("info",0)
	await step(10)
	await shoot("ky-nang")

const FUNDS := ["Bạc khóa  1001 Vạn 9200","Bạc  999 Vạn 9793","Đồng  999 Vạn 7646","Đồng khóa  1000 Vạn"]

# Gói cửa hàng giả: hàng thường, giảm giá, có hạn, đổi bằng vật phẩm.
func wares(id:int,title:String,currency:int,count:int,discount:=0) -> Dictionary:
	var field = client.game.field
	var goods:Array = client.game.desk.session.goods
	return {1:title,2:id,3:range(count).map(func(i):
		var item:int = goods[i*3%goods.size()][2]
		return {1:id*100+i,2:item,3:-1,4:0,9:0,10:350 if i==5 else 0,11:goods[goods.size()-1][2] if i==4 else 0,12:[45,1280,250000,99999999][i%4],13:[-1,-1,1,2,-1,-1,0][i%7],14:3+i}),
		4:currency,5:discount,7:"",8:goods.slice(20,26).map(func(row): return row.merged({3:-1},true))}

# Kho, tiệm NPC, gian hàng và giao dịch.
func market():
	var field = client.game.field
	var desk = client.game.desk
	var art:Dictionary = ui.hud.textures
	var Bag := load("res://src/game/bag_items.gd")
	var Shop := load("res://src/game/shop.gd")
	var Exchange := load("res://src/game/exchange.gd")
	var goods:Array = desk.session.goods
	var context:Dictionary = desk.item_context()
	ui.wallet(FUNDS)
	var store := {"capacity":100,"slots":{}}
	for i in 25:
		store.slots[i*2] = field.describe_item(goods[(i*7+3)%goods.size()],goods[(i*7+3)%goods.size()][9])
	ui.warehouse.display({"open":true,"owner":1,"can_move":true,"money":9999793,"silver":123456789,"hand_label":"999 Vạn 9793","store_label":"1 Ức 2345 Vạn 6789",
		"bag":Bag.decorate(field.bag(),field.items,context),"store":Bag.decorate(store,field.items,context)},art,"")
	await step(10)
	await shoot("kho")
	ui.warehouse.money(1)
	await shoot("kho-gui-bac")
	ui.warehouse.hide()
	var session:Dictionary = desk.session.duplicate()
	session.shop = {"open":true,"tab":wares(25,"Tiệm tạp hóa Lâm An",1,9,75)}
	session.bag_events = []
	ui.shop.set_inventory(Shop.counter(field,session,context),art)
	ui.shop.display(Shop.view(session.shop,field.items,[10019200,9999793,9997646,10000000]))
	await step(10)
	await shoot("tiem-mua")
	ui.shop.select(1)
	await shoot("tiem-hop-mua")
	ui.shop.select(-1)
	await click(ui.shop.tabs[1])
	await shoot("tiem-ban")
	ui.shop.hide()
	ui.stalls.display({"mode":"name"})
	await shoot("ten-cua-hang")
	var stock:Array = goods.slice(12,30).map(func(row): return row.merged({3:-1,4:0,10:int(row[1]%5==0)},true))
	var prices := {}
	for i in stock.size():
		prices[stock[i][1]] = [1200,45000,9999999,250][i%4]
	for mode in ["sell","buy"]:
		var state := {"mode":mode,"data":{2:9,4:"Tiệm Của Tst8d72ba10",5:stock.slice(0,9),6:prices}}
		ui.stalls.display(Shop.stall(state,stock,field.items,field.icons,field.rating),art,60)
		await step(5)
		await shoot("gian-hang-ban" if mode=="sell" else "gian-hang-mua")
		if mode=="sell":
			for i in ui.stalls.items.size():
				if not ui.stalls.items[i].locked:
					ui.stalls.inventory.select(i)
					ui.stalls.show_review(ui.stalls.items[i],4)
					break
			ui.stalls.price.value = 9999999
			await shoot("gian-hang-dat-gia")
		else:
			ui.stalls.show_review(ui.stalls.listed[2],8)
			await shoot("gian-hang-hop-mua")
	ui.stalls.clear_review()
	ui.stalls.hide()
	var sides := [goods.slice(0,4),goods.slice(14,21)]
	for fixed in [false,true]:
		var trade := {"open":true,"valid":true,"ticket":5,"name":"Tên Dài Nhất Có Thể","offer":1234567,"receive":98765432,"confirmed":fixed,"fixed":fixed,"other":true,"ready":fixed,
			"mine":sides[0],"theirs":sides[1]}
		trade.merge(Exchange.project(trade,9999793,field.items),true)
		trade.bag = Exchange.inventory(field,context)
		trade.mine = Exchange.display_slots(field,trade.mine,context)
		trade.theirs = Exchange.display_slots(field,trade.theirs,context)
		ui.trade.display(trade,art)
		await step(5)
		await shoot("giao-dich-da-khoa" if fixed else "giao-dich")
	ui.trade.hide()

func token_shop():
	var Shop := load("res://src/game/shop.gd")
	var field = client.game.field
	ui.wallet(FUNDS)
	var packs := []
	for i in 7:
		packs.append({1:"pkg%d"%i,2:"Gói %d Đồng"%(1000*(i+1)),3:"Tặng thêm %d Đồng khóa và rương quà tân thủ"%(500*i) if i%2 else "",4:"icon_goi_%d"%(i%6+1),5:i%3==0,6:20000*(i+1)})
	var data:Dictionary = Shop.catalog({1:["Nổi bật","Thuốc","Cường hóa","Thời trang","Thú cưỡi","Tiện ích"].map(func(name): return wares(30+name.length(),name,2,12,75 if name=="Nổi bật" else 0)),
		2:[wares(50,"Đồng khóa",3,7)],3:packs},field.items,[10019200,9999793,9997646,10000000],client.game.desk.session.goods,field.icons)
	ui.tokens.open(data,ui.hud.textures)
	await step(10)
	await shoot("ky-tran-cac")
	ui.tokens.display(1)
	await shoot("ky-tran-cac-trang-2")
	ui.tokens.display(0)
	ui.tokens.select(0)
	await shoot("ky-tran-cac-hop-mua")
	ui.tokens.open_coupons()
	await shoot("ky-tran-cac-phieu")
	ui.tokens.change(2)
	await shoot("ky-tran-cac-dong-khoa")
	ui.tokens.select(0)
	await shoot("ky-tran-cac-mua-dong-khoa")
	ui.tokens.change(3)
	await shoot("ky-tran-cac-nap")
	ui.tokens.change(0)

# Một trang bị có công thức luyện hóa, đủ công thức và Huyền Tinh cho nó.
func upgradable() -> Array:
	var field = client.game.field
	var ids := []
	for row in field.upgrades.recipes:
		ids = [int(row.SourceEquipID),int(row.RecipeItemID),int(row.ProductEquipID)]
		if ids.all(func(id): return field.items.has(str(id)) and field.icons.has(field.items[str(id)].IconBundleDir+"/"+field.items[str(id)].Icon)):
			break
	print("UPGRADE ",ids)
	var goods := [ids[0],ids[1],189,190,190,190,191,191,192,193,194]
	return GOODS.map(func(row): return {1:row[0],2:row[1],3:row[2],4:8,7:0,9:1,10:1,11:-1,12:row[3],13:1})+range(goods.size()).map(func(i): return {1:300+i,2:goods[i],3:-1,4:0,7:0,9:1,10:1,11:i,12:100,13:1})

func options():
	var field = client.game.field
	var desk = client.game.desk
	ui.wallet(FUNDS)
	ui.settings.open([80,45,300,1,0,0,1,0,1,0,0,1,1,0,2])
	await shoot("thiet-lap")
	ui.settings.panel.hide()
	var config:Dictionary = desk.options.duplicate(true)
	config[3][4] = [38,43,46,41,-1]
	ui.auto_panel.open(config,field.auto_choices(desk.context.learned,desk.context.faction,desk.context.route,desk.options))
	for page in [2,1,0]:
		ui.auto_panel.select(page)
		await shoot("auto-%d"%page)
	ui.auto_panel.select(2)
	ui.auto_panel.show_choices(ui.auto_panel.slots[7])
	await shoot("auto-chon-chieu")
	ui.auto_panel.panel.hide()
	var model = client.game.world.forge.level_up
	for row in field.upgrades.recipes:
		model.recipes.get_or_add(int(row.SourceEquipID),{}).get_or_add(int(row.RecipeItemID),[]).append(int(row.ProductEquipID))
	model.sync(desk.session.goods,field.items)
	for id in range(300,309):
		print("UPGRADE_ADD ",id," ",model.add(id,field.items))
	client.game.world.forge.present("level_up",{"opening":true,"view":model.view(field.items,field.upgrades.values)})
	await step(10)
	await shoot("luyen-hoa-trang-bi")
	ui.level_up.hide()

func agenda():
	client.game.simulation().travel.handle("agenda",{"day":0})
	await step(20)
	await shoot("hoat-dong")
	ui.agenda.scroll.scroll_vertical = 100000
	await shoot("hoat-dong-cuoi")

# Gói của máy chủ đi qua đúng phần xử lý sự kiện của game.
func board(code:int,data:Dictionary):
	var desk = client.game.desk
	desk.session.boards = [[code,data]]
	client.game.world.events.receive()
	desk.session.boards = []

func lucky():
	var ids:Array = belongings().map(func(row): return row[2])
	board(50154,{1:range(28).map(func(i): return {1:ids[i%ids.size()],2:1+i*7%60,3:i%8-1}),2:-1,3:[0]})
	await step(10)
	await shoot("quay-so")
	var prizes = client.game.world.events.prizes
	for i in 5:
		prizes.history.append(prizes.rows[i*5])
	ui.draw_panel.display(prizes.view().merged({"index":7,"claim":true,"begin":false},true))
	await shoot("quay-so-trung")

func ranking():
	var people = ui.people
	var schools:Array = client.game.field.visuals.factions.keys()
	people.choose("rank",{})
	var rows := range(11).map(func(i): return {8:i if i<10 else 27,3:"Tên Dài Nhất Có Thể" if i==4 else "Tst%d"%(8720+i*37),6:150-i*3,4:int(schools[(i+1)%schools.size()]),7:987654321-i*7654321})
	people.receive(50076,{1:rows,2:0,3:97},{},ui.hud.textures)
	await shoot("xep-hang")
	people.ranks.select(-1)
	await shoot("xep-hang-mon-phai")
	people.panel.hide()
	people.choose("search",{})
	people.name_input.text = "Tst"
	people.receive(50065,{1:rows.slice(0,6).map(func(row): return {2:row[8]+9000,3:row[3],5:row[4],7:row[6],22:-1,25:0,30:0,35:0,36:"Thiên Hạ",38:0,40:0,41:0})},{},ui.hud.textures)
	await shoot("tim-nguoi")
	people.results.get_child(2).button_pressed = true
	await shoot("tim-nguoi-chon")
	people.panel.hide()
	var chart = ui.board.chart
	chart.receive(50064,{1:rows.map(func(row): return {1:row[8]+1,2:row[3],3:row[6],4:row[4],5:12,6:3400-row[8]*90,7:5,8:"Tống" if row[8]%2 else "Kim"}),2:12300,3:11800})
	await shoot("xep-hang-tong-kim")
	chart.reset()

func blessing():
	var records:Array = client.game.field.visuals.prayers
	var longest:Dictionary = records[0]
	for row in records:
		if (row.PrayWord+row.PrayThing).length()>(longest.PrayWord+longest.PrayThing).length() and row.Items:
			longest = row
	var Packet := load("res://src/infra/network/prayer.gd")
	board(50135,Packet.decode("0:3:0:1:0".to_utf8_buffer()))
	await step(5)
	await shoot("chuc-phuc")
	var panel = ui.prayer
	var game = client.game.world.events.prayer
	var field = client.game.field
	panel.display({"action":1,"left":2,"start":false,"claim":true},game.describe({"key":longest.Result},records,field.spells.data.skills,field.items,field.icons),ui.hud.textures)
	for i in 5:
		panel.point(i*72+36,i+1)
		await shoot("chuc-phuc-%d"%(i+1))

func maps():
	var map = ui.local_map
	var travel = client.game.simulation().travel
	travel.open_map()
	if not await until(func(): return map.visible and map.art!=null,"hình bản đồ"):
		return
	map.request(map.hero+Vector2(1500,900))
	await click(map.quick.column.get_child(0))
	await step(20)
	map.quick.section.values()[0].get_child(1).set_pressed_no_signal(true)
	await shoot("ban-do")
	for pair in [[1,"the-gioi"],[2,"lanh-tho"],[3,"lien-may-chu"]]:
		await click(map.window.tab_button(pair[0]))
		if not map.world_map.visible:
			travel.handle("open_world",{"token":map.revision})
		if not await until(func(): return map.world_map.visible and map.window.at(map.window.PAGES[pair[0]]).visible,pair[1]):
			return
		if pair[0]==2:
			map.world_map.populate(range(4).map(func(i): return {1:i+1,2:["Thiên Hạ Đệ Nhất","Hào Kiệt","Bang Tên Dài Nhất Có Thể","Phong Vân"][i],3:map.world_map.spots[i*3].node,4:["#ff5050","#50c0ff","#ffe050","#60ff70"][i],5:1+i%2,6:5*i}))
		await step(20)
		await shoot(pair[1])
		if pair[0]==2:
			map.world_map.select_at(map.world_map.project(map.world_map.spots[0].point))
			await shoot("lanh-tho-chi-tiet")

# Tổ Đội: chưa có đội, đội đủ các kiểu thẻ, người xin vào.
func party():
	var state = client.ui.state
	var team = ui.team
	var art:Dictionary = ui.hud.textures
	var maps:Dictionary = state.tables.get("maps",{})
	var field = client.game.field
	client.process_mode = Node.PROCESS_MODE_DISABLED         # client không có đội thật, đừng để nó xóa đội giả
	var data := {"id":-1,"leader":-1,"members":{},"requests":{},"invite":{},"tip":""}
	team.me = ROLE
	team.receive(data.duplicate(true),state.factions(),state.portraits(),art,maps)
	team.open()
	await shoot("to-doi-chua-co")
	var faces:Array = state.portraits().keys()
	for i in 4:
		data.members[ROLE+i] = {"name":["Tst8d72ba10","Tên Dài Nhất Có Thể","Tst8d72ba2","NguoiMoi"][i],"level":120-i,"map":6,"x":7800,"y":3400,"hp":300-i*40,
			"max_hp":350,"portrait":int(faces[i*2%faces.size()]),"faction":1+i,"sex":i%2,"outfit":{1:3304,3:3767,0:-1,15:-1},"forge":0,"series":0}
	for i in 6:
		data.requests[3000+i] = {"name":"Tên Dài Nhất Có Thể" if i==1 else "NguoiMoi%d"%i,"level":90+i,"faction":1+i%5,"portrait":int(faces[(i*2+1)%faces.size()])}
	data.id = 1
	data.leader = ROLE
	var cards:Dictionary = load("res://src/game/team_cards.gd").build(data.members,client.game.desk.session,field.visuals,field.items,false,0)
	team.receive(data,state.factions(),state.portraits(),art,maps,cards)
	await shoot("to-doi")
	team.pick(team.roster.get_child(2))
	await shoot("to-doi-chon")
	team.select_tab(1)
	await shoot("to-doi-xin-vao")

# Người lạ như máy chủ gửi về trong kết quả tìm kiếm.
func passer(id:int) -> Dictionary:
	return {2:id,3:"Tên Dài Nhất Có Thể" if id%4==1 else "Tst8d72ba%d"%(id%100),5:1+id%5,7:20+id%90,8:390,9:170,22:-1,24:6,25:id%4,30:0,35:0,36:"Thiên Hạ Bang",38:0,39:"Tống Gia",40:0,41:0}

func strangers():
	var state = client.ui.state
	var art:Dictionary = ui.hud.textures
	var field = client.game.field
	var people = ui.people
	var gear:Array = GOODS.slice(0,3).map(func(row): return {1:row[0],2:row[1],3:row[2],4:8,7:0,9:1,10:1,12:row[3],13:1})
	var card:Dictionary = load("res://src/game/inspection.gd").build(111,{1:4001,2:"Tên Dài Nhất Có Thể",3:0,4:2,5:118,27:gear},field.visuals,field.elements,field.items)
	client.game.world.hero.describe(card)
	load("res://src/game/inspection.gd").prepare(card,field.items,client.game.desk.item_context())
	ui.inspection.display(card,art)
	await until(func(): return not ui.inspection.frames.is_empty(),"hình nhân vật được xem")
	await shoot("xem-trang-bi")
	ui.inspection.hide()
	client.process_mode = Node.PROCESS_MODE_DISABLED
	people.factions = state.factions()
	people.names = state.tables.get("maps",{})
	people.me = ROLE
	people.choose("search",{})
	await shoot("tim-nguoi")
	people.receive(50065,{1:range(8).map(func(i): return passer(4000+i))},state.portraits(),art)
	await shoot("tim-nguoi-ket-qua")
	people.details(passer(4001),state.portraits(),art)
	await shoot("tim-nguoi-menu")
	people.receive(50066,passer(4001),state.portraits(),art)
	await shoot("vi-tri")
	people.report.hide()
	people.choose("rank",{})
	people.receive(50076,{1:range(10).map(func(i): return {2:23+i,3:"Tst8d72ba%d"%i,4:1+i%5,6:120-i,7:99000-i*700,8:i+1})+[{8:4}],2:0,3:34})
	await shoot("xep-hang")
	people.other({1:4002,2:"Tên Dài Nhất Có Thể",4:3,5:118,34:-1,24:2,11:0,6:0,8:0,38:0,39:0},state.portraits(),art)
	await shoot("menu-nguoi-choi")
	people.panel.hide()
	ui.nearby.panel.show()
	ui.nearby.display({"near":[]})
	await shoot("o-gan-trong")
	ui.nearby.display({"near":range(6).map(func(i): return {"slot":i,"id":4000+i,"name":"Tên Dài Nhất Có Thể" if i==1 else "Tst8d72ba%d"%i,"kind":["","danger","enemy"][i%3],
		"school":state.factions()[str(1+i%5)].Name,"element":1+i%5,"level":90+i})})
	await shoot("o-gan")
	ui.nearby.panel.hide()
	var goods:Dictionary = client.game.desk.bag_cells().slots
	ui.bag.show()
	ui.bag.advertisement.present({"op":"bag_action"},card.slots.values()[0] if goods.is_empty() else goods.values()[0],art,"Tên Dài Nhất Có Thể")
	await shoot("quang-ba")

func clan():
	var state = client.ui.state
	var family = ui.family
	var sheet = ui.hud.textures.get("family")
	client.process_mode = Node.PROCESS_MODE_DISABLED
	family.receive({"mode":"create"},state.factions(),sheet)
	await shoot("gia-toc-tao")
	family.dismiss()
	family.receive({"mode":"list","member":false,"rows":range(9).map(func(i): return {1:i+1,2:"Tống Gia %d"%i,3:"Tst8d72ba%d"%i,4:1200*i,5:"Tuyển người chăm chỉ, tối nào cũng đi Bạch Hổ Đường.",7:20+i,8:"Thiên Hạ"})},state.factions(),sheet)
	await shoot("gia-toc-danh-sach")
	family.dismiss()
	var data := {1:20,2:"Tống Gia Trang",4:123456,5:"Đồng lòng dựng nghiệp, một người khó cả nhà cùng giúp. "+"Tối thứ bảy họp mặt ở Thạch Cổ Trấn. ".repeat(4),6:"Cấp 60 trở lên",
		7:range(16).map(func(i): return {1:ROLE+i,2:"Tên Dài Nhất Có Thể" if i==1 else "Tst8d72ba%d"%i,3:1+i%5,4:1 if i==0 else (2 if i==1 else 0),5:120-i,7:int(i%3!=0)}),
		9:range(5).map(func(i): return {2:3000+i,3:"NguoiMoi%d"%i,4:1+i%5,6:60+i,7:300*i,8:639000000000000000+i*36000000000}),10:1234567,11:1}
	family.receive({"mode":"roster","data":data,"role":ROLE,"rank":1},state.factions(),sheet)
	await shoot("gia-toc")
	family.select(2)
	await shoot("gia-toc-chon")
	family.choose("ranks")
	await shoot("gia-toc-bo-nhiem")
	family.choose("notice")
	await shoot("gia-toc-ton-chi")
	family.choose("requests")
	await shoot("gia-toc-don-xin")

func alliance():
	var state = client.ui.state
	var guild = ui.guild
	var schools:Dictionary = state.factions()
	client.process_mode = Node.PROCESS_MODE_DISABLED
	guild.receive({"create":true},schools)
	await shoot("bang-hoi-tao")
	guild.panel.hide()
	guild.receive({"info":{2:"Thiên Hạ Bang",3:4,4:120,5:2,6:98000,7:123456789,8:60,9:5000000,10:200000,11:"Đồng tâm hiệp lực, bảo vệ lãnh thổ. "+"Ai vắng Tống Kim quá ba buổi thì báo trước với trưởng lão. ".repeat(2),12:"Tên Dài Nhất Có Thể"},
		"rank":1,"family_rank":1,"silver":3000000,7:"1 Ức 2345 Vạn 6789",9:"500 Vạn",10:"20 Vạn"},schools)
	await shoot("bang-hoi")
	guild.edit("slogan")
	await shoot("bang-hoi-ton-chi")
	guild.prompt.hide()
	guild.edit("donate")
	await shoot("bang-hoi-cong-hien")
	guild.prompt.hide()
	guild.receive({"members":{1:range(5).map(func(i): return {1:i+1,2:"Tống Gia %d"%i,3:20+i,4:123000*i}),
		2:range(12).map(func(i): return {1:ROLE+i,2:"Tên Dài Nhất Có Thể" if i==1 else "Tst8d72ba%d"%i,3:1+i%5,4:[1,2,3,4,0][mini(i,4)],5:120-i,9:"Tống Gia %d"%(i%5),11:int(i%3!=0)}),3:1,4:3},"rank":1,"me":ROLE},schools)
	await shoot("bang-hoi-thanh-vien")
	guild.list.select(3)
	await shoot("bang-hoi-thanh-vien-chon")
	guild.list.hide()
	for board in [{"mode":"shares","rows":range(9).map(func(i): return {1:i+1,8:"Tst8d72ba%d"%i,4:"Tống Gia %d"%(i%5),9:i%5,7:0.12-i*0.01}),"data":{}},
			{"mode":"vote","rows":range(9).map(func(i): return {1:i+1,2:"Tst8d72ba%d"%i,3:1+i%5,5:120-i,9:"Tống Gia %d"%(i%5),13:30-i,14:i+1}),"data":{1:52,2:"21/12",3:"27/12",4:""}}]:
		guild.receive({"board":board.merged({"page":1,"total":3})},schools)
		await shoot("bang-hoi-"+board.mode)
	guild.board.hide()
	guild.child("land")
	await shoot("bang-hoi-lanh-tho-trong")
	guild.receive({"land":{"rows":range(3).map(func(i): return {2:i+1,3:["Thạch Cổ Trấn","Vĩnh Lạc Trấn","Đạo Hương Thôn"][i],5:3-i,6:i+1,8:int(i==0)}),"total":3,"edit":true}},schools)
	guild.land.select(1)
	await shoot("bang-hoi-lanh-tho")

# Bảng theo dõi sự kiện, thông báo liên trảm và biển cửa hàng trên cảnh.
func watch():
	var board = ui.board
	for id in board.BUTTONS:
		board.accept(50063,{1:id,2:1})
		board.accept(50061,{1:"<color=yellow>Chiến Trường Tống Kim</color>",2:"TIME|1325",3:["Tích lũy: <color=#29b4ff>3400</color>","Hạ địch: <color=green>12</color>, liên trảm: <color=green>5</color>",
			"Tổng điểm Tống: <color=#ff5050>12300</color>","Tổng điểm Kim: <color=yellow>11800</color>","Hạng của bạn: 27"]})
		await step(20)
		await shoot("theo-doi-%d"%id)
		board.buttons[id].hide()
	board.fold()
	await step(20)
	await shoot("theo-doi-thu-gon")
	board.fold()
	for count in ["7","128"]:
		board.accept(50062,{1:int(count)})
		await shoot("lien-tram-"+count)
	client.process_mode = Node.PROCESS_MODE_DISABLED
	board.reset()
	var signs = ui.stall_labels
	var center:Vector2 = ui.board.size/2
	var rows := range(5).map(func(i): return {"id":i+1,"leader":i==0,"serial":0,"mounted":i==4,"point":center+Vector2([0,-330,330,-330,330][i],[0,-140,-140,150,150][i])})
	for now in [0,2000]:
		signs.update_rows(rows,{2:"Bán Đồ Cấp 10",3:"Thu Mua Huyền Tinh Các",4:"Tiệm Của Tst8d72ba10",5:"Ô Vân Đạp Tuyết 99 Vạn"},"Hàng Tốt",1.0,1,now,ui.hud.textures.get("top_functions"))
	await shoot("bien-cua-hang")

# Các bảng ít gặp: vỏ sò, Du Long Các, nộp vật phẩm, quà tải tài nguyên, kiểm tra BOT, chờ dữ liệu và chữ nhận thưởng.
func leftovers():
	var field = client.game.field
	var state = client.ui.state
	var art:Dictionary = ui.hud.textures
	var goods:Array = client.game.desk.session.goods
	var pairs := range(20).map(func(i): return [goods[i%goods.size()][2],1+i*3])
	ui.shells.display({"bet":10,"rates":{"Bet_10":5},"enabled":[true,true,false,true],"pos":4,"storage":123456,"owned":987,"stage":2,"revision":1,
		"reward":"Chúc mừng! Nhận [color=green]Vỏ sò x10[/color].","stages":["Vỏ sò","Rương vỏ sò","Bạc khóa","Đồng khóa","Hồn Thạch","Rương vỏ sò vàng"],
		"history":range(20).map(func(i): return "[color=#fff000]Nhận [color=green]%d[/color] [color=yellow]Rương vỏ sò vàng[/color].[/color]"%(i+1))},true,art)
	await step(10)
	await shoot("vo-so")
	ui.shells.panel.hide()
	ui.rounds.display({"step":0,"rows":pairs},state.items,state.icons,art,{},field.visuals.get("round_guide",""))
	ui.rounds.display({"step":1,"row":pairs[2],"coins":120,"remove":true},state.items,state.icons,art)
	await step(10)
	await shoot("du-long-cac")
	ui.rounds.hide()
	ui.wallet(FUNDS)
	var store := {"capacity":100,"slots":{}}
	for i in 25:
		store.slots[i*2] = field.describe_item(goods[i%goods.size()],goods[i%goods.size()][9])
	var bag:Dictionary = load("res://src/game/bag_items.gd").decorate(store,field.items,client.game.desk.item_context())
	for gear in [true,false]:
		var placed := {}
		for i in 4:
			placed[i] = bag.slots.values()[i]
		if gear:
			placed[-1] = bag.slots.values()[5]
		ui.submission.display({"title":"Tinh Luyện","message":"Đặt vào <color=yellow>trang bị</color> và <color=green>Huyền Tinh</color> cần dùng. "+"Vật phẩm đã nộp không lấy lại được. ".repeat(3),
			"detail":"Tỉ lệ thành công: <color=green>85%</color>","include_gear":gear,"capacity":bag.capacity,"bag":bag.slots,"placed":placed},true)
		await step(10)
		await shoot("nop-vat-pham-trang-bi" if gear else "nop-vat-pham")
	ui.submission.hide()
	ui.submission.display({})
	await shoot("gift-code")
	ui.submission.hide()
	ui.resource_bonus.receive({1:true,2:range(6).map(func(i): return {1:pairs[i][0],2:pairs[i][1]})},[{"name":"actors.zip","size":104857600}],state.items,state.icons,art)
	await step(10)
	await shoot("qua-tai-tai-nguyen")
	ui.resource_bonus.box.hide()
	await shoot("nut-tai-tai-nguyen")
	ui.resource_bonus.dismiss()
	var picture := Image.create(480,136,false,Image.FORMAT_RGB8)
	picture.fill(Color("7f9fbf"))
	ui.challenge.present({1:picture.save_png_to_buffer(),2:["1234","5678","9012","3456"]})
	await step(5)
	await shoot("kiem-tra-bot")
	ui.challenge.dismiss()
	ui.query_progress.present(50076,"Đang tải dữ liệu bảng xếp hạng...")
	await shoot("cho-du-lieu")
	ui.query_progress.clear()
	for money in [true,false]:
		ui.gains.play({"text":"Bạc +12345" if money else "Kinh nghiệm +98765","money":money})
		await step(20)
	await shoot("chu-nhan-thuong")
	var sheet = load("res://src/ui/admin_sheet.gd").new(art)
	ui.layers.add_ui(sheet)
	if ui.hud.kit and sheet.has_method("dress"):
		sheet.dress(ui.hud.kit)
	sheet.layout(ui.get_viewport().get_visible_rect().size)
	sheet.populate(range(8).map(func(i): return ["AddMoney <loại> <số lượng> %d"%i,"Thêm tiền cho nhân vật đang chơi, loại 0 đến 3."]))
	sheet.show()
	await step(10)
	await shoot("lenh-gm")
	sheet.queue_free()

# Màn chính đông nhất: mọi thứ quanh góc trên cùng hiện một lúc.
func corner():
	var state = client.ui.state
	var art:Dictionary = ui.hud.textures
	client.process_mode = Node.PROCESS_MODE_DISABLED
	busy_screen(art)
	var icons:Array = state.skill_icons.values()
	ui.spectator.hide()
	for count in [12,3]:
		ui.hud.state.effects = range(count).map(func(i): return {"icon":icons[i],"timer":["29 ngày","12:34","59:30"][i%3],"id":i})
		ui.network_info(35+count,count,59.8,50)
		ui.nearby.target.display(4000,{4000:{1:4000,2:"Tên Dài Nhất Có Thể",3:0,4:3,5:118,16:260,17:350,18:0,19:0,24:1002}},{},state.factions(),state.portraits(),state.elements,art,true,true)
		await step(3)
		ui.draw_state(ui.hud.state)
		await step(3)
		await shoot("day-%d"%count)
	ui.notifications.broadcast("Cao thủ võ lâm <b><color=yellow>[Tần Thủy Hoàng]</color></b> đã xuất hiện, mau đến!")
	for wait in [0.1,2.5]:
		ui.notifications._process(wait)
	ui.hud.state.town = "Đông Long Hổ Huyễn Cảnh"
	ui.hud.queue_redraw()
	await step(3)
	await shoot("dai")
	ui.notifications.reset()
	ui.radar.fold.hide()
	ui.radar.folded = true
	ui.radar.place()
	ui.hud.state.radar_shift = ui.radar.shift
	ui.hud.queue_redraw()
	await step(3)
	await shoot("thu-gon")

const GM := "<color=#0486dc>[GM]</color> Punity180"

# Các chỗ tester báo ở bản dev22 (KiemTheMobile#343 đến #348), đúng dữ liệu đã gây lỗi.
func after_test():
	var state = client.ui.state
	var art:Dictionary = ui.hud.textures
	var map = ui.local_map
	client.game.simulation().travel.open_map()
	if not await until(func(): return map.visible and map.art!=null,"hình bản đồ"):
		return
	client.process_mode = Node.PROCESS_MODE_DISABLED
	map.window.show_place("Đông Long Hổ Huyễn Cảnh",Vector2i(244,115))
	await shoot("ban-do")
	map.dismiss()
	busy_screen(art)
	await step(5)
	await shoot("man-chinh-day")
	ui.board.reset()
	ui.hud.strip.refresh([],art,state.margin,state.size.x)
	var words := {"title":"Bôn Lôi Toàn Long Thương","id":1,"icon":state.skill_icons.values()[0]}
	ui.auto_panel.open(client.game.desk.options.duplicate(true),{"skills":[words,words.merged({"title":"Thiên Ngoại Lưu Tinh Tuyệt Kỹ Trấn Phái","id":2},true)]})
	ui.auto_panel.show_choices(ui.auto_panel.slots[0])
	await shoot("tu-danh-chon-chieu")
	ui.auto_panel.picker.hide()
	ui.notifications.broadcast("Cao thủ võ lâm <b><color=#ffe83c>[Tần Thủy Hoàng]</color></b> đã xuất hiện tại <b><color=#24c1ff>Đông Long Hổ Huyễn Cảnh</color></b>, <i>mau đến</i>!")
	ui.notifications._process(0.1)
	ui.notifications._process(3)
	await shoot("dai-thong-bao-tren-bang")
	ui.auto_panel.panel.hide()
	for wait in 3:
		ui.notifications._process([0.1,2.5,1.6][wait])
	await shoot("dai-thong-bao")
	ui.notifications.reset()
	ui.notifications.push("Nhận thưởng chúc phúc thành công, danh vọng chúc phúc tăng 1 điểm!")
	await shoot("bao-ngan")
	ui.notifications.reset()
	var welfare = ui.welfare
	welfare.open_window(false,art)
	welfare.choose(850)
	welfare.monthly.display({"rows":range(30).map(func(i): return {"id":i+1,"goods":"%d,%d"%[GOODS[i%GOODS.size()][1],i+1],"state":0}),"credit":500,"remaining":0,
		"slogan":"<color=orange>30 ngày có thể tích lũy hoàn trả <color=yellow>15.000 Đồng Khóa</color> và rất nhiều phần quà giá trị</color>"},state.items,state.icons,art)
	await shoot("the-thang")
	welfare.dismiss()
	ui.npc_talk.display({"id":1,"name":"Trâu Đức Khoái"},true)
	await shoot("nut-npc")
	ui.npc_talk.display({},false)
	ui.open_bag(client.game.desk.bag_cells())
	await shoot("hanh-trang")
	ui.bag.hide()
	ui.profile.modes.show()
	await shoot("trang-thai-pk")
	ui.profile.modes.hide()
	var people = ui.people
	people.factions = state.factions()
	people.choose("rank",{})
	await shoot("xep-hang-vua-mo")
	people.receive(50076,{1:range(10).map(func(i): return {2:23+i,3:GM if i==2 else "Tst8d72ba%d"%i,4:1+i%5,6:180-i,7:99000-i*700,8:i})+[{8:1}],2:0,3:100})
	await shoot("xep-hang")
	people.other({1:4002,2:GM,4:3,5:180,34:-1,24:2,11:0,6:0,8:0,38:0,39:0},state.portraits(),art)
	await shoot("gm-menu")
	people.panel.hide()
	ui.nearby.panel.show()
	ui.nearby.display({"near":range(3).map(func(i): return {"slot":i,"id":4000+i,"name":GM if i==1 else "Tst8d72ba%d"%i,"kind":"","school":"Thiên Vương","element":1,"level":180})})
	await shoot("gm-o-gan")
	ui.nearby.panel.hide()
	var chart = ui.board.chart
	chart.receive(50064,{1:range(4).map(func(i): return {1:i+1,2:GM if i==0 else "Tst%d"%i,3:180,4:2,5:12,6:3400-i*90,7:5,8:"Tống" if i%2 else "Kim"}),2:12300,3:11800})
	await shoot("gm-tong-kim")
	chart.reset()
	var card:Dictionary = load("res://src/game/inspection.gd").build(111,{1:4001,2:GM,3:0,4:2,5:180,27:[]},client.game.field.visuals,client.game.field.elements,client.game.field.items)
	client.game.world.hero.describe(card)
	ui.inspection.display(card,art)
	await shoot("gm-trang-bi")
	ui.inspection.hide()
	var none := {"capacity":10,"slots":{}}
	ui.trade.display({"open":true,"available":5,"ticket":1,"name":GM,"confirmed":false,"other":true,"fixed":false,"ready":false,"full":false,
		"labels":["0","0","0"],"mine":none,"theirs":none,"bag":none},art)
	await shoot("gm-giao-dich")
	ui.trade.hide()
	ui.level_up.show()
	for tab in ui.level_up.tabs:
		tab.disabled = true
	await shoot("luyen-hoa-chua-dat")
	ui.level_up.hide()

# Câu hỏi, lời mời và khung chat khi người kia là GM: server gắn thẻ màu ngay trong tên (KiemTheMobile#348).
func titled():
	client.process_mode = Node.PROCESS_MODE_DISABLED
	var rows := []
	var tips := []
	var trade = load("res://src/infra/network/trade.gd").new()
	trade.receive("11:7:9:1",9,{7:{2:GM}},rows,tips)
	load("res://src/infra/network/duel.gd").notify(50034,7,GM,rows,tips)
	load("res://src/infra/network/guild.gd").new().invitation(50116,"7:%s:5:A"%GM,{6:5,38:1},rows)
	for i in rows.size():
		ui.message_box.present(rows[i])
		await shoot(["giao-dich","thach-dau","bang-hoi"][i])
		ui.message_box.dismiss()
	ui.chat.open()
	ui.chat.append({1:GM,2:"",3:"Chào cả nhà",4:5})
	ui.chat.whisper(GM)
	await shoot("nhan-mat")

# Màn chính lúc đông nhất: chat ba dòng, hiệu ứng tính bằng ngày, bảng sự kiện bốn dòng.
func busy_screen(art:Dictionary):
	var state = client.ui.state
	var said := "[Hệ thống]: Chiến trường Tống Kim [Dương Châu (Sơ)] đã chính thức bắt đầu."
	ui.chat.preview.add_line(said).append_text(said)
	ui.chat.preview.add_line("Tst1: Ở đâu?").append_text("Tst1: Ở đâu?")
	var icons:Array = state.skill_icons.values()
	ui.hud.strip.refresh(["29 ngày","12:34","59:30"].map(func(timer): return {"icon":icons[timer.length()],"timer":timer,"id":timer.length()}),art,state.margin,state.size.x)
	ui.board.accept(50063,{1:20,2:1})
	ui.board.accept(50061,{1:"Tống Kim Công Báo",2:"Thời gian: <color=#00ff00>42:18</color>",3:["Giết Địch : 3","Bị Giết : 0","Tích Lũy : 225","Hạng Hiện Tại :1"]})
