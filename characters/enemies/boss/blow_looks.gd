extends RefCounted

const Debris := preload("res://systems/combat/debris.gd")
const LINK := -1

const LOOKS: Dictionary[StringName, Dictionary] = {
	&"akaname_giant": {
		"high": 1.5,
		"flash": Color(0.86, 0.95, 0.35),
		"dust": Color(0.58, 0.57, 0.52),
		"stone": Color(0.44, 0.45, 0.43),
		"pieces": [
			[Debris.Kind.SPLINTER, Vector3(0.12, 0.62, 0.14), 9, Color(0.44, 0.28, 0.15), 0.0],
			[Debris.Kind.BOARD, Vector3(0.17, 0.75, 0.05), 5, Color(0.38, 0.24, 0.13), 0.0],
		],
		"splash": [Color(0.5, 0.58, 0.12), 1.2, 190],
		"jolt": 13.0,
		"breath": 1.25,
		"sounds": [
			[preload("res://assets/sfx/enemies/akaname_giant/break_1.wav"), -9.0, 0.8, 0.0],
			[preload("res://assets/sfx/enemies/akaname_giant/slam_2.wav"), -8.0, 0.62, 0.0],
			[preload("res://assets/sfx/player/splash_2.wav"), -4.0, 0.6, 0.12],
		],
	},
	&"cedar": {
		"high": 1.8,
		"flash": Color(1.0, 0.68, 0.2),
		"dust": Color(0.5, 0.42, 0.3),
		"stone": Color(0.27, 0.19, 0.12),
		"pieces": [
			[Debris.Kind.SPLINTER, Vector3(0.16, 0.85, 0.18), 10, Color(0.36, 0.23, 0.14), 0.0],
			[Debris.Kind.CHIP, Vector3(0.36, 0.3, 0.12), 8, Color(0.24, 0.17, 0.12), 0.0],
		],
		"splash": [Color(0.95, 0.5, 0.06), 1.05, 190],
		"leaves": 34,
		"jolt": 11.0,
		"breath": 1.3,
		"sounds": [
			[preload("res://assets/sfx/seal/snap_big.wav"), -4.0, 0.72, 0.0],
			[preload("res://assets/sfx/enemies/heart_hit.wav"), 0.0, 0.5, 0.0],
			[preload("res://assets/sfx/enemies/roots_burst.wav"), -5.0, 0.8, 0.1],
			[preload("res://assets/sfx/ambience/creak_5.ogg"), -1.0, 0.7, 0.55],
		],
	},
	&"mezu": {
		"high": 1.5,
		"flash": Color(0.75, 0.88, 1.0),
		"dust": Color(0.6, 0.57, 0.52),
		"stone": Color(0.4, 0.38, 0.36),
		"pieces": [
			[LINK, Vector3(0.12, 0.12, 0.19), 13, Color(0.3, 0.31, 0.34), 0.0],
			[Debris.Kind.CHIP, Vector3(0.24, 0.05, 0.15), 6, Color(0.24, 0.24, 0.27), 0.0],
		],
		"sparks": [Color(1.0, 0.82, 0.45), 95],
		"jolt": 12.0,
		"breath": 1.2,
		"sounds": [
			[preload("res://assets/sfx/player/block_perfect.wav"), -4.5, 0.55, 0.0],
			[preload("res://assets/sfx/enemies/mezu/spear_1.wav"), -3.5, 0.6, 0.0],
			[preload("res://assets/sfx/ambience/chain_1.ogg"), 1.5, 0.85, 0.16],
			[preload("res://assets/sfx/world/hammer_1.wav"), -5.5, 0.5, 0.05],
		],
	},
	&"gozu": {
		"high": 1.7,
		"flash": Color(1.0, 0.42, 0.12),
		"dust": Color(0.4, 0.36, 0.34),
		"stone": Color(0.3, 0.28, 0.28),
		"pieces": [
			[Debris.Kind.CHIP, Vector3(0.4, 0.3, 0.34), 9, Color(0.34, 0.31, 0.31), 0.0],
			[Debris.Kind.SPLINTER, Vector3(0.13, 0.42, 0.13), 8, Color(0.85, 0.77, 0.6), 0.0],
			[Debris.Kind.CHIP, Vector3(0.17, 0.13, 0.15), 9, Color(1.0, 0.36, 0.06), 2.2],
		],
		"embers": 95,
		"jolt": 14.0,
		"breath": 1.6,
		"sounds": [
			[preload("res://assets/sfx/secrets/chest_burst.wav"), -4.0, 0.6, 0.0],
			[preload("res://assets/sfx/spirit/lock.wav"), -6.0, 0.5, 0.0],
			[preload("res://assets/sfx/enemies/enma_falls.wav"), -6.0, 0.75, 0.12],
			[preload("res://assets/sfx/world/fire_out.wav"), -9.0, 0.8, 0.2],
		],
	},
	&"enma": {
		"high": 2.2,
		"flash": Color(1.0, 0.2, 0.14),
		"dust": Color(0.42, 0.36, 0.38),
		"stone": Color(0.42, 0.35, 0.37),
		"pieces": [
			[Debris.Kind.SPLINTER, Vector3(0.1, 0.5, 0.12), 4, Color(0.55, 0.07, 0.05), 0.0],
			[Debris.Kind.CHIP, Vector3(0.22, 0.17, 0.2), 6, Color(0.93, 0.68, 0.24), 0.1],
		],
		"splash": [Color(0.025, 0.022, 0.035), 1.6, 170],
		"sheets": 44,
		"jolt": 9.0,
		"breath": 1.3,
		"sounds": [
			[preload("res://assets/sfx/ui/scroll_stamp.wav"), -4.5, 0.55, 0.0],
			[preload("res://assets/sfx/enemies/enma_stamp.wav"), -7.5, 0.8, 0.0],
			[preload("res://assets/sfx/secrets/paper_open.wav"), 1.5, 0.8, 0.14],
			[preload("res://assets/sfx/ambience/far_bell.ogg"), -2.5, 0.6, 0.04],
		],
	},
}


static func of(boss: Boss) -> Dictionary:
	var look: Dictionary = LOOKS.get(boss.enemy_id, LOOKS[&"gozu"])
	if boss.get(&"broken"):
		look = look.duplicate()
		look["pieces"] = []
		look["sounds"] = look["sounds"].slice(1)
	return look
