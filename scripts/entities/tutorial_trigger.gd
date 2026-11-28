class_name TutorialTrigger
extends Area2D

signal tutorial_triggered(tutorial_type: int, message: String)

@export var tutorial_type: int = 0

var _shown: bool = false

const TUTORIAL_HINTS := {
	2: "Hold SPACE / W to crouch and release to JUMP!",
	3: "Use A / D (or Left / Right) to lean and do Flips in mid-air!",
	4: "Hold S / Down to crouch and gain downhill speed!",
	5: "Land flat on your wheels for a PERFECT LANDING!",
	6: "Hold J / Shift in the air to GRAB the board (Indy)!",
	7: "Release Grab before landing so you don't bail!",
	8: "Fill the EXTREME POWER bar with tricks to activate your SHIELD!",
	9: "With EXTREME POWER shield active, smash through rotten trunks!",
	10: "Press J / Shift near a hanging rope to SWING!",
	11: "Press K / E on rails to perform a BOARDSLIDE!",
	13: "Tap SPACE / W while on a rope to launch forward!",
	14: "Hold J / Shift under a zipline to ROPE SLIDE!",
	15: "Lean back or forward on the ground to MANUAL!",
	16: "Press K / E in mid-air for a SWITCH 180!",
	17: "Press L / Q in mid-air for a POP SHOVE-IT!",
	18: "Lean upside down and press K / E for a HELICOPTER!",
	19: "Lean forward in mid-air and hold J / Shift for SUPERMAN!",
	21: "Lean upside down and hold J / Shift for HEAD DIVE!",
	22: "Chain tricks together to multiply your score!",
	24: "Explore upper and lower paths for hidden coins!",
	25: "Watch out for spikes — jump over or smash through with Extreme Power!",
	27: "Press K / E on a rail to switch into a BOARDSLIDE!",
	28: "Press K / E in mid-air to perform a 180!",
	29: "Hold A or D gently on flat ground to hold a MANUAL!",
	30: "Hold J / Shift in mid-air to perform an INDY GRAB!",
	31: "Press L / Q in mid-air to perform a POP SHOVE-IT!",
	32: "Rotate upside-down and press K / E for a HELICOPTER!",
	33: "Hold K / E while riding a rail for a BOARDSLIDE!",
	34: "Lean forward in mid-air + hold J / Shift for SUPERMAN!",
	35: "Rotate upside-down + hold J / Shift for a HEAD DIVE!",
	36: "Collect coins and beat all 3 missions to master the level!",
	38: "Hold J / Shift to grab the zipline and slide across!",
}


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func reset_state() -> void:
	_shown = false


func _on_body_entered(body: Node2D) -> void:
	if _shown:
		return
	if Skater.from_body(body) != null:
		_shown = true
		var msg: String = TUTORIAL_HINTS.get(tutorial_type, "Pull off tricks to charge Extreme Power!")
		SoundManager.play_sfx("hint", -4.0)
		tutorial_triggered.emit(tutorial_type, msg)
