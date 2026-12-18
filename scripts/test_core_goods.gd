extends SceneTree

const Driver = preload("res://infra/network/driver/session.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
const Direct = preload("res://infra/network/driver/direct.gd")
const Frames = preload("res://tests/social_wire.gd")

func delta(action:int,db:int,slot:int,site:int,count:int) -> PackedByteArray:
	return Direct.write("item_delta",PackedInt32Array([0,action,db,slot,site,count,6,1]))

func _initialize():
	await process_frame
	preload("res://tests/auto_inventory.gd").run(root,preload("res://game/field.gd"),preload("res://game/merchant.gd"),
		preload("res://infra/network/session.gd"))
	var d := Driver.new()
	check_orders(d.bag_updates)
	check_inventory(d.bag_updates)
	check_crafting(d.craft_feedback)
	d.role_id = 9
	var event := {1:9,2:17,3:201,5:2,8:1,9:"1900-01-01 12$00$00",12:{3:"Hà"}}
	var data := Proto.encode("add_goods_data",event)
	d.inventory_frame(130,data)
	assert(d.early_items.size()==1)
	d.bind_goods({1:9,27:null})
	assert(not d.early_items and not d.take_bag() and not d.item_hints)
	var row:Dictionary = d.character[27][0]
	assert(row[6]=="1900-01-01 12:00:00" and row[3]==-1 and row[14]=={3:"Hà"})
	d.active = true
	for bad in [data,Proto.encode("add_goods_data",event.merged({1:11,2:18},true)),PackedByteArray([255])]:
		d.ingest(Frames.frame(130,bad))
	assert(d.character[27].size()==1 and not d.take_bag())
	d.ingest(Frames.frame(130,Proto.encode("add_goods_data",event.merged({2:18},true)).compress(FileAccess.COMPRESSION_DEFLATE)))
	var reward:Dictionary = d.take_bag()[0]
	assert(reward.amount==2 and is_same(reward.row,d.character[27][1]) and d.item_hints.size()==1)
	d.ingest(Frames.frame(131,delta(3,17,-1,0,8)))
	assert(d.take_bag()[0].amount==6 and row[9]==8)
	d.ingest(Frames.frame(131,delta(1,17,4,0,8)))
	var worn:Dictionary = d.take_bag()[0]
	assert(worn.body_slot==4 and worn.notice=="Trang bị thành công!" and row[10]==1)
	d.ingest(Frames.frame(131,delta(2,17,-1,0,8)))
	assert(d.take_bag()[0].body_slot==4 and row[3]==-1)
	d.ingest(Frames.frame(131,delta(3,17,-1,1,8)))
	assert(d.character[27].size()==1 and is_same(row,d.warehouse.rows[0]) and d.take_bag()[0].amount==0)
	d.ingest(Frames.frame(131,delta(3,17,-1,0,8)))
	assert(d.warehouse.rows.is_empty() and d.take_bag()[0].amount==0 and is_same(row,d.character[27][1]))
	# ItemManager.cs stores an item as 174 (remove) and 130 (add at the new site).
	for bad in ["","9","9:99","9:x","9:17:1"]:
		d.ingest(Frames.frame(174,bad.to_utf8_buffer()))
	assert(d.character[27].size()==2 and not d.take_bag())
	for site in [1,0]:
		d.warehouse.changed = false
		d.ingest(Frames.frame(174,"9:17".to_utf8_buffer()))
		var gone:Array = d.take_bag()
		assert(gone.size()==site and d.warehouse.changed==(site==0))
		assert(d.character[27].size()==1 and d.warehouse.rows.is_empty())
		if site:
			assert(is_same(gone[0].row,row) and row[9]==0 and gone[0].amount==0)
		var moved := Proto.encode("add_goods_data",event.merged({2:17,7:site,8:0},true))
		d.ingest(Frames.frame(130,moved.compress(FileAccess.COMPRESSION_DEFLATE)))
		assert(d.warehouse.rows.size()==site and d.character[27].size()==2-site)
		d.take_bag()
	d.ingest(Frames.frame(131,delta(0,18,-1,0,0)))
	assert(d.take_bag()[0].row[9]==0 and reward.row[9]==0)
	var fresh := PackedByteArray()
	Proto.append_value(fresh,1,"goods_data",{1:18,2:101,3:4,9:7,11:11,14:{3:"A"}})
	Proto.append_value(fresh,1,"goods_data",{1:21,2:103,3:-1,9:8,11:12})
	d.ingest(Frames.frame(237,fresh))
	assert(d.take_bag()==[{"amount":0,"reload":true}] and d.character[27].size()==2)
	var first:Dictionary = d.character[27][0]
	assert(first[14]=={3:"A"} and first[1]==18)
	d.ingest(Frames.frame(163,"0:9:18:7:0"))
	assert(not d.take_bag() and first[4]==7)
	d.ingest(Frames.frame(163,"1:9:18:8:1"))
	assert(d.take_bag().size()==1 and first[4]==8 and first[10]==1)
	var changed := Proto.encode("goods_data",{1:18,2:102,3:99,9:90,11:100,12:8,14:{5:"T"}})
	d.ingest(Frames.frame(428,changed.compress(FileAccess.COMPRESSION_DEFLATE)))
	assert(d.take_bag().size()==1 and first[2]==102 and first[14]=={5:"T"})
	assert(first[3]==4 and first[9]==7 and first[11]==11 and first[4]==8)
	for cmd in [130,131,237,428]:
		d.ingest(Frames.frame(cmd,PackedByteArray([255])))
	d.ingest(Frames.frame(163,"1:42:18:5:1"))
	assert(not d.take_bag() and is_same(first,d.character[27][0]) and first[4]==8)
	d.ingest(Frames.frame(237,PackedByteArray()))
	assert(d.character[27]==[] and d.take_bag().size()==1)
	d.character[27] = [{1:42,2:250,3:-1,9:3}]
	d.ingest(Frames.frame(131,Direct.write("item_delta",PackedInt32Array([-1,1,42,1,0,9,6,1]))))
	assert(not d.take_bag() and d.character[27][0][9]==3)
	# Refused changes are announced even for an unknown item and leave the bag alone.
	d.tips.clear()
	for state in [-1000,-3,-4]:
		d.ingest(Frames.frame(131,Direct.write("item_delta",PackedInt32Array([state,2,99,-1,0,0,0,0]))))
	assert(d.tips==["Túi đã đầy, không thể tháo trang bị!","Túi đã đầy!"])
	assert(not d.take_bag() and d.character[27][0][9]==3)
	d.tips.clear()
	d.ingest(Frames.frame(131,delta(4,42,-1,0,11)))
	assert(d.take_bag()[0].amount==8 and d.character[27][0][11]==6)
	d.drop()
	assert(not d.take_bag() and not d.item_hints)
	d.free()
	print("PASS goods driver ",ProjectSettings.get_setting("ktmcore/goods","script"))
	quit()

func check_orders(driver):
	const Forge = preload("res://infra/network/driver/forge.gd")
	const Submission = preload("res://infra/network/driver/submission.gd")
	if driver.mode!="script":
		assert(driver.bridge and driver.codec)
	for code in Forge.COMMANDS:
		for stones in [[],[7,8]]:
			var order := {"command":code,"item":2,"currency":3,"kind":4,"recipe":5,"product":6,"stones":stones}
			assert(driver.order(order)==Forge.encode(code,order))
		for text in [""," 1 :2","0","-1","2","2147483648","bad"]:
			var body:PackedByteArray = text.to_utf8_buffer()
			assert(driver.forge_result(code,body)==Forge.result(code,body))
	for code in [50078,50079]:
		var order := {"command":code,"gear":{1:7},"rows":[{1:1,14:{4:"Đá"}},{1:3}],"tag":"Mốc"}
		assert(driver.order(order)==Submission.encode(order))
		var gear:bool = code==50079
		var schema := "g2_c_input_equip_and_materials" if gear else "g2_c_input_items"
		var row := {1:"a",2:"b",3:"c",4:false,5:"tag"} if gear else {1:"a",2:"b",3:"c",4:"tag"}
		for body in [Proto.encode(schema,row),PackedByteArray(),PackedByteArray([8])]:
			assert(driver.form(code,body)==Submission.open(code,body))
	for key in Submission.CLOSABLE+Submission.OPEN_ONLY+["unknown"]:
		assert(driver.closable(key)==(key in Submission.CLOSABLE))
		for args in [[],[1],[1,2]]:
			var body := Proto.encode("g2_c_open_ui",{1:key,2:args})
			assert(driver.window(body)==Submission.window(body))
	assert(driver.window(PackedByteArray([8])).is_empty())

func check_crafting(job):
	var role := {56:{7:{},4:{}}}
	job.sent(7,4)
	assert(not job.finish("7:x:3".to_utf8_buffer(),role))
	assert(not job.finish("7:2147483648:3".to_utf8_buffer(),role))
	assert(job.finish("7:5:3".to_utf8_buffer(),role))
	assert(role[56]=={4:{2:5,3:3},7:{}})
	job.sent(7,4)
	assert(job.finish("-1".to_utf8_buffer(),role))
	assert(job.finish("7:3:9".to_utf8_buffer(),role))
	assert(role[56][7]=={2:3,3:9})
	job.sent(7,4)
	job.clear()
	assert(job.finish("7:2:8".to_utf8_buffer(),role))
	assert(role[56][7]=={2:2,3:8})
	assert(job.finish("7:3:9".to_utf8_buffer(),{}))


func check_inventory(core):
	const Sale = preload("res://infra/network/driver/auto_sale.gd")
	const Modify = preload("res://infra/network/driver/bag_modify.gd")
	const Equip = preload("res://infra/network/driver/equip_change.gd")
	var requests := preload("res://infra/network/driver/core_bag_request.gd").new()
	for slot in [-1,0,16,17,99,100,116,117]:
		for binding in [0,1]:
			var row := {1:2,2:4,3:slot,4:0,7:0,9:5,10:binding,11:8,14:{2:"a"}}
			var role := {1:1,27:[row]}
			var expected := {"db":2,"id":4,"count":5,"binding":binding,"index":8,"position":3}
			if slot >= 0:
				expected.merge({"role":1,"using":slot,"site":0})
			var order := {"owner":1,"sell":2,"snapshot":row.duplicate(true)}
			for change in [{},{1:3},{2:2},{3:1},{4:1},{7:2},{9:4},{10:1},{11:9},{14:{2:"b"}}]:
				var current := role.duplicate(true)
				current[27][0].merge(change,true)
				for id in [1,2]:
					assert(requests.request("sell",order,current,id) == Sale.request(order,id,current))
					for action in ["discard","equip","split","unequip","unknown"]:
						for amount in [0,3,5]:
							var data := {"item":expected,"action":action,"amount":amount,"confirmed":amount>0}
							assert(requests.request("bag_modify",data,current,id) == Modify.request(data,current,id))
	var peer := {1:2,54:1,"appearance":[1,2,3,4,5],"forge":0,"series":1}
	var before := [{2:peer},{2:true},[],[]]
	var after := before.duplicate(true)
	for id in [0,1,2,3]:
		for slot in [-2,-1,0,1,3,10,15,20]:
			for goods in [null,{2:0,3:slot},{2:30,3:slot,4:7,13:2}]:
				var body := Proto.encode("change_equip_data",{1:id,2:goods,3:slot})
				if id==2:
					body = body.compress(FileAccess.COMPRESSION_DEFLATE)
				Equip.receive(body,1,before[0],before[1],before[2],before[3])
				core.equipment(body,1,after[0],after[1],after[2],after[3])
				assert(before == after)
