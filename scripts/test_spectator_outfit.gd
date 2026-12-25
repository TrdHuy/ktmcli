extends SceneTree

# Bot đổi vũ khí khi đang xem (#246). Ba gói theo đúng thứ tự server gửi: 131 gỡ kiếm,
# 131 mặc phi đao, 137 báo hình. Trong lúc hình mới còn tải, nhân vật giữ hình đang
# mặc: thân có sẵn trong bản web luôn cầm kiếm nên không được hiện ra.
const Session = preload("res://src/infra/network/driver/session.gd")
const Field = preload("res://src/game/field.gd")
const Proto = preload("res://src/infra/network/driver/proto.gd")
const Direct = preload("res://src/infra/network/driver/direct.gd")
const BOT := 200108
const SWORD := 10030
const KNIFE := 12628
const WORN := [[0,null,[0,0,8,8,0,0],8]]

func moved(kind:int,db:int,slot:int,bag:int) -> PackedByteArray:
	return Direct.write("item_delta",PackedInt32Array([0,kind,db,slot,0,1,bag,0]))

func _initialize():
	verify.call_deferred()

func verify():
	var driver := Session.new()
	driver.active = true
	driver.role_id = BOT
	var row := func(db:int,item:int,slot:int,bag:int): return {1:db,2:item,3:slot,4:0,7:0,9:1,10:0,11:bag,13:0}
	driver.character = {1:BOT,27:[row.call(501,SWORD,3,-1),row.call(502,KNIFE,-1,4)]}
	var game := Field.new()
	root.add_child(game)
	game.visuals = {"parts":{"MaleWeapon":{"0":"kongshou","1":"danshoujian01"},"MaleArmor":{"0":"armor00"},"MaleHead":{"0":"helm00"}}}
	game.items = {str(SWORD):{"Category":12,"ResMale":1},str(KNIFE):{"Category":22,"ResMale":0}}
	game.online = true
	game.alive = true
	game.refresh_bag(driver.character[27],[])
	assert(game.suit.Weapon=="danshoujian01" and game.bundled_suit())
	game.refresh_bag(driver.character[27],swap(driver))
	assert(game.displayed_gear(3)[2]==KNIFE and game.armed)
	assert(game.suit.Weapon=="kongshou" and not game.bundled_suit())
	# A pose not used before is requested. The worn frame stays until it arrives.
	game.pad.octant = 3
	game.leader_pose.last = {"outfit":WORN}
	assert(game.suit_frame(false,0)==WORN,"The bundled body with a sword replaced the outfit")
	assert(game.wardrobe.pending)
	game.wardrobe.cache[game.wardrobe.pending] = [["knife"]]
	game.wardrobe.pending = ""
	assert(game.suit_frame(false,0)==["knife"])
	# A pose that cannot load must not freeze the character.
	game.pad.octant = 5
	game.last_outfit = ""
	assert(game.suit_frame(false,0)==WORN)
	game.wardrobe.failed[game.wardrobe.pending] = Time.get_ticks_msec()+60000
	game.wardrobe.pending = ""
	assert(game.suit_frame(false,0)==[])
	game.free()
	driver.free()
	print("PASS weapon swap packets and outfit held while the new pose loads")
	quit()

func swap(driver) -> Array:
	driver.inventory_frame(131,moved(2,501,-1,4))
	driver.inventory_frame(131,moved(1,502,3,-1))
	var art := Proto.encode("change_equip_data",{1:BOT,2:{2:KNIFE,3:3,4:0,13:0},3:-1})
	driver.bag_updates.equipment(art,BOT,{},{},[],driver.bag_events)
	var events:Array = driver.take_bag()
	assert(events.size()==3)
	return events
