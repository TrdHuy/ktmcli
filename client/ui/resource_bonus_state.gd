extends RefCounted

var files := []
var completed := 0
var verifying := false
var total := 0
var received := 0
var percent := 0
var phase := "closed"
var can_claim := false
var token := 0

func close():
	phase = "closed"
	verifying = false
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
	verifying = false
	percent = 0
	token += 1
	return {"op":"bonus_map","id":files[completed].id,"token":token}

func progress(ticket:int,value:int,checking:=false):
	if ticket==token and phase=="loading":
		percent = clampi(value,0,100)
		verifying = checking and percent==100

func finish(ticket:int,status:String) -> bool:
	if ticket!=token or phase!="loading":
		return false
	if status=="ok":
		verifying = false
		received += int(files[completed].size)
		completed += 1
		percent = 100
		phase = "done" if completed==files.size() else "ready"
	else:
		phase = "unpack" if status=="unpack" else "retry"
	return true

func overall() -> int:
	return 100 if phase=="done" else floori(100.0*(completed+int(verifying))/maxi(1,files.size()))

static func pretty_bytes(value:int) -> String:
	return preload("res://ui/startup.gd").amount(value)

func summary() -> String:
	if phase=="done":
		return "Đã tải hoàn tất"
	# Received bytes are visible before unpacking enables the reward.
	var count := completed+int(verifying)
	var amount := received+(int(files[completed].size) if verifying else 0)
	return "Tổng số đã tải: %d/%d (%s/%s)"%[count,files.size(),"0" if count==0 else pretty_bytes(amount),pretty_bytes(total)]
