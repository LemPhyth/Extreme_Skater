extends RefCounted

# Authentic 1:1 registry of all 34 original Extreme Skater tutorial sprites
# and all TutorialType definitions recovered from the original game & texts.json.

# --- 13 sprites in AwesomeStuntsTutorials/ ---
const TEX_180_BACK := "res://assets/sprites/AwesomeStuntsTutorials/180Back.png"
const TEX_180_BOARD_1 := "res://assets/sprites/AwesomeStuntsTutorials/180BoardFrame1.png"
const TEX_180_BOARD_2 := "res://assets/sprites/AwesomeStuntsTutorials/180BoardFrame2.png"
const TEX_180_BOARD_3 := "res://assets/sprites/AwesomeStuntsTutorials/180BoardFrame3.png"
const TEX_180_RIDER_1 := "res://assets/sprites/AwesomeStuntsTutorials/180Frame1.png"
const TEX_180_RIDER_2 := "res://assets/sprites/AwesomeStuntsTutorials/180Frame2.png"
const TEX_180_RIDER_3 := "res://assets/sprites/AwesomeStuntsTutorials/180Frame3.png"
const TEX_BOARD_FULL := "res://assets/sprites/AwesomeStuntsTutorials/BoardFull.png"
const TEX_GROUND_1 := "res://assets/sprites/AwesomeStuntsTutorials/Ground1.png"
const TEX_GROUND_2 := "res://assets/sprites/AwesomeStuntsTutorials/Ground2.png"
const TEX_GROUND_3 := "res://assets/sprites/AwesomeStuntsTutorials/Ground3.png"
const TEX_RAIL_AWESOME := "res://assets/sprites/AwesomeStuntsTutorials/Rail.png"
const TEX_RIDER_5050 := "res://assets/sprites/AwesomeStuntsTutorials/Rider5050Grind.png"

# --- 11 sprites in TutorialsSpecific/ ---
const TEX_HELI := "res://assets/sprites/TutorialsSpecific/Heli.png"
const TEX_RAIL_SPECIFIC := "res://assets/sprites/TutorialsSpecific/Rail.png"
const TEX_RIDER_ROPE_GRAB := "res://assets/sprites/TutorialsSpecific/RiderRopeGrab.png"
const TEX_WORD_CROUCH_NOW := "res://assets/sprites/TutorialsSpecific/Text_CrouchNow.png"
const TEX_WORD_FINGER := "res://assets/sprites/TutorialsSpecific/Text_Finger.png"
const TEX_WORD_H := "res://assets/sprites/TutorialsSpecific/Text_H.png"
const TEX_WORD_HOLD := "res://assets/sprites/TutorialsSpecific/Text_Hold.png"
const TEX_WORD_JUMP_HERE := "res://assets/sprites/TutorialsSpecific/Text_JumpHere.png"
const TEX_WORD_YOUR := "res://assets/sprites/TutorialsSpecific/Text_Your.png"
const TEX_WORD_LD := "res://assets/sprites/TutorialsSpecific/Text_ld.png"
const TEX_WORD_O := "res://assets/sprites/TutorialsSpecific/Text_o.png"

# --- 10 sprites in TutotialsGeneric/ (original folder spelling preserved) ---
const TEX_CLICK_LIGHT := "res://assets/sprites/TutotialsGeneric/ClickLight.png"
const TEX_DEVICE := "res://assets/sprites/TutotialsGeneric/Device.png"
const TEX_DRAG_LIGHT := "res://assets/sprites/TutotialsGeneric/DragLight.png"
const TEX_FINGER := "res://assets/sprites/TutotialsGeneric/Finger.png"
const TEX_LEFT_HAND := "res://assets/sprites/TutotialsGeneric/LeftHand.png"
const TEX_POINTING_ARROW := "res://assets/sprites/TutotialsGeneric/PointingArrow.png"
const TEX_RIDER := "res://assets/sprites/TutotialsGeneric/Rider.png"
const TEX_RIDER_CROUCH := "res://assets/sprites/TutotialsGeneric/RiderCrouch.png"
const TEX_TEXT_BALLOON := "res://assets/sprites/TutotialsGeneric/TextBallon.png"
const TEX_TILT_ARROW := "res://assets/sprites/TutotialsGeneric/TiltArrow.png"

const FRAMES_180_RIDER: PackedStringArray = [
	TEX_180_RIDER_1,
	TEX_180_RIDER_2,
	TEX_180_RIDER_3,
]

const FRAMES_180_BOARD: PackedStringArray = [
	TEX_180_BOARD_1,
	TEX_180_BOARD_2,
	TEX_180_BOARD_3,
]

const GROUND_TILES: PackedStringArray = [
	TEX_GROUND_1,
	TEX_GROUND_2,
	TEX_GROUND_3,
]

const COLOR_STUNT := Color(1.0, 0.84, 0.22, 1.0)
const COLOR_MOVE := Color(1.0, 0.66, 0.24, 1.0)
const COLOR_ROPE := Color(0.42, 0.94, 0.56, 1.0)
const COLOR_FEVER := Color(0.32, 0.92, 1.0, 1.0)
const COLOR_TIP := Color(0.95, 0.88, 0.54, 1.0)

# Complete 1:1 authentic mapping of original TutorialType IDs (1..38)
# Verified directly against libextremeskater.so + 78 level JSONs + texts.json.
const TUTORIAL_DEFS: Dictionary = {
	1: {
		"title": "DROP IN!",
		"category": "ADVENTURE",
		"demo": "tip_heli",
		"text_keys": ["tut_I_can_see_it_from_here", "tut_My_adventure_begins_now", "tut_TAP_TO_DROP"],
		"fallback_lines": ["I can see it from here...", "My adventure begins now!", "TAP TO DROP"],
		"pc_key": "SPACE",
		"pc_desc": "Drop onto the mountain and start riding!",
		"dismiss_actions": ["crouch_jump", "tutorial_continue"],
		"accent": COLOR_TIP,
		"duration": 4.6,
		"slow_mo": 1.0,
	},
	2: {
		"title": "MID-AIR BALANCE",
		"category": "BASIC MOVE",
		"demo": "move_lean",
		"text_keys": ["tut_Tilt_the_device", "tut_to_control_the_fall_in_midair", "tut_Tap_to_Continue"],
		"fallback_lines": ["Tilt the device", "to control the fall in midair", "Tap to Continue"],
		"pc_key": "A / D",
		"pc_desc": "Lean left or right in mid-air to balance & flip",
		"dismiss_actions": ["lean_left", "lean_right", "tutorial_continue"],
		"accent": COLOR_MOVE,
		"duration": 5.2,
		"slow_mo": 0.82,
	},
	3: {
		"title": "COLLECT COINS",
		"category": "PRO TIP",
		"demo": "tip_coins",
		"text_keys": ["tut_Awesome", "tut_Coins_award_extra_points"],
		"fallback_lines": ["Awesome!", "Coins award extra points!"],
		"pc_key": "COINS",
		"pc_desc": "Grab silver & gold coins for points and Store upgrades",
		"dismiss_actions": ["tutorial_continue"],
		"accent": COLOR_TIP,
		"duration": 4.2,
		"slow_mo": 1.0,
	},
	4: {
		"title": "JUMP!",
		"category": "BASIC MOVE",
		"demo": "move_jump",
		"text_keys": ["tut_Swipe_up_to_jump", "tut_Tap_to_Continue"],
		"fallback_lines": ["Swipe up to jump!", "Tap to Continue"],
		"pc_key": "SPACE / W",
		"pc_desc": "Press SPACE, W, or Up Arrow to jump off ramps",
		"dismiss_actions": ["crouch_jump", "tutorial_continue"],
		"accent": COLOR_MOVE,
		"duration": 5.0,
		"slow_mo": 0.82,
	},
	5: {
		"title": "SPIKES AHEAD!",
		"category": "HAZARD",
		"demo": "move_jump",
		"text_keys": ["tut_Beware_of_the_deadly", "tut_spikes_ahead", "tut_SWIPE_TO_JUMP"],
		"fallback_lines": ["Beware of the deadly", "spikes ahead!", "SWIPE TO JUMP"],
		"pc_key": "SPACE / W",
		"pc_desc": "Time your jump to leap cleanly over the spikes",
		"dismiss_actions": ["crouch_jump", "tutorial_continue"],
		"accent": COLOR_MOVE,
		"duration": 4.6,
		"slow_mo": 0.88,
	},
	6: {
		"title": "CROUCH & TUCK",
		"category": "BASIC MOVE",
		"demo": "move_crouch",
		"text_keys": ["tut_Narrow_tunnels", "tut_are_tricky"],
		"fallback_lines": ["Narrow tunnels", "are tricky!"],
		"pc_key": "HOLD S / DOWN",
		"pc_desc": "Hold S or Down to duck low and pick up speed",
		"dismiss_actions": ["crouch_hold", "tutorial_continue"],
		"accent": COLOR_MOVE,
		"duration": 5.0,
		"slow_mo": 0.84,
	},
	7: {
		"title": "50-50 GRIND",
		"category": "RAIL SKILL",
		"demo": "tip_rail",
		"text_keys": ["tut_Cool", "tut_a_50-50_Grind"],
		"fallback_lines": ["Cool,", "a 50-50 Grind."],
		"pc_key": "LAND ON RAIL",
		"pc_desc": "Ride rails for steady combo points (press K/E to Boardslide)",
		"dismiss_actions": ["trick_spin", "crouch_jump", "tutorial_continue"],
		"accent": COLOR_TIP,
		"duration": 4.4,
		"slow_mo": 1.0,
	},
	8: {
		"title": "FLIP TIME!",
		"category": "STUNT TIP",
		"demo": "tip_flip",
		"text_keys": ["tut_Upside_down_YEAH"],
		"fallback_lines": ["Upside down, YEAH!"],
		"pc_key": "HOLD A / D",
		"pc_desc": "Hold A or D in big air for Backflips & Frontflips",
		"dismiss_actions": ["lean_left", "lean_right", "tutorial_continue"],
		"accent": COLOR_STUNT,
		"duration": 4.2,
		"slow_mo": 1.0,
	},
	9: {
		"title": "SPEED BOOST",
		"category": "TRACK SIGN",
		"demo": "tip_boost",
		"text_keys": ["tut_BOOSTS_give_you_", "tut_extra_speed"],
		"fallback_lines": ["BOOSTS give you ", "extra speed."],
		"pc_key": "BOOST SIGN",
		"pc_desc": "Pass green arrow signs for an instant surge of speed",
		"dismiss_actions": ["tutorial_continue"],
		"accent": COLOR_TIP,
		"duration": 4.2,
		"slow_mo": 1.0,
	},
	10: {
		"title": "SLOW DOWN SIGN",
		"category": "TRACK SIGN",
		"demo": "tip_slow",
		"text_keys": ["tut_STOP_signs_reduce", "tut_your_speed"],
		"fallback_lines": ["STOP signs reduce", "your speed."],
		"pc_key": "SPACE / W",
		"pc_desc": "Jump over red STOP signs if you want to keep speed",
		"dismiss_actions": ["crouch_jump", "tutorial_continue"],
		"accent": COLOR_TIP,
		"duration": 4.2,
		"slow_mo": 1.0,
	},
	11: {
		"title": "ROPE SLIDE",
		"category": "ROPE SKILL",
		"demo": "rope_slide",
		"text_keys": ["tut_Hold_to_grab_ropes", "tut_Grab_after_a_yellow_sign", "tut_Hold_to_continue"],
		"fallback_lines": ["Hold to grab ropes.", "Grab after a yellow sign", "Hold to continue"],
		"pc_key": "HOLD J / SHIFT",
		"pc_desc": "Hold J or Shift under a zipline to grab & slide across",
		"dismiss_actions": ["grab_trick", "tutorial_continue"],
		"accent": COLOR_ROPE,
		"duration": 5.4,
		"slow_mo": 0.82,
	},
	12: {
		"title": "ROPE CHAIN",
		"category": "ROPE SKILL",
		"demo": "rope_slide",
		"text_keys": ["tut_Try_to_grab", "tut_another_one", "tut_Release_to_let_go"],
		"fallback_lines": ["Try to grab", "another one!", "Release to let go"],
		"pc_key": "RELEASE / HOLD J",
		"pc_desc": "Release J to drop off and hold again on the next rope",
		"dismiss_actions": ["grab_trick", "tutorial_continue"],
		"accent": COLOR_ROPE,
		"duration": 4.8,
		"slow_mo": 1.0,
	},
	13: {
		"title": "ROPE LAUNCH",
		"category": "ROPE SKILL",
		"demo": "rope_jump",
		"text_keys": ["tut_While_holding_the_grab_button", "tut_swipe_up_with_another_finger", "tut_Hold_and_Swipe_Up"],
		"fallback_lines": ["While holding the grab button,", "swipe up with another finger", "Hold and Swipe Up"],
		"pc_key": "HOLD J + SPACE",
		"pc_desc": "While sliding on a rope, tap SPACE / W to vault upward",
		"dismiss_actions": ["crouch_jump", "grab_trick", "tutorial_continue"],
		"accent": COLOR_ROPE,
		"duration": 5.4,
		"slow_mo": 0.84,
	},
	14: {
		"title": "GRAB TRICKS",
		"category": "BASIC MOVE",
		"demo": "move_grab",
		"text_keys": ["tut_Time_to_show_off", "tut_Hold_the_button"],
		"fallback_lines": ["Time to show off.", "Hold the button!"],
		"pc_key": "HOLD J / SHIFT",
		"pc_desc": "Hold J or Shift in mid-air to perform Grab stunts",
		"dismiss_actions": ["grab_trick", "tutorial_continue"],
		"accent": COLOR_STUNT,
		"duration": 5.2,
		"slow_mo": 0.82,
	},
	15: {
		"title": "LAND CLEAN!",
		"category": "BASIC MOVE",
		"demo": "move_release_grab",
		"text_keys": ["tut_Avoid_hitting_anything", "tut_while_doing_STUNTS", "tut_Release_the_button"],
		"fallback_lines": ["Avoid hitting anything", "while doing STUNTS", "Release the button before landing"],
		"pc_key": "RELEASE J",
		"pc_desc": "Let go of J / Shift before landing so you don't bail!",
		"dismiss_actions": ["tutorial_continue", "crouch_jump"],
		"accent": COLOR_MOVE,
		"duration": 5.0,
		"slow_mo": 0.86,
	},
	16: {
		"title": "ROPE SWING",
		"category": "ROPE SKILL",
		"demo": "tarzan_swing",
		"text_keys": ["tut_Hold_to_swing", "tut_Hold_the_button_to_continue"],
		"fallback_lines": ["Hold to swing.", "Hold the button to continue"],
		"pc_key": "HOLD J / SHIFT",
		"pc_desc": "Hold J or Shift near a hanging rope to swing across",
		"dismiss_actions": ["grab_trick", "tutorial_continue"],
		"accent": COLOR_ROPE,
		"duration": 5.4,
		"slow_mo": 0.82,
	},
	17: {
		"title": "COIN SWING",
		"category": "ROPE SKILL",
		"demo": "tarzan_swing",
		"text_keys": ["tut_Grab_those_coins_for", "tut_extra_points"],
		"fallback_lines": ["Grab those coins for", "extra points!"],
		"pc_key": "RELEASE J",
		"pc_desc": "Release J at swing peak to grab coins!",
		"dismiss_actions": ["grab_trick", "tutorial_continue"],
		"accent": COLOR_ROPE,
		"duration": 4.4,
		"slow_mo": 1.0,
	},
	18: {
		"title": "SWING & CLEAR",
		"category": "ROPE SKILL",
		"demo": "tarzan_swing",
		"text_keys": ["tut_Grab_the_swing_", "tut_to_avoid_those_spikes"],
		"fallback_lines": ["Grab the swing ", "to avoid those spikes."],
		"pc_key": "HOLD J / SHIFT",
		"pc_desc": "Catch the hanging rope over the spikes!",
		"dismiss_actions": ["grab_trick", "tutorial_continue"],
		"accent": COLOR_ROPE,
		"duration": 4.6,
		"slow_mo": 1.0,
	},
	19: {
		"title": "FORK IN THE ROAD",
		"category": "EXPLORATION",
		"demo": "tip_paths",
		"text_keys": ["tut_Which_way_to_go", "tut_up_or_down"],
		"fallback_lines": ["Which way to go,", "up or down?"],
		"pc_key": "SPACE / S",
		"pc_desc": "Jump for high routes or crouch-roll down lower paths",
		"dismiss_actions": ["crouch_jump", "crouch_hold", "tutorial_continue"],
		"accent": COLOR_TIP,
		"duration": 4.4,
		"slow_mo": 1.0,
	},
	21: {
		"title": "SECRET ROUTES",
		"category": "EXPLORATION",
		"demo": "tip_paths",
		"text_keys": ["tut_Explore_other_paths", "tut_for_greater_rewards"],
		"fallback_lines": ["Explore other paths", "for greater rewards!"],
		"pc_key": "EXPLORE",
		"pc_desc": "Hidden paths hold gold coins & mission secrets",
		"dismiss_actions": ["tutorial_continue"],
		"accent": COLOR_TIP,
		"duration": 4.4,
		"slow_mo": 1.0,
	},
	22: {
		"title": "CRYSTAL POWER!",
		"category": "EXTREME POWER",
		"demo": "fever_shield",
		"text_keys": ["tut_Youve_earned_the", "tut_Crystal_Power"],
		"fallback_lines": ["You've earned the", "Crystal Power!!!"],
		"pc_key": "SHIELD ACTIVE",
		"pc_desc": "Your Extreme Power shield is glowing and active!",
		"dismiss_actions": ["tutorial_continue"],
		"accent": COLOR_FEVER,
		"duration": 5.0,
		"slow_mo": 0.88,
	},
	24: {
		"title": "POWER SHIELD",
		"category": "EXTREME POWER",
		"demo": "fever_shield",
		"text_keys": ["tut_This_POWER_protects_you", "tut_from_most_dangers"],
		"fallback_lines": ["This POWER protects you", "from most dangers"],
		"pc_key": "INVINCIBLE",
		"pc_desc": "Ride safely over spikes & hazards while shielded",
		"dismiss_actions": ["tutorial_continue"],
		"accent": COLOR_FEVER,
		"duration": 4.6,
		"slow_mo": 1.0,
	},
	25: {
		"title": "SMASH OBSTACLES!",
		"category": "EXTREME POWER",
		"demo": "fever_shield",
		"text_keys": ["tut_Some_objects_can_be", "tut_broken_with_your_shield"],
		"fallback_lines": ["Some objects can be", "broken with your shield"],
		"pc_key": "SMASH THROUGH",
		"pc_desc": "Charge straight into cracked trunks & barriers with shield!",
		"dismiss_actions": ["tutorial_continue"],
		"accent": COLOR_FEVER,
		"duration": 4.6,
		"slow_mo": 1.0,
	},
	26: {
		"title": "GRAB AGAIN!",
		"category": "ROPE SKILL",
		"demo": "rope_slide",
		"text_keys": ["tut_Grab_again", "tut_Tap_and_hold_to_grab"],
		"fallback_lines": ["Grab again!", "Tap and hold to grab"],
		"pc_key": "HOLD J / SHIFT",
		"pc_desc": "Hold J or Shift again to latch onto the next rope",
		"dismiss_actions": ["grab_trick", "tutorial_continue"],
		"accent": COLOR_ROPE,
		"duration": 4.6,
		"slow_mo": 0.88,
	},
	27: {
		"title": "DANGER SIGN!",
		"category": "HAZARD",
		"demo": "move_jump",
		"text_keys": ["tut_Get_ready_to_jump", "tut_after_a_danger_sign"],
		"fallback_lines": ["Get ready to jump", "after a danger sign!"],
		"pc_key": "SPACE / W",
		"pc_desc": "Danger signs warn of pits or spikes — get ready to jump!",
		"dismiss_actions": ["crouch_jump", "tutorial_continue"],
		"accent": COLOR_MOVE,
		"duration": 4.6,
		"slow_mo": 1.0,
	},
	# --- 8 AWESOME STUNTS TUTORIALS (Pack 0 Parks 1..8) ---
	28: {
		"title": "SWITCH 180",
		"category": "AWESOME STUNT",
		"demo": "stunt_180",
		"text_keys": ["tut_Swipe_horizontally_in_the_air", "tut_to_perform_a_SWITCH_180"],
		"fallback_lines": ["Swipe horizontally in the air", "to perform a SWITCH 180!"],
		"pc_key": "K / E",
		"pc_desc": "Tap K or E in mid-air to spin 180 (chain to 900!)",
		"dismiss_actions": ["trick_spin", "tutorial_continue"],
		"accent": COLOR_STUNT,
		"duration": 5.8,
		"slow_mo": 0.80,
	},
	29: {
		"title": "INDY GRAB",
		"category": "AWESOME STUNT",
		"demo": "stunt_indy",
		"text_keys": ["tut_Tap_the_screen_and_hold", "tut_stunt_button_to_do_an_INDY", "tut_Now_hold_the_stunt_button"],
		"fallback_lines": ["Tap the screen and hold", "stunt button to do an INDY!", "Now hold the stunt button"],
		"pc_key": "HOLD J / SHIFT",
		"pc_desc": "Hold J or Shift in mid-air for an Indy Grab!",
		"dismiss_actions": ["grab_trick", "tutorial_continue"],
		"accent": COLOR_STUNT,
		"duration": 5.8,
		"slow_mo": 0.80,
	},
	30: {
		"title": "HELICOPTER",
		"category": "AWESOME STUNT",
		"demo": "stunt_helicopter",
		"text_keys": ["tut_Tilt_the_rider_upside_down_and_swipe", "tut_horizontally_for_a_HELICOPTER"],
		"fallback_lines": ["Tilt the rider upside down and swipe", "horizontally for a HELICOPTER!"],
		"pc_key": "A/D + K / E",
		"pc_desc": "Flip upside-down in mid-air, then press K or E!",
		"dismiss_actions": ["trick_spin", "lean_left", "lean_right", "tutorial_continue"],
		"accent": COLOR_STUNT,
		"duration": 6.0,
		"slow_mo": 0.80,
	},
	31: {
		"title": "HEAD DIVE",
		"category": "AWESOME STUNT",
		"demo": "stunt_head_dive",
		"text_keys": ["tut_Tilt_the_rider_upside_down_and_tap", "tut_the_screen_for_a_HEAD_DIVE_move"],
		"fallback_lines": ["Tilt the rider upside down and tap", "the screen for a HEAD DIVE move!"],
		"pc_key": "A/D + HOLD J",
		"pc_desc": "Flip upside-down in mid-air and hold J / Shift!",
		"dismiss_actions": ["grab_trick", "lean_left", "lean_right", "tutorial_continue"],
		"accent": COLOR_STUNT,
		"duration": 6.0,
		"slow_mo": 0.80,
	},
	32: {
		"title": "POP SHOVE IT",
		"category": "AWESOME STUNT",
		"demo": "stunt_pop_shove",
		"text_keys": ["tut_Swipe_down_and_up_to", "tut_do_a_POP_SHOVE_IT"],
		"fallback_lines": ["Swipe down and up to", "do a POP SHOVE IT!"],
		"pc_key": "L / Q",
		"pc_desc": "Press L or Q in mid-air to spin the board!",
		"dismiss_actions": ["trick_shove", "tutorial_continue"],
		"accent": COLOR_STUNT,
		"duration": 5.8,
		"slow_mo": 0.80,
	},
	33: {
		"title": "BOARDSLIDE",
		"category": "AWESOME STUNT",
		"demo": "stunt_boardslide",
		"text_keys": ["tut_Swipe_horizontally_on_top_of_a_rail", "tut_to_perform_a_BOARDSLIDE"],
		"fallback_lines": ["Swipe horizontally on top of a rail", "to perform a BOARDSLIDE!"],
		"pc_key": "K / E ON RAIL",
		"pc_desc": "Press K or E while on a rail to Boardslide!",
		"dismiss_actions": ["trick_spin", "tutorial_continue"],
		"accent": COLOR_STUNT,
		"duration": 5.8,
		"slow_mo": 0.80,
	},
	34: {
		"title": "SUPERMAN",
		"category": "AWESOME STUNT",
		"demo": "stunt_superman",
		"text_keys": ["tut_Tilt_the_rider_forward_and_tap", "tut_to_perform_a_SUPERMAN"],
		"fallback_lines": ["Tilt the rider forward and tap", "to perform a SUPERMAN!"],
		"pc_key": "LEAN D + HOLD J",
		"pc_desc": "Lean forward in mid-air and hold J / Shift!",
		"dismiss_actions": ["grab_trick", "lean_right", "tutorial_continue"],
		"accent": COLOR_STUNT,
		"duration": 5.8,
		"slow_mo": 0.80,
	},
	35: {
		"title": "MANUALS",
		"category": "AWESOME STUNT",
		"demo": "stunt_manual",
		"text_keys": ["tut_Tilt_the_device_sideways_for", "tut_REVERSE_and_MANUAL_moves"],
		"fallback_lines": ["Tilt the device sideways for", "REVERSE and MANUAL moves!"],
		"pc_key": "GENTLE A / D",
		"pc_desc": "Lean gently back (A) or forward (D) on ground!",
		"dismiss_actions": ["lean_left", "lean_right", "tutorial_continue"],
		"accent": COLOR_STUNT,
		"duration": 5.8,
		"slow_mo": 0.82,
	},
	36: {
		"title": "CRYSTAL POWER",
		"category": "EXTREME POWER",
		"demo": "fever_shield",
		"text_keys": ["tut_Stunts_and_coins_activate", "tut_the_Crystal_Power"],
		"fallback_lines": ["Stunts and coins activate", "the Crystal Power"],
		"pc_key": "TRICKS + COINS",
		"pc_desc": "Land tricks (J/K/L/F) & grab coins to charge!",
		"dismiss_actions": ["grab_trick", "trick_spin", "trick_shove", "trick_feet_off", "tutorial_continue"],
		"accent": COLOR_FEVER,
		"duration": 4.8,
		"slow_mo": 1.0,
	},
	38: {
		"title": "POWER SHIELD",
		"category": "EXTREME POWER",
		"demo": "fever_shield",
		"text_keys": ["tut_You_need_Crystal_Power", "tut_to_get_those_coins"],
		"fallback_lines": ["You need Crystal Power", "to get those coins"],
		"pc_key": "FILL POWER BAR",
		"pc_desc": "Activate shield first to smash the coin train!",
		"dismiss_actions": ["tutorial_continue"],
		"accent": COLOR_FEVER,
		"duration": 4.8,
		"slow_mo": 1.0,
	},
}

const DEFAULT_FALLBACK_DEF: Dictionary = {
	"title": "STUNT TIP",
	"category": "TUTORIAL",
	"demo": "tip_coins",
	"text_keys": [],
	"fallback_lines": ["Pull off tricks to charge Extreme Power!"],
	"pc_key": "A/D  SPACE  J/K/L/F",
	"pc_desc": "Lean, Jump, Grab, 180, Shove-It & No-Feet to chain combos!",
	"dismiss_actions": ["tutorial_continue"],
	"accent": COLOR_TIP,
	"duration": 4.5,
	"slow_mo": 1.0,
}

# Ordered list of all 32 active in-level tutorial IDs for standalone preview cycling
const ACTIVE_TUTORIAL_IDS: PackedInt32Array = [
	28, 33, 35, 29, 32, 30, 34, 31,
	2, 3, 4, 5, 6, 7, 8, 9, 10,
	11, 13, 14, 15, 16, 17, 18,
	19, 21, 22, 24, 25, 27, 36, 38,
]

static var _tex_cache: Dictionary = {}


static func load_texture(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			_tex_cache[path] = res
			return res as Texture2D
	return null


static func get_all_texture_paths() -> PackedStringArray:
	return PackedStringArray([
		TEX_180_BACK, TEX_180_BOARD_1, TEX_180_BOARD_2, TEX_180_BOARD_3,
		TEX_180_RIDER_1, TEX_180_RIDER_2, TEX_180_RIDER_3, TEX_BOARD_FULL,
		TEX_GROUND_1, TEX_GROUND_2, TEX_GROUND_3, TEX_RAIL_AWESOME, TEX_RIDER_5050,
		TEX_HELI, TEX_RAIL_SPECIFIC, TEX_RIDER_ROPE_GRAB,
		TEX_WORD_CROUCH_NOW, TEX_WORD_FINGER, TEX_WORD_H, TEX_WORD_HOLD,
		TEX_WORD_JUMP_HERE, TEX_WORD_YOUR, TEX_WORD_LD, TEX_WORD_O,
		TEX_CLICK_LIGHT, TEX_DEVICE, TEX_DRAG_LIGHT, TEX_FINGER, TEX_LEFT_HAND,
		TEX_POINTING_ARROW, TEX_RIDER, TEX_RIDER_CROUCH, TEX_TEXT_BALLOON, TEX_TILT_ARROW,
	])


static func get_definition(tutorial_type: int) -> Dictionary:
	if TUTORIAL_DEFS.has(tutorial_type):
		return TUTORIAL_DEFS[tutorial_type] as Dictionary
	return DEFAULT_FALLBACK_DEF


static func _lookup_text(key: String, fallback: String = "") -> String:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		var gs: Node = (ml as SceneTree).root.get_node_or_null("GameState")
		if gs != null:
			var texts_var: Variant = gs.get("texts")
			if texts_var is Dictionary:
				var texts_dict: Dictionary = texts_var as Dictionary
				if texts_dict.has(key):
					var val: String = str(texts_dict[key]).strip_edges()
					if val != "":
						return val
	return fallback


static func get_resolved_lines(tutorial_type: int, fallback_msg: String = "") -> Array[String]:
	var lines: Array[String] = []
	if not TUTORIAL_DEFS.has(tutorial_type):
		var clean_fb: String = fallback_msg.strip_edges()
		if clean_fb != "":
			for part: String in clean_fb.split("\n"):
				var trimmed: String = part.strip_edges()
				if trimmed != "":
					lines.append(trimmed)
			if not lines.is_empty():
				return lines
		lines.append("Pull off tricks to charge Extreme Power!")
		return lines

	var def: Dictionary = TUTORIAL_DEFS[tutorial_type] as Dictionary
	var keys: Array = def.get("text_keys", [])
	var fallbacks: Array = def.get("fallback_lines", [])

	for i: int in range(keys.size()):
		var k: String = str(keys[i])
		var fb: String = str(fallbacks[i]) if i < fallbacks.size() else ""
		var resolved: String = _lookup_text(k, fb)
		# Special authentic pair for Type 15 ReleaseGrabTutorial ("Release the button" + "before landing")
		if tutorial_type == 15 and k == "tut_Release_the_button":
			var before_txt: String = _lookup_text("tut_before_landing", "before landing")
			if before_txt != "" and not (before_txt in resolved):
				resolved = "%s %s" % [resolved, before_txt]
		if resolved != "":
			lines.append(resolved)

	if lines.is_empty() and fallback_msg.strip_edges() != "":
		lines.append(fallback_msg.strip_edges())
	return lines


static func get_summary_message(tutorial_type: int, fallback_msg: String = "") -> String:
	var def: Dictionary = get_definition(tutorial_type)
	var lines: Array[String] = get_resolved_lines(tutorial_type, fallback_msg)
	var body: String = " ".join(lines.slice(0, 2))
	var pc_key: String = str(def.get("pc_key", ""))
	if pc_key != "":
		return "%s  [%s]" % [body, pc_key]
	return body
