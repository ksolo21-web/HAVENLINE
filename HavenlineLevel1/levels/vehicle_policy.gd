extends RefCounted

const UNLOCK_LEVEL := 27
const BILLS := {
	"snow_garage":{"wood":30,"stone":20,"planks":12,"blocks":8},
	"snow_truck":{"metal":32,"fuel":24,"rubber":24,"coal":12}
}

# Historic receipt denominations are decoded only when retiring locked vehicles.
const HISTORICAL_BILLS := {
	"snow_garage":{"wood":18,"stone":12},
	"snow_truck":{"wood":24,"stone":16}
}
