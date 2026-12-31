extends Node
# Âm giao diện (KiemTheMobile#416). Số kênh cố định và tạo một lần, nên phát một tiếng không tạo node nào.
# Tên có trong rules (am.json) thì theo biến thể, độ to và giới hạn ghi ở đó. Tên khác, như "click" của gói cũ, phát thẳng clip cùng tên.
const CHANNELS := 8
const PLAIN := {"gain_db":0.0,"toi_da":CHANNELS,"cach_ms":0,"lech_cao_do":0.0}
var clips := {}
var rules := {}
var channels:Array[AudioStreamPlayer] = []
var names:Array[String] = []                                 # âm đang ở từng kênh
var ends:Array[int] = []                                     # lúc từng kênh kêu xong, mili giây
var last := {}                                               # tên âm -> [lúc phát gần nhất, biến thể đã chọn]

func _init():
	for i in CHANNELS:
		channels.append(AudioStreamPlayer.new())
		names.append("")
		ends.append(0)
		add_child(channels[i])

func bind(sounds:Dictionary,table:Dictionary):
	clips = sounds
	rules = table

func play(sound:String,level:int):
	var rule:Dictionary = rules.get(sound,PLAIN)
	var takes:Array = rule.get("tep",[sound])
	var before:Array = last.get(sound,[-INF,-1])
	var now := Time.get_ticks_msec()
	if level<=0 or not clips.get(takes[0]) or now-before[0]<rule.cach_ms:
		return
	var channel := pick(sound,int(rule.toi_da),now)
	if channel<0:
		return
	# Không lặp lại biến thể vừa phát.
	var take := randi()%takes.size()
	if take==before[1]:
		take = (take+1)%takes.size()
	last[sound] = [now,take]
	var player := channels[channel]
	player.stream = clips[takes[take]]
	player.pitch_scale = 1.0+randf_range(-rule.lech_cao_do,rule.lech_cao_do)
	player.volume_db = rule.gain_db+linear_to_db(minf(level/100.0,1.0))
	player.play()
	names[channel] = sound
	ends[channel] = now+ceili(player.stream.get_length()*1000.0/player.pitch_scale)

# Kênh rảnh. Âm đã kêu đủ số tiếng, hoặc hết kênh, thì thay tiếng cũ nhất của chính âm đó; không có thì -1.
func pick(sound:String,most:int,now:int) -> int:
	var free := -1
	var oldest := -1
	var count := 0
	for i in CHANNELS:
		if ends[i]<=now:
			free = i
		elif names[i]==sound:
			count += 1
			if oldest<0 or ends[i]<ends[oldest]:
				oldest = i
	return free if count<most and free>=0 else oldest
