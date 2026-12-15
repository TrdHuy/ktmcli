extends RefCounted

var files := []
var completed := 0
var total := 0
var received := 0
var percent := 0
var phase := "closed"
var can_claim := false
var token := 0

func close():
	phase = "closed"
	files = []
	token += 1

func open(data,missing:Array) -> bool:
	if data==null or (not data.get(1,false) and missing.is_empty()):
		close()
		return false
	if phase!="closed":
		return false
	can_claim = data.get(1,false)
	files = missing.duplicate(true)
	completed = 0
	total = 0
	received = 0
	for file in files:
		total += int(file.size)
	phase = "done" if files.is_empty() else "ready"
	percent = 100 if files.is_empty() else 0
	return true

func next() -> Dictionary:
	if phase not in ["ready","retry"]:
		return {}
	phase = "loading"
	percent = 0
	token += 1
	return {"op":"bonus_map","id":files[completed].id,"token":token}

func progress(ticket:int,value:int):
	if ticket==token and phase=="loading":
		percent = clampi(value,0,100)

func finish(ticket:int,status:String) -> bool:
	if ticket!=token or phase!="loading":
		return false
	if status=="ok":
		received += int(files[completed].size)
		completed += 1
		percent = 100
		phase = "done" if completed==files.size() else "ready"
	else:
		phase = "unpack" if status=="unpack" else "retry"
	return true

func overall() -> int:
	return 100 if phase=="done" else floori(100.0*completed/maxi(1,files.size()))

static func pretty_bytes(value:int) -> String:
	for exponent in range(4,0,-1):
		var unit := 1 << (10*exponent)
		var amount := snappedf(float(value)/unit,0.01)
		if amount>1:
			return String.num(amount,2).trim_suffix(".0")+["B","KB","MB","GB","TB"][exponent]
	return str(value)+"B"

func summary() -> String:
	if phase=="done":
		return "Đã tải hoàn tất"
	return "Tổng số đã tải: %d/%d (%s/%s)"%[completed,files.size(),"0" if completed==0 else pretty_bytes(received),pretty_bytes(total)]
