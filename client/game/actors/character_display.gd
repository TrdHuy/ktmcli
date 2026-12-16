extends RefCounted

const DANGER := Color("ff52df")
const ENEMY := Color("ff5200")
var name_color:Color
var hp_color := Color("2eff5f")
var show_mp:bool
var map_color:Color
var map_name := false
var map_icon := true
var map_size := Vector2(50,50)

func _init(leader:bool):
	activate(leader)

func activate(leader:bool):
	hp_color = Color("2eff5f")
	map_name = false
	map_icon = true
	map_size = Vector2(50,50)
	name_color = Color("2effb2") if leader else Color("2effd9")
	show_mp = leader
	map_color = Color("5fff2e") if leader else Color("2ebdff")

# The name and HP bar restore the colors captured when the header prefab
# awoke. These are different from the colors assigned when a peer spawns.
func refresh_peer(kind:String):
	if kind in ["danger","enemy"]:
		name_color = DANGER if kind=="danger" else ENEMY
		hp_color = name_color
	else:
		name_color = Color(0.3443396,1,0.478243)
		hp_color = Color(0.16907978,1,0)

func clear():
	show_mp = false
	map_name = false
	map_icon = false
	map_color = Color.TRANSPARENT
	map_size = Vector2.ZERO
