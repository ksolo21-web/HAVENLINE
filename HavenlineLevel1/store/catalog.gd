extends RefCounted
## Local test price book. USD in cents is display-only. Zero means no
## checkout in that currency. Cosmetic slots never feed gameplay stats.
const SECTIONS := ["Featured / Deals", "Gems", "Skips", "Camp Club & VIP", "Characters",
	"Pets", "Skins & Outfits", "Camp Themes & Decor", "Pet Cosmetics", "Login calendar"]
const FIRST := "first_hearth"
const VEHICLE := "snow_truck"
const CLUB := "camp_club"
const VIP := "camp_club_vip"
const TOKEN_SECONDS := {"skip_5":300, "skip_30":1800, "skip_60":3600, "skip_240":14400}
const STARTER := ["pennant", "frame", "wave"]
const MILESTONES := {7:7, 14:14, 21:21, 30:30}
const CHARACTER := {"character_1":1, "character_2":2, "character_3":3, "character_4":4, "midnight_man":5, "briar_vale":6}
const FREE := "Earn Gems on the login calendar"
const ROWS := [
	# SKU, display name, section, type, USD cents, Gems, rarity, repeatable, earn path, quantity
	[FIRST,"First Hearth",0,"bundle",199,0,"Rare",false,"Free test claim after Level 5",1],
	["gem_pack_pocket","Pocket of Gems",1,"gems",99,0,"Common",true,"Login calendar",20],
	["gem_pack_pile","Pile of Gems",1,"gems",499,0,"Common",true,"Login calendar",110],
	["gem_pack_bag","Bag of Gems",1,"gems",999,0,"Common",true,"Login calendar",250],
	["gem_pack_sack","Sack of Gems",1,"gems",1999,0,"Common",true,"Login calendar",550],
	["gem_pack_crate","Crate of Gems",1,"gems",4999,0,"Common",true,"Login calendar",1500],
	["gem_pack_chest","Chest of Gems",1,"gems",9999,0,"Common",true,"Login calendar",3200],
	["skip_5","5-min token",2,"token",0,2,"Common",true,"Login calendar",1],
	["skip_30","30-min token",2,"token",0,15,"Common",true,FREE,1],
	["skip_60","60-min token",2,"token",0,30,"Rare",true,FREE,1],
	["skip_240","4 hr token",2,"token",0,120,"Rare",true,FREE,1],
	[CLUB,"Camp Club",3,"membership",499,0,"Rare",true,"Free test month",1],
	[VIP,"Camp Club VIP",3,"membership",999,0,"Rare",true,"Free test month",1],
	["character_1","Character 1",4,"character",0,0,"Common",false,"Free in Characters",1],
	["character_2","Character 2",4,"character",0,0,"Common",false,"Free in Characters",1],
	["character_3","Character 3",4,"character",0,0,"Common",false,"Free in Characters",1],
	["character_4","Character 4",4,"character",0,0,"Common",false,"Free in Characters",1],
	["midnight_man","Midnight Man",4,"character",0,0,"Rare",false,"Free in Characters",1],
	["briar_vale","Briar Vale",4,"character",0,0,"Rare",false,"Free in Characters",1],
	["pet_dog","Guardian dog",5,"pet",0,4,"Common",false,FREE,1],
	["pet_wolf","Gray wolf",5,"pet",0,6,"Rare",false,FREE,1],
	["pet_fox","Fox",5,"pet",0,4,"Common",false,FREE,1],
	["pet_owl","Owl",5,"pet",0,4,"Common",false,FREE,1],
	["pet_lion","Male lion",5,"pet",0,8,"Rare",false,FREE,1],
	["pet_tiger","White tiger",5,"pet",0,8,"Rare",false,FREE,1],
	["pet_bear","Brown bear",5,"pet",0,8,"Rare",false,FREE,1],
	["cos_c1_coat_ember","Ember coat",6,"coat",199,40,"Rare",false,FREE,1],
	["cos_c1_coat_spruce","Spruce coat",6,"coat",199,40,"Rare",false,FREE,1],
	["w1-l4-1","Axe skin",6,"axe",0,6,"Common",false,FREE,1],
	["w1-l6-1","Crew outfit accent",6,"outfit",0,4,"Common",false,FREE,1],
	["cos_truck_paint_aurora","Aurora truck paint",7,"truck_paint",299,60,"Rare",false,FREE,1],
	["cos_garage_paint_aurora","Aurora garage paint",7,"garage_paint",99,20,"Rare",false,FREE,1],
	["w1-l50-4","Signal Fire camp theme",7,"theme",0,12,"Rare",false,FREE,1],
	["first_hearth_furnishings","First Hearth furnishings set",7,"theme",0,8,"Rare",false,FREE,1],
	["w1-l5-2","Lantern decor",7,"decor",0,4,"Common",false,FREE,1],
	["pennant","Emberline Camp Pennant",7,"pennant",0,0,"Rare",false,"First Hearth",1],
	["frame","First Hearth Profile Frame",6,"frame",0,0,"Rare",false,"First Hearth",1],
	["wave","Warm Welcome Wave",6,"emote",0,0,"Rare",false,"First Hearth",1],
	["w1-l20-4","Dog-coat cosmetic",8,"pet_cosmetic",0,4,"Rare",false,FREE,1],
	[VEHICLE,"Snow truck",9,"vehicle",0,0,"Rare",false,"Login day 30",1]
]

static func items() -> Dictionary:
	var result := {}
	for r in ROWS:
		result[r[0]] = {"name":r[1], "section":r[2], "type":r[3], "usd":r[4], "gems":r[5],
			"rarity":r[6], "repeatable":r[7], "earn":r[8], "quantity":r[9]}
	return result
