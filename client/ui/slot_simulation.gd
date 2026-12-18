extends RefCounted

var rounds := 2:
	set(value):
		halt()
		rounds = value
var velocity := 100.0:
	set(value):
		halt()
		velocity = value
var acceleration := 0.0:
	set(value):
		halt()
		acceleration = value
var auto_play := false
var stop_index := 0:
	set(value):
		halt()
		stop_index = value
var height := 110.0
var entries := []
var stop := -1
var passed := 0
var first := 0
var speed := 0.0
var offset := 0.0

func replace(values:Array):
	halt()
	entries = values.duplicate()
	first = 0

func activate():
	halt()
	if auto_play:
		play(stop_index)

func find_node(entry) -> int:
	for index in entries.size():
		if is_same(entries[index],entry):
			return index
	return -1

func rearrange():
	halt()
	first = 0

func play(index:int,restore:=false):
	if index<0 or index>=entries.size():
		return
	if restore:
		rearrange()
	stop_index = index
	stop = rounds*entries.size()+posmod(stop_index-first,entries.size())
	speed = velocity
	passed = 0
	if stop==0:
		offset = 0

func halt():
	stop = -1

func advance(delta:float):
	if passed>=stop:
		return
	speed += acceleration*delta*(1 if passed<=(stop>>1) else -1)
	# Unity stores the anchored position in a single-precision Vector2.
	offset = Vector2(offset+speed*delta,0).x
	# The source moves at most one child to the end per frame.
	if absf(offset)>height:
		offset = absf(offset)-height
		passed += 1
		first = (first+1)%entries.size()
		if passed==stop:
			offset = 0
