extends Node
## Real-money purchases through Google Play, using Godot's official
## GodotGooglePlayBilling plugin (BillingClient). The plugin is not bundled yet:
## until it is installed (addons/GodotGooglePlayBilling, gradle build) and the
## game is installed from Google Play with these products set up in Play Console,
## available() stays false and the shop says so instead of charging anything.
##
## All four products are one-time, non-consumable unlocks: they are acknowledged,
## never consumed, and restored from query_purchases on every start.

signal owned(id: String)          # shop id: noads, super, heli, tank
signal note(text: String)         # short line for the player
signal prices_changed

## shop id -> Play Console product id and the price shown until Play answers
const PRODUCTS := {
	"noads": {"pid": "noads", "tl": "54,99 TL"},
	"super": {"pid": "unit_super", "tl": "149,99 TL"},
	"heli": {"pid": "unit_heli", "tl": "249,99 TL"},
	"tank": {"pid": "unit_tank", "tl": "399,49 TL"},
}

# BillingClient values, kept as numbers so this script parses without the plugin
const OK := 0
const USER_CANCELED := 1
const ITEM_ALREADY_OWNED := 7
const PURCHASED := 1
const PENDING := 2
const INAPP := 0

var client: Object = null
var ready_ok := false
var price := {}   # shop id -> price text from Play


func _ready() -> void:
	for k in PRODUCTS:
		price[k] = PRODUCTS[k]["tl"]
	if OS.get_name() != "Android":
		return
	var path := ""
	for c in ProjectSettings.get_global_class_list():
		if str(c.get("class", "")) == "BillingClient":
			path = str(c.get("path", ""))
	if path == "" or not ResourceLoader.exists(path):
		return
	var scr = load(path)
	if scr == null:
		return
	client = scr.new()
	if client is Node:
		add_child(client)
	client.connected.connect(_on_connected)
	client.disconnected.connect(func(): ready_ok = false)
	client.connect_error.connect(func(_c, _m): ready_ok = false)
	client.query_product_details_response.connect(_on_details)
	client.query_purchases_response.connect(_on_purchases)
	client.on_purchase_updated.connect(_on_purchases)
	client.acknowledge_purchase_response.connect(func(_r): pass)
	client.start_connection()


func available() -> bool:
	return client != null and ready_ok


func price_of(id: String) -> String:
	return str(price.get(id, ""))


func buy(id: String) -> void:
	if not (id in PRODUCTS):
		return
	if not available():
		note.emit("Gerçek parayla satın alma, oyun Google Play'den yüklenince açılacak.")
		return
	var r = client.purchase(str(PRODUCTS[id]["pid"]))
	if r is Dictionary and int(r.get("response_code", OK)) != OK:
		note.emit("Satın alma şu an başlatılamadı.")


func _id_of(pid: String) -> String:
	for k in PRODUCTS:
		if str(PRODUCTS[k]["pid"]) == pid:
			return k
	return ""


func _on_connected() -> void:
	ready_ok = true
	var ids := []
	for k in PRODUCTS:
		ids.append(PRODUCTS[k]["pid"])
	client.query_product_details(ids, INAPP)
	client.query_purchases(INAPP)


func _on_details(r: Dictionary) -> void:
	if int(r.get("response_code", -99)) != OK:
		return
	for d in r.get("product_details", []):
		if not (d is Dictionary):
			continue
		var k := _id_of(str(d.get("product_id", d.get("id", ""))))
		var off = d.get("one_time_purchase_offer_details", null)
		if k != "" and off is Dictionary and str(off.get("formatted_price", "")) != "":
			price[k] = str(off["formatted_price"])
	prices_changed.emit()


func _on_purchases(r: Dictionary) -> void:
	var code := int(r.get("response_code", -99))
	if code == USER_CANCELED:
		return
	if code != OK:
		if code == ITEM_ALREADY_OWNED:
			client.query_purchases(INAPP)
		else:
			note.emit("Satın alma tamamlanamadı.")
		return
	for p in r.get("purchases", []):
		if not (p is Dictionary):
			continue
		var st := int(p.get("purchase_state", 0))
		if st == PENDING:
			note.emit("Ödeme onay bekliyor. Onaylanınca birim açılacak.")
			continue
		if st != PURCHASED:
			continue
		for pid in p.get("product_ids", []):
			var k := _id_of(str(pid))
			if k != "":
				owned.emit(k)
		if not bool(p.get("is_acknowledged", false)):
			client.acknowledge_purchase(str(p.get("purchase_token", "")))
