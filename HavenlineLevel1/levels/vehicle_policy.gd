extends RefCounted

const UNLOCK_LEVEL := 27
const BILLS := {
	"snow_garage":{"wood":30,"stone":20,"planks":12,"blocks":8},
	"snow_truck":{"metal":32,"fuel":24,"rubber":24,"coal":12}
}

# Existing saves retain the receipt keys and amounts issued before Level 27
# is playable. The authored future policy above describes new purchases.
const GRANDFATHERED_LEDGER_BILLS := {
	"snow_garage":{"wood":18,"stone":12},
	"snow_truck":{"wood":24,"stone":16}
}
