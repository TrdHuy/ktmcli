extends Control

# The main canvas expands about a 2230 x 1080 reference rectangle.
const REFERENCE := Vector2(2230,1080)
const SHEET := Vector2(1792,1016)

class Caption extends TextureRect:
	var atlas := AtlasTexture.new()
	var frame := 0
	var elapsed := 0.0
	var first := true
	var count:int
	var columns:int
	var origin:int
	var cell:Vector2
	var bottom:float

	func _init(frames:int,across:int,start:int,dimensions:Vector2,anchor:float):
		count = frames
		columns = across
		origin = start
		cell = dimensions
		bottom = anchor
		mouse_filter = MOUSE_FILTER_IGNORE
		expand_mode = EXPAND_IGNORE_SIZE
		atlas.filter_clip = true
		texture = atlas
		hide()
		visibility_changed.connect(activate)

	func _ready():
		activate()

	func layout(view:Vector2,ratio:float):
		size = cell*ratio
		position = Vector2((view.x-size.x)/2,view.y-bottom*ratio-size.y)

	func toggle(sheet:Texture2D,active:bool):
		if sheet!=atlas.atlas:
			atlas.atlas = sheet
			if visible:
				activate()
		visible = active and sheet!=null

	func activate():
		set_process(is_visible_in_tree() and atlas.atlas!=null)
		if is_processing():
			elapsed = 0.0
			first = true
			frame = 0
			draw_frame()

	func draw_frame():
		atlas.region = Rect2(Vector2((frame%columns)*cell.x,origin+int(frame/columns)*cell.y),cell)

	func _process(delta:float):
		# RepeatToID is exclusive after the first complete pass. Each wait
		# resumes once even if a single rendered frame spans several delays.
		var limit := count if first else count-1
		elapsed += delta
		if elapsed<2.0/limit:
			return
		elapsed = 0
		frame += 1
		if frame>=limit:
			first = false
			frame = 0
		draw_frame()

# The path container is centered on its anchor. The attack one is bottom aligned.
var path := Caption.new(48,8,0,Vector2(224,76),271.75-38)
var fight := Caption.new(30,7,456,Vector2(254,112),271.75)

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(path)
	add_child(fight)

const ART := ["chung/dau_muc","hoat-dong/tu_tim_duong","hud/auto_bat"]
var guide:Control                                            # thay hai chữ động "Tự tìm đường", "Tự động đánh" khi có bộ Thủy Mặc
var duel:Control

func dress(kit):
	if guide or not kit.ready(ART):
		return
	guide = banner(kit,ART[1],"Tự tìm đường")
	duel = banner(kit,ART[2],"Tự động đánh")
	size = Vector2.ZERO

func banner(kit,key:String,words:String) -> Control:
	var strip:Panel = kit.panel(ART[0],Rect2(0,0,430,70))
	strip.add_child(kit.picture(key,Rect2(28,-16,78,98)))
	var label := Label.new()
	label.text = words
	strip.add_child(kit.place(label,Rect2(112,0,300,70)))
	kit.caption(label,42,kit.CREAM,kit.TITLE)
	strip.hide()
	add_child(strip)
	return strip

# Chỗ của các dòng đang hiện, kể cả hình nhô khỏi dải mực.
func shown() -> Array:
	return get_children().filter(func(child): return child is Control and child.is_visible_in_tree()).map(func(child):
		return child.get_children().reduce(func(sum,part): return sum.merge(part.get_global_rect()),child.get_global_rect()))

func display(view:Vector2,sheet:Texture2D,finding:bool,fighting:bool):
	if view!=size:
		size = view
		var ratio := minf(view.x/REFERENCE.x,view.y/REFERENCE.y)
		path.layout(view,ratio)
		fight.layout(view,ratio)
		if guide:
			for strip in [guide,duel]:                       # hai việc cùng lúc thì hai dải xếp chồng, "Tự động đánh" ở dưới cho xa chữ thưởng
				strip.scale = Vector2.ONE*ratio
				strip.position = Vector2(view.x/2,view.y-(271.75 if strip==duel else 271.75+80)*ratio)-strip.size*ratio/2
	if sheet and sheet.get_size()!=SHEET:
		sheet = null
	if guide:
		guide.visible = finding
		duel.visible = fighting
	path.toggle(sheet,finding and not guide)
	fight.toggle(sheet,fighting and not duel)
