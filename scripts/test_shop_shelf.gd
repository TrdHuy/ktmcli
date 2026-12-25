extends "test_touch_scroll.gd"

# Cửa hàng NPC: mỗi món có hình, tên, giá, hạn dùng; vuốt tới món cuối mà không chọn nhầm; tên tiệm và tên món hiện đủ.
const Shop = preload("res://src/game/shop.gd")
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
	for size in SIZES:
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
	await tap(middle(ui.shop.close))
	assert(not ui.shop.visible and ui.shop.events.pop_back().action=="close")
