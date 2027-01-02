extends RefCounted

const Data = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

func fields(value:Object) -> Array:
	return value.get_property_list().filter(func(p): return p.usage&PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(p): return p.name)

func run():
	var frame := Data.Frame.new()
	check(frame.phase in Data.Frame.PHASES and frame.phase=="guest","Frame mới phải ở phase guest")
	check(frame.update.phase=="idle","chưa tải gì thì update là idle")
	check(not frame.watch.active,"mặc định không phải chế độ khán giả")
	# Mỗi trường chỉ có một chỗ, để bên đọc không phải đoán.
	var home := {}
	for part in [frame.link,frame.hero,frame.world,frame.events,frame.replies]:
		for name in fields(part):
			check(not home.has(name),"trường %s nằm ở hai phần"%name)
			home[name] = true
	# Frame dùng lại được: phần con là đối tượng riêng của từng Frame, bảng mặc định không dùng chung.
	var other := Data.Frame.new()
	frame.events.hits.append(1)
	frame.world.nearby[5] = {}
	check(other.events.hits.is_empty() and other.world.nearby.is_empty(),"hai Frame dùng chung bảng mặc định")
	# Bảng sống được trỏ thẳng, không chép.
	var live := {7:{"hp":1}}
	frame.world.monsters = live
	live[8] = {}
	check(frame.world.monsters.size()==2 and is_same(frame.world.monsters,live),"World phải giữ tham chiếu bảng sống")
	# Các trường có thể chưa có.
	for pair in [[frame.hero,"goods"],[frame.hero,"learned"],[frame.events,"challenge"],[frame.events,"owners"]]:
		check(pair[0].get(pair[1])==null,"%s mặc định là null"%pair[1])
	var dojo := Data.Dojo.new()
	check(Data.Dojo.LAYOUT.split(" ").size()==Data.Dojo.FIELDS.size() and Data.Dojo.FIELDS.all(func(name): return name in fields(dojo)),
		"mỗi trường của gói tân thủ phải có một kiểu và một chỗ giữ")
	check(Data.Assets.new().tables.is_empty(),"Assets mặc định rỗng")
	return problems
