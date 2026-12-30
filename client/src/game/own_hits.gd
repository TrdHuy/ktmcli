extends RefCounted
# Số bay của chính nhân vật (KiemTheMobile#430): "+5500" khi hồi, "-3200" khi trúng đòn, "Bạo kích -8500" khi bị bạo kích. Hàng trả ra cùng dạng
# với hits.gd nên ui vẽ chung. Chữ "Né", "Hóa giải", "Miễn dịch" của mình cũng ở đây. Chữ trên quái, trên người khác và sát thương mình gây ra
# vẫn do hits.gd.
const LIFE := 900
const BEAT := 300                                            # nhiều quái cùng đánh thì cộng lại, một số cho mỗi nhịp
# aside: px trên khung 2230x1080. Máu mất bay bên trái, máu hồi bên phải: giữa đầu là chỗ của sát thương mình gây ra khi đánh sát người.
const HURT := {"size":54,"color":Color("ff5a52"),"text":"-%d","aside":-170.0}
const CRIT := {"size":72,"color":Color("ffae3d"),"text":"Bạo kích -%d","aside":-270.0}
const HEAL := {"size":54,"color":Color("9dff7a"),"text":"+%d","aside":170.0}
# Loại tin của server -> chữ. Nhiều quái đánh hụt cùng lúc thì mỗi nhịp một chữ mỗi loại. Các chữ thay phiên hai bên người và bay thấp hơn
# chỗ số bắt đầu nên không chồng lên số.
const WORDS := {1:{"size":40,"color":Color.WHITE,"text":"Né"},2:{"size":40,"color":Color.WHITE,"text":"Hóa giải"},3:{"size":40,"color":Color.WHITE,"text":"Miễn dịch"}}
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
var side := 0
var word_due := 0
var wing := 1

func clear():
	flying.clear()
	waiting.clear()
	next.clear()
	word_due = 0
	gained = 0
	life = -1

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
		waiting.erase(kind)
	flying = flying.filter(func(row): return now-row.start<LIFE)
	if gained<maxf(LEAST,vitals.limits[0]*SHARE) or now<next.get(HEAL,0):
		return false
	launch(HEAL,gained,now,SPAN)
	gained = 0
	return true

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
	side = (side+1)%3
	flying.append({"kind":kind,"text":kind.text%amount,"start":now,"side":side-1})

func speak(word:Dictionary,now:int):
	next[word] = now+BEAT
	word_due = now+WORD_GAP
	wing = -wing
	flying.append({"kind":word,"text":word.text,"start":now,"wing":wing})

# Bắt đầu ngay trên danh hiệu của nhân vật, để số không đè lên tên và thanh máu.
func rows(now:int,origin:Vector2,hero:Vector2) -> Array:
	return flying.map(func(row):
		var age := float(now-row.start)/LIFE
		var color:Color = row.kind.color
		color.a = minf(1.0,age*10)*minf(1.0,(1-age)*3)
		if row.has("wing"):
			return {"number":false,"text":row.text,"size":row.kind.size,"color":color,"aside":row.wing*WORD_ASIDE,
				"screen":origin+hero*Vector2(1,-1)-Vector2(0,30+80*age)}
		var rise := 150+100*(1-(1-age)*(1-age))
		return {"number":true,"text":row.text,"size":row.kind.size,"color":color,"scale":1+0.35*pow(maxf(0,1-age*6),2),"aside":row.kind.aside,
			"screen":origin+hero*Vector2(1,-1)+Vector2(row.side*26,-rise)})
