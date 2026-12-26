# Túi đồ, kho và chi tiết món.
extends "parts/suite.gd"

func cases() -> Array[Callable]:
	return [check_items,
		check_wallet,
		check_bag_frames]

func check_bag_frames():
	preload("res://tests/bag_grid.gd").run(root,preload("res://src/game/shop.gd"),preload("res://src/game/submission.gd"),preload("res://src/game/crystals.gd"),preload("res://src/ui/trade.gd"),preload("res://src/ui/stalls.gd"))
	var driver = preload("res://src/infra/network/driver.gd").new()
	var codec = preload("res://src/infra/network/proto.gd")
	var direct = preload("res://src/infra/network/direct.gd")
	driver.role_id = 7
	var body := {1:7,2:40,3:100,5:3,8:1,9:"22$24$59",11:2}
	var add := packed_frame(130,codec.encode("add_goods_data",body))
	driver.ingest(add+server_frame(104,"ok")+add+add,104)
	assert(driver.early_items.size()==2)
	driver.ingest(add,105)
	driver.bind_goods({1:7,27:null})
	var items:Array = driver.character[27]
	assert(items.size()==1 and items[0][3]==-1 and items[0][6]=="22:24:59")
	assert(driver.take_bag().is_empty())
	driver.active = true
	driver.ingest(add)
	body[2] = 41
	for bad in [{1:6},{2:-1},{7:1}]:
		var invalid:Dictionary = body.duplicate()
		invalid.merge(bad,true)
		driver.ingest(packed_frame(130,codec.encode("add_goods_data",invalid)))
	assert(items.size()==1 and driver.take_bag().is_empty())
	assert(driver.warehouse.rows.size()==1 and driver.warehouse.rows[0][1]==41)
	driver.warehouse.clear()
	for byte in packed_frame(130,codec.encode("add_goods_data",body)):
		driver.ingest(PackedByteArray([byte]))
	assert(items.size()==2 and driver.take_bag()[0].amount==3)
	for change in [[-1,3,41,-1,0,9,3,1],[0,3,99,-1,0,4,2,1]]:
		driver.ingest(packed_frame(131,direct.write("item_delta",change)))
	assert(driver.take_bag().is_empty())
	for change in [[0,3,41,-1,0,5,3,1],[0,1,41,3,0,1,4,0],[0,2,41,-1,0,1,3,0],[0,4,41,-1,0,0,3,1]]:
		driver.ingest(packed_frame(131,direct.write("item_delta",change)))
		var event:Dictionary = driver.take_bag()[0]
		assert(event.amount==(2 if change[1]==3 else 0))
		if change[5]>0:
			assert(items[1][11]==change[6] and items[1][3]==change[3])
		if change[1]==1:
			assert(items[1][10]==1)
	assert(items.size()==1)
	driver.drop()
	assert(driver.early_items.is_empty() and driver.take_bag().is_empty())
	driver.free()
	print("PASS bag notifications around login, repeated ID, role, site, delta and removal")

func check_wallet():
	const Wallet = preload("res://src/game/wallet.gd")
	const Update = preload("res://src/infra/network/updates.gd")
	var role := {1:9,7:12,41:66,32:120,40:88}
	var bag = preload("res://src/ui/bag.gd").new()
	var gains = preload("res://src/ui/gains.gd").new()
	root.add_child(bag)
	root.add_child(gains)
	for text in ["7:5:1","9:1:a","9:2147483648:5","9:1:0:8"]:
		assert(not Update.apply(138,text.to_utf8_buffer(),role,{}))
		assert(role[7]==12 and role[41]==66)
	var a := Update.apply(138,"9:10012:65".to_utf8_buffer(),role,{})
	var b := Update.apply(170,"9:120:100000088".to_utf8_buffer(),role,{})
	var output := Wallet.messages(a+b+["Kinh nghiệm +20"])
	assert(output.size()==3 and output[0].text=="Bạc +1 Vạn")
	assert(output[1].chat[3]=="<color=red>Nhận được <color=yellow>1 Ức Đồng khóa</color></color>")
	assert(not output[2].has("chat"))
	for value in output:
		gains.enqueue(value)
	gains._process(0.1)
	assert(gains.active.back().label.text==output[0].text)
	gains._process(1.6)
	assert(gains.active.back().label.text==output[1].text)
	gains.clear()
	assert(not gains.visible and not gains.queue)
	bag.wallet(Wallet.labels([role[41],role[7],role[32],role[40]]))
	assert(bag.balances[0].text=="Bạc khóa  65" and bag.balances[1].text=="Bạc  1 Vạn 12")
	assert(not Update.apply(170,"9:100:90".to_utf8_buffer(),role,{}))
	bag.free()
	gains.free()

func check_items():
	preload("res://tests/bag_slots.gd").run(root,preload("res://src/ui/bag.gd").new(),preload("res://src/game/inventory.gd").new())
	preload("res://tests/bag_items.gd").run(root,preload("res://src/game/bag_items.gd"),preload("res://src/ui/bag.gd"),preload("res://src/infra/network/bag_modify.gd"))
	preload("res://tests/item_details.gd").run(root,preload("res://src/game/item_details.gd"),preload("res://src/ui/item_details.gd"),preload("res://src/ui/item_stars.gd"))
	preload("res://tests/advertise_item.gd").run(root,preload("res://src/ui/advertise_item.gd"))
	preload("res://tests/warehouse.gd").run(root,preload("res://src/infra/network/warehouse.gd"),preload("res://src/game/warehouse.gd"),preload("res://src/ui/warehouse.gd"),preload("res://src/infra/network/proto.gd"))
