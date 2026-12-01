extends RefCounted
## Checks a fake purchase signature against a key generated at runtime.
## That key is not a Play key, a keystore, or an API credential, and it is
## never written into the repository.

var secret := ""


static func signature_for(signing_key: String, product_id: String, token: String) -> String:
	# Named so this does not bind to Godot's global sign() (one numeric argument).
	return ("%s\n%s\n%s" % [signing_key, product_id, token]).sha256_text()


func verify(product_id: String, token: String, signature: String) -> bool:
	if secret.is_empty() or product_id.is_empty() or token.is_empty() or signature.is_empty():
		return false
	var expected := signature_for(secret, product_id, token)
	return signature.length() == expected.length() and signature == expected
