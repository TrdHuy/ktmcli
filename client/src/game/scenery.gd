# Vật tách rời của map (cây, tre, lau, cờ): xin gói khi vào map, giữ vật tới khi rời map hoặc tắt hiệu ứng, và chọn tán nào
# phải mờ. Vật chỉ vẽ ở khung mà ô nền đã bỏ hình của nó, nên không bao giờ có hai lớp cây hay mất cây.
extends RefCounted

const Load = preload("contract/load.gd")
const Prop = preload("stage/module.gd").Prop
# Ô "Chất lượng hiệu ứng" trong Thiết Lập, 0 là vô hiệu hóa.
const QUALITY := 14
const HIDE_SELF := 5
# Nhân vật bị tán che khi nằm trong khung hình trừ các lề này, và đầu cao quá một phần tư hình tính từ chân cây.
const SIDE := 15.0
const TOP := 20.0
const HEAD := 99.0
const TRUNK := 0.25
# Bản đồ nhỏ thấy chừng này quanh nhân vật (field.gd xin ô nền cùng cỡ).
const RADAR := Rect2(-600,-600,1200,1200)

var desk
var props:Array[Prop] = []
# props xếp xa trước gần sau, cho bản đồ nhỏ.
var sorted:Array[Prop] = []
var ticket:Load = null
# Map đã xin gói; giữ cả khi map không có gói, để khỏi xin lại.
var asked := 0
# Vừa tắt hiệu ứng, chờ infra trả ô thường rồi bỏ vật.
var leaving := false

func _init(table):
	desk = table

# Mỗi khung, sau khi field đã sang map mới. shown là câu trả lời của khung trước. Trả Wanted.bare.
func update(shown:bool) -> bool:
	var field = desk.field
	var here:int = field.map_id if desk.playing() else 0
	if asked and (here!=asked or leaving and not shown):
		drop()
	if not here:
		return false
	if field.display[QUALITY]<=0:
		# Khung trước còn vẽ ô đã bỏ cây thì giữ vật tới khi infra trả ô thường.
		leaving = shown
		if asked and not shown:
			drop()
		return false
	if leaving:
		return false
	if not asked:
		asked = here
		ticket = desk.ask(Load.Kind.SCENERY,{"id":here})
	return not props.is_empty()

func drop():
	props = []
	sorted = []
	ticket = null
	asked = 0
	leaving = false
	desk.field.water.close()
	desk.field.air.close()

func receive(job:Load,data:Dictionary):
	if job!=ticket:
		return
	ticket = null
	if data.get("map")!=asked:
		return
	for row in data.props:
		var prop := Prop.new()
		for key in Load.SCENERY.props:
			prop.set(key,row[key])
		props.append(prop)
	sorted = props.duplicate()
	sorted.sort_custom(func(a,b): return a.foot.y>b.foot.y)
	desk.field.water.open(data.water)
	desk.field.air.open({"smoke":data.smoke,"lamps":data.lamps,"petals":data.petals})

# Đưa vật vào khung sắp vẽ. shown: ô nền của khung này đã bỏ cây.
func dress(state:Dictionary,shown:bool):
	var covered := false
	var field = desk.field
	var showing := shown and not props.is_empty()
	field.water.visible = showing
	field.air.visible = showing
	if showing:
		field.water.render(field.terrain.tiles(),field.terrain.positions(),state.origin,state.area,state.elapsed)
		field.air.render(state.origin,state.area,state.elapsed)
		var hero:Vector2 = field.hero
		var visible:bool = field.display[HIDE_SELF]==0
		for prop in props:
			prop.faded = visible and covers(prop,hero)
			covered = covered or prop.faded
		state.scenery = props
		ground(state)
	field.conditions.opacity.cleared = covered

static func covers(prop:Prop,hero:Vector2) -> bool:
	var box := prop.box
	return prop.kind in Prop.COVERS and hero.y>prop.foot.y and hero.y<box.end.y-TOP and hero.y+HEAD>prop.foot.y+box.size.y*TRUNK \
		and hero.x>box.position.x+SIDE and hero.x<box.end.x-SIDE

# Đồ rơi đang tung lên vẫn xếp theo chỗ nó nằm trên đất.
func ground(state:Dictionary):
	for item in state.loot:
		var row:Dictionary = desk.field.drops[item.id]
		item.foot = state.origin+Vector2(row[3],-row[4])

# Vật quanh nhân vật, cùng hệ với ô nền của bản đồ nhỏ.
func on_map(state:Dictionary) -> Array:
	var result := []
	if state.has("scenery"):
		var area := Rect2(state.focus+RADAR.position,RADAR.size)
		for prop in sorted:
			var box := place(prop,state.origin)
			if box.intersects(area):
				result.append([prop.image,box])
	return result

static func place(prop:Prop,origin:Vector2) -> Rect2:
	return Rect2(origin+Vector2(prop.box.position.x,-prop.box.end.y),prop.box.size)
