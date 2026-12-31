extends RefCounted

const PLACES: Array[Array] = [
	["Village", [
		["Village street", Vector3(209.3, 5.7, 410.8), Vector3(212.8, 5, 392)],
		["Village square", Vector3(214, 5, 378), Vector3(232, 5, 361)],
		["Forge", Vector3(206, 4.7, 373.3), Vector3(200, 5, 374)],
		["Chief's house", Vector3(228.4, 5.2, 364.2), Vector3(237, 6, 357)],
		["Farm", Vector3(292, 5.2, 353), Vector3(284, 6, 357)],
		["Rice fields", Vector3(331, 4.6, 363), Vector3(343, 3, 374)],
	]],
	["Coast", [
		["Beach", Vector3(214, 0.9, 466), Vector3(198, 1.5, 481)],
		["Fisherman's house", Vector3(175, 4.6, 427), Vector3(167, 5, 424.5)],
		["Cliff over the sea", Vector3(56, 12.4, 463), Vector3(30, 9, 470)],
	]],
	["Bathhouse", [
		["Outside the bathhouse", Vector3(108, 5, 390), Vector3(108, 6, 371)],
		["Changing room", Vector3(124.8, 4.9, 369.6), Vector3(124.5, 5.2, 367.6)],
		["Water gate", Vector3(117.5, 6.5, 347.5), Vector3(115, 6, 347)],
	]],
	["Forest", [
		["Forest path", Vector3(165, 6.2, 350), Vector3(150, 7, 345)],
		["Forest shrine", Vector3(137.5, 12.9, 316), Vector3(136.6, 13, 310)],
		["Cedar's clearing", Vector3(134, 13.9, 254), Vector3(133.6, 14, 239.6)],
		["Kairi's cliff", Vector3(68, 23, 165), Vector3(62, 22.5, 160.5)],
		["Thorn Wall", Vector3(196, 13.5, 294), Vector3(204.5, 14, 294)],
	]],
	["Pass", [
		["Start of the Pass", Vector3(216, 13.1, 294.5), Vector3(238, 14, 297)],
		["Mitsu's stall", Vector3(327.5, 22, 318), Vector3(331, 22, 324)],
		["Watchtower", Vector3(317, 26.2, 272), Vector3(327, 34, 258)],
		["Mezu's ring", Vector3(344.6, 27.5, 297), Vector3(361, 32, 283)],
	]],
	["Cave", [
		["Hall of water", Vector3(383, 41.1, 232), Vector3(379, 41, 221)],
		["Gozu's room", Vector3(315.5, 44.3, 202), Vector3(300, 43.8, 200)],
		["Violet crystals", Vector3(368, 45.5, 184), Vector3(380, 46, 187)],
		["Prison", Vector3(371, 45.5, 155), Vector3(386, 46, 156)],
		["Stone forest", Vector3(335, 45.5, 176), Vector3(331, 46, 161)],
		["Glow worms", Vector3(301, 53.5, 160), Vector3(284, 56, 156)],
		["Mushroom garden", Vector3(247, 49.8, 204), Vector3(240, 50, 213)],
		["Way out", Vector3(224, 58.2, 163.8), Vector3(214, 60, 161.5)],
	]],
	["Summit", [
		["Genzo's stall", Vector3(225.8, 59, 137.5), Vector3(227.5, 59, 131.5)],
		["Summit trail", Vector3(255, 60.4, 132), Vector3(275, 62, 129)],
		["Enma's gate", Vector3(313, 62, 106), Vector3(313, 64, 98)],
		["Enma's throne", Vector3(313, 62.6, 88.5), Vector3(313, 63, 73)],
	]],
	["Secrets", [
		["Offering statue", Vector3(287, 1.6, 448), Vector3(288, 1.6, 440)],
		["Moving scarecrow", Vector3(329, 4.2, 390), Vector3(341, 3, 380)],
		["Tanto", Vector3(362, 1.8, 358), Vector3(363.6, 1.8, 356.6)],
		["Naginata", Vector3(252, 17, 246), Vector3(251.7, 20, 238.4)],
	]],
]

const SPOTS: Dictionary[String, Array] = {
	"foul_water/0": [Vector3(287.6, 5.1, 362.1), Vector3(296.5, 5.1, 362.3)],
	"foul_water/1": [Vector3(108, 5, 390), Vector3(108, 6, 371)],
	"foul_water/2": [Vector3(124.8, 4.9, 369.6), Vector3(124.5, 5.2, 367.6)],
	"foul_water/3": [Vector3(117.5, 6.5, 347.5), Vector3(115, 6, 347)],
	"sticky_situation/0": [Vector3(134, 13.9, 254), Vector3(133.6, 14, 239.6)],
	"sticky_situation/1": [Vector3(134, 13.9, 254), Vector3(133.6, 14, 239.6)],
	"splinter/0": [Vector3(205.4, 4.7, 373.4), Vector3(200.1, 4.7, 374.1)],
	"tetsus_charm/0": [Vector3(216, 13.1, 294.5), Vector3(238, 14, 297)],
	"tetsus_charm/1": [Vector3(205.4, 4.7, 373.4), Vector3(200.1, 4.7, 374.1)],
	"the_seal/0": [Vector3(344.6, 27.5, 297), Vector3(361, 32, 283)],
	"warden/0": [Vector3(315.5, 44.3, 202), Vector3(300, 43.8, 200)],
	"caged_spirits/0": [Vector3(379.5, 45.8, 159.5), Vector3(383.1, 45.8, 162.4)],
	"the_summit/0": [Vector3(313, 62, 106), Vector3(313, 64, 98)],
	"the_summit/1": [Vector3(313, 62.6, 88.5), Vector3(313, 63, 73)],
	"jigoku_no_shima/0": [Vector3(313, 62.6, 88.5), Vector3(313, 63, 73)],
	"the_truth/0": [Vector3(230.2, 5.2, 361.9), Vector3(233.2, 6, 359.4)],
	"lantern_night/0": [Vector3(230.2, 5.2, 361.9), Vector3(233.2, 6, 359.4)],
	"lantern_night/1": [Vector3(288.9, 43.9, 194.6), Vector3(288.6, 46, 193.4)],
	"lantern_night/2": [Vector3(212.8, 1.1, 465.5), Vector3(212.8, 1.1, 480)],
	"kairis_flower/0": [Vector3(68, 23, 165), Vector3(62, 22.5, 160.5)],
	"the_boat/2": [Vector3(203, 1, 470.6), Vector3(203, 0.7, 474.5)],
	"/0": [Vector3(214, 5, 378), Vector3(232, 5, 361)],
}

const BOSSES: Array[Array] = [
	["Giant Akaname", &"akaname_giant", &"foul_water", 1],
	["Cedar", &"cedar", &"sticky_situation", 1],
	["Mezu", &"mezu", &"the_seal", 0],
	["Gozu", &"gozu", &"warden", 0],
	["Enma", &"enma", &"jigoku_no_shima", 0],
]
