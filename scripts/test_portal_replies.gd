extends SceneTree

const Sink = preload("test_scene_transfer.gd").Sink
const Codec = preload("res://src/infra/network/driver/proto.gd")
const Gates = preload("res://src/game/gates.gd")
const Trip = preload("res://src/game/world/itinerary.gd")

class Observed extends "res://src/infra/network/driver/load_performance.gd":
	var reports := []
	func write(id:int,stage:String,detail:String):
		reports.append([id,stage,detail])

func _initialize():
	check.call_deferred()

func check():
	var sink := Sink.new()
	var trace := Observed.new()
	sink.perf = trace
	sink.role_id = 7
	sink.map_id = 6
	sink.character = {1:7,12:6,13:120,14:100,15:7}
	sink.active = true
	var gates := Gates.new()
	var trip := Trip.new()
	var points := [[9,"Town",100,100,14,23,2100,1200,80]]
	var maps := {"14":{"MapType":"city","Level":9}}
	var info := Gates.describe(points[0],maps)
	assert(info.id==23 and info.resource=="passerby164" and info.destination==14)
	assert(info.name=="Town" and info.position==Vector2(100,100) and info.exit==Vector2i(2100,1200))
	assert(info.radius==80 and info.type==0 and info.level==9)
	var gate := gates.poll(2.1,Vector2(120,100),10,points,maps)
	gate.attempt = trip.request_id(6,14)
	assert(gate.attempt==0)
	assert(sink.portal(gate))
	assert(not trace.reports and not trace.requests)
	var queues := [sink.player_stage,sink.bot_stage,sink.population.packs,sink.population.areas,sink.population.plants,sink.population.stage]
	for queue in queues:
		queue.live[44] = {1:44}
		queue.pending.append({1:52})
	sink.population.residents[19] = {1:19}
	sink.steering.append({"peer":44})
	trace.enabled = true
	assert(sink.portal(gate))
	var packet:Array = sink.packets.back()
	var request = Codec.decode("scmap_change",packet[1],[1,2,3,4,5])
	assert(packet[0]==123 and request[1]==7 and request[2]==23 and request[3]==14)
	assert(request[4]==2100 and request[5]==1200 and request[8]==0)
	assert(trace.requests.has(123))
	var first := trace.active
	assert(trace.reports.any(func(r): return r[0]==first and r[1]=="portal_request" and "from=6 teleport=23 attempt=0" in r[2]))
	# The server may decline manual travel without an error packet.
	# A subsequent poll starts a new measurement, not a transfer.
	assert(not sink.transfer and sink.map_id==6 and not sink.portal_error)
	assert(gates.poll(2.1,Vector2(120,100),10,points,maps).key==gate.key)
	assert(sink.portal(gate))
	assert(trace.active!=first and trace.requests.has(123))
	assert(trace.reports.any(func(r): return r[0]==first and r[1]=="portal_pending" and "key=23 attempt=0" in r[2]))
	for code in range(5):
		# These replies do not contain key, destination or serial.
		sink.frame(123,Codec.encode("scmap_change",{1:7,7:code}))
		assert(not sink.portal_error.is_empty() and not sink.transfer)
		assert(trace.reports.back()[1]=="portal_reply_unmatched" and "code=%d"%code in trace.reports.back()[2])
		assert(trace.requests.has(123))
	trip.portal = [6,14]
	trip.attempt = 11
	gate.attempt = trip.request_id(6,14)
	assert(sink.portal(gate))
	assert(trace.reports.any(func(r): return r[0]==trace.active and r[1]=="portal_request" and "from=6 teleport=23 attempt=11" in r[2]))
	sink.frame(123,Codec.encode("scmap_change",{1:7,2:23,3:14,7:5,8:10}))
	assert(trace.requests.has(123) and trace.reports.back()[1]=="portal_reply_unmatched")
	sink.frame(123,Codec.encode("scmap_change",{1:7,2:23,3:14,7:5,8:11}))
	assert(not trace.active and not trace.requests and not sink.transfer)
	assert(sink.rejection=={"id":11,"goal":14})
	for queue in queues:
		assert(queue.live.has(44) and queue.pending.size()==1)
	assert(sink.portal(gate))
	# Success echoes the portal key but omits the attempt id.
	sink.frame(123,Codec.encode("scmap_change",{1:7,2:23,3:14,4:2100,5:1200,7:-1}))
	assert(not trace.requests and sink.transfer and sink.map_id==14)
	assert(not sink.portal_error and not sink.rejection)
	assert(not sink.steering and not sink.population.residents)
	for queue in queues:
		assert(not queue.live and not queue.pending)
	# A delayed spawn acknowledgement cannot revive an old scene.
	sink.frame(211,Codec.encode("load_already_data",{1:44,2:15,3:17,4:3,5:3,7:60,8:80}))
	assert(not sink.steering and not sink.population.changed)
	# Entry is acknowledged exactly once by the local role's speed update.
	trace.send(124)
	sink.receive_motion(45019,Codec.encode("g2_c_move_speed_changed",{1:8,2:100}))
	assert(trace.requests.has(124))
	for i in 2:
		sink.receive_motion(45019,Codec.encode("g2_c_move_speed_changed",{1:7,2:100}))
	assert(not trace.requests.has(124))
	var replies := trace.reports.filter(func(r): return r[1]=="server_receive" and "command=enter_map" in r[2])
	assert(replies.size()==1 and replies[0][0]==trace.active and "signal=leader_speed_update" in replies[0][2])
	sink.free()
	print("PASS portal reply, manual silence, uncorrelated error, stale rejection and arrival")
	quit()
