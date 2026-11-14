extends Node
## Skill catalogue and unlock state.
## The playable prototype ships with every system online so the complete movement
## language can be tested immediately. The unlock API is retained for campaign
## content and the skill interface.

signal skill_unlocked(skill_id: String)

const DEFS := {
	"gear1": {
		"name": "GEAR 1 // CRUISE",
		"group": "GEAR SYSTEMS",
		"key": "SHIFT + SPAM L/R",
		"desc": "Mash either mouse button while holding SHIFT and W. A short sustained burst fills the drive meter into cruise.",
		"tier": 1,
	},
	"gear2": {
		"name": "GEAR 2 // SUPERSONIC",
		"group": "GEAR SYSTEMS",
		"key": "SHIFT + FASTER SPAM",
		"desc": "A higher sustained click rate pushes the six-speed drive into supersonic. Wider FOV, heavier distortion.",
		"tier": 2,
	},
	"gear3": {
		"name": "GEAR 3 // HYPER-DRIVE",
		"group": "GEAR SYSTEMS",
		"key": "SHIFT + RAPID SPAM",
		"desc": "The first hyper tier. Faster spam, longer acceleration, sharper wall consequences.",
		"tier": 3,
	},
	"gear4": {
		"name": "GEAR 4 // OVERDRIVE",
		"group": "GEAR SYSTEMS",
		"key": "SHIFT + HARD SPAM",
		"desc": "Overdrive demands a hard, steady mash. The drive meter climbs from yellow toward red.",
		"tier": 4,
	},
	"gear5": {
		"name": "GEAR 5 // REDLINE",
		"group": "GEAR SYSTEMS",
		"key": "SHIFT + REDLINE SPAM",
		"desc": "Redline pushes the six-speed box near its thermal ceiling. Steering stays camera-precise.",
		"tier": 5,
	},
	"gear6": {
		"name": "GEAR 6 // SINGULARITY",
		"group": "GEAR SYSTEMS",
		"key": "SHIFT + MAX SPAM",
		"desc": "The final gear. Only a sustained maximum-rate mash will fill the red meter and engage Singularity.",
		"tier": 6,
	},
	"slide_jump": {
		"name": "SKILL 01 // SLIDE JUMP",
		"group": "TIER ONE",
		"key": "C → SPACE",
		"desc": "Jumping out of a slide converts horizontal momentum into a directional launch without dropping gear.",
		"tier": 1,
	},
	"kinetic_shockwave": {
		"name": "SKILL 02 // KINETIC SHOCKWAVE",
		"group": "TIER ONE",
		"key": "S + SPACE",
		"desc": "Vent stored forward momentum as a radial blast that scatters enemies and drops you to base speed.",
		"tier": 1,
	},
	"rhythm_calibration": {
		"name": "SKILL 03 // RHYTHM CALIBRATION",
		"group": "TIER ONE",
		"key": "PASSIVE",
		"desc": "Lowers every gear's required spam rate by 15%, making the yellow-to-red meter easier to fill.",
		"tier": 1,
	},
	"grapple_pivot": {
		"name": "SKILL 04 // GRAPPLE PIVOT",
		"group": "TIER TWO",
		"key": "G",
		"desc": "Anchor to a wall ahead and whip around it at 90 degrees, preserving the overwhelming majority of speed.",
		"tier": 2,
	},
	"digital_decoys": {
		"name": "SKILL 05 // DIGITAL DECOYS",
		"group": "TIER TWO",
		"key": "PASSIVE",
		"desc": "Every gear shift leaves a ghost signature. Predictive weapons waste their lead on the phantom.",
		"tier": 2,
	},
	"flow_state": {
		"name": "SKILL 06 // FLOW STATE",
		"group": "TIER TWO",
		"key": "PASSIVE",
		"desc": "Skimming walls or enemies grants a small speed bonus and lets you hold momentum on the edge of control.",
		"tier": 2,
	},
	"phase_dash": {
		"name": "SKILL 07 // PHASE DASH",
		"group": "TIER THREE",
		"key": "E (GEAR 3)",
		"desc": "A short invulnerable phase through targets and hazards. Anything caught in the wake is shredded.",
		"tier": 3,
	},
	"sonic_barrier": {
		"name": "SKILL 08 // SONIC BARRIER",
		"group": "TIER THREE",
		"key": "PASSIVE (GEAR 3)",
		"desc": "Hyper-Drive emits a sonic pulse every second, deleting light projectiles before they reach you.",
		"tier": 3,
	},
	"kinetic_discharge": {
		"name": "SKILL 09 // KINETIC DISCHARGE",
		"group": "TIER THREE",
		"key": "DROP G3 → BASE",
		"desc": "Downshift all the way out of Hyper-Drive to fire the retained kinetic energy as a forward beam.",
		"tier": 3,
	},
	"overclock_sacrifice": {
		"name": "SKILL 10 // OVERCLOCK SACRIFICE",
		"group": "OVERCLOCK",
		"key": "F",
		"desc": "Force the drive one gear higher with no rhythm sequence. You enter a one-hit override state until you heal or return to base speed.",
		"tier": 3,
	},
	"shield_charge": {
		"name": "SHIELD CHARGE",
		"group": "DEFENSE",
		"key": "R",
		"desc": "Project a kinetic shield that shreds basic infection swarms and deletes incoming light projectiles while preserving speed.",
		"tier": 1,
	},
}

const ORDER := [
	"gear1", "gear2", "gear3", "gear4", "gear5", "gear6",
	"slide_jump", "kinetic_shockwave", "rhythm_calibration",
	"grapple_pivot", "digital_decoys", "flow_state",
	"phase_dash", "sonic_barrier", "kinetic_discharge",
	"overclock_sacrifice", "shield_charge",
]

var unlocked: Dictionary = {}


func _ready() -> void:
	unlock_all()


func unlock_all() -> void:
	for id in DEFS.keys():
		unlocked[id] = true


func reset_to_campaign_defaults() -> void:
	unlocked.clear()
	# Gear 1 is the only drive tier available at the beginning of a campaign run.
	for id in ["gear1", "slide_jump", "rhythm_calibration", "shield_charge"]:
		unlocked[id] = true


func is_unlocked(id: String) -> bool:
	return bool(unlocked.get(id, false))


func unlock(id: String) -> void:
	if not DEFS.has(id):
		return
	unlocked[id] = true
	skill_unlocked.emit(id)


func get_def(id: String) -> Dictionary:
	return DEFS.get(id, {})


func get_all_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in ORDER:
		if not DEFS.has(id):
			continue
		var entry: Dictionary = DEFS[id].duplicate(true)
		entry["id"] = id
		entry["unlocked"] = is_unlocked(id)
		out.append(entry)
	return out
