extends "test_spectator.gd"

# Mở trang xem lúc bot đang chạy (#245). Ảnh chụp chỉ còn lệnh đi 107 mới nhất và
# vị trí 112 mới nhất bot gửi, 112 đi mỗi 800 ms cả khi đang chạy. Nhân vật phải
# chạy tiếp từ chỗ bot đang đứng tới hết đường, như người khác đang chạy đi vào
# tầm nhìn trong Unity: server gửi vị trí hiện tại kèm đường còn lại (LoadAlreadyData).
const Field = preload("res://src/game/field.gd")
const SPEED := 20 # 300 px mỗi giây
const ROUTE := [Vector2(1000,3000),Vector2(4000,3000),Vector2(4000,6000)]

func bot(command:int,name:String,values:Dictionary) -> PackedByteArray:
	return record(1,frame(command,Proto.encode(name,values)))

func walk(points:Array) -> PackedByteArray:
	var nodes := "|".join(points.map(func(p): return "%d_%d"%[p.x,p.y]))
	return bot(107,"sprite_move_data",{1:BOT,2:points[0].x,3:points[0].y,4:points[-1].x,5:points[-1].y,6:nodes})

func at(point:Vector2,map:=6) -> PackedByteArray:
	return bot(112,"sprite_position_data",{1:BOT,2:map,3:int(point.x),4:int(point.y)})

func halt(point:Vector2,direction:int) -> PackedByteArray:
	return bot(413,"sprite_stop_move",{1:BOT,2:int(point.x),3:int(point.y),4:1,5:SPEED,6:direction})

func live() -> PackedByteArray:
	return record(2,PackedByteArray())

func enter(map:=6) -> PackedByteArray:
	return record(0,frame(104,role_data(map,Vector2i(1000,3000))))

# Open the page with this snapshot, spend some time loading the map while more
# records arrive, then place the leader as main does and apply the first frames.
func open(snapshot:PackedByteArray,loading_ms:=0,during:=PackedByteArray()) -> Dictionary:
	var dashboard := Dashboard.new()
	var seen := Seen.new()
	var connection = await watch(dashboard,seen)
	assert(dashboard.peer.put_packet(snapshot)==OK)
	for i in 300:
		await step(connection,dashboard,seen)
		if connection.phase=="loading_region":
			break
	assert(connection.phase=="loading_region",connection.phase)
	var game = Field.new()
	var view := {"dashboard":dashboard,"seen":seen,"connection":connection,"game":game}
	await load_map(view,loading_ms,during)
	return view

func load_map(view:Dictionary,loading_ms:int,during:PackedByteArray):
	var connection = view.connection
	if during:
		assert(view.dashboard.peer.put_packet(during)==OK)
	var until:int = Time.get_ticks_msec()+loading_ms
	for i in 5:
		await step(connection,view.dashboard,view.seen)
	while Time.get_ticks_msec()<until:
		await step(connection,view.dashboard,view.seen)
	view.seen.steering.clear()
	var game = view.game
	game.motion = Motion.new()
	game.hero = connection.driver.spawn
	game.motion.facing = connection.driver.character[15]
	game.spectating = true
	game.online = true
	game.alive = true
	await connection.finish_region(true)
	assert(connection.phase=="playing")
	await settle(view)

func settle(view:Dictionary):
	for i in 4:
		await step(view.connection,view.dashboard,view.seen)
	view.game.apply_motion(view.seen.steering)
	view.seen.steering.clear()

# Let the leader walk on its own for this long, without any message.
func run(view:Dictionary,seconds:float) -> Array:
	var game = view.game
	var track := [game.hero]
	for i in roundi(seconds*50):
		game.hero = game.motion.integrate(game.hero,SPEED,0.02)
		track.append(game.hero)
	return track

func close(view:Dictionary):
	assert(view.dashboard.received==0 and view.connection.driver.socket.refused==0)
	view.connection.queue_free()
	view.game.free()
	view.dashboard.listener.stop()

# Progress along ROUTE, and how far beside it the point lies.
func progress(point:Vector2) -> Array:
	if point.x<3999 or point.y<3001:
		return [point.x-1000,absf(point.y-3000)]
	return [3000+point.y-3000,absf(point.x-4000)]

func check_running() -> bool:
	# Snapshot: the walk started long ago and the bot now stands at (2500,3000).
	var started := Time.get_ticks_msec()
	var view:Dictionary = await open(enter()+walk(ROUTE)+at(Vector2(2500,3000))+live(),1500)
	var game = view.game
	var most:float = 1500+(Time.get_ticks_msec()-started)*0.3
	var first:Array = progress(game.hero)
	# 1.5 s of loading at 300 px/s: the leader is where the bot is by now.
	assert(first[0]>=1500+450 and first[0]<=most and first[1]<=1,"%s most %s"%[game.hero,most])
	assert(game.motion.path==[ROUTE[1],ROUTE[2]] and not game.motion.walking,str(game.motion.path))
	var track := run(view,1.0)
	assert(game.motion.facing==Motion.heading(Vector2(1,0)))
	assert(absf(progress(game.hero)[0]-first[0]-300)<=8,str(game.hero))
	# The bot reports itself while it walks. The leader is neither pulled nor stopped.
	var before:Vector2 = game.hero
	game.apply_motion([{"spectator_position":before-Vector2(200,0)}])
	assert(game.hero==before and game.motion.path.size()==2)
	track.append_array(run(view,20.0))
	var last := -1.0
	for point in track:
		var now:Array = progress(point)
		assert(now[0]>=last and now[1]<=1,str(point))
		assert(last<0 or now[0]-last<=12,"jump at "+str(point))
		last = now[0]
	assert(game.hero==ROUTE[2] and game.motion.path.is_empty() and game.motion.facing==Motion.heading(Vector2(0,1)))
	close(view)
	print("PASS running bot: the leader goes on from ",1000+int(first[0])," to the end without a jump")
	return true

# More records arrive while the map loads. The newest place wins.
func check_loading() -> bool:
	var view:Dictionary = await open(enter()+walk(ROUTE)+at(Vector2(1300,3000))+live(),0,
		at(Vector2(2000,3000))+at(Vector2(3000,3000))+at(Vector2(4000,3200)))
	var game = view.game
	var now := progress(game.hero)
	assert(now[0]>=3200 and now[0]<=3400 and now[1]<=1,str(game.hero))
	assert(game.motion.path==[ROUTE[2]])
	close(view)
	# A new walk while loading replaces the one of the snapshot.
	view = await open(enter()+walk(ROUTE)+at(Vector2(1300,3000))+live(),0,
		at(Vector2(2000,3000))+walk([Vector2(2100,3000),Vector2(2100,1000)]))
	game = view.game
	assert(game.hero.x==2100 and game.hero.y<=3000 and game.hero.y>=2800,str(game.hero))
	assert(game.motion.path==[Vector2(2100,1000)])
	close(view)
	print("PASS records that arrived during loading place the leader at the newest point")
	return true

func check_finished() -> bool:
	# The bot arrived and only its place was sent since: stand at the end.
	var view:Dictionary = await open(enter()+walk(ROUTE)+at(ROUTE[2])+live())
	assert(view.game.hero==ROUTE[2] and view.game.motion.path.is_empty(),str(view.game.hero))
	assert(view.game.motion.facing==Motion.heading(Vector2(0,1)),str(view.game.motion.facing))
	assert(run(view,1.0).all(func(p): return p==ROUTE[2]))
	close(view)
	# The rest of the way is shorter than the loading time: never past the end.
	view = await open(enter()+walk(ROUTE)+at(Vector2(4000,5900))+live(),1000)
	assert(view.game.hero==ROUTE[2] and view.game.motion.path.is_empty(),str(view.game.hero))
	assert(view.game.motion.facing==Motion.heading(Vector2(0,1)))
	close(view)
	# Stopped in the snapshot, and stopped far away while the map loads.
	view = await open(enter()+walk(ROUTE)+at(Vector2(2500,3000))+halt(Vector2(2600,3000),6)+live())
	assert(view.game.hero==Vector2(2600,3000) and view.game.motion.path.is_empty() and view.game.motion.facing==6,
		str([view.game.hero,view.game.motion.facing]))
	close(view)
	view = await open(enter()+walk(ROUTE)+at(Vector2(1500,3000))+live(),0,halt(Vector2(3500,3000),4))
	assert(view.game.hero==Vector2(3500,3000) and view.game.motion.path.is_empty() and view.game.motion.facing==4,
		str(view.game.hero))
	close(view)
	print("PASS finished or stopped walk: the leader stands at the last point")
	return true

# The server took the walk away after the 107: moved the bot, killed it or both.
func check_interrupted() -> bool:
	var pulled := record(0,frame(161,("%d:1200:3100:2"%BOT).to_utf8_buffer()))
	for during in [false,true]:
		var snapshot := enter()+walk(ROUTE)+at(Vector2(1500,3000))
		var rest := live()+pulled if during else pulled+live()
		var view:Dictionary = await open(snapshot+rest)
		assert(view.game.hero==Vector2(1200,3100) and view.game.motion.path.is_empty(),str([during,view.game.hero]))
		close(view)
	var dead:Dictionary = await open(enter()+walk(ROUTE)+at(Vector2(1500,3000))+
		record(0,frame(183,str(BOT).to_utf8_buffer()))+live())
	assert(dead.connection.driver.character[16]==0 and dead.game.motion.path.is_empty())
	assert(dead.game.hero==Vector2(1500,3000),str(dead.game.hero))
	close(dead)
	print("PASS a correction or death after the walk leaves no old path")
	return true

# A map change right after opening, during the first load, and a bot that enters again.
func check_new_map() -> bool:
	var entry:PackedByteArray = fixture().filter(func(r): return r[1]==123)[0][2]
	var view:Dictionary = await open(enter()+walk(ROUTE)+at(Vector2(2500,3000))+live(),0,
		record(0,frame(123,entry))+walk([Vector2(2218,689),Vector2(2218,1889)])+at(Vector2(2218,989),35))
	var connection = view.connection
	assert(connection.phase=="loading_region" and connection.driver.map_id==35 and view.game.motion.path.is_empty())
	await load_map(view,0,PackedByteArray())
	assert(view.game.hero.x==2218 and view.game.hero.y>=989 and view.game.hero.y<=1189,str(view.game.hero))
	assert(view.game.motion.path==[Vector2(2218,1889)])
	# Offline for a while, then a new 104 and a walk while its map loads.
	assert(view.dashboard.peer.put_packet(enter())==OK)
	for i in 300:
		await step(connection,view.dashboard,view.seen)
		if connection.phase=="loading_region":
			break
	assert(connection.phase=="loading_region" and connection.driver.map_id==6)
	await load_map(view,0,PackedByteArray())
	assert(view.game.hero==Vector2(1000,3000) and view.game.motion.path.is_empty(),str(view.game.hero))
	assert(view.dashboard.peer.put_packet(enter())==OK)
	for i in 300:
		await step(connection,view.dashboard,view.seen)
		if connection.phase=="loading_region":
			break
	await load_map(view,0,walk(ROUTE)+at(Vector2(2000,3000)))
	assert(progress(view.game.hero)[0]>=1000 and view.game.motion.path==[ROUTE[1],ROUTE[2]],str(view.game.hero))
	close(view)
	# A second 104 inside the snapshot drops the walk of the session before it.
	view = await open(enter()+walk(ROUTE)+at(Vector2(2500,3000))+enter()+live())
	assert(view.game.hero==Vector2(1000,3000) and view.game.motion.path.is_empty(),str(view.game.hero))
	close(view)
	print("PASS a new map or a new login never continues the old walk")
	return true

# On a horse the bot runs faster (45019). The time spent loading counts at that speed.
func check_mounted() -> bool:
	var fast := record(0,frame(45019,Proto.encode("g2_c_move_speed_changed",{1:BOT,2:40})))
	var started := Time.get_ticks_msec()
	var view:Dictionary = await open(enter()+fast+walk(ROUTE)+at(Vector2(1000,3000))+live(),1000)
	var gone:float = progress(view.game.hero)[0]
	assert(gone>=600 and gone<=(Time.get_ticks_msec()-started)*0.6,str(gone))
	close(view)
	print("PASS mounted bot goes on at its own speed")
	return true

# A bot that fights stands still: the last walk ended where it reports itself.
func check_fighting() -> bool:
	var spot := Vector2(3000,3000)
	var use := Proto.encode("c2_g_use_skill",{1:4,2:1,4:3000,5:3000})
	var fight := record(1,frame(45009,use))+record(0,frame(45010,cast_echo(use)))+at(spot)
	var view:Dictionary = await open(enter()+walk([ROUTE[0],spot])+at(spot)+fight+live(),500,fight)
	assert(view.game.hero==spot and view.game.motion.path.is_empty(),str(view.game.hero))
	assert(view.seen.skills.size()==1,str(view.seen.skills))
	close(view)
	print("PASS fighting bot stays where it stands and still attacks")
	return true

func verify():
	var results := [await check_running(),await check_loading(),await check_finished(),await check_interrupted(),
		await check_new_map(),await check_mounted(),await check_fighting()]
	if results.all(func(r): return r==true):
		print("PASS spectator running")
		quit()
	else:
		print("FAIL spectator running ",results)
		quit(1)
