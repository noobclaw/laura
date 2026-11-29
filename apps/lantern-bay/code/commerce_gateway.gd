extends RefCounted

# Stable UI boundary. Native billing and verified delivery are implemented by the payment adapter.
signal products_loaded(products: Array)
signal purchase_succeeded(product_id: String, transaction: Dictionary)
signal purchase_failed(product_id: String, reason: String)
signal purchase_cancelled(product_id: String)
signal purchase_pending(product_id: String)
signal restored(result: Dictionary)

var settings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/store.json"))
var catalog_requested: bool = false

func catalog() -> Array:
	var products: Array = settings.products.duplicate(true)
	for product in products:
		product["available"] = false
		product["localized_price"] = ""
	return products

func load_products() -> void:
	catalog_requested = true
	call_deferred("_emit_catalog")

func _emit_catalog() -> void:
	products_loaded.emit(catalog())

func purchase(product_id: String) -> Dictionary:
	var known: bool = settings.products.any(func(product): return product.id == product_id)
	var status: String = "not_configured" if known else "unknown_product"
	call_deferred("_emit_failure",product_id,status)
	return {"status":status,"product_id":product_id,"entitlements":[]}

func _emit_failure(product_id: String, reason: String) -> void:
	purchase_failed.emit(product_id,reason)

func restore_purchases() -> Dictionary:
	var result: Dictionary = {"status":"not_configured", "entitlements":[]}
	call_deferred("_emit_restore",result)
	return result

func _emit_restore(result: Dictionary) -> void:
	restored.emit(result)
