extends "role_panel_capture.gd"
# Chụp Kỳ Trân Các trong chính client, chạy như role_panel_capture.gd. Hàng hóa giống ảnh Unity trong
# TrdHuy/KiemTheMobile#256, thêm một cửa hàng có món giới hạn mua và tên dài.

const GOODS_ON_SALE := [["Thỏi vàng",1500,0],["Vô Hạn Truyền Tống Phù(7 Ngày)",400,10080],["Càn Khôn Phù (10)",200,0],
	["Kim Tê (cấp 3)",300,0],["Tu Luyện Đơn",1800,0],["Nguyệt Ảnh Thạch",250,0],["Bản đồ bí cảnh",1400,0],["Thẻ Đổi Môn Phái",10000,0]]

# Mỗi loại tiền có 1000 Vạn.
func more_role() -> Dictionary:
	return {7:10000000,32:10000000,40:10000000,41:10000000}

func find(title:String) -> int:
	for id in main.game.items:
		if main.game.items[id].get("Name","")==title:
			return int(id)
	push_warning("Gói nội dung không có vật phẩm "+title)
	return -1

func shop() -> PackedByteArray:
	var rows := []
	for row in GOODS_ON_SALE:
		var id := find(row[0])
		if id>=0:
			rows.append({1:rows.size()+1,2:id,9:row[2],12:row[1],13:-1})
	# Tên dài nhất trong bảng vật phẩm, đủ các kiểu giới hạn, để thấy không chữ nào bị cắt.
	var names:Array = main.game.items.keys()
	names.sort_custom(func(a,b): return str(main.game.items[a].get("Name","")).length()>str(main.game.items[b].get("Name","")).length())
	var long := []
	for i in 12:
		long.append({1:100+i,2:int(names[i]),9:10080,12:123456789,13:i%4-1,14:20})
	var packs := []
	# Chữ của TokenShop.xml trên máy chủ, gồm gói có số dài nhất.
	for row in [[5000,"5000 đồng"],[10000,"1 vạn đồng"],[20000,"2 vạn đồng"],[50000,"5 vạn đồng"],[10000000,"1000 vạn Đồng"],[20000000,"2000 vạn Đồng"]]:
		packs.append({1:"pack.%d"%row[0],2:"%d Đồng"%row[0],3:"Nạp lần đầu tặng thêm %s khóa"%row[1],4:"icon_goi_%d"%(packs.size()+1),5:true,6:row[0]*10})
	var tabs := [{1:"Khuyến Mại",2:30,3:rows,4:2},{1:"Huyền Tinh",2:31,3:long,4:2},{1:"Thường dùng",2:32,4:2},{1:"Đạo Cụ",2:33,4:2}]
	return Proto.encode("token_shop",{1:tabs,2:[{1:"Khuyến Mại",2:34,3:rows,4:3}],3:packs})

func run():
	if not await enter():
		return
	var ui = main.ui.tokens
	ui.dress(layout_of("token_shop"))
	main.balances = []                                      # client ghi lại số dư vào khung vừa dựng
	# Người xem không thấy cửa hàng của nhân vật, nên giải mã gói tin rồi mở bảng ngay tại đây, đúng các bước của main.gd.
	var driver = preload("res://src/infra/network/driver/shop.gd").new()
	driver.receive(50043,shop(),{})
	var game = main.game
	ui.open(preload("res://src/game/shop.gd").catalog(driver.take_catalog(),game.items,[10000000,10000000,10000000,10000000],[],game.icons),main.ui.hud.textures)
	assert(ui.panel.visible)
	await step(20)
	await shoot("ky-tran-cac")
	if ui.window:
		await click(ui.window.press(ui.window.stamped[ui.window.shops][1]))
	else:
		ui.tabs.select(1)
		ui.tabs.item_selected.emit(1)
	await shoot("ten-dai")
	if ui.window:
		var item:String = ui.window.stamped[ui.window.at(ui.window.GRID)][0]
		await click(ui.window.press(ui.window.inside(item,ui.window.BUY)))
	else:
		await click(ui.offers.get_child(0))
	await shoot("xac-nhan")
	ui.order.hide()
	if ui.window:
		await click(ui.window.press(ui.window.SECTIONS[3]))
	else:
		ui.change(3)
	await shoot("nap")
	print("PASS captured token shop")
	quit()
