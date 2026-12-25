extends SceneTree

const Driver = preload("res://src/infra/network/driver/session.gd")
const Packet = preload("res://tests/social_wire.gd")
const Shop = preload("res://src/game/shop.gd")
const PanelUI = preload("res://src/ui/stalls.gd")
const ITEMS := {"37":{"Name":"Tea","Price":1,"IsEquip":false,"BindType":0}}
const PEERS := {11:{},12:{}}

func data(owner:int,price:int=88,amount:int=2,kind:int=37) -> PackedByteArray:
	var tab := {1:7,2:owner,4:"Test",5:[{1:55,2:kind,3:-1,4:0,9:amount,10:0}],6:{55:price}}
	return Packet.frame(176,Driver.Proto.encode("stall_data",tab))

func _initialize():
	verify.call_deferred()

func verify():
	var driver := Driver.new()
	driver.active = true
	driver.role_id = 9
	var stalls = driver.stalls
	var tips := []
	var show := Packet.frame(175,"1:9:7")
	var form := PanelUI.new()
	root.add_child(form)
	assert(stalls.request({"action":7,"id":11},9,false,tips,PEERS)==[175,"9:7:11:"])
	# The server confirms the command before sending the vendor's items.
	driver.ingest(show)
	assert(stalls.snapshot().is_empty())
	driver.ingest(data(11))
	var first:Dictionary = stalls.snapshot()
	assert(first.get("mode")=="buy" and first.data[2]==11,"Opening a stall lost its first item list")
	form.display(Shop.stall(first,[],ITEMS))
	form.select_listing(0)
	assert(form.shade.visible)
	driver.ingest(show)
	assert(stalls.snapshot().is_empty())
	form.confirm()
	var buy:Dictionary = form.events.pop_front()
	assert(stalls.request(buy,9,false,tips)==[175,"9:8:11:55"])
	driver.ingest(data(11,90))
	assert(stalls.snapshot().data[6][55]==90)
	assert(stalls.request(buy,9,false,tips).is_empty())
	for changed in [data(11,88,1),data(11,88,2,38)]:
		driver.ingest(changed)
		assert(stalls.request(buy,9,false,tips).is_empty())
	form.close()
	assert(stalls.request(form.events.pop_front(),9,false,tips).is_empty())
	assert(stalls.request({"action":7,"id":12},9,false,tips,PEERS)==[175,"9:7:12:"])
	driver.ingest(show+data(11))
	assert(stalls.snapshot().is_empty())
	driver.ingest(data(12))
	var second:Dictionary = stalls.snapshot()
	assert(second.data[2]==12 and stalls.request(buy,9,false,tips).is_empty())
	form.display(Shop.stall(second,[],ITEMS))
	form.select_listing(0)
	form.confirm()
	assert(stalls.request(form.events.pop_front(),9,false,tips)==[175,"9:8:12:55"])
	form.close()
	stalls.request(form.events.pop_front(),9,false,tips)
	driver.ingest(show+data(12))
	assert(stalls.snapshot().is_empty())
	stalls.request({"action":7,"id":11},9,false,tips,PEERS)
	driver.ingest(Packet.frame(175,"-2:9:7")+data(11))
	assert(not stalls.browsing and not stalls.snapshot())
	stalls.request({"action":7,"id":11},9,false,tips,PEERS)
	driver.ingest(show)
	stalls.clear()
	driver.ingest(data(11))
	assert(not stalls.browsing and not stalls.snapshot())
	driver.ingest(data(9)+Packet.frame(175,"0:9:2"))
	assert(stalls.snapshot().mode=="sell")
	driver.ingest(Packet.frame(175,"0:9:2"))
	assert(stalls.snapshot().is_empty())
	form.free()
	driver.free()
	print("PASS stall open command before items, same packet, duplicate command and stale purchase")
	quit()
