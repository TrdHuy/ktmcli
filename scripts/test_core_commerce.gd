extends SceneTree

const Commerce = preload("res://game/commerce.gd")
const Warehouse = preload("res://game/warehouse.gd")
const Exchange = preload("res://game/exchange.gd")
const Shop = preload("res://game/shop.gd")
const Stall = preload("res://game/stall_items.gd")
const Field = preload("res://game/field.gd")

func _initialize():
	await process_frame
	assert(Commerce.mode in ["script","native","compare"])
	assert((Commerce.bridge()!=null)==(Commerce.mode!="script"))
	var game := Field.new()
	root.add_child(game)
	game.alive = true
	game.items = {"37":{"Name":"Tea","IsEquip":false,"Price":0,"BindType":0,"IconBundleDir":"i","Icon":"tea"},
		"39":{"Name":"Cape","IsEquip":true,"Price":5,"BindType":1,"DetailType":1,"Level":2,
			"IconBundleDir":"i","Icon":"cape","ItemValue":200,"GreenProp":[],"HiddenProp":[]}}
	game.rating.setup({"modifiers":[],"levels":{},"values":{
		"Magic_Combine_Def":{"MagicSourceDef":[],"MagicDescDef":[]},
		"List_Equip_Random_Pos":[],"List_Equip_Type_Rate":[],"List_Equip_Level":[],
		"List_StarLevelStruct":[],"List_Equip_StarLevel":[],"List_Enhance_Value":[]}})
	game.capacity = 42
	game.inventory.load_role([item(10,0)])
	check_store(game)
	check_trade(game)
	check_stalls(game)
	if "--catalog" in OS.get_cmdline_user_args():
		check_catalog(game)
	assert(Commerce.mismatches==0 and game.rating.gear_mismatches==0)
	game.free()
	print("PASS commerce ",Commerce.mode)
	quit()

func item(db:int,index:int,site:=0,template:=37) -> Dictionary:
	return {1:db,2:template,3:-1,4:0,7:site,9:2,10:0,11:index,99:"opaque"}

func check_store(game):
	var store := {"open":false,"changed":false,"silver":100020003,"rows":[]}
	var session := {"local_id":11,"money":12345,"warehouse":store,"bag_events":[]}
	var data := Warehouse.screen(game,session)
	assert(not data.open and not data.has("store") and not data.has("reload"))
	assert(data.can_move and data.hand_label=="1 Vạn 2345" and data.store_label=="1 Ức 2 Vạn 3")
	store.changed = true
	game.conditions.active[13] = 1
	var first := item(101,99,1)
	var second := item(102,99,1)
	var empty := item(103,2,1)
	empty[9] = 0
	var equipped := item(104,3,1)
	equipped[3] = 7
	store.rows = [null,first,empty,equipped,item(105,-1,1),item(106,100,1),item(107,4),item(108,5,1,500),second]
	data = Warehouse.screen(game,session)
	assert(not data.reload and not data.can_move and data.owner==11)
	assert(data.store.capacity==100 and data.store.slots.size()==1)
	assert(is_same(data.store.slots[99].source,second) and data.store.slots[99].source[99]=="opaque")
	assert(not data.bag.slots[0].actions.is_empty())
	game.conditions.active.clear()
	store.changed = false
	session.bag_events = [{},{"reload":true}]
	game.alive = false
	data = Warehouse.screen(game,session)
	assert(data.reload and not data.can_move)
	game.alive = true
	store.open = true
	assert(Warehouse.screen(game,session).can_move)

func check_trade(game):
	var trade := {"open":false,"ticket":10}
	var session := {"trade":trade,"money":90}
	assert(Exchange.screen(game,session)==trade)
	trade.merge({"open":true,"mine":[null,item(2,1),item(3,2,0,543)],"theirs":[],
		"offer":70000,"receive":119999},true)
	var row := item(4,8)
	trade.theirs.resize(10)
	trade.theirs[9] = row
	var data := Exchange.screen(game,session)
	assert(not data.full and data.available==90 and data.ticket==10 and data.tax==11999)
	assert(data.mine.slots.keys()==[1] and is_same(data.theirs.slots[9].source,row))
	assert(not data.mine.slots[1].has("actions") and not data.bag.slots[0].has("actions"))
	trade.theirs.append(item(5,10))
	trade.receive = 214748365
	data = Exchange.screen(game,session)
	assert(data.full and data.theirs.slots.size()==1 and data.tax==-21474836)
	assert(data.labels[2]=="-4836" and trade.theirs.size()==11)

func check_stalls(game):
	var a := item(1,5)
	var b := item(2,0,0,39)
	b[4] = 1
	var copy := item(3,5)
	var loose := item(4,0)
	loose.erase(11)
	var goods := [null,a,loose,b,copy,item(5,1,1)]
	var rows := Shop.stock(goods,game.items,false)
	assert(rows.size()==3 and rows[0].id==2 and not rows[0].allowed and rows[1].price==1)
	assert(is_same(rows[1].source,copy) and rows[2].id==4)
	var replacement := a.duplicate()
	replacement[9] = 11
	var prices := {1:75,2:25}
	var listed := Shop.stock([a,b,replacement,loose],game.items,true)
	var result := Stall.listings(listed,prices)
	assert(result.size()==2 and is_same(result[0],listed[2]) and result[0].amount==11)
	assert(listed[0].price==75 and listed[1].price==25 and listed[3].price==1)
	var state := {"mode":"sell","data":{2:19,3:"Name",4:"",5:[a,b,replacement],6:prices}}
	var data := Shop.stall(state,goods,game.items,{"i/tea":[18]},game.rating)
	assert(data.title=="Name" and data.listed[0].icon==[18] and data.listed[1].tier==0)
	assert(data.listed[1].name=="Cape +1" and data.items.size()==3 and data.listed[1].allowed)

func check_catalog(game):
	var archive := ZIPReader.new()
	assert(archive.open(ProjectSettings.globalize_path("res://../out/http/v2/world.zip"))==OK)
	var items:Dictionary = JSON.parse_string(archive.read_file("items.json").get_string_from_utf8())
	game.rating.setup(JSON.parse_string(archive.read_file("upgrades.json").get_string_from_utf8()))
	archive.close()
	var rows := []
	for key in items:
		var id := int(key)
		var source := item(10000000000+id,rows.size(),0,id)
		source[4] = id%17 if items[key].IsEquip else 0
		source[14] = {0:"7|12",1:"12|0"}
		rows.append(source)
	var stock := Shop.stock(rows,items,false)
	var decorated := Stall.decorate(stock,items,{},game.rating)
	assert(decorated.size()==rows.size() and not rows.is_empty())
	print("PASS commerce catalog items=",rows.size())
