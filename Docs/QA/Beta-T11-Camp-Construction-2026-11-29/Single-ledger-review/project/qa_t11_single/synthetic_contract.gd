extends RefCounted
## A single named experimental recipe. Not a price/catalogue or shipping flag.
const FIELD := "__qa_t11_single_ledger"
const CONTRACT := "havenline-t11-test-contract-v1"
const RECIPE := "qa_only_blue_roof_timber_assembly"
const TARGET := "qa_only_one_site"
const TRANSACTION := "qa_only_one_full_spend"
const ASSET_SHA := "78e8483453aabff0a2321a85bf27c00106268133cbc82642f993fb0259c17151"
const COST := {"wood":2,"stone":1}
const SITE := Vector3(-3.5,0,2.5)

static func expected_receipt() -> Dictionary:
	var canonical := [CONTRACT,1,RECIPE,TARGET,TRANSACTION,"completed",ASSET_SHA,[["wood",COST.wood],["stone",COST.stone]]]
	return {"contract":CONTRACT,"schema":1,"recipe":RECIPE,"target":TARGET,"transaction":TRANSACTION,
		"status":"completed","revision":1,"mesh_sha256":ASSET_SHA,"debits":COST.duplicate(),
		"fingerprint":JSON.stringify(canonical).sha256_text()}

static func valid_receipt(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var expected := expected_receipt()
	if value.size()!=expected.size() or not value.has_all(expected.keys()):
		return false
	for key: String in expected:
		if key == "debits":
			continue
		if value[key] != expected[key]:
			return false
	if not value.debits is Dictionary or value.debits.size()!=COST.size() or not value.debits.has_all(COST.keys()):
		return false
	for kind: String in COST:
		var qty: Variant = value.debits[kind]
		if not (qty is int or qty is float) or qty != COST[kind]:
			return false
	return true
