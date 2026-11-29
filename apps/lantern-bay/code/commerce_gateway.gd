extends RefCounted

# Platform adapters belong here. This local build never grants purchase rights.
var settings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/store.json"))

func catalog() -> Array:
	var products: Array = settings.products.duplicate(true)
	for product in products:
		product["available"] = false
		product["localized_price"] = ""
	return products

func purchase(product_id: String) -> Dictionary:
	var known: bool = false
	for product in settings.products:
		if product.id == product_id: known = true
	return {"status":"not_configured" if known else "unknown_product", "product_id":product_id, "entitlements":[]}

func restore_purchases() -> Dictionary:
	return {"status":"not_configured", "entitlements":[]}
