extends RefCounted

const PREFIX := [0,1001,1022,1002,1023,1003,1024]
# Huy hiệu của gói nhan-ten (KiemTheMobile#426). NPCTaskStates của server: số lẻ là có nhiệm vụ để nhận (!), số chẵn là NPC trả nhiệm vụ (?),
# server gửi cùng một số khi nhiệm vụ còn làm dở. Từng cặp là chính tuyến, phụ, tuần hoàn: giữ ba màu vàng, lam, lục của hình cũ. Hình gốc màu
# vàng nên hai màu kia nhân lên quá 1 ở kênh thiếu.
const PIECES := ["nhan-ten/nv_tra","nhan-ten/nv_nhan"]
const TINTS := [Color.WHITE,Color(0.42,1.12,3.0),Color(0.5,1.3,1.15)]

# Both local and mini map sprites use a 20-frame, two-second loop.
var timing := preload("sprite_timing.gd").new()

func _init():
	restart()

func restart():
	timing.start(20,2.0)

func advance(delta:float) -> bool:
	return timing.advance(delta)

# Nhịp phóng và quầng sáng (KiemTheMobile#426). Quầng vẽ thường chứ không cộng sáng, viền ngoài sẫm, nên nền sáng lẫn nền tối đều thấy.
const GLOWS := [Color("ffae1a"),Color("2a86ff"),Color("1fd267")]
const BEAT := 1200                                           # mili giây một nhịp
const POP := 450                                             # mili giây cú nảy lúc dấu vừa hiện hoặc vừa đổi
const GROW := 0.18
const HOP := 0.08                                            # nhấc lên theo nhịp, phần của cạnh huy hiệu
const HALO := 2.1                                            # bề rộng quầng so với cạnh huy hiệu
const RING := Vector2(1.4,2.5)                               # vòng của dấu trả nhiệm vụ lan từ cỡ này tới cỡ kia

# Hai hình tròn dựng một lần lúc đọc gói: quầng và vòng lan, trắng để tô màu lúc vẽ.
static func lights() -> Array:
	return [disc([[0.0,1.0,0.95],[0.45,1.0,0.8],[0.72,0.6,0.3],[1.0,0.3,0.0]]),disc([[0.72,1.0,0.0],[0.85,1.0,1.0],[0.92,0.3,0.4],[1.0,0.2,0.0]])]

static func disc(stops:Array) -> GradientTexture2D:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array(stops.map(func(stop): return stop[0]))
	fade.colors = PackedColorArray(stops.map(func(stop): return Color(stop[1],stop[1],stop[1],stop[2])))
	var image := GradientTexture2D.new()
	image.gradient = fade
	image.width = 128
	image.height = 128
	image.fill = GradientTexture2D.FILL_RADIAL
	image.fill_from = Vector2(0.5,0.5)
	image.fill_to = Vector2(1,0.5)
	return image

# x: cỡ so với lúc đứng yên, y: độ sáng 0..1, z: vòng lan đi được bao nhiêu 0..1. Vòng bắt đầu lúc huy hiệu to nhất.
# calm: người chơi chọn giảm chuyển động, huy hiệu đứng yên với quầng sáng đều và không có vòng lan.
static func pulse(now:int,phase:float,born:int,calm:=false) -> Vector3:
	if calm:
		return Vector3.ONE
	var age := float(now-born)/POP
	var turn := fposmod(float(now)/BEAT+phase,1.0)
	var beat := 0.5-0.5*cos(TAU*turn)
	var settled := smoothstep(1.0,2.0,age)
	var grown := 1+GROW*beat*settled
	if age<0.4:
		grown = lerpf(0.3,1.3,ease(maxf(age,0)/0.4,0.4))
	elif age<1:
		grown = lerpf(1.3,1.0,smoothstep(0.4,1.0,age))
	return Vector3(grown,maxf(beat,1-settled),fposmod(turn-0.5,1.0))

# marks: [trạng thái, tâm lúc đứng yên, cạnh, pha, mili giây lúc dấu hiện]. Huy hiệu lớn lên từ mép dưới nên không lấn xuống nhãn tên.
# Vẽ hết quầng, tới vòng, tới từng loại huy hiệu: cùng một hình liền nhau thì GPU gộp lại, bao nhiêu NPC cũng chỉ bốn lệnh vẽ.
static func paint(canvas:CanvasItem,textures:Dictionary,marks:Array,now:int,calm:=false):
	var badges:Array = textures.quest_badges
	var lamps:Array = textures.quest_lights
	var shapes := marks.map(func(mark):
		var beat := pulse(now,mark[3],mark[4],calm)
		return [mark[1]-Vector2(0,mark[2]*((beat.x-1)/2+HOP*beat.y)),mark[2]*beat.x,beat])
	for i in marks.size():
		@warning_ignore("integer_division")
		var glow:Color = GLOWS[(marks[i][0]-1)/2]
		square(canvas,lamps[0],shapes[i][0],shapes[i][1]*HALO*(0.85+0.15*shapes[i][2].y),Color(glow,0.4+0.6*shapes[i][2].y))
	for i in marks.size():
		if marks[i][0]%2==0:
			var spread:float = shapes[i][2].z
			@warning_ignore("integer_division")
			square(canvas,lamps[1],shapes[i][0],marks[i][2]*lerpf(RING.x,RING.y,sqrt(spread)),Color(GLOWS[(marks[i][0]-1)/2],1-spread))
	for kind in 2:
		for i in marks.size():
			if marks[i][0]%2==kind:
				@warning_ignore("integer_division")
				square(canvas,badges[kind],shapes[i][0],shapes[i][1],TINTS[(marks[i][0]-1)/2])

static func square(canvas:CanvasItem,image:Texture2D,center:Vector2,side:float,tint:Color):
	canvas.draw_texture_rect(image,Rect2(center-Vector2.ONE*side/2,Vector2.ONE*side),false,tint)

func sprite(state:int) -> String:
	if state<1 or state>=PREFIX.size():
		return ""
	return "%d-%d"%[PREFIX[state],timing.index+1]
