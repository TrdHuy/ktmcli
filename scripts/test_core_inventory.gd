extends SceneTree

const Sale = preload("res://infra/network/driver/auto_sale.gd")
const Modify = preload("res://infra/network/driver/bag_modify.gd")
const Equip = preload("res://infra/network/driver/equip_change.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
const Layouts = preload("res://infra/network/driver/layouts.gd")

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
	print("PASS core inventory parity")
	quit()
