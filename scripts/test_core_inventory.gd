extends SceneTree

const Sale = preload("res://src/infra/network/driver/auto_sale.gd")
const Modify = preload("res://src/infra/network/driver/bag_modify.gd")
const Equip = preload("res://src/infra/network/driver/equip_change.gd")
const Proto = preload("res://src/infra/network/driver/proto.gd")
const Layouts = preload("res://src/infra/network/driver/layouts.gd")

func _initialize():
	var core = ClassDB.instantiate(&"KtmInventory")
	var codec = ClassDB.instantiate(&"KtmProtobufCodec")
	assert(codec.configure(Layouts.TYPES,Layouts.INITIAL))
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
					assert(core.sale(order,id,current) == Sale.request(order,id,current))
					for action in ["discard","equip","split","unequip","unknown"]:
						for amount in [0,3,5]:
							var data := {"item":expected,"action":action,"amount":amount,"confirmed":amount>0}
							assert(core.modify(data,current,id) == Modify.request(data,current,id))
	var peer := {1:2,54:1,"appearance":[1,2,3,4,5],"forge":0,"series":1}
	var before := [{2:peer},{2:true},[],[]]
	var after := before.duplicate(true)
	for id in [0,1,2,3]:
		for slot in [-2,-1,0,1,3,10,15,20]:
			for goods in [null,{2:0,3:slot},{2:30,3:slot,4:7,13:2}]:
				var body := Proto.encode("change_equip_data",{1:id,2:goods,3:slot})
				var packet = codec.decode_message("change_equip_data",body,[1])
				Equip.receive(body,1,before[0],before[1],before[2],before[3])
				if packet != null:
					core.equipment(packet,1,after[0],after[1],after[2],after[3])
				assert(before == after)
	forge_parity(core,codec)
	submission_parity(core,codec)
	print("PASS core inventory parity")
	quit()

func forge_parity(core,codec):
	const Forge = preload("res://src/infra/network/driver/forge.gd")
	const Notice = preload("res://src/infra/network/driver/forge_notice.gd")
	const Feedback = preload("res://src/infra/network/driver/craft_feedback.gd")
	for code in Forge.COMMANDS + [0]:
		for text in [""," 1 :2","0","-1","2","2147483648","bad"]:
			assert(Forge.result(code,text.to_utf8_buffer()) == core.forge_result(code,text))
		for stones in [[],[7,8]]:
			var order := {"item":2,"currency":3,"kind":4,"recipe":5,"product":6,"stones":stones}
			var fields = core.forge_fields(code,order)
			var packet := PackedByteArray()
			if fields.size()==2:
				packet = codec.encode_message(fields[0],fields[1])
			elif fields.size()==1:
				packet = fields[0].to_ascii_buffer()
			assert(Forge.encode(code,order) == packet)
	for text in ["1:2:3:4:5","0:2:3:4:5","1:2:3","1:2:x:4:5","1:1:3:4:5","1:2:2:4:5"]:
		var before := {1:2,27:[{1:3,4:0,10:1}]}
		var after := before.duplicate(true)
		assert(Notice.apply(before,text.to_utf8_buffer()) == core.forge_notice(after,text))
		assert(before == after)
	var job := Feedback.new()
	for text in ["7:x:3","-1","7:5:3:4","7:2147483648:3","4:5:3",""]:
		var before := {56:{7:{},4:{}}}
		var after := before.duplicate(true)
		job.sent(7,4)
		core.sent(7,4)
		for reply in [text,"7:1:2"]:
			assert(job.finish(reply.to_utf8_buffer(),before) == core.finish(reply,after))
			assert(before == after)

func submission_parity(core,codec):
	const Notice = preload("res://src/infra/network/driver/goods_notice.gd")
	const Submission = preload("res://src/infra/network/driver/submission.gd")
	for id in [1,2]:
		var before := {27:[{1:2,2:5,3:-1,4:3,9:4,10:1,11:7}]}
		var after := before.duplicate(true)
		var body := Proto.encode("goods_data",{1:id,2:3,3:4,4:1,9:2,10:0,11:3,14:{1:"text"}})
		var update = codec.decode_message("goods_data",body,[1])
		assert(Notice.apply(before,body) == core.properties(after,update))
		assert(before == after)
	for code in [50078,50079]:
		var order := {"command":code,"gear":{1:7},"rows":[{1:1},{1:3}],"tag":"tag"}
		var schema := "c2_g_input_equip_and_materials" if code==50079 else "c2_g_input_items"
		assert(Submission.encode(order) == codec.encode_message(schema,core.submission(order)))
		var row := {1:"a",2:"b",3:"c",4:"tag"}
		schema = "g2_c_input_items"
		if code==50079:
			row[4] = false
			row[5] = "tag"
			schema = "g2_c_input_equip_and_materials"
		var body := Proto.encode(schema,row)
		assert(Submission.open(code,body) == core.open_submission(code,codec.decode_message(schema,body,[])))
	for name_ in Submission.CLOSABLE + Submission.OPEN_ONLY + ["unknown"]:
		for args in [[],[1],[1,2]]:
			var body := Proto.encode("g2_c_open_ui",{1:name_,2:args})
			var row = codec.decode_message("g2_c_open_ui",body,[1])
			assert(core.window(row,false) == (not Submission.window(body).is_empty()))
			assert(core.window(row,true) == (name_ in Submission.CLOSABLE))
