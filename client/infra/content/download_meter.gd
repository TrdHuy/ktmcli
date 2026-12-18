extends RefCounted

var transfer := {}
var pending := []
var complete := 0
var total := 0
var done := 0
var speed := 0
var sample_time := 0
var sample_bytes := 0
var file := ""
var size := 0

func plan(items:Array):
	pending = items.duplicate()
	total = 0
	for item in pending:
		total += int(item.size)
	transfer = {"total":total}
	complete = 0
	done = 0
	speed = 0
	sample_time = 0
	sample_bytes = 0
	size = 0
	file = ""

func begin(item:Dictionary,now:int):
	file = item.url
	size = int(item.size)
	sample_time = now
	sample_bytes = 0
	speed = 0

func finish():
	complete += 1
	done += size
	size = 0
	speed = 0

# The ZIP passed its digest check, then failed to open. Keep the download
# complete on screen during the retry delay without committing a bad pack
# or counting the same bytes again on the next attempt.
func opening_archive() -> Dictionary:
	return {"file":file,"done":done+size,"total":total,"speed":0,
		"percent":100,"files":pending.size(),"complete":complete+1}

func snapshot(now:int) -> Dictionary:
	var count:int = transfer.get("waiting_bytes",0)
	if transfer.has("request"):
		count = transfer.request.get_downloaded_bytes()
	return measure(now,count)

func measure(now:int,count:int) -> Dictionary:
	count = clampi(count,0,size)
	var dt := now-sample_time
	if dt>=1000 and size>0:
		speed = maxi(0,int((count-sample_bytes)*1000.0/dt))
		sample_time = now
		sample_bytes = count
	return {"file":file,"done":done+count,"total":total,"speed":speed,
		"percent":int(100.0*count/size) if size>0 else (100 if complete>0 else 0),
		"files":pending.size(),"complete":complete}
