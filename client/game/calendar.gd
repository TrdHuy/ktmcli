extends RefCounted

const JOIN := 0
const OPEN := 1
const ENDED := 2
const CLOSED := 3

static func listing(activity:Dictionary,now_ms:int) -> Dictionary:
	var minute_of_day := int(now_ms/60000.0)%1440
	var hour := floori(minute_of_day/60.0)
	var minute := minute_of_day%60
	var status:int = activity.State
	var labels := PackedStringArray()
	var remaining := []
	var first := -1
	var later := false
	if activity.Time==null:
		return {"state":status,"all":"Toàn ngày","next":"Toàn ngày"}
	for slot in activity.Time:
		var h := int(slot.Hour)
		var m := int(slot.Minute)
		var label := "%02d:%02d"%[h,m]
		labels.append(label)
		if h==hour and first==-1:
			first = m
		if h>hour:
			later = true
		if (h*60+m)*60000>=now_ms%86400000:
			remaining.append(label)
	if status!=CLOSED:
		if activity.Time.is_empty():
			status = JOIN
		elif first<0:
			status = JOIN if later else ENDED
		elif minute<=first:
			status = JOIN
		elif minute-first>=5 and minute-first<10:
			status = OPEN
		elif minute-first>10:
			status = ENDED
	remaining.sort()
	return {"state":status,"all":", ".join(labels),"next":", ".join(remaining.slice(0,2))}
