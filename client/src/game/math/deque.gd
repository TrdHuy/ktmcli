extends RefCounted
var entries := {}
var begin := 0
var end := 0
var fallback

func _init(empty=null):
	fallback = empty

func push(item,front:=false):
	if front:
		begin -= 1
		entries[begin] = item
	else:
		entries[end] = item
		end += 1

func peek(front:=true):
	return entries.get(begin if front else end-1,fallback)

func pop(front:=true):
	if begin==end:
		return fallback
	var index := begin if front else end-1
	var item = entries[index]
	entries.erase(index)
	if front:
		begin += 1
	else:
		end -= 1
	return item

func clear():
	entries.clear()
	begin = 0
	end = 0

func size() -> int:
	return end-begin

func values(reverse:=false) -> Array:
	var out := []
	for i in range(size()):
		out.append(entries[end-1-i if reverse else begin+i])
	return out
