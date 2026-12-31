extends SceneTree
# Huy hiệu nhiệm vụ trên đầu NPC (KiemTheMobile#426): gói có đủ hai hình thì ui vẽ và game thôi phát hiệu ứng cũ, gói thiếu thì ngược lại.
# Không lúc nào hiện cả hai hay mất cả hai. Không cần hình game.
const Field = preload("res://src/game/field.gd")
const Kit = preload("res://src/ui/kit.gd")
const Marker = preload("res://src/ui/quest_marker.gd")
const Marks = preload("res://src/ui/quest_marks.gd")
const Radar = preload("res://src/ui/radar.gd")
const BASE := 0x7F000000
var failures := 0

class Pack:
	func bytes(_entry:String) -> PackedByteArray:
		return Image.create_empty(8,8,false,Image.FORMAT_RGBA8).save_webp_to_buffer()

class Labels:
	var layer = self
	var boxes := {}
	func vung(id:String) -> Rect2:
		return boxes.get(id,Rect2())

func _initialize():
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		push_error("FAIL "+text)

func pack(names:Array) -> Dictionary:
	var pieces := {}
	for name in names:
		pieces[name] = {"rong":8,"cao":8,"pack":Pack.new()}
	return {"nhan-ten":pieces}

# Số hiệu ứng game phát cho một NPC đang có nhiệm vụ.
func auras(groups:Dictionary) -> int:
	var game = Field.new()
	root.add_child(game)
	game.visuals = {"kit":groups}
	game.creature_step({"monsters":{},"residents":{5:{1:5,2:42,5:150,6:120}},"npc_states":[{1:42,2:1}],"population":{},"steering":[],"rate":60},0.1)
	var count:int = game.magic.auras.size()
	game.free()
	return count

func places(marks:Control,states:Array,plates,change:={}) -> Array:
	var state := {"focus":Vector2.ZERO,"zoom":1.0,"display":PackedInt32Array([0,0,0,0]),"trial":{"actors":[]}}
	state.merge(change,true)
	var actors := []
	var residents := {}
	var tasks := []
	var headers := {}
	for i in states.size():
		var actor := [i+1,100+i,false]
		actors.append({"actor":actor,"pos":Vector2(200*i,600),"hostile":false,"portal":false})
		residents[i+1] = {1:i+1,2:100+i}
		tasks.append({1:100+i,2:states[i]})
		headers[actor] = {"id":str(i+1),"height":150.0,"ready":100,"name":"Xa Phu","title":""}
	var badge := PlaceholderTexture2D.new()
	marks.refresh(state,actors,residents,tasks,headers,plates,{"quest_badges":[badge,badge],"quest_lights":Marker.lights()},change.get("now",500))
	return marks.rows

# Nhịp phóng, quầng sáng và cú nảy.
func beats(marks:Control):
	var sizes := []
	var glows := []
	for t in range(100000,100000+Marker.BEAT,20):
		var beat := Marker.pulse(t,0,0)
		sizes.append(beat.x)
		glows.append(beat.y)
	check(is_equal_approx(sizes.min(),1) and sizes.max()>1.15 and sizes.max()<1.25,"một nhịp phóng từ 1 tới khoảng 1,18")
	check(sizes.find(sizes.max())==glows.find(glows.max()) and glows.min()<0.01 and glows.max()>0.99,"quầng sáng nhất lúc huy hiệu to nhất")
	check(Marker.pulse(100000,0.37,0)!=Marker.pulse(100000,0.74,0),"các NPC lệch pha")
	check(Marker.pulse(100000,0.37,99990,true)==Marker.pulse(100450,0.74,0,true),"giảm chuyển động thì huy hiệu đứng yên, không nảy")
	var drawn := [0]
	marks.draw.connect(func(): drawn[0] += 1)
	for calm in [true,false]:
		marks.calm = calm
		places(marks,[1,2],null,{"now":600})
		await process_frame
		drawn[0] = 0
		for i in 3:
			places(marks,[1,2],null,{"now":700+i})
			await process_frame
		check(drawn[0]==(0 if calm else 3),"giảm chuyển động %s: vẽ lại %d lần"%[calm,drawn[0]])
	places(marks,[],null)
	var pop := range(0,Marker.POP*3,10).map(func(age): return Marker.pulse(5000+age,0.2,5000).x)
	check(pop[0]<0.4 and pop.max()>1.25 and pop.max()<1.35,"vừa hiện thì nảy từ nhỏ lên khoảng 1,3")
	var jumps := range(1,pop.size()).map(func(i): return absf(pop[i]-pop[i-1]))
	check(jumps.slice(18).max()<0.03,"hết nảy thì vào nhịp phóng, không giật")
	check(places(marks,[1,2],null,{"now":1000}).map(func(row): return row[4])==[1000,1000],"dấu vừa hiện")
	check(places(marks,[1,2],null,{"now":2000}).map(func(row): return row[4])==[1000,1000],"không đổi thì không nảy lại")
	check(places(marks,[1,3],null,{"now":3000}).map(func(row): return row[4])==[1000,3000],"dấu nào đổi thì dấu đó nảy")
	places(marks,[],null,{"now":4000})
	check(places(marks,[1],null,{"now":5000})[0][4]==5000,"mất rồi hiện lại thì nảy lại")
	var lamps := Marker.lights()
	check(lamps.size()==2 and lamps.all(func(lamp): return lamp.gradient.colors[-1].a==0),"quầng và vòng tan hết trước mép hình")

# Bản đồ lớn vẽ huy hiệu ở lớp riêng, gói thiếu hình thì không có lớp này.
func maps():
	var map := preload("res://src/ui/local_map.gd").new()
	root.add_child(map)
	map.show()
	map.sync_quests([{1:42,2:1},{1:43,2:2}],{})
	check(not map.badges and map.states.size()==2,"gói thiếu hình thì bản đồ lớn vẽ như cũ")
	var badge := PlaceholderTexture2D.new()
	var images := {"quest_badges":[badge,badge],"quest_lights":Marker.lights()}
	map.sync_quests([{1:42,2:1},{1:43,2:2}],images)
	check(map.badges and map.badges.get_parent()==map.surface,"huy hiệu ở lớp riêng trên nền bản đồ")
	map.surface.size = Vector2(300,200)
	check(map.badges.size==map.surface.size,"lớp huy hiệu theo cỡ nền, cỡ 0 thì bị bỏ qua lúc vẽ")
	map.births = {42:10,43:10}
	map.sync_quests([{1:42,2:1},{1:43,2:3}],images)
	check(map.births=={42:10},"dấu vừa đổi trên bản đồ lớn thì nảy lại")
	map.free()

# Bản đồ nhỏ: huy hiệu nằm dưới chân chữ của tên suốt cả nhịp, lúc phồng to nhất cũng vậy.
func names():
	var spot := Radar.under_name(Vector2.ZERO)
	for ms in range(0,Marker.BEAT,20):
		var beat := Marker.pulse(ms,0.0,-10000)
		var top := spot.y-Radar.BADGE*((beat.x-1)/2+Marker.HOP*beat.y+beat.x/2)
		check(top>=Radar.UNDER_NAME-Radar.NAME_RISE-0.01,"huy hiệu che tên trên bản đồ nhỏ, mili giây %d"%ms)

func run():
	var both := Marker.PIECES.map(func(path): return path.get_file())
	for names in [[],both.slice(0,1),both.slice(1),both]:
		var kit := Kit.new(pack(names))
		var textures := {}
		kit.install(textures,{})
		var drawn:bool = textures.has("quest_badges")
		check(drawn==(names.size()==2),"ui dùng huy hiệu khi gói có %s"%[names])
		check(auras(pack(names))==(0 if drawn else 1),"game phát hiệu ứng cũ khi gói có %s"%[names])
	check(auras({})==1,"gói cũ không có nhóm nhãn")
	check(Marker.PIECES[1].ends_with("nhan") and Marker.PIECES[0].ends_with("tra"),"số lẻ là nhận, số chẵn là trả")
	var marks := Marks.new()
	root.add_child(marks)
	var factor := minf(root.size.x/2230.0,root.size.y/1080.0)
	var labels := Labels.new()
	labels.boxes = {"q1":Rect2(-50,380,100,60)}
	var rows := places(marks,[1,2,3,4,5,6,0,7],labels)
	check(rows.map(func(row): return row[0])==[1,2,3,4,5,6],"sáu trạng thái có huy hiệu, 0 và số lạ thì không")
	var half := Marks.SIDE/2*factor
	check(rows[0][1].y+half<380 and rows[0][1].x==0,"huy hiệu ở trên nhãn mới")
	check(rows[1][1].y+half<450 and rows[1][1].x==200,"chưa có nhãn thì ở trên đầu")
	var bare:float = places(marks,[1],null,{"display":PackedInt32Array([0,0,0,1])})[0][1].y
	check(bare>places(marks,[1],null)[0][1].y,"nhãn cũ: tắt tên thì huy hiệu xuống sát đầu")
	check(places(marks,[1],null,{"now":50}).is_empty(),"nhãn chưa tới lúc hiện thì huy hiệu cũng chưa")
	check(places(marks,[1],null,{"trial":{"actors":[1]}}).is_empty(),"cảnh giới thiệu không có huy hiệu")
	await beats(marks)
	maps()
	names()
	marks.free()
	print("PASS quest badges replace the old aura only when both pictures are in the pack" if failures==0 else "FAILED %d"%failures)
	quit(mini(failures,1))
