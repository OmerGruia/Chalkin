extends Node

signal photo_picked(status: String, path_or_error: String)
## "ok" once the share sheet opens with the finished video, "error" otherwise.
signal video_share_result(status: String)
## "ok" when the share sheet saved or sent the picture, "cancel" when it was closed.
signal image_share_result(status: String)
signal photo_built(status: String, out_dir_or_error: String)
signal iap_products_loaded(prices: Dictionary)
signal iap_purchase_result(status: String, sku_or_error: String)
signal iap_restore_result(status: String, owned_skus: Array)
signal iap_entitlements_updated(owned_skus: Array, revoked_skus: Array)
## Emitted right before `iap_entitlements_updated` and `iap_restore_result`:
## StoreKit originalPurchaseDate per owned SKU (Unix seconds; family-shared
## transactions are left out). `initial` marks the snapshot sent at launch.
signal iap_entitlements_info(purchase_dates: Dictionary, initial: bool)
## Emitted right before `iap_purchase_result("ok", sku)` when StoreKit sent
## the transaction's originalPurchaseDate.
signal iap_purchase_date(sku: String, purchased_at: int)
## A purchase finished after this bridge stopped waiting for it (timeout).
signal iap_purchase_late(sku: String)
signal odr_pack_ready(pack_id: String, status: String, error: String)
signal odr_pack_progress(pack_id: String, fraction: float)
## A copy of the grant ledger from the Keychain / iCloud key-value store.
## `ledger` is an empty Dictionary when nothing is stored natively yet.
## `kvs_pending`: iCloud is signed in but has not delivered a value yet.
signal grant_ledger_received(ledger: Dictionary, reason: String, kvs_pending: bool)

const PHOTO_PICK_REQ_TMP := "user://exports/.photo_pick_request.tmp"
const PHOTO_PICK_REQ_PATH := "user://exports/.photo_pick_request"
const PHOTO_PICK_READY_PATH := "user://exports/.photo_pick_ready"
const PHOTO_BUILD_REQ_TMP := "user://exports/.photo_build_request.tmp"
const PHOTO_BUILD_REQ_PATH := "user://exports/.photo_build_request"
const PHOTO_BUILD_READY_PATH := "user://exports/.photo_build_ready"
const VIDEO_READY_PATH := "user://exports/.video_ready"
const VIDEO_TIMEOUT_MS := 60000
const IMAGE_SHARE_READY_PATH := "user://exports/.share_ready"
## Native writes this when iOS says another app plays sound, or Reduce Motion changes:
## two lines, "1" or "0" each.
const SYSTEM_STATE_PATH := "user://exports/.system_state"
const SYSTEM_STATE_CLAIMED_PATH := "user://exports/.system_state.claimed"
const SYSTEM_STATE_POLL_SEC := 0.4
const DISPLAY_REQ_TMP := "user://exports/.display_rate_request.tmp"
const DISPLAY_REQ_PATH := "user://exports/.display_rate_request"
const HAPTIC_REQ_TMP := "user://exports/.haptic_request.tmp"
const HAPTIC_REQ_PATH := "user://exports/.haptic_request"
const EDGE_DEFER_REQ_TMP := "user://exports/.edge_defer_request.tmp"
const EDGE_DEFER_REQ_PATH := "user://exports/.edge_defer_request"
const REVIEW_REQ_TMP := "user://exports/.review_request.tmp"
const REVIEW_REQ_PATH := "user://exports/.review_request"
const IAP_FETCH_REQ_TMP := "user://exports/.iap_fetch_request.tmp"
const IAP_FETCH_REQ_PATH := "user://exports/.iap_fetch_request"
const IAP_PRODUCTS_READY_PATH := "user://exports/.iap_products_ready"
const IAP_PURCHASE_REQ_TMP := "user://exports/.iap_purchase_request.tmp"
const IAP_PURCHASE_REQ_PATH := "user://exports/.iap_purchase_request"
const IAP_PURCHASE_READY_PATH := "user://exports/.iap_purchase_ready"
const IAP_RESTORE_REQ_TMP := "user://exports/.iap_restore_request.tmp"
const IAP_RESTORE_REQ_PATH := "user://exports/.iap_restore_request"
const IAP_RESTORE_READY_PATH := "user://exports/.iap_restore_ready"
const IAP_ENTITLEMENTS_UPDATE_PATH := "user://exports/.iap_entitlements_update"
## Claimed by rename before reading, so an update native writes between our
## read and delete is never lost (same pattern as the grant ledger).
const IAP_ENTITLEMENTS_CLAIMED_PATH := "user://exports/.iap_entitlements_update.claimed"
const ODR_REQ_TMP := "user://exports/.odr_request.tmp"
const ODR_REQ_PATH := "user://exports/.odr_request"
const ODR_PROGRESS_PATH := "user://exports/.odr_progress"
const ODR_READY_PATH := "user://exports/.odr_ready"
const GRANT_READ_REQ_TMP := "user://exports/.grant_ledger_read_request.tmp"
const GRANT_READ_REQ_PATH := "user://exports/.grant_ledger_read_request"
const GRANT_WRITE_REQ_TMP := "user://exports/.grant_ledger_write_request.tmp"
const GRANT_WRITE_REQ_PATH := "user://exports/.grant_ledger_write_request"
const GRANT_UPDATE_PATH := "user://exports/.grant_ledger_update"
## The update file is renamed here before reading, so a newer update written by
## native between our read and delete can never be lost.
const GRANT_UPDATE_CLAIMED_PATH := "user://exports/.grant_ledger_update.claimed"
const GRANT_READ_TIMEOUT_MS := 4000

const IPC_TIMEOUT_MS := 30000
const INTERACTIVE_IAP_TIMEOUT_MS := 180000
const PHOTO_PICK_TIMEOUT_MS := 600000
const PHOTO_BUILD_TIMEOUT_MS := 120000
const ODR_TIMEOUT_MS := 180000
const IAP_POLL_INTERVAL_SEC := 1.5
## Haptics that must never be replaced by a light tick in the one-slot request file.
const STRONG_HAPTICS := ["success", "canvas_complete", "region_complete", "wax_seal", "error", "medium"]
## A light tick this soon after a strong haptic is skipped: native may not have
## read the strong request yet, and the tick would overwrite it.
const STRONG_HAPTIC_GUARD_MS := 120

var _plugin: Object = null
var _waiting_for_photo_pick: bool = false
var _waiting_for_photo_build: bool = false
var _waiting_for_video: bool = false
var _waiting_for_image_share: bool = false
var _video_started_ms: int = 0
var _waiting_for_iap_products: bool = false
var _waiting_for_iap_purchase: bool = false
var _waiting_for_iap_restore: bool = false
var _waiting_for_odr: bool = false
var _odr_pack_id: String = ""
var _last_odr_progress: float = -1.0
var _photo_pick_started_ms: int = 0
var _photo_build_started_ms: int = 0
var _iap_products_started_ms: int = 0
var _iap_purchase_started_ms: int = 0
var _iap_restore_started_ms: int = 0
var _odr_started_ms: int = 0
var _iap_poll_accum: float = 0.0
var _exports_dir_ready: bool = false
var mock_photo_preview_path: String = ""
var last_iap_restore_error: String = ""
var _waiting_for_grant_read: bool = false
## The last purchase request timed out (or native was still busy with an
## older one): a result that shows up later is reported as `iap_purchase_late`.
var _iap_purchase_late_watch: bool = false
var _grant_read_started_ms: int = 0
var _last_strong_haptic_ms: int = -100000


func _ready() -> void:
	if Engine.has_singleton("ChalkinIOS"):
		_plugin = Engine.get_singleton("ChalkinIOS")


## 120 frames a second while the screen is in use, 60 while it rests (FramePacer decides).
func set_fast_display(fast: bool) -> void:
	if OS.get_name() == "iOS":
		_write_ipc_request(DISPLAY_REQ_TMP, DISPLAY_REQ_PATH, "1" if fast else "0")


var _system_state_in: float = 0.0
func _poll_system_state(delta: float) -> void:
	_system_state_in -= delta
	if _system_state_in > 0.0:
		return
	_system_state_in = SYSTEM_STATE_POLL_SEC
	if not FileAccess.file_exists(SYSTEM_STATE_PATH):
		return
	# Renamed before reading, so a newer state written meanwhile is never lost.
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(SYSTEM_STATE_PATH), ProjectSettings.globalize_path(SYSTEM_STATE_CLAIMED_PATH)) != OK:
		return
	var text := FileAccess.get_file_as_string(SYSTEM_STATE_CLAIMED_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SYSTEM_STATE_CLAIMED_PATH))
	apply_system_state(text)


func apply_system_state(text: String) -> void:
	var lines := text.split("\n")
	if lines.size() < 2:
		return
	AudioManager.set_other_audio(lines[0].strip_edges() == "1")
	GameState.follow_device_motion(lines[1].strip_edges() == "1")


func _process(delta: float) -> void:
	_poll_system_state(delta)
	var now_ms := Time.get_ticks_msec()
	if _waiting_for_photo_pick and FileAccess.file_exists(PHOTO_PICK_READY_PATH):
		var text: String = FileAccess.get_file_as_string(PHOTO_PICK_READY_PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PHOTO_PICK_READY_PATH))
		_waiting_for_photo_pick = false
		var lines := text.split("\n")
		var code := lines[0].strip_edges().to_upper() if lines.size() > 0 else "ERR"
		var payload := lines[1].strip_edges() if lines.size() > 1 else ""
		if code == "OK" and not payload.is_empty():
			photo_picked.emit("ok", payload)
		elif code == "CANCEL":
			photo_picked.emit("cancel", "")
		else:
			photo_picked.emit("error", payload if not payload.is_empty() else "Could not load photo.")
	elif _waiting_for_photo_pick and (now_ms - _photo_pick_started_ms) > PHOTO_PICK_TIMEOUT_MS:
		_waiting_for_photo_pick = false
		photo_picked.emit("error", "Photo picker timed out.")

	# No timeout: the sheet stays open for as long as the player likes.
	if _waiting_for_image_share and FileAccess.file_exists(IMAGE_SHARE_READY_PATH):
		var done := FileAccess.get_file_as_string(IMAGE_SHARE_READY_PATH).begins_with("OK")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(IMAGE_SHARE_READY_PATH))
		_waiting_for_image_share = false
		image_share_result.emit("ok" if done else "cancel")

	if _waiting_for_video:
		if FileAccess.file_exists(VIDEO_READY_PATH):
			var ok := FileAccess.get_file_as_string(VIDEO_READY_PATH).begins_with("OK")
			DirAccess.remove_absolute(ProjectSettings.globalize_path(VIDEO_READY_PATH))
			_waiting_for_video = false
			video_share_result.emit("ok" if ok else "error")
		elif now_ms - _video_started_ms > VIDEO_TIMEOUT_MS:
			_waiting_for_video = false
			video_share_result.emit("error")

	if _waiting_for_photo_build and FileAccess.file_exists(PHOTO_BUILD_READY_PATH):
		var text: String = FileAccess.get_file_as_string(PHOTO_BUILD_READY_PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PHOTO_BUILD_READY_PATH))
		_waiting_for_photo_build = false
		var lines := text.split("\n")
		var code := lines[0].strip_edges().to_upper() if lines.size() > 0 else "ERR"
		var payload := lines[1].strip_edges() if lines.size() > 1 else ""
		if code == "OK" and not payload.is_empty():
			photo_built.emit("ok", payload)
		else:
			photo_built.emit("error", payload if not payload.is_empty() else "Could not create custom painting.")
	elif _waiting_for_photo_build and (now_ms - _photo_build_started_ms) > PHOTO_BUILD_TIMEOUT_MS:
		_waiting_for_photo_build = false
		photo_built.emit("error", "Photo processing timed out.")

	if _waiting_for_iap_products and FileAccess.file_exists(IAP_PRODUCTS_READY_PATH):
		var text: String = FileAccess.get_file_as_string(IAP_PRODUCTS_READY_PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(IAP_PRODUCTS_READY_PATH))
		_waiting_for_iap_products = false
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) == TYPE_DICTIONARY:
			var prices: Variant = (parsed as Dictionary).get("prices", {})
			if typeof(prices) == TYPE_DICTIONARY:
				iap_products_loaded.emit(prices)
	elif _waiting_for_iap_products and (now_ms - _iap_products_started_ms) > IPC_TIMEOUT_MS:
		_waiting_for_iap_products = false

	if _waiting_for_iap_purchase and FileAccess.file_exists(IAP_PURCHASE_READY_PATH):
		var text: String = FileAccess.get_file_as_string(IAP_PURCHASE_READY_PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(IAP_PURCHASE_READY_PATH))
		_waiting_for_iap_purchase = false
		handle_iap_purchase_ready(text)
	elif _waiting_for_iap_purchase and (now_ms - _iap_purchase_started_ms) > INTERACTIVE_IAP_TIMEOUT_MS:
		_waiting_for_iap_purchase = false
		_iap_purchase_late_watch = true
		iap_purchase_result.emit("error", "Purchase request timed out.")
	elif _iap_purchase_late_watch and not _waiting_for_iap_purchase and FileAccess.file_exists(IAP_PURCHASE_READY_PATH):
		var late_text: String = FileAccess.get_file_as_string(IAP_PURCHASE_READY_PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(IAP_PURCHASE_READY_PATH))
		handle_iap_purchase_ready(late_text, true)

	if _waiting_for_iap_restore and FileAccess.file_exists(IAP_RESTORE_READY_PATH):
		var text: String = FileAccess.get_file_as_string(IAP_RESTORE_READY_PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(IAP_RESTORE_READY_PATH))
		_waiting_for_iap_restore = false
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) == TYPE_DICTIONARY:
			var d := parsed as Dictionary
			var status := str(d.get("status", "error"))
			var skus: Variant = d.get("skus", [])
			last_iap_restore_error = str(d.get("error", "")).strip_edges() if status == "error" else ""
			if status == "ok":
				iap_entitlements_info.emit(_parse_purchase_dates(d.get("purchases", {})), false)
			iap_restore_result.emit(status, skus if typeof(skus) == TYPE_ARRAY else [])
		else:
			last_iap_restore_error = "Invalid restore response."
			iap_restore_result.emit("error", [])
	elif _waiting_for_iap_restore and (now_ms - _iap_restore_started_ms) > INTERACTIVE_IAP_TIMEOUT_MS:
		_waiting_for_iap_restore = false
		last_iap_restore_error = "Restore request timed out."
		iap_restore_result.emit("error", [])

	if _waiting_for_odr and FileAccess.file_exists(ODR_PROGRESS_PATH):
		var ptext: String = FileAccess.get_file_as_string(ODR_PROGRESS_PATH).strip_edges()
		if not ptext.is_empty():
			var plines := ptext.split("\n")
			var raw_p := plines[0].strip_edges()
			if raw_p.is_valid_float():
				var frac := clampf(float(raw_p), 0.0, 1.0)
				if absf(frac - _last_odr_progress) > 0.002:
					_last_odr_progress = frac
					# A download that keeps moving is never timed out.
					_odr_started_ms = now_ms
					odr_pack_progress.emit(_odr_pack_id, frac)

	if _waiting_for_odr and FileAccess.file_exists(ODR_READY_PATH):
		var text: String = FileAccess.get_file_as_string(ODR_READY_PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ODR_READY_PATH))
		if FileAccess.file_exists(ODR_PROGRESS_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(ODR_PROGRESS_PATH))
		_waiting_for_odr = false
		_last_odr_progress = -1.0
		var lines := text.split("\n")
		var code := lines[0].strip_edges().to_upper() if lines.size() > 0 else "ERR"
		var pid := lines[1].strip_edges() if lines.size() > 1 else _odr_pack_id
		var err_msg := lines[2].strip_edges() if lines.size() > 2 else ""
		_odr_pack_id = ""
		if code == "OK":
			odr_pack_ready.emit(pid, "ok", "")
		else:
			odr_pack_ready.emit(pid, "error", err_msg if not err_msg.is_empty() else "Could not download pack.")
	elif _waiting_for_odr and (now_ms - _odr_started_ms) > ODR_TIMEOUT_MS:
		var timed_out_pack := _odr_pack_id
		_clear_odr_wait()
		odr_pack_ready.emit(timed_out_pack, "error", "Pack download timed out.")

	if OS.get_name() == "iOS":
		_iap_poll_accum += delta
		# The first ledger read gates the welcome gift, so poll it every frame.
		if _waiting_for_grant_read:
			_poll_grant_ledger_update()
			# Stop fast polling; a late reply is still picked up by the slow poll.
			if _waiting_for_grant_read and (now_ms - _grant_read_started_ms) > GRANT_READ_TIMEOUT_MS:
				_waiting_for_grant_read = false
		if _iap_poll_accum >= IAP_POLL_INTERVAL_SEC:
			_iap_poll_accum = 0.0
			_poll_grant_ledger_update()
			_poll_iap_entitlements_update()


func _poll_iap_entitlements_update() -> void:
	if not FileAccess.file_exists(IAP_ENTITLEMENTS_UPDATE_PATH):
		return
	var claimed := ProjectSettings.globalize_path(IAP_ENTITLEMENTS_CLAIMED_PATH)
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(IAP_ENTITLEMENTS_UPDATE_PATH), claimed) != OK:
		return
	var text: String = FileAccess.get_file_as_string(IAP_ENTITLEMENTS_CLAIMED_PATH)
	DirAccess.remove_absolute(claimed)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		handle_iap_entitlements_payload(parsed as Dictionary)


## Parses an `.iap_entitlements_update` payload:
## {"skus": [...], "revoked": [...]?, "purchases": {sku: unix}?, "initial": bool?}.
func handle_iap_entitlements_payload(d: Dictionary) -> void:
	var skus: Variant = d.get("skus", [])
	var revoked: Variant = d.get("revoked", [])
	if typeof(skus) != TYPE_ARRAY:
		return
	# A SKU that is still owned (e.g. the player's own purchase next to a
	# withdrawn Family Sharing copy) is never revoked.
	var revoked_out: Array = []
	if typeof(revoked) == TYPE_ARRAY:
		for raw in revoked:
			if not (skus as Array).has(raw) and not revoked_out.has(raw):
				revoked_out.append(raw)
	iap_entitlements_info.emit(_parse_purchase_dates(d.get("purchases", {})), d.get("initial", false) == true)
	iap_entitlements_updated.emit(skus, revoked_out)


static func _parse_purchase_dates(raw: Variant) -> Dictionary:
	var out := {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for k in (raw as Dictionary).keys():
		var v: Variant = (raw as Dictionary)[k]
		if typeof(k) == TYPE_STRING and (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT):
			var f := float(v)
			if is_finite(f) and f > 0.0 and f < 1.0e12:
				out[str(k)] = int(floor(f))
	return out


## Parses `.iap_purchase_ready`: "OK\n<sku>\n<originalPurchaseDate>?",
## "CANCEL", "PENDING", "BUSY" or "ERR\n<message>".
func handle_iap_purchase_ready(text: String, late: bool = false) -> void:
	var lines := text.split("\n")
	var code := lines[0].strip_edges().to_upper() if lines.size() > 0 else "ERR"
	var payload := lines[1].strip_edges() if lines.size() > 1 else ""
	var date_str := lines[2].strip_edges() if lines.size() > 2 else ""
	if late:
		# Only a real purchase matters once nobody is waiting; keep watching
		# after a BUSY answer, since the older purchase is still running.
		if code == "OK" and not payload.is_empty():
			_iap_purchase_late_watch = false
			if date_str.is_valid_int() and int(date_str) > 0:
				iap_purchase_date.emit(payload, int(date_str))
			iap_purchase_late.emit(payload)
		elif code != "BUSY":
			_iap_purchase_late_watch = false
		return
	if code == "OK" and not payload.is_empty():
		_iap_purchase_late_watch = false
		if date_str.is_valid_int() and int(date_str) > 0:
			iap_purchase_date.emit(payload, int(date_str))
		iap_purchase_result.emit("ok", payload)
	elif code == "CANCEL":
		iap_purchase_result.emit("cancel", "")
	elif code == "PENDING":
		iap_purchase_result.emit("pending", "")
	elif code == "BUSY":
		# Native is still finishing an older purchase that timed out here.
		_iap_purchase_late_watch = true
		iap_purchase_result.emit("error", "The App Store is still finishing your previous purchase. Please wait a moment and try again.")
	else:
		iap_purchase_result.emit("error", payload if not payload.is_empty() else "Purchase could not be completed.")


func _poll_grant_ledger_update() -> void:
	if not FileAccess.file_exists(GRANT_UPDATE_PATH):
		return
	var claimed := ProjectSettings.globalize_path(GRANT_UPDATE_CLAIMED_PATH)
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(GRANT_UPDATE_PATH), claimed) != OK:
		return
	var text: String = FileAccess.get_file_as_string(GRANT_UPDATE_CLAIMED_PATH)
	DirAccess.remove_absolute(claimed)
	handle_grant_ledger_update(text)


## Parses a `.grant_ledger_update` payload: {"ledger": {...} | null, "reason": "..."}.
## Corrupt payloads still count as a finished read with an empty ledger.
func handle_grant_ledger_update(text: String) -> void:
	_waiting_for_grant_read = false
	var parsed: Variant = JSON.parse_string(text)
	var ledger: Dictionary = {}
	var reason := "unknown"
	var kvs_pending := false
	if typeof(parsed) == TYPE_DICTIONARY:
		var d := parsed as Dictionary
		reason = str(d.get("reason", reason))
		kvs_pending = d.get("kvs_pending", false) == true
		var l: Variant = d.get("ledger", null)
		if typeof(l) == TYPE_DICTIONARY:
			ledger = l
	grant_ledger_received.emit(ledger, reason, kvs_pending)


func request_grant_ledger_read() -> void:
	if OS.get_name() != "iOS":
		return
	if FileAccess.file_exists(GRANT_UPDATE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GRANT_UPDATE_PATH))
	_waiting_for_grant_read = true
	_grant_read_started_ms = Time.get_ticks_msec()
	if not _write_ipc_request(GRANT_READ_REQ_TMP, GRANT_READ_REQ_PATH, "1"):
		_waiting_for_grant_read = false


## Sends the ledger to native, which merges it with the Keychain and iCloud
## copies, stores the result in both and answers with `.grant_ledger_update`.
func write_grant_ledger(ledger_json: String) -> void:
	if OS.get_name() != "iOS" or ledger_json.is_empty():
		return
	_write_ipc_request(GRANT_WRITE_REQ_TMP, GRANT_WRITE_REQ_PATH, ledger_json)


func is_ios_plugin_available() -> bool:
	return _plugin != null


func _write_ipc_request(tmp_path: String, dst_path: String, payload: String) -> bool:
	if not _exports_dir_ready:
		var exports_dir := ProjectSettings.globalize_path("user://exports")
		DirAccess.make_dir_recursive_absolute(exports_dir)
		_exports_dir_ready = true
	var req := FileAccess.open(tmp_path, FileAccess.WRITE)
	if req == null:
		return false
	req.store_string(payload)
	req.close()
	var err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path),
		ProjectSettings.globalize_path(dst_path)
	)
	return err == OK


func trigger_haptic(kind: String) -> void:
	if not GameState.haptics_enabled:
		return
	if _plugin != null and _plugin.has_method("triggerHaptic"):
		_plugin.call("triggerHaptic", kind)
		return
	if OS.get_name() != "iOS":
		return
	if not should_send_haptic(kind, Time.get_ticks_msec()):
		return
	_write_ipc_request(HAPTIC_REQ_TMP, HAPTIC_REQ_PATH, kind)


## The request file holds one haptic: a light tick right after a strong one
## (completion, error, seal) would replace it before native reads it.
func should_send_haptic(kind: String, now_ms: int) -> bool:
	if STRONG_HAPTICS.has(kind.to_lower()):
		_last_strong_haptic_ms = now_ms
		return true
	return now_ms - _last_strong_haptic_ms >= STRONG_HAPTIC_GUARD_MS


func set_edge_defer(enabled: bool) -> void:
	if OS.get_name() != "iOS":
		return
	_write_ipc_request(EDGE_DEFER_REQ_TMP, EDGE_DEFER_REQ_PATH, "1" if enabled else "0")


## The app's number in App Store Connect. Empty until the app has a listing.
const APP_STORE_ID := ""


## "Rate Chalkin": the App Store's own review page. Without a number yet, the small
## system window, which iOS may decide not to show.
func open_review_page() -> void:
	if APP_STORE_ID.is_empty():
		request_review()
	else:
		OS.shell_open("itms-apps://apps.apple.com/app/id%s?action=write-review" % APP_STORE_ID)


func request_review() -> void:
	if OS.get_name() != "iOS":
		return
	_write_ipc_request(REVIEW_REQ_TMP, REVIEW_REQ_PATH, "1")


func fetch_iap_products(skus: Array[String]) -> void:
	if OS.get_name() != "iOS" or skus.is_empty():
		return
	if FileAccess.file_exists(IAP_PRODUCTS_READY_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(IAP_PRODUCTS_READY_PATH))
	_waiting_for_iap_products = true
	_iap_products_started_ms = Time.get_ticks_msec()
	if not _write_ipc_request(IAP_FETCH_REQ_TMP, IAP_FETCH_REQ_PATH, JSON.stringify(skus)):
		_waiting_for_iap_products = false


func is_purchase_in_flight() -> bool:
	return _waiting_for_iap_purchase


func is_restore_in_flight() -> bool:
	return _waiting_for_iap_restore


func purchase_iap(sku: String) -> void:
	if sku.is_empty():
		iap_purchase_result.emit("error", "Missing product identifier.")
		return
	# An unreleased album has no App Store product yet, so a test install just unlocks it.
	if OS.get_name() != "iOS" or AlbumCatalog.is_upcoming(sku):
		iap_purchase_result.emit("ok", sku)
		return
	if _waiting_for_iap_purchase:
		return
	if FileAccess.file_exists(IAP_PURCHASE_READY_PATH):
		# A late result for a purchase that timed out is still a purchase.
		var stale: String = FileAccess.get_file_as_string(IAP_PURCHASE_READY_PATH)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(IAP_PURCHASE_READY_PATH))
		if _iap_purchase_late_watch:
			handle_iap_purchase_ready(stale, true)
	_waiting_for_iap_purchase = true
	_iap_purchase_started_ms = Time.get_ticks_msec()
	if not _write_ipc_request(IAP_PURCHASE_REQ_TMP, IAP_PURCHASE_REQ_PATH, sku):
		_waiting_for_iap_purchase = false
		iap_purchase_result.emit("error", "Failed to dispatch purchase request.")


func restore_iap() -> void:
	last_iap_restore_error = ""
	if OS.get_name() != "iOS":
		iap_restore_result.emit("ok", [])
		return
	if _waiting_for_iap_restore:
		return
	if FileAccess.file_exists(IAP_RESTORE_READY_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(IAP_RESTORE_READY_PATH))
	_waiting_for_iap_restore = true
	_iap_restore_started_ms = Time.get_ticks_msec()
	if not _write_ipc_request(IAP_RESTORE_REQ_TMP, IAP_RESTORE_REQ_PATH, "1"):
		_waiting_for_iap_restore = false
		last_iap_restore_error = "Failed to dispatch restore request."
		iap_restore_result.emit("error", [])


func request_odr_pack(pack_id: String) -> void:
	if pack_id.is_empty():
		call_deferred("emit_signal", "odr_pack_ready", "", "error", "Missing pack identifier.")
		return
	if OS.get_name() != "iOS":
		call_deferred("emit_signal", "odr_pack_ready", pack_id, "ok", "")
		return
	if _waiting_for_odr:
		return
	if FileAccess.file_exists(ODR_READY_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ODR_READY_PATH))
	if FileAccess.file_exists(ODR_PROGRESS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ODR_PROGRESS_PATH))
	var dest_dir := ProjectSettings.globalize_path(AssetCache.USER_PACKS_DIR)
	DirAccess.make_dir_recursive_absolute(dest_dir)
	_waiting_for_odr = true
	_last_odr_progress = -1.0
	_odr_pack_id = pack_id
	_odr_started_ms = Time.get_ticks_msec()
	var payload := "%s\n%s\n" % [pack_id, dest_dir]
	if not _write_ipc_request(ODR_REQ_TMP, ODR_REQ_PATH, payload):
		_waiting_for_odr = false
		_odr_pack_id = ""
		call_deferred("emit_signal", "odr_pack_ready", pack_id, "error", "Failed to dispatch pack download request.")


## Stops waiting for the current pack download and reports it as cancelled.
## Native keeps going; if it finishes, the pack simply shows up as downloaded.
func cancel_odr() -> void:
	if not _waiting_for_odr:
		return
	var pid := _odr_pack_id
	_clear_odr_wait()
	odr_pack_ready.emit(pid, "error", "cancelled")


func is_odr_in_flight() -> bool:
	return _waiting_for_odr


func _clear_odr_wait() -> void:
	_waiting_for_odr = false
	_last_odr_progress = -1.0
	_odr_pack_id = ""
	if FileAccess.file_exists(ODR_PROGRESS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ODR_PROGRESS_PATH))


func is_pencil_active() -> bool:
	if _plugin != null and _plugin.has_method("isPencilActive"):
		return bool(_plugin.call("isPencilActive"))
	return false


func export_timelapse_mp4(frames_dir: String, out_path: String, fps: int = 30) -> bool:
	if _plugin != null and _plugin.has_method("exportTimelapseMP4"):
		return bool(_plugin.call("exportTimelapseMP4", frames_dir, out_path, fps))
	return false


func share_timelapse_video(frames_user_dir: String, out_mp4_user_path: String, fps: int = 30, music_user_path: String = "") -> bool:
	if frames_user_dir.is_empty() or out_mp4_user_path.is_empty():
		return false
	if OS.get_name() != "iOS":
		video_share_result.emit.call_deferred("ok")
		return true
	var exports_dir := ProjectSettings.globalize_path("user://exports")
	DirAccess.make_dir_recursive_absolute(exports_dir)
	var abs_frames := ProjectSettings.globalize_path(frames_user_dir)
	var abs_out := ProjectSettings.globalize_path(out_mp4_user_path)
	if FileAccess.file_exists(VIDEO_READY_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(VIDEO_READY_PATH))
	var tmp_path := "user://exports/.video_request.tmp"
	var req := FileAccess.open(tmp_path, FileAccess.WRITE)
	if req == null:
		return false
	var abs_music := "" if music_user_path.is_empty() else ProjectSettings.globalize_path(music_user_path)
	req.store_string("%s\n%s\n%d\n%s\n" % [abs_frames, abs_out, clampi(fps, 6, 30), abs_music])
	req.close()
	var err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path),
		ProjectSettings.globalize_path("user://exports/.video_request")
	)
	_waiting_for_video = err == OK
	_video_started_ms = Time.get_ticks_msec()
	return err == OK


func share_image(user_path: String) -> bool:
	if user_path.is_empty() or not FileAccess.file_exists(user_path):
		return false
	if OS.get_name() != "iOS":
		image_share_result.emit.call_deferred("ok")
		return true
	var exports_dir := ProjectSettings.globalize_path("user://exports")
	DirAccess.make_dir_recursive_absolute(exports_dir)
	var abs_path := ProjectSettings.globalize_path(user_path)
	if FileAccess.file_exists(IMAGE_SHARE_READY_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(IMAGE_SHARE_READY_PATH))
	var tmp_path := "user://exports/.share_request.tmp"
	var req := FileAccess.open(tmp_path, FileAccess.WRITE)
	if req == null:
		return false
	req.store_string(abs_path)
	req.close()
	var err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(tmp_path),
		ProjectSettings.globalize_path("user://exports/.share_request")
	)
	_waiting_for_image_share = err == OK
	return err == OK


func request_photo_pick(source: String) -> bool:
	var mode := "camera" if source == "camera" else "library"
	if OS.get_name() != "iOS":
		if not mock_photo_preview_path.is_empty():
			call_deferred("emit_signal", "photo_picked", "ok", mock_photo_preview_path)
			return true
		call_deferred("emit_signal", "photo_picked", "error", "Photo import is only available on iPad/iOS.")
		return false

	if _waiting_for_photo_pick:
		return false
	var exports_dir := ProjectSettings.globalize_path("user://exports")
	DirAccess.make_dir_recursive_absolute(exports_dir)
	if FileAccess.file_exists(PHOTO_PICK_READY_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PHOTO_PICK_READY_PATH))
	_waiting_for_photo_pick = true
	_photo_pick_started_ms = Time.get_ticks_msec()
	var req := FileAccess.open(PHOTO_PICK_REQ_TMP, FileAccess.WRITE)
	if req == null:
		_waiting_for_photo_pick = false
		call_deferred("emit_signal", "photo_picked", "error", "Failed to write photo request.")
		return false
	req.store_string(mode)
	req.close()
	var err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(PHOTO_PICK_REQ_TMP),
		ProjectSettings.globalize_path(PHOTO_PICK_REQ_PATH)
	)
	if err != OK:
		_waiting_for_photo_pick = false
		call_deferred("emit_signal", "photo_picked", "error", "Failed to dispatch photo request.")
		return false
	return true


func request_photo_build(params: Dictionary) -> bool:
	if OS.get_name() != "iOS":
		if DisplayServer.get_name() == "headless":
			call_deferred("emit_signal", "photo_built", "ok", str(params.get("out_dir", "")))
		else:
			call_deferred("emit_signal", "photo_built", "error", "Custom photo segmentation is only available on iPad/iOS.")
		return true

	if _waiting_for_photo_build:
		return false
	var exports_dir := ProjectSettings.globalize_path("user://exports")
	DirAccess.make_dir_recursive_absolute(exports_dir)
	if FileAccess.file_exists(PHOTO_BUILD_READY_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PHOTO_BUILD_READY_PATH))
	_waiting_for_photo_build = true
	_photo_build_started_ms = Time.get_ticks_msec()
	var req := FileAccess.open(PHOTO_BUILD_REQ_TMP, FileAccess.WRITE)
	if req == null:
		_waiting_for_photo_build = false
		call_deferred("emit_signal", "photo_built", "error", "Failed to write photo build request.")
		return false
	req.store_string(JSON.stringify(params))
	req.close()
	var err := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(PHOTO_BUILD_REQ_TMP),
		ProjectSettings.globalize_path(PHOTO_BUILD_REQ_PATH)
	)
	if err != OK:
		_waiting_for_photo_build = false
		call_deferred("emit_signal", "photo_built", "error", "Failed to dispatch photo build request.")
		return false
	return true
