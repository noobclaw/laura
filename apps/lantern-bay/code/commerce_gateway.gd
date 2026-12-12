extends RefCounted

# Stable UI boundary. On iOS the StoreKit 2 plugin (singleton IOSInAppPurchase, hrk4649 0.1.2) does billing;
# in the taptap.io Android build the TapTapIAP plugin (tapio/plugin) answers the same request()/response contract;
# everywhere else (desktop, web, tests) nothing is purchasable and nothing is ever charged or granted.
signal products_loaded(products: Array)
signal purchase_succeeded(product_id: String, transaction: Dictionary)
signal purchase_failed(product_id: String, reason: String)
signal purchase_cancelled(product_id: String)
signal purchase_pending(product_id: String)
signal restored(result: Dictionary)

const NATIVE_NAME := "IOSInAppPurchase"
const TAPTAP_NAME := "TapTapIAP"
# Written by the taptap.io CI build only (git-ignored): {"clientId": ..., "clientToken": ...}.
const TAPTAP_CONFIG := "res://data/tapio.json"

var settings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/store.json"))
var catalog_requested: bool = false
var native: Object = null
var prices: Dictionary = {}  # store product id -> StoreKit displayPrice (already localized)
var catalog_error: String = ""

var play: RefCounted
var taptap: bool = false  # TapTap Payments: the game must finish each order after delivering it

func _init() -> void:
	if Engine.has_singleton(NATIVE_NAME): attach_native(Engine.get_singleton(NATIVE_NAME))
	elif Engine.has_singleton("GodotGooglePlayBilling"):
		var play_url := "https://play.google.com/store/apps/details?id=com.laura.lanternbay"
		settings["share_url"] = play_url
		settings["review_url"] = play_url
		play = preload("res://code/play_billing.gd").new(Engine.get_singleton("GodotGooglePlayBilling"))
		attach_native(play)
	elif Engine.has_singleton(TAPTAP_NAME) and FileAccess.file_exists(TAPTAP_CONFIG):
		var config: Variant = JSON.parse_string(FileAccess.get_file_as_string(TAPTAP_CONFIG))
		if config is Dictionary:
			var adapter: Object = Engine.get_singleton(TAPTAP_NAME)
			adapter.call("request", "init", {"clientId": str(config.get("clientId", "")), "clientToken": str(config.get("clientToken", ""))})
			taptap = true
			attach_native(adapter)

# Tests inject a fake with the same request()/response contract.
func attach_native(adapter: Object) -> void:
	if adapter == null or not bool(settings.get("payments_enabled", false)): return
	native = adapter
	if not native.is_connected("response", _on_native_response):
		native.connect("response", _on_native_response)
	# Approved "Ask to Buy" purchases and purchases left unfinished by a crash arrive here.
	native.call("request", "startUpdateTask", {})
	native.call("request", "proceedUnfinishedTransactions", {})

func _store_id(product: Dictionary) -> String:
	return str(product.get("platform_ids", {}).get("android" if taptap else "ios", ""))

func _product_for_store_id(store_id: String) -> Dictionary:
	for product in settings.products:
		if _store_id(product) == store_id: return product
	return {}

func _sellable(product: Dictionary) -> bool:
	return bool(product.get("content_ready", false)) and not _store_id(product).is_empty()

func catalog() -> Array:
	var products: Array = settings.products.duplicate(true)
	for product in products:
		var price: String = str(prices.get(_store_id(product), "")) if native != null and _sellable(product) else ""
		product["available"] = not price.is_empty()
		product["localized_price"] = price
	return products

func load_products() -> void:
	catalog_requested = true
	if native == null:
		call_deferred("_emit_catalog")
		return
	var ids: Array = []
	for product in settings.products:
		if _sellable(product): ids.append(_store_id(product))
	native.call("request", "products", {"productIDs": ids})

func _emit_catalog() -> void:
	products_loaded.emit(catalog())

func purchase(product_id: String) -> Dictionary:
	var product: Dictionary = {}
	for item in settings.products:
		if item.id == product_id: product = item
	var status: String = "unknown_product" if product.is_empty() else "not_configured"
	if not product.is_empty() and native != null:
		status = "started" if prices.has(_store_id(product)) and _sellable(product) else "unavailable"
	if status == "started":
		native.call("request", "purchase", {"productID": _store_id(product)})
	else:
		call_deferred("_emit_failure", product_id, status)
	# Entitlements are never returned synchronously: delivery only follows a verified StoreKit transaction.
	return {"status": status, "product_id": product_id, "entitlements": []}

func _emit_failure(product_id: String, reason: String) -> void:
	purchase_failed.emit(product_id, reason)

func restore_purchases() -> Dictionary:
	if native == null:
		var result: Dictionary = {"status": "not_configured", "entitlements": []}
		call_deferred("_emit_restore", result)
		return result
	native.call("request", "appStoreSync", {})
	native.call("request", "purchasedProducts", {})
	return {"status": "started", "entitlements": []}

func _emit_restore(result: Dictionary) -> void:
	restored.emit(result)

static func transaction_id(data: Dictionary) -> String:
	for key in ["transactionID", "transactionId", "id"]:
		if data.has(key) and not str(data[key]).is_empty(): return str(data[key])
	var parsed: Variant = JSON.parse_string(str(data.get("json", "")))
	if parsed is Dictionary:
		for key in ["transactionId", "id"]:
			if parsed.has(key): return str(parsed[key]).replace(".0", "") if parsed[key] is float else str(parsed[key])
	return ""

func _on_native_response(name: String, data: Dictionary) -> void:
	match name:
		"products":
			if str(data.get("result", "")) == "success":
				catalog_error = ""
				for item in data.get("products", []):
					if item is Dictionary and not str(item.get("displayPrice", "")).is_empty():
						prices[str(item.get("id", ""))] = str(item.displayPrice)
			else:
				catalog_error = str(data.get("error", "unknown"))
			products_loaded.emit(catalog())
		"purchase":
			var product: Dictionary = _product_for_store_id(str(data.get("productID", "")))
			var product_id: String = str(product.get("id", data.get("productID", "")))
			match str(data.get("result", "")):
				"success":
					if product.is_empty():
						purchase_failed.emit(product_id, "unknown_product")
					else:
						purchase_succeeded.emit(product_id, {"transaction_id": transaction_id(data), "product_type": str(data.get("productType", ""))})
						# TapTap refunds orders that are not finished within 3 days. The reward is saved inside the
						# purchase_succeeded handler (signals run synchronously), so finishing here comes after delivery.
						if taptap and native != null:
							native.call("request", "finish", {"transactionID": transaction_id(data), "purchaseToken": str(data.get("purchaseToken", ""))})
				"userCancelled": purchase_cancelled.emit(product_id)
				"pending": purchase_pending.emit(product_id)
				"revoked": pass  # tips are consumed decorations; a refund does not take a lantern back
				_: purchase_failed.emit(product_id, str(data.get("error", data.get("result", "unknown"))))
		"purchasedProducts":
			var owned: Array = []
			for store_id in data.get("productIDs", []):
				var product: Dictionary = _product_for_store_id(str(store_id))
				if not product.is_empty() and str(product.get("type", "")) == "non_consumable": owned.append(str(product.id))
			restored.emit({"status": "success", "entitlements": owned})
