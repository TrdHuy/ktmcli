# Vật thể quanh nhân vật. Mọi bảng là bảng sống của driver, khóa là mã vật thể.
var nearby := {}
var bot_headers := {}
var monsters := {}
var pending_monsters := []
var residents := {}             # NPC
var npc_revision := 0
var drops := {}
var drop_slots = {}
var gather_points := {}
var zones := {}
var population := {}            # vật thể mới vào hoặc rời tầm nhìn trong khung này
