extends RefCounted
## Presentation metadata. Paid receipt identities remain stable across saves.
const PATH := "res://levels/data/world1_level_cards.json"
static var cards: Dictionary = {}

static func row(ordinal: int) -> Dictionary:
	if cards.is_empty():
		cards = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return cards.get(str(ordinal), {})

static func goal(ordinal: int) -> String:
	return row(ordinal).get("goal", "")

static func teaser(ordinal: int) -> String:
	return row(ordinal).get("teaser", {}).get("headline", "")

## Match a previously paid build step to its current display kit. The input
## receipt remains the authority for settlement ownership and exit checks.
static func display_id(ordinal: int, receipt: String) -> String:
	return row(ordinal).get("receipt_aliases", {}).get(receipt, receipt)
