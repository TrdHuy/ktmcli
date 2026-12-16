extends SceneTree

const Driver = preload("res://infra/network/driver/session.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
const Direct = preload("res://infra/network/driver/direct.gd")
const Frames = preload("res://tests/social_wire.gd")

func delta(action:int,db:int,slot:int,site:int,count:int) -> PackedByteArray:
	return Direct.write("item_delta",PackedInt32Array([0,action,db,slot,site,count,6,1]))

func _initialize():
	var d := Driver.new()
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
	d.ingest(Frames.frame(131,delta(4,42,-1,0,11)))
	assert(d.take_bag()[0].amount==8 and d.character[27][0][11]==6)
	d.drop()
	assert(not d.take_bag() and not d.item_hints)
	d.free()
	print("PASS goods driver ",ProjectSettings.get_setting("ktmcore/goods","script"))
	quit()
