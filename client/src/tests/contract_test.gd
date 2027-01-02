extends RefCounted

# Contract của gốc, và chỗ bốn module gặp nhau: file lắp ráp chỉ được chép trường cùng tên và chuyển op cùng tên.
const Root = preload("../module.gd")
const Flow = preload("../flow/module.gd")
const Ui = preload("../ui/module.gd")
const Game = preload("../game/module.gd")
const Infra = preload("../infra/module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

func fields(value:Object) -> Array:
	var names := value.get_property_list().filter(func(p): return p.usage&PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(p): return p.name)
	names.sort()
	return names

func without(names:Array,skip:Array) -> Array:
	return names.filter(func(name): return name not in skip)

# Thao tác flow tự quyết, hoặc file lắp ráp gọi thẳng một hàm riêng của infra.
const FLOW := ["answer_network","answer_update","answer_app_update","retry","access","exit_game","confirm_quit","settings_quit"]
const DIRECT := {"retry_scene_pack":"Content.retry_pack","toggle_trial":"Device.toggle_trial","save_feel":"Device.save_feel"}

class FakeClient extends Root.Client:
	func snapshot() -> Root.Snapshot: return Root.Snapshot.new()

func run():
	var client := FakeClient.new()
	check(client.snapshot().owner==-1,"snapshot mặc định: không có ngón nào giữ cần điều khiển")
	client.free()
	check(without(fields(Game.Snapshot.new()),fields(Root.Snapshot.new())).is_empty(),"Snapshot của gốc phải có đủ trường của game")

	# Mỗi thao tác của ui có đúng một nơi nhận.
	var sends:Dictionary = Infra.Command.PLAY.merged(Infra.Command.ENTRY).merged(Infra.Command.VOICE).merged(Infra.Command.WATCH)
	for op in Ui.Intent.OPS:
		var game:bool = op in Game.Controls.HANDLES
		check(int(game)+int(op in FLOW)+int(DIRECT.has(op))+int(sends.has(op) and not game)==1,"thao tác %s không có đúng một nơi nhận"%op)
		# Thao tác đi thẳng tới infra phải mang đủ trường của lệnh.
		if sends.has(op) and not game:
			check(Ui.Intent.OPS[op].size()>=sends[op].filter(func(f): return f!="confirmed").size() and \
				sends[op].all(func(f): return f in Ui.Intent.OPS[op]),"thao tác %s thiếu trường của lệnh"%op)
	for op in Game.Controls.HANDLES:
		check(Ui.Intent.OPS.has(op),"game nhận %s nhưng ui không phát"%op)
	# Mỗi lệnh của game infra đều nhận, với đủ trường.
	for op in Game.Order.SENDS:
		check(Infra.Command.PLAY.get(op)==Game.Order.SENDS[op],"lệnh %s của game và infra ghi khác nhau"%op)
	# Mỗi lệnh của infra đều có bên gửi.
	for op in sends:
		check(Game.Order.SENDS.has(op) or Ui.Intent.OPS.has(op),"không ai gửi lệnh %s"%op)

	check(Game.View.PANELS==Ui.PanelView.PANELS,"game và ui ghi khác nhau về bảng")
	check(Game.View.DOJO==Ui.PanelView.DOJO and Game.View.DOJO_MODES==Ui.PanelView.DOJO_MODES,"game và ui ghi khác nhau về bảng chọn phái")
	check(Game.View.CARD==Ui.PanelView.CARD and Game.View.SECTIONS==Ui.PanelView.SECTIONS,"game và ui ghi khác nhau về khung chi tiết")
	# Cặp kiểu file lắp ráp chép từng trường. Trường chỉ một bên có thì ghi ở đây.
	for pair in [
			["Scene",Game.Scene.new(),Ui.Scene.new(),["muted","entry_blocker"],[]],
			["Surface",Ui.Surface.new(),Game.Surface.new(),["click_ready"],["margin","trial"]],
			["View",Game.View.new(),Ui.PanelView.new(),[],[]],
			["Dialog",Flow.Dialog.new(),Ui.Dialog.new(),[],[]],
			["AccountPage",Flow.AccountPage.new(),Ui.AccountPage.new(),["submit","fields"],["busy"]],
			["Setup",Infra.Launch.new(),Flow.Setup.new(),["remembers","trace_portals","trace_panels","vibration","calm"],[]],
			["Order",Game.Order.new(),Infra.Command.new(),[],[]],
			["Load",Game.Load.new(),Infra.Job.new(),[],[]],
			["Wanted",Game.Wanted.new(),Infra.Tiles.new(),["entrance"],[]]]:
		check(without(fields(pair[1]),pair[3])==without(fields(pair[2]),pair[4]),"hai bên của %s lệch trường"%pair[0])
	for key in Ui.Scene.STATE_KEYS+Infra.Sound.STATE_KEYS:
		check(key in Game.Scene.STATE_KEYS,"Scene.state của game thiếu khóa %s"%key)
	check(Game.Load.Kind==Infra.Job.Kind,"loại phiếu tải của game và infra lệch nhau")
	check(Game.Load.SCENERY==Infra.Job.SCENERY,"kết quả phiếu SCENERY của game và infra ghi khác nhau")
	check(Ui.Screen.Art==Infra.Content.Art,"loại ảnh màn hình của ui và infra lệch nhau")
	check(Game.Touch.Where==Ui.Hit.Where,"nơi chạm của ui và game lệch nhau")
	return problems
