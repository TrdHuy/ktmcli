extends SceneTree

# Bot đổi vũ khí khi đang xem (#246). Ba gói theo đúng thứ tự server gửi: 131 gỡ kiếm,
# 131 mặc phi đao, 137 báo hình. Trong lúc hình mới còn tải, nhân vật giữ hình đang
# mặc: thân có sẵn trong bản web luôn cầm kiếm nên không được hiện ra.
const Session = preload("res://src/infra/network/driver.gd")
const Field = preload("res://src/game/field.gd")
const Proto = preload("res://src/infra/network/proto.gd")
const Direct = preload("res://src/infra/network/direct.gd")
const Packets = preload("res://tests/skill_sync.gd")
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
	# Giây tải của mỗi động tác. Trang xem đo được 1–2 giây cho lần đầu.
	for delay in [0.0,0.3,0.8,1.2]:
		check_strikes(delay,0.0)
		# Bot đứng 7 giây rồi mới đánh: hình đã tải sẵn, đòn nào cũng vung đúng lúc.
		check_strikes(delay,7.0)
	check_hold_ends()
	check_peer()
	print("PASS every confirmed strike is seen after the swap, however late its clip loads")
	quit()

# Bot kttcd55374, 22:13 ngày 26/12: cầm kiếm rồi server xác nhận ba đòn cách nhau
# 1,5 giây. Hai đòn đầu là đòn thường, đòn ba chí mạng (45010 dài 14, 14, 16 byte).
const BEATS := [0.0,1.5,3.0]
const FRAME := 1.0/30.0

func armed_bot() -> Dictionary:
	var driver := Session.new()
	driver.active = true
	driver.role_id = BOT
	var row := func(db:int,item:int,slot:int,bag:int): return {1:db,2:item,3:slot,4:0,7:0,9:1,10:0,11:bag,13:0}
	driver.character = {1:BOT,27:[row.call(501,SWORD,-1,4),row.call(502,KNIFE,3,-1)]}
	var game := Field.new()
	root.add_child(game)
	game.visuals = {"parts":{"MaleWeapon":{"0":"kongshou","1":"danshoujian01"},"MaleArmor":{"0":"armor01"},"MaleHead":{"0":"helm00"}}}
	game.items = {str(SWORD):{"Category":12,"ResMale":1},str(KNIFE):{"Category":22,"ResMale":0}}
	game.tables = {"maps":{}}
	for clip in ["MeleeWCut","MeleeWNormalStand","FreeAttack","FreeNormalStand"]:
		game.clips[clip] = {"count":10,"period":70}
	game.online = true
	game.alive = true
	game.local_actor = BOT
	game.refresh_bag(driver.character[27],[])
	assert(game.suit.Weapon=="kongshou")
	game.leader_pose.last = {"outfit":WORN}
	# Vẫn quay về phía con quái vừa đánh bằng phi đao.
	game.motion.facing = 6
	game.pad.octant = 6
	driver.inventory_frame(131,moved(2,502,-1,4))
	driver.inventory_frame(131,moved(1,501,3,-1))
	driver.bag_updates.equipment(Proto.encode("change_equip_data",{1:BOT,2:{2:SWORD,3:3,4:0,13:0},3:-1}),BOT,{},{},[],driver.bag_events)
	game.refresh_bag(driver.character[27],driver.take_bag())
	assert(game.suit.Weapon=="danshoujian01" and not game.bundled_suit())
	game.spells = preload("res://src/game/spells.gd").new({"skills":{"1":{"CastEffectID":-1,"MaleCastSound":"","FemaleCastSound":"","CastActionID":9,"FixedAttackActionCount":-1}}})
	return {"driver":driver,"game":game,"loads":[],"now":0.0}

func strike(world:Dictionary,special:bool):
	var raw := {1:BOT,2:6,3:1,4:int(world.game.hero.x),5:int(world.game.hero.y)}
	if special:
		raw[6] = true
	world.driver.ingest(Packets.frame(45010,Proto.encode("g2_c_use_skill",raw)))
	var events:Array = world.driver.take_skill_events()
	assert(events.size()==1,"The server's cast was filtered")
	world.game.receive_casts({"local_id":BOT,"rate":60,"attack_speed":0,"cast_speed":0,"hits":[],"steering":[],
		"skill_events":events,"casts":world.driver.take_casts()})

# One rendered frame, then the loader: the same order as the game loop.
func render(world:Dictionary,delay:float) -> Array:
	var game = world.game
	game.advance(FRAME,{"actors":false},0.0)
	var shown:Array = game.state.outfit
	world.now += FRAME
	var request:Dictionary = game.wardrobe.take()
	if request:
		request.ready = world.now+delay
		world.loads.append(request)
	if world.loads and world.now>=world.loads[0].ready:
		var done:Dictionary = world.loads.pop_front()
		game.wardrobe.cache[done.key] = range(10).map(func(i): return [done.action,i,done.skin.Weapon])
		game.wardrobe.poses[done.key] = done.action
		game.wardrobe.pending = ""
	return shown

func close(world:Dictionary):
	world.game.free()
	world.driver.free()

# late là số giây từ lúc server xác nhận đòn tới khung đầu của động tác.
func check_strikes(delay:float,idle:float):
	var world := armed_bot()
	for i in int(idle/FRAME):
		render(world,delay)
	var late := [-1.0,-1.0,-1.0]
	var sizes := [{},{},{}]
	for i in int(4.5/FRAME):
		var beat := BEATS.find(snappedf(i*FRAME,0.001))
		if beat>=0:
			strike(world,beat==2)
		var shown := render(world,delay)
		var turn := mini(int(i*FRAME/1.5+0.001),2)
		var pose := "CritAttack" if turn==2 else "NormalAttack"
		if not shown or not shown[0] is String or shown[0]!=pose or not world.game.leader_action.last_layer:
			continue
		assert(shown[2]=="danshoujian01")
		if late[turn]<0:
			assert(shown[1]==0,"The swing must start at its first frame")
			late[turn] = i*FRAME-BEATS[turn]
		sizes[turn][shown[1]] = true
	print("STRIKES load=",delay," idle=",idle," late=",late," frames=",sizes.map(func(row): return row.size()))
	for turn in 3:
		assert(late[turn]>=0,"Strike %d not seen with a load of %.1f s"%[turn+1,delay])
	# Đòn hai và ba không bị cụt khi hình tới trễ.
	assert(sizes[1].size()>=7 and sizes[2].size()>=7)
	assert(idle==0 or late.max()<0.05)
	close(world)

func poses(world:Dictionary,delay:float,seconds:float) -> Array:
	var names := []
	for i in int(seconds/FRAME):
		var shown := render(world,delay)
		if shown and shown[0] is String and (not names or names[-1]!=shown[0]):
			names.append(shown[0])
	return names

# Chờ hình không được giữ mãi một đòn đã qua.
func check_hold_ends():
	# Tải quá lâu thì bỏ đòn, không vung tay khi trận đánh đã xong.
	var world := armed_bot()
	strike(world,true)
	assert(not poses(world,4.0,10.0).has("CritAttack"))
	close(world)
	# Bước đi hủy đòn đang chờ.
	world = armed_bot()
	strike(world,true)
	poses(world,1.0,0.5)
	world.game.leader_action.advance(FRAME,true,true,false,false,6,0.0)
	assert(not poses(world,1.0,3.0).has("CritAttack"))
	close(world)
	# Không tải được hình thì đòn hết giờ, kể cả khi còn hình khác đang tải.
	world = armed_bot()
	strike(world,true)
	render(world,60.0)
	world.game.wardrobe.failed[world.game.wardrobe.pending] = Time.get_ticks_msec()+60000
	world.game.wardrobe.pending = ""
	world.loads.clear()
	poses(world,60.0,3.0)
	assert(world.game.leader_action.pose=="FightStand")
	close(world)

func swap(driver) -> Array:
	driver.inventory_frame(131,moved(2,501,-1,4))
	driver.inventory_frame(131,moved(1,502,3,-1))
	var art := Proto.encode("change_equip_data",{1:BOT,2:{2:KNIFE,3:3,4:0,13:0},3:-1})
	driver.bag_updates.equipment(art,BOT,{},{},[],driver.bag_events)
	var events:Array = driver.take_bag()
	assert(events.size()==3)
	return events

# Người chơi khác trong khung nhìn dùng chung cách chờ hình.
func check_peer():
	var game := Field.new()
	root.add_child(game)
	game.update_player({"peer":11,"spawn":Vector2(100,100),"direction":6,"speed":20,"sex":0,"hp":100,"name":"Peer"})
	var peer:Dictionary = game.players[11]
	peer.skin = {"Armor":"armor00","Weapon":"danshoujian01","Head":"helm00","Mantle":"","Rider":""}
	peer.pose_set = ""
	peer.model_frame = {"parts":WORN}
	peer.combat_pose.cast({"CastActionID":9},true,6,0,0,false)
	var seen := {}
	for i in int(3.0/FRAME):
		var shown:Array = game.advance_players(FRAME,Vector2.ZERO,Rect2(-500,-500,1000,1000))[0].parts
		if shown[0] is String:
			seen[shown] = true
		if i*FRAME>=1.2 and game.wardrobe.pending:
			var request:Dictionary = game.wardrobe.request
			game.wardrobe.cache[request.key] = range(10).map(func(at): return [request.action,at])
			game.wardrobe.pending = ""
	assert(seen.has(["CritAttack",0]) and seen.keys().filter(func(row): return row[0]=="CritAttack").size()>=7)
	game.free()
