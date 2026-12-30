extends RefCounted
# Số bay của chính nhân vật (KiemTheMobile#430): "+5.500" khi hồi, "−3.200" khi trúng đòn, to và sáng hơn khi bị bạo kích. Số nằm giữa, ngay trên
# nhãn đầu, nhiều số thì xếp dọc. Chữ "Né", "Hóa giải", "Miễn dịch" của mình cũng ở đây. Chữ trên quái, trên người khác và sát thương mình
# gây ra vẫn do hits.gd. Cỡ, màu, nhịp lấy từ video mẫu của Owner, cỡ tính trên khung 2230x1080.
const RISE := 62.0                                           # số đi lên chừng này trong CLIMB mili giây
const CLIMB := 1150.0
const FADE := 0.64                                           # từ mốc này của đời số thì mờ dần
const BEAT := 300                                            # nhiều quái cùng đánh thì cộng lại, một số cho mỗi nhịp
const STACK := 4                                             # nhiều hơn thì số cũ nhất nhảy tới mốc HURRY để mờ sớm
const HURRY := 0.72
const HURT := {"size":38,"life":1200,"color":Color("ffaeb0"),"sign":"−"}
const CRIT := {"size":54,"life":1250,"color":Color("fff4d0"),"sign":"−"}
const HEAL := {"size":42,"life":1300,"color":Color("e4ffdc"),"sign":"+"}
# Cảnh rung khi trúng đòn, theo video mẫu: [mili giây, độ lệch] tính bằng phần nghìn bề ngang màn. Mỗi nhịp BEAT nhiều nhất một lần, lần sau
# thay lần trước chứ không cộng thêm. Bị bạo kích đang rung thì đòn thường không chen vào.
const JOLTS := {HURT:[[0,Vector2(0.3,-0.8)],[40,Vector2(1.3,-0.5)],[80,Vector2(0.3,0)],[110,Vector2.ZERO]],
	CRIT:[[0,Vector2(-4.6,-1.6)],[35,Vector2(1.6,-2.1)],[80,Vector2(1.4,-1)],[130,Vector2(-0.5,-0.4)],[170,Vector2.ZERO]]}
const FAINT := 0.005                                         # đòn dưới 0,5% máu thì không rung
# Loại tin của server -> chữ. Nhiều quái đánh hụt cùng lúc thì mỗi nhịp một chữ mỗi loại. Các chữ thay phiên hai bên người và bay thấp hơn
# chỗ số bắt đầu nên không chồng lên số.
const WORDS := {1:{"size":40,"life":900,"color":Color.WHITE,"text":"Né"},2:{"size":40,"life":900,"color":Color.WHITE,"text":"Hóa giải"},3:{"size":40,"life":900,"color":Color.WHITE,"text":"Miễn dịch"}}
const WORD_GAP := 150                                        # mili giây giữa hai chữ bất kể loại, đủ để chữ trước cùng bên bay khỏi
const WORD_ASIDE := 160.0                                    # px trên khung 2230x1080, qua khỏi thanh máu
# Server không có tin hồi máu, chỉ gửi máu hiện tại mỗi nửa giây, nên lượng hồi là phần tăng giữa hai lần nhận. Chỉ hiện khi trong một giây hồi
# được ít nhất 2,5% máu tối đa và 50 điểm: bình mạnh nhất hồi 5,5% mỗi giây ở cấp 180, còn hồi tự nhiên của trang bị (dồn một lần mỗi
# 5 giây) khoảng 2% và ngồi thiền 20 điểm mỗi giây thì không tới.
const SPAN := 1000
const SHARE := 0.025
const LEAST := 50
var flying := []
var waiting := {}                                            # kiểu số -> tổng đang gộp
var next := {}                                               # kiểu số -> lúc được hiện số tiếp theo
var gained := 0
var since := 0
var life := -1
var level := -1
var word_due := 0
var wing := 1
var calm := false                                            # giảm chuyển động (#416): không rung, không quầng đỏ
var struck_kind = null                                       # HURT hoặc CRIT của lần rung gần nhất
var struck_at := 0

func clear():
	flying.clear()
	waiting.clear()
	next.clear()
	word_due = 0
	gained = 0
	life = -1
	struck_kind = null

# Trả true khi vừa hiện một số hồi máu, để vẽ vòng sáng dưới chân.
func advance(now:int,hits:Array,vitals:Dictionary) -> bool:
	if not vitals.has_all(["values","limits","level"]):
		clear()
		return false
	for hit in hits:
		if struck(hit):
			var kind:Dictionary = CRIT if hit.kind==5 else HURT
			waiting[kind] = waiting.get(kind,0)+hit.amount
		elif owns(hit):
			waiting[WORDS[hit.kind]] = 0
	observe(now,hits,vitals)
	for kind in waiting.keys():
		var word:bool = kind in WORDS.values()
		if now<next.get(kind,0) or word and now<word_due:
			continue
		if word:
			speak(kind,now)
		else:
			launch(kind,waiting[kind],now,BEAT)
			if waiting[kind]>=vitals.limits[0]*FAINT and now-struck_at>=(JOLTS[CRIT][-1][0] if kind==HURT and struck_kind==CRIT else 0):
				struck_kind = kind
				struck_at = now
		waiting.erase(kind)
	flying = flying.filter(func(row): return now-row.start<row.kind.life)
	if gained<maxf(LEAST,vitals.limits[0]*SHARE) or now<next.get(HEAL,0):
		return false
	launch(HEAL,gained,now,SPAN)
	gained = 0
	return true

# Độ lệch của cảnh lúc này, theo phần của bề ngang màn.
func jolt(now:int) -> Vector2:
	if struck_kind==null or calm:
		return Vector2.ZERO
	var steps:Array = JOLTS[struck_kind]
	var age := now-struck_at
	for i in range(1,steps.size()):
		if age<steps[i][0]:
			return steps[i-1][1].lerp(steps[i][1],inverse_lerp(steps[i-1][0],steps[i][0],age))/1000
	return Vector2.ZERO

# Quầng đỏ cam quanh thân lúc vừa trúng đòn, đòn thường rất nhẹ.
func flush(now:int) -> float:
	return 0.0 if struck_kind==null or calm else (1.0 if struck_kind==CRIT else 0.3)*maxf(0,1-(now-struck_at)/90.0)

# Tin do lớp này hiện, hits.gd bỏ qua.
static func owns(hit:Dictionary) -> bool:
	return struck(hit) or hit.leader and WORDS.has(hit.kind)

static func struck(hit:Dictionary) -> bool:
	return hit.leader and hit.taken and hit.kind>=4 and hit.amount>0

# Mỗi tin sát thương mang theo máu còn lại, nên so lần lượt từng mốc chứ không trừ sát thương: phần bị khiên đỡ không thành hồi máu giả.
# Hồi sinh và lên cấp cũng làm đầy máu nhưng không phải hồi máu.
func observe(now:int,hits:Array,vitals:Dictionary):
	if gained and now-since>=SPAN and now>=next.get(HEAL,0):
		gained = 0
	var fresh:bool = level==vitals.level
	level = vitals.level
	for value in hits.filter(struck).map(func(hit): return hit.hp)+[vitals.values[0]]:
		if fresh and life>0 and value>life:
			if not gained:
				since = now
			gained += value-life
		life = value

func launch(kind:Dictionary,amount:int,now:int,rest:int):
	next[kind] = now+rest
	flying.append({"kind":kind,"text":kind.sign+grouped(amount),"start":now})
	var numbers := flying.filter(func(row): return not row.has("wing"))
	for row in numbers.slice(0,maxi(0,numbers.size()-STACK)):
		row.start = mini(row.start,now-int(row.kind.life*HURRY))

static func grouped(amount:int) -> String:
	var text := str(amount)
	for at in range(text.length()-3,0,-3):
		text = text.insert(at,".")
	return text

func speak(word:Dictionary,now:int):
	next[word] = now+BEAT
	word_due = now+WORD_GAP
	wing = -wing
	flying.append({"kind":word,"text":word.text,"start":now,"wing":wing})

# Số trả ra "rise": độ cao so với đỉnh nhãn đầu, ui tự đặt vì chỉ ui biết nhãn cao tới đâu. Số mới đẩy các số cũ lên cho khỏi đè nhau.
func rows(now:int,origin:Vector2,hero:Vector2) -> Array:
	var result := []
	var below := {}
	var foot := origin+hero*Vector2(1,-1)
	for i in range(flying.size()-1,-1,-1):
		var row:Dictionary = flying[i]
		var age:float = float(now-row.start)/row.kind.life
		var color:Color = row.kind.color
		if row.has("wing"):
			color.a = minf(1.0,age*10)*minf(1.0,(1-age)*3)
			result.append({"number":false,"text":row.text,"size":row.kind.size,"color":color,"aside":row.wing*WORD_ASIDE,"screen":foot-Vector2(0,30+80*age)})
			continue
		color.a = 1-smoothstep(FADE,1.0,age)
		var rise:float = RISE*(1-pow(1-minf(1,(now-row.start)/CLIMB),3))
		if below:
			rise = maxf(rise,below.rise+(row.kind.size+below.size)*0.42*minf(1,below.age*30))
		var pop:float = 0.17*sin(PI*clampf((now-row.start+30)/300.0,0,1)) if row.kind==HEAL else 0.0
		below = {"rise":rise,"size":row.kind.size,"age":age}
		result.append({"number":true,"text":row.text,"size":row.kind.size,"color":color,"scale":1+pop,"rise":rise,"screen":foot})
	return result
