extends RefCounted
## Public, client-facing account configuration. Every value defaults to empty,
## so an unconfigured build stays in offline mode with the exact release
## Continue fallback. Only the Supabase project URL, the publishable/anon key,
## the gateway path and the allowlisted return-to-app URI belong here. The
## Google client secret, the service_role key and the database password stay
## server-side and are refused if they are ever injected.
##
## Sources, lowest to highest precedence:
## 1. ProjectSettings `havenline/account/<key>` (staged-build injection only;
##    never committed with real values).
## 2. `res://account/account_public.cfg` section `[account]` (git-ignored,
##    written by the build job from its environment).
## 3. Environment variables `HAVENLINE_<KEY>` in debug builds only, for local
##    headless runs.
## 4. Explicit overrides passed by a test.

const Http := preload("res://account/account_http.gd")
const SETTING_PREFIX := "havenline/account/"
const INJECTED_FILE := "res://account/account_public.cfg"
const DEFAULT_GATEWAY_PATH := "/functions/v1/w1-account-gateway"
const KEYS := ["supabase_url", "anon_key", "gateway_path", "redirect_uri", "google_client_id", "google_link_enabled", "bind_state_in_redirect"]

var supabase_url := ""
var anon_key := ""
var gateway_path := DEFAULT_GATEWAY_PATH
var redirect_uri := ""
## Informational only: Supabase-hosted OAuth keeps the Google client in the
## Supabase Auth provider. A client ID is not a secret, but it is not needed
## by the hosted PKCE flow and is never required here.
var google_client_id := ""
var google_link_enabled := false
## OAuth `state` binding, ON by default. The local transaction nonce rides in
## the return-to-app URI as `state`, and a callback is accepted only when it
## returns that same nonce. Because the nonce is appended as a query, the
## Supabase Redirect URLs entry must also cover `<redirect_uri>?state=*`
## (or `<redirect_uri>**`) before Google linking is enabled.
## Explicit opt-out for backwards compatibility only: set
## `bind_state_in_redirect=false` when the allowlist cannot carry the query.
## With the opt-out, callbacks are not checked against the nonce.
var bind_state_in_redirect := true
var refused := ""

static func load_config(overrides := {}) -> RefCounted:
	var config = new()
	var values := {}
	for key: String in KEYS:
		var setting := SETTING_PREFIX + key
		if ProjectSettings.has_setting(setting): values[key] = ProjectSettings.get_setting(setting)
	if FileAccess.file_exists(INJECTED_FILE):
		var file := ConfigFile.new()
		if file.load(INJECTED_FILE) == OK:
			for key: String in KEYS:
				if file.has_section_key("account", key): values[key] = file.get_value("account", key)
	if OS.is_debug_build():
		for key: String in KEYS:
			var name := "HAVENLINE_" + key.to_upper()
			if OS.has_environment(name): values[key] = OS.get_environment(name)
	for key in overrides: values[key] = overrides[key]
	config.apply(values)
	return config

func apply(values: Dictionary) -> void:
	supabase_url = String(values.get("supabase_url", "")).strip_edges().trim_suffix("/")
	anon_key = String(values.get("anon_key", "")).strip_edges()
	var path := String(values.get("gateway_path", DEFAULT_GATEWAY_PATH)).strip_edges()
	gateway_path = path if path.begins_with("/") else DEFAULT_GATEWAY_PATH
	redirect_uri = String(values.get("redirect_uri", "")).strip_edges()
	google_client_id = String(values.get("google_client_id", "")).strip_edges()
	google_link_enabled = _truthy(values.get("google_link_enabled", false))
	bind_state_in_redirect = _truthy(values.get("bind_state_in_redirect", true))
	refused = ""
	if is_secret_key(anon_key):
		# A server credential must never ship. Drop it and stay offline.
		anon_key = ""
		refused = "secret_key_refused"
	if not supabase_url.is_empty() and not _allowed_url(supabase_url):
		supabase_url = ""
		refused = "insecure_url_refused"
	if not redirect_uri.is_empty() and not valid_redirect(redirect_uri):
		redirect_uri = ""
		if refused.is_empty(): refused = "invalid_redirect_refused"

static func _truthy(value: Variant) -> bool:
	if value is bool: return value
	return String(value).strip_edges().to_lower() in ["1", "true", "yes", "on"]

## Rejects sb_secret_ keys and legacy JWT keys whose role is service_role.
static func is_secret_key(key: String) -> bool:
	if key.begins_with("sb_secret_"): return true
	var parts := key.split(".")
	if parts.size() != 3: return false
	var payload := parts[1].replace("-", "+").replace("_", "/")
	while payload.length() % 4 != 0: payload += "="
	var decoded: Variant = Http.parse_json(Marshalls.base64_to_utf8(payload))
	return decoded is Dictionary and String(decoded.get("role", "")) != "anon"

static func _allowed_url(url: String) -> bool:
	if url.begins_with("https://") and url.length() > 8: return true
	# Plain HTTP only for a loopback stub in a debug build.
	return OS.is_debug_build() and (url.begins_with("http://127.0.0.1:") or url.begins_with("http://localhost:"))

## The return-to-app URI is a custom scheme or an https App Link with an
## explicit host and path, never a wildcard.
static func valid_redirect(uri: String) -> bool:
	if uri.contains("*") or uri.contains("#") or uri.contains("?"): return false
	var at := uri.find("://")
	if at <= 0: return false
	var scheme := uri.substr(0, at)
	var rest := uri.substr(at + 3)
	var slash := rest.find("/")
	if slash <= 0 or slash == rest.length() - 1: return false
	var scheme_ok := RegEx.create_from_string("^[a-z][a-z0-9+.-]*$").search(scheme) != null
	return scheme_ok and scheme not in ["http", "javascript", "data", "file"]

func is_configured() -> bool:
	return not supabase_url.is_empty() and not anon_key.is_empty()

func can_link() -> bool:
	return is_configured() and google_link_enabled and not redirect_uri.is_empty()

func auth_url(path: String) -> String:
	return supabase_url + "/auth/v1" + path

func gateway_url() -> String:
	return supabase_url + gateway_path

func redirect_parts() -> Dictionary:
	var at := redirect_uri.find("://")
	if at <= 0: return {}
	var rest := redirect_uri.substr(at + 3)
	var slash := rest.find("/")
	return {"scheme": redirect_uri.substr(0, at), "host": rest.substr(0, slash), "path": rest.substr(slash)}

## Safe for logs: no key material, only whether each value is present.
func describe() -> Dictionary:
	return {"configured": is_configured(), "can_link": can_link(), "url_set": not supabase_url.is_empty(),
		"key_set": not anon_key.is_empty(), "redirect_set": not redirect_uri.is_empty(), "refused": refused}
