extends SceneTree

const Codec = preload("res://src/infra/network/driver/proto.gd")
const Wire = preload("res://tests/social_wire.gd")
const Direct = preload("res://src/infra/network/driver/direct.gd")
const Field = preload("res://src/game/field.gd")
const Driver = preload("res://src/infra/network/driver/session.gd")

class Skills extends RefCounted:
	var data := {"skills":{"1":{"WeaponLimit":11},"2":{"WeaponLimit":15}}}

func _initialize():
	verify.call_deferred()

func change(id:int,slot:int,item:int) -> PackedByteArray:
	var goods := {2:item,3:slot,4:7,13:3}
	return Wire.frame(137,Codec.encode("change_equip_data",{1:id,2:goods,3:-1 if item else slot}))

func add_goods(id:int,template:int,site:int,amount:int,hint:=1,role:=7) -> PackedByteArray:
	return Wire.frame(130,Codec.encode("add_goods_data",{1:role,2:id,3:template,5:amount,7:site,8:hint,11:id,13:-1}))

func check_item_hints():
	var session = preload("res://src/infra/network/session.gd").new()
	root.add_child(session)
	var driver = session.driver
	driver.role_id = 7
	driver.character = Codec.decode("role_data",Codec.encode("role_data",{1:7,2:"Test"}))
	driver.active = true
	session.phase = "playing"
	var shared := add_goods(3,301,1,4)
	driver.ingest(add_goods(1,302,1,2)+add_goods(2,301,0,1)+shared+shared)
	driver.ingest(add_goods(4,304,1,4,0)+add_goods(5,305,1,2,1,8))
	driver.ingest(Wire.frame(131,Direct.write("item_delta",[0,3,2,-1,0,3,2,1])))
	var current:Dictionary = session.snapshot()
	assert(current.bag_events.size()==2 and current.goods.size()==1 and current.goods[0][1]==2)
	assert(current.warehouse.rows.size()==3 and current.item_hints.size()==4)
	var panel = preload("res://src/ui/rewards.gd").new()
	var field := Field.new()
	root.add_child(field)
	for id in ["301","302"]:
		field.items[id] = {"Name":id,"Icon":"","IconBundleDir":"","IsEquip":false}
	for event in current.item_hints:
		panel.push(field.describe_item(event.row,event.amount))
	var first:Dictionary = panel.take(0.5)
	var second:Dictionary = panel.take(0.5)
	assert(first.id==302 and first.count==2 and first.source[7]==1)
	assert(second.id==301 and second.count==7 and second.source[7]==0)
	field.free()
	assert(panel.take(0.5).is_empty())
	assert(session.snapshot().item_hints.is_empty())
	driver.ingest(add_goods(6,306,1,1))
	current = session.snapshot()
	assert(current.bag_events.is_empty() and current.item_hints.size()==1)
	driver.ingest(add_goods(7,307,1,1))
	driver.drop()
	assert(driver.item_hints.is_empty())
	panel.free()
	session.free()
	print("PASS ordered bag and warehouse hints, duplicate, muted, wrong actor and teardown")

func verify():
	check_item_hints()
	var driver := Driver.new()
	driver.role_id = 7
	driver.active = true
	driver.character = {1:7,27:[{1:803,2:301,3:-1,4:2,7:0,9:1,11:2,13:1}]}
	assert(peers(driver))
	var game := Field.new()
	root.add_child(game)
	assert(owner(driver,game))
	game.spells = null
	assert(actions(game))
	game.free()
	driver.free()
	print("PASS scene actions, equipment deltas, pending peers, NPC selection and click guards")
	quit()

func peers(d):
	var player := Wire.frame(110,Codec.encode("role_data_mini",{2:18,15:11,16:12,17:1,18:13,19:14,20:15,21:true}))
	var gear := change(18,3,301)
	d.ingest(player+gear.slice(0,9))
	assert(d.peers[18].appearance==[11,12,13,14,15])
	d.ingest(gear.slice(9))
	assert(not d.steering)
	assert(d.player_stage.advance(5,d.steering)==18)
	var first:Dictionary = d.take_motion().back()
	assert(first.gear==[11,301,13,14,15] and first.forge==7 and first.series==3 and first.mounted)
	d.ingest(change(18,0,401)+change(18,1,403)+change(18,10,405)+change(18,15,404)+change(18,3,0))
	var events:Array = d.take_motion()
	assert(events.size()==5 and events[0].gear==[11,301,401,14,15])
	assert(events.back().gear==[403,-1,401,404,405] and events.back().forge==0 and events.back().series==0)
	assert(first.gear==[11,301,13,14,15])
	d.ingest(change(18,0,0))
	assert(d.take_motion()[0].gear[2]==-1)
	d.ingest(change(98,3,111)+change(18,103,222)+Wire.frame(137,Codec.encode("change_equip_data",{1:18,3:-1})))
	assert(not d.take_motion() and not d.take_bag())
	d.ingest(Wire.frame(50134,Codec.encode("role_data_mini",{2:18,16:801,17:5,26:4})))
	var update:Dictionary = d.take_motion()[0]
	assert(update.gear[1]==801 and update.series==4 and update.forge==5)
	return true

func owner(d,game):
	game.items = {"301":{"Category":15}}
	game.spells = Skills.new()
	var owned:Array = d.character[27]
	var before := owned.duplicate(true)
	game.online = true
	game.hero = Vector2(10,15)
	game.motion.path = [Vector2(12,12)]
	game.casting.chasing = 42
	d.ingest(change(7,3,301))
	var entered:Dictionary = game.refresh_bag(owned,d.take_bag())
	assert(entered.stop=={"stop":Vector2i(10,15),"direction":game.motion.facing})
	assert(game.armed and game.bar[0]==2 and game.displayed_gear(3)[4]==7)
	assert(not game.motion.path and game.casting.chasing==-1)
	assert(owned==before and not game.inventory.first(3))
	d.ingest(Wire.frame(131,Direct.write("item_delta",[0,1,803,3,0,1,4,0])))
	game.refresh_bag(owned,d.take_bag())
	assert(game.displayed_gear(3)[4]==2 and game.inventory.first(3)[1]==803)
	var equipped := owned.duplicate(true)
	d.ingest(change(7,3,0))
	game.refresh_bag(owned,d.take_bag())
	assert(owned==equipped and not game.armed and game.bar[0]==1)
	game.motion.path = [Vector2(20,12)]
	game.motion.departure = {"path":"pending"}
	d.ingest(Wire.frame(131,Direct.write("item_delta",[0,2,803,-1,0,1,6,0])))
	assert(not game.refresh_bag(owned,d.take_bag()).stop)
	assert(not game.motion.path and not game.appearance_changes and game.inventory.slots[6][1]==803)
	game.motion.path = [Vector2(20,12)]
	d.ingest(Wire.frame(131,Direct.write("item_delta",[0,3,803,-1,0,1,9,0])))
	game.refresh_bag(owned,d.take_bag())
	assert(game.motion.path and game.inventory.slots[9][1]==803)
	var snapshot := PackedByteArray()
	Codec.append_value(snapshot,1,"goods_data",owned[0])
	d.ingest(change(7,3,301)+Wire.frame(237,snapshot))
	game.refresh_bag(d.character[27],d.take_bag())
	assert(not game.armed and not game.appearance_changes and d.character[27].size()==1)
	return true

func actions(game):
	const Selection = preload("res://src/game/actors/selection.gd")
	var contact := preload("res://src/game/contact_pick.gd").new()
	var row := {1:4,2:51,5:120,6:100}
	var data := {"phase":"playing","has_stall":false,"residents":{4:row},"gather_points":{}}
	game.online = true
	game.alive = true
	game.hero = Vector2(100,100)
	game.sprite_index.sync(data.residents,[],true)
	game.loot.labels = [{"id":13,"point":Vector2(10,10)}]
	game.skill_timing.action_end = Time.get_ticks_msec()+10000
	contact.step(game,data,0)
	var click := {"gather":false,"id":4,"point":Vector2(120,100),"row":row}
	contact.pending = click
	assert(not contact.step(game,data,100))
	assert(game.touch_drop(Vector2(10,10)) and game.loot.approach<0)
	game.skill_timing.action_end = 200
	contact.pending = click
	assert(contact.step(game,data,200)=={"npc":4})
	var index = game.sprite_index
	assert(Selection.locate(index.marked,Vector2(-100,200),{4:{"point":Vector2.ONE}},{},{},index.residents)==Vector2(20,100))
	index.sync({4:row.duplicate()},[],true)
	assert(index.marked==0)
	index.select_npc(4)
	game.casting.selected = 31
	assert(index.marked==index.NPC_BASE+4)
	var actors := {31:{},32:{}}
	index.marked = 31
	index.release(actors,32,{},preload("res://src/game/hits.gd").new())
	assert(index.marked==31)
	index.release(actors,31,{},preload("res://src/game/hits.gd").new())
	actors[31] = {}
	assert(index.marked==0)
	index.marked = 31
	index.clear()
	assert(index.marked==0)
	return true
