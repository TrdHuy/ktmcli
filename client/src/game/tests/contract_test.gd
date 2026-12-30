extends RefCounted

const Game = preload("../module.gd")
const Data = preload("../../../libs/gamedata/src/module.gd")
const Stage = preload("../stage/module.gd")
const World = preload("../world/module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

# Luật nhỏ nhất: chạm vào cảnh thì đi, mở túi thì ra bảng, xem bot thì không có lệnh nào.
class FakeControls extends Game.Controls:
	var watching := false
	var online := false
	var orders:Array[Game.Order] = []
	var views:Array[Game.View] = []
	func order(op:String,data:Dictionary) -> void:
		if watching or not online:
			return
		var item := Game.Order.new()
		item.op = op
		item.data = data
		orders.append(item)
	func view(panel:String,data:Dictionary) -> void:
		var item := Game.View.new()
		item.panel = panel
		item.data = data
		views.append(item)
	func touch(event: Game.Touch) -> bool:
		if event.where!=Game.Touch.Where.WORLD:
			return false
		order("motion",{"direction":0})
		return true
	func release_all() -> void: pass
	func handle(op: String, _data: Dictionary) -> void:
		if op=="open_bag":
			view("bag",{"cells":{}})
		elif op=="mount":
			order("mount",{})
	func take_orders() -> Array[Game.Order]:
		var out := orders
		orders = []
		return out
	var progress := {}
	func resume_guide(saved: Dictionary) -> void: progress = saved
	func take_guide_progress() -> Dictionary:
		var out := progress
		progress = {}
		return out
	func take_views() -> Array[Game.View]:
		var out := views
		views = []
		return out

class FakeSimulation extends Game.Simulation:
	var controls:FakeControls
	var state := {"hero":Vector2.ZERO,"players":[]}
	func open(_assets: Data.Assets) -> void: pass
	func change_region(_region: Dictionary) -> void: pass
	func step(_delta: float, frame: Data.Frame, _surface: Game.Surface) -> Game.Wanted:
		controls.online = frame.phase=="playing"
		var wanted := Game.Wanted.new()
		wanted.ids = [1]
		return wanted
	func draw(_tiles: Dictionary) -> Game.Scene:
		var scene := Game.Scene.new()
		scene.state = state
		return scene
	func snapshot() -> Game.Snapshot: return Game.Snapshot.new()

class FakeLoads extends Game.Loads:
	var waiting:Array[Game.Load] = [Game.Load.new()]
	var done := []
	func take() -> Array[Game.Load]:
		var out := waiting
		waiting = []
		return out
	func complete(load: Game.Load, _data: Dictionary) -> void: done.append(load)

class FakeGame extends Game.Game:
	var hands := FakeControls.new()
	var world := FakeSimulation.new()
	var files := FakeLoads.new()
	func _init():
		world.controls = hands
	func simulation() -> Game.Simulation: return world
	func controls() -> Game.Controls: return hands
	func loads() -> Game.Loads: return files
	func watch() -> void: hands.watching = true
	func trace_portals() -> void: pass

func run():
	var frame := Data.Frame.new()
	frame.phase = "playing"
	var touch := Game.Touch.new()
	touch.event = InputEventScreenTouch.new()
	for watching in [false,true]:
		var game := FakeGame.new()
		if watching:
			game.watch()
		check(game.simulation().step(0.016,frame,Game.Surface.new()).ids==[1],"step trả ô nền cần tải")
		check(game.controls().touch(touch),"chạm vào cảnh là của game")
		game.controls().handle("mount",{})
		game.controls().handle("open_bag",{})
		var ops := game.controls().take_orders().map(func(order): return order.op)
		check(ops==([] if watching else ["motion","mount"]),"lệnh theo thứ tự; xem bot thì không có lệnh")
		check(game.controls().take_orders().is_empty(),"lệnh chỉ lấy được một lần")
		var views := game.controls().take_views()
		check(views.size()==1 and views[0].data.has_all(Game.View.PANELS[views[0].panel]),"bảng có đủ khóa đã ghi")
		var scene := game.simulation().draw({})
		check(is_same(scene.state,game.world.state),"Scene trỏ thẳng bảng trạng thái, không chép")
		var load:Game.Load = game.loads().take()[0]
		game.loads().complete(load,{})
		check(is_same(game.files.done[0],load),"kết quả tải trả về đúng phiếu")
		game.free()
	for op in Game.Controls.HANDLES:
		check(Game.Controls.HANDLES.count(op)==1,"op %s ghi hai lần"%op)
	# Dữ liệu lớp của map đi thẳng từ phiếu sang nơi vẽ, nên khóa phải khớp.
	check(Game.Load.SCENERY.water==World.Water.KEYS,"nước của phiếu SCENERY khác khóa Water nhận")
	check(Game.Load.SCENERY.has_all(Stage.Air.KEYS),"phiếu SCENERY thiếu khóa của Air")
	var prop := Stage.Prop.new()
	for key in Game.Load.SCENERY.props:
		check(key in prop,"Prop thiếu trường %s của phiếu SCENERY"%key)
	check(Game.Scene.new().map_props.is_empty(),"map thường thì bản đồ nhỏ không vẽ thêm vật")
	return problems
