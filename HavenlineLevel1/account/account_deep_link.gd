extends Node
## Collects the OAuth return-to-app URI on Android. The OAuth Gradle preset
## adds an exported activity-alias whose VIEW/BROWSABLE intent-filter matches
## only the configured scheme, host and path. GodotActivity keeps the newest
## intent, and HavenlineAuthLink.consume() hands over its data URI exactly
## once (then clears it), so a duplicate return is ignored. The URI is passed
## straight to the session and never printed.

const BRIDGE_FEATURE := "havenline_auth_bridge"
const BRIDGE_CLASS := "com.godot.game.HavenlineAuthLink"
const NODE_NAME := "HavenlineAccountDeepLink"

var session
var _bridge
var _activity

static func install(account_session) -> void:
	if not OS.has_feature(BRIDGE_FEATURE): return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root.has_node(NODE_NAME): return
	var watcher = new()
	watcher.name = NODE_NAME
	watcher.session = account_session
	tree.root.add_child.call_deferred(watcher)

func _ready() -> void:
	poll()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN]: poll()

func poll() -> void:
	var uri := _consume()
	if not uri.is_empty() and session != null: session.deliver_callback(uri)

func _consume() -> String:
	if session == null or not Engine.has_singleton("AndroidRuntime") or not Engine.has_singleton("JavaClassWrapper"): return ""
	var parts: Dictionary = session.config.redirect_parts()
	if parts.is_empty(): return ""
	if _bridge == null: _bridge = Engine.get_singleton("JavaClassWrapper").wrap(BRIDGE_CLASS)
	if _activity == null: _activity = Engine.get_singleton("AndroidRuntime").getActivity()
	if _bridge == null or _activity == null: return ""
	var uri: Variant = _bridge.consume(_activity, parts.scheme, parts.host, parts.path)
	return String(uri) if uri is String else ""
