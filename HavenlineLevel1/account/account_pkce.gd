extends RefCounted
## RFC 7636 PKCE helpers plus the return-to-app callback parser. Nothing here
## logs a verifier, code or callback query.

const UNRESERVED := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"

static func base64url(bytes: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").replace("=", "")

## 64 random bytes -> 86 base64url characters, inside RFC 7636's 43..128.
static func new_verifier() -> String:
	return base64url(Crypto.new().generate_random_bytes(64))

static func new_state() -> String:
	return base64url(Crypto.new().generate_random_bytes(24))

static func valid_verifier(verifier: String) -> bool:
	if verifier.length() < 43 or verifier.length() > 128: return false
	for character in verifier:
		if not UNRESERVED.contains(character): return false
	return true

static func challenge(verifier: String) -> String:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(verifier.to_ascii_buffer())
	return base64url(hashing.finish())

static func encode_query(fields: Dictionary) -> String:
	var parts := PackedStringArray()
	for key in fields: parts.append(String(key).uri_encode() + "=" + String(fields[key]).uri_encode())
	return "&".join(parts)

static func parse_params(text: String) -> Dictionary:
	var out := {}
	for pair in text.split("&", false):
		var at := pair.find("=")
		var key := pair if at < 0 else pair.substr(0, at)
		var value := "" if at < 0 else pair.substr(at + 1)
		key = key.replace("+", " ").uri_decode()
		if out.has(key): return {"_ambiguous": true}
		out[key] = value.replace("+", " ").uri_decode()
	return out

## Accepts a callback only on the exact configured route. Returns
## {"ok":false} for any other URI, otherwise the merged query and fragment
## parameters (Supabase may report errors in either).
static func parse_callback(uri: String, redirect_uri: String) -> Dictionary:
	if redirect_uri.is_empty() or not uri.begins_with(redirect_uri): return {"ok": false, "error": "wrong_route"}
	var tail := uri.substr(redirect_uri.length())
	if not tail.is_empty() and not tail.begins_with("?") and not tail.begins_with("#"):
		return {"ok": false, "error": "wrong_route"}
	var query := ""
	var fragment := ""
	var hash_at := tail.find("#")
	if hash_at >= 0:
		fragment = tail.substr(hash_at + 1)
		tail = tail.substr(0, hash_at)
	if tail.begins_with("?"): query = tail.substr(1)
	var params := parse_params(query)
	var extra := parse_params(fragment)
	if params.has("_ambiguous") or extra.has("_ambiguous"): return {"ok": false}
	for key in extra:
		if params.has(key): return {"ok": false}
		params[key] = extra[key]
	return {"ok": true, "params": params}
