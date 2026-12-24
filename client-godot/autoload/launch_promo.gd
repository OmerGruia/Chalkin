extends RefCounted
class_name LaunchPromo
## Pure helpers for the launch promotion "buy 1 pack, get 1 free" (plan 04).
##
## The window is [start, start + DURATION_DAYS) in UTC. A single-pack purchase
## earns one free pick when its StoreKit `originalPurchaseDate` falls inside
## the window; the device clock is only used to decide whether to advertise.
##
## IMPORTANT: set LAUNCH_PROMO_START_UTC to the release day ("YYYY-MM-DD")
## before submitting. Empty means OFF in every exported app, including Debug
## builds on a device, and ON only when run from the Godot editor binary
## (there, every purchase counts, and the "Ends" date is 30 days from today).

const LAUNCH_PROMO_START_UTC := "2027-01-01"
const DURATION_DAYS := 30
const DAY_SEC := 86400
const PURCHASE_GRACE_SEC := 2 * DAY_SEC

const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


## Unix seconds of 00:00:00 UTC on `date_str` ("YYYY-MM-DD"), or -1.
static func parse_start_utc(date_str: String) -> int:
	var s := date_str.strip_edges()
	var parts := s.split("-")
	if s.length() != 10 or parts.size() != 3 or parts[0].length() != 4 or parts[1].length() != 2 or parts[2].length() != 2:
		return -1
	for part in parts:
		for ch in part:
			if ch < "0" or ch > "9":
				return -1
	var y := int(parts[0])
	var mo := int(parts[1])
	var d := int(parts[2])
	var leap := (y % 4 == 0 and y % 100 != 0) or y % 400 == 0
	var month_days := [31, 29 if leap else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	if y < 2000 or mo < 1 or mo > 12 or d < 1 or d > int(month_days[mo - 1]):
		return -1
	return int(Time.get_unix_time_from_datetime_dict({"year": y, "month": mo, "day": d, "hour": 0, "minute": 0, "second": 0}))


## {"start": int, "end": int (exclusive), "debug": bool}, or {} when the
## promotion is off. `now` only matters for the editor window's end date.
static func window(start_str: String, is_editor: bool, now: int) -> Dictionary:
	if start_str.strip_edges().is_empty():
		if not is_editor:
			return {}
		var today := now - posmod(now, DAY_SEC)
		return {"start": 0, "end": today + DURATION_DAYS * DAY_SEC, "debug": true}
	var start := parse_start_utc(start_str)
	if start < 0:
		return {}
	return {"start": start, "end": start + DURATION_DAYS * DAY_SEC, "debug": false}


static func contains(win: Dictionary, t: int) -> bool:
	if win.is_empty() or t <= 0:
		return false
	return t >= int(win.get("start", 0)) and t < int(win.get("end", 0))


## True if a purchase dated `t` by StoreKit earns a pick. The grace period covers
## purchases that were advertised in time but dated later: a slow payment sheet,
## Ask to Buy approved the next day, or a device clock that runs behind.
static func purchase_counts(win: Dictionary, t: int) -> bool:
	if win.is_empty() or t <= 0:
		return false
	return t >= int(win.get("start", 0)) and t < int(win.get("end", 0)) + PURCHASE_GRACE_SEC


## Advertising stops at the last local midnight that falls inside the window, so
## the advertised last day is always a full day wherever the player is.
static func advertise_end(win: Dictionary, bias_minutes: int) -> int:
	if win.is_empty():
		return 0
	var local_end := int(win.get("end", 0)) + bias_minutes * 60
	return local_end - posmod(local_end, DAY_SEC) - bias_minutes * 60


## "Ends Jan 30": the last full local day of the offer.
## `bias_minutes` is the local offset from UTC (Time.get_time_zone_from_system).
static func end_label(win: Dictionary, bias_minutes: int) -> String:
	if win.is_empty():
		return ""
	var last := advertise_end(win, bias_minutes) + bias_minutes * 60 - 1
	var d := Time.get_datetime_dict_from_unix_time(last)
	return "Ends %s %d" % [MONTHS[clampi(int(d["month"]) - 1, 0, 11)], int(d["day"])]
