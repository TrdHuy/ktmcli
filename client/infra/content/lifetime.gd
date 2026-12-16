extends RefCounted
enum Mode { NONE, KEEP, DESTROY }
var pending := 0
var retired := false
var requested := Mode.NONE
var started := false

func begin():
	pending += 1

func finish():
	pending -= 1

func request(mode:int):
	retired = retired or mode==Mode.DESTROY
	if mode>requested:
		requested = mode

func take() -> int:
	if pending!=0 or started or requested==Mode.NONE:
		return Mode.NONE
	started = true
	return requested
