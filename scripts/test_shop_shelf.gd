extends "test_touch_scroll.gd"

# Cửa hàng NPC: mỗi món có hình, tên, giá, hạn dùng; vuốt tới món cuối mà không chọn nhầm; tên tiệm và tên món hiện đủ.
const Shop = preload("res://src/game/shop.gd")
const Wallet = preload("res://src/game/wallet.gd")
# 16:9 at two sizes, then the inner and outer screens of the Fold.
const SCREENS := [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2504,2256),Vector2i(2316,904)]
const RICH := [10001429,9999799,9999600,2147483647]
const TITLE := "Tiệm Phi Phong Hồn Thạch-Kim"
const LONGEST := "Phi Phong Hỗn Thiên Trấn Nguyên - Siêu Phàm Hi Ký - Chưa cường hóa"

class Field:
	var items := {"900":{"Name":"Ngũ Hành Hồn Thạch","Price":1,"IconBundleDir":"d","Icon":"stone"}}
	var icons := {"d/stone":[1,16,0,16,16]}
	func _init():
		for i in 20:
			items[str(100+i)] = {"Name":"Phi Phong %d"%i,"Price":200,"BindType":1,"DetailType":1}
	func describe_item(row:Dictionary,amount:int) -> Dictionary:
		var name:String = LONGEST if row[2]==101 else items[str(row[2])].Name
		return {"source":row,"name":name,"id":row[2],"db":row[1],"count":amount,"color":Color("14a9ff"),"icon":[1,0,0,16,16]}
	func bag() -> Dictionary:
		return {"capacity":36,"slots":{}}

func verify():
	for size in SCREENS:
		root.size = size
		ui = View.new()
		root.add_child(ui)
		ui.open({})
		ui.startup.hide()
		ui.cover.hide()
		ui.layout(root.get_visible_rect().size)
		await frames()
		await shelf(art())
		# Content packs published before shop.webp still show every item picture.
		var older := art()
		older.erase("shop")
		await shelf(older)
		for images in [art(),older]:
			await rich(images)
		ui.free()
		await frames()
	print("PASS shop shelf pictures, durations, swipe to the last item, purchase and full titles")
	quit()

func session(currency:int) -> Dictionary:
	var listings := []
	for i in 20:
		listings.append({1:i+1,2:100+i,3:0,4:1,5:0,6:0,7:0,8:0,9:43200,10:0,11:900 if i%2==0 else 0,12:153,13:-1,14:-1})
	return {"local_id":9,"bag_events":[],"shop":{"open":true,"tab":{1:TITLE,2:7,3:listings,4:currency,5:75,6:"",7:"",8:[]}}}

func art() -> Dictionary:
	var image := ImageTexture.create_from_image(Image.create(64,64,false,Image.FORMAT_RGBA8))
	var sheet := ImageTexture.create_from_image(Image.create(2288,1002,false,Image.FORMAT_RGBA8))
	return {"items1":image,"token_Icon_BacKhoa":image,"shop":sheet}

func fits(label:Label) -> bool:
	var points := label.get_theme_font_size("font_size")
	var text := label.text.to_upper() if label.uppercase else label.text
	var wrap := label.autowrap_mode!=TextServer.AUTOWRAP_OFF
	var extent := label.get_theme_font("font").get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,label.size.x if wrap else -1.0,points)
	return not label.clip_text and extent.x<=label.size.x and extent.y<=label.size.y

func whole(box) -> bool:
	var points:int = box.value.get_theme_font_size("font_size")
	var width:float = box.value.get_theme_font("font").get_string_size(box.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	return width<=box.value.size.x and points>=16

# Every balance and price shows its last digit. The bag shows five whole columns and
# the edge of the sixth, as UIShop.prefab does.
func rich(images:Dictionary):
	var field := Field.new()
	var state := session(0)
	var labels:Array = Wallet.labels(RICH)
	assert(labels[0].ends_with("1000 Vạn 1429"),labels[0])
	ui.wallet(labels)
	var data:Dictionary = Shop.counter(field,state,{})
	data.capacity = 100
	data.slots = {}
	for i in 100:
		data.slots[i] = {"source":[0,i+1,101],"name":"Món %d"%i,"id":101,"db":i+1,"count":1,"color":Color.WHITE,"icon":[1,0,0,16,16],"actions":[]}
	data.buyback = [{"source":[0,900,101],"name":LONGEST,"id":101,"db":900,"count":1,"color":Color.WHITE,"icon":[1,0,0,16,16],"cost":"21 Ức 4748 Vạn 3647 Bạc khóa"}]
	data.reload = true
	ui.shop.set_inventory(data,images)
	ui.shop.display(Shop.view(state.shop,field.items,RICH))
	await frames()
	assert(ui.shop.balance.text==labels[0] and whole(ui.shop.balance),"balance on the buy tab")
	await tap(middle(ui.shop.tabs[1]))
	await frames()
	var counter = ui.shop.counter
	var purse:Array = counter.purse.get_children()
	for box in purse:
		assert(whole(box),"balance on the sell tab: "+box.text)
		assert(box.value.get_theme_font_size("font_size")==purse[0].value.get_theme_font_size("font_size"),"one size for four balances")
		assert(ui.shop.board.get_global_rect().encloses(box.get_global_rect()))
	assert(purse.map(func(box): return box.text)==[labels[2],labels[1],labels[3],labels[0]])
	for label in counter.returns.get_child(0).find_children("*","Label",true,false):
		assert(fits(label),"buyback text "+label.text)
	var scroll:ScrollContainer = counter.inventory_scroll
	var frame := scroll.get_global_rect().grow(0.5)
	var cells:Array = counter.grid.get_children()
	assert(cells.filter(func(cell): return frame.encloses(cell.get_global_rect())).size()==25,"five whole columns")
	var edge:float = scroll.get_global_rect().intersection(cells[25].get_global_rect()).size.x/cells[25].get_global_rect().size.x
	assert(absf(edge-0.3)<0.02,"the edge of the sixth column, 36 of 120 in Unity")
	assert(not scroll.get_h_scroll_bar().visible)
	await swipe_to_end(scroll,shown.bind(scroll,cells),Vector2(-150,0))
	assert(frame.encloses(cells[-1].get_global_rect()),"swipe to the last bag slot")
	ui.drain()
	await shaky_tap(middle(cells[-1]))
	assert(ui.drain().any(func(row): return row.get("op")=="inspect_item" and row.row[1]==100),"last bag item opens")
	await tap(middle(ui.shop.close))
	ui.drain()

func shelf(images:Dictionary):
	var field := Field.new()
	var state := session(0)
	ui.wallet(["5","6","7","8"])
	ui.shop.set_inventory(Shop.counter(field,state,{}),images)
	ui.shop.display(Shop.view(state.shop,field.items,[90000,0,0,0]))
	await frames()
	var rows = ui.shop.rows
	assert(ui.shop.heading.text==TITLE and fits(ui.shop.heading),"shop title")
	assert(rows.item_count==20)
	for card in rows.cards:
		assert(card.icon.icon is AtlasTexture,"card picture")
		assert(card.icon.entry.duration.begins_with("29"),"duration like the reference: "+card.icon.entry.duration)
		assert(fits(card.title),"card title "+card.title.text)
		assert(card.price.get_parsed_text().begins_with("Giá: 15"),"card price "+card.price.get_parsed_text())
	assert(rows.cards[1].title.text==LONGEST)
	var parts:Dictionary = ui.shop.price_parts(ui.shop.offers[0],images)
	assert(parts.icon.region==Rect2(16,0,16,16) and parts.now=="153" and not parts.old,"payment picture")
	parts = ui.shop.price_parts(ui.shop.offers[1],images)
	assert(parts.icon==images.token_Icon_BacKhoa and parts.now=="150" and parts.old=="200","discount")
	var buttons:Array = rows.cards.map(func(card):return card.buy)
	var last:Control = buttons[-1]
	assert(not rows.get_global_rect().has_point(middle(last)))
	ui.shop.events.clear()
	await swipe_to_end(rows,func():return shown(rows,buttons),Vector2(0,-150))
	assert(rows.get_global_rect().has_point(middle(last)),"swipe to the last item")
	ui.shop.handle_shelf()
	assert(ui.shop.selected==-1 and ui.shop.events.is_empty() and not ui.shop.order.visible,"swipe must not pick")
	await swipe_to_end(rows,func():return shown(rows,rows.cards.map(func(card):return card.icon)),Vector2(0,150))
	ui.shop.handle_shelf()
	assert(rows.scroll_vertical==0 and ui.shop.events.is_empty(),"swipe from a picture")
	await swipe_to_end(rows,func():return shown(rows,buttons),Vector2(0,-150))
	await shaky_tap(middle(rows.cards[-1].icon))
	assert(ui.drain().any(func(row):return row.get("op")=="inspect_item" and row.row[2]==119) and ui.shop.selected==-1,"picture opens the item")
	await shaky_tap(middle(last))
	ui.drain()
	assert(ui.shop.selected==19 and ui.shop.order.visible,"tap picks the last item")
	assert(ui.shop.product.text=="Phi Phong 19" and fits(ui.shop.product))
	await tap(middle(ui.shop.more))
	assert(ui.shop.count==2 and ui.shop.quote().contains("Đơn giá: 150 200") and ui.shop.quote().contains("Tổng tiền: 300"))
	await tap(middle(ui.shop.buy))
	assert(ui.shop.events.pop_back()=={"op":"shop","action":"buy","id":20,"count":2})
	assert(not ui.shop.order.visible)
	await tap(middle(ui.shop.tabs[1]))
	assert(ui.shop.section==1 and ui.shop.counter.visible and not rows.visible)
	await tap(middle(ui.shop.tabs[0]))
	assert(ui.shop.section==0 and rows.is_visible_in_tree() and rows.item_count==20)
	# Món nhiệm vụ nằm cuối tiệm (KiemTheMobile#465): mở ra là thấy ngay.
	ui.shop.offers[19].goal = 1
	ui.shop.switch_to(0)
	await frames(4)
	assert(rows.get_global_rect().encloses(rows.cards[-1].node.get_global_rect().grow(-1)),"món nhiệm vụ cuối tiệm")
	# Bán mất món đó trong tiệm: server chỉ gửi lại số tồn, bấm lại tab Mua vẫn phải cuộn tới.
	ui.shop.offers[19].goal = 0
	var later:Array = ui.shop.offers.map(func(row): return row.duplicate())
	later[19].goal = 1
	ui.shop.display({"open":false,"offers":later})
	rows.scroll_vertical = 0
	ui.shop.switch_to(0)
	await frames(4)
	assert(rows.get_global_rect().encloses(rows.cards[-1].node.get_global_rect().grow(-1)),"bán món cần mua rồi về tab Mua")
	await tap(middle(ui.shop.close))
	assert(not ui.shop.visible and ui.shop.events.pop_back().action=="close")
