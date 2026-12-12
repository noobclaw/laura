extends RefCounted

signal response(name: String, data: Dictionary)

var store: Object
var ids := PackedStringArray()
var options := {}
var buying := ""
var restoring := false

func _init(plugin: Object) -> void:
	store = plugin
	store.initPlugin()
	store.connected.connect(_connected)
	store.query_product_details_response.connect(_products)
	store.on_purchase_updated.connect(_orders)
	store.query_purchases_response.connect(_owned)
	store.disconnected.connect(func(): options.clear())
	store.consume_purchase_response.connect(func(result: Dictionary):
		if int(result.response_code) != 0: push_warning("Play will retry unfinished purchases on the next sync."))

func request(action: String, data: Dictionary) -> void:
	match action:
		"startUpdateTask":
			store.startConnection()
		"products":
			ids = PackedStringArray(data.productIDs)
			if store.isReady(): store.queryProductDetails(ids, "inapp")
			elif store.getConnectionState() == 0: store.startConnection()
		"purchase":
			buying = str(data.productID)
			if not store.isReady() or not options.has(buying):
				_failure(-1)
				return
			var result: Dictionary = store.purchase(buying, str(options[buying]), "", false)
			if int(result.response_code) != 0: _failure(int(result.response_code))
		"purchasedProducts":
			restoring = true
			if store.isReady(): store.queryPurchases("inapp", false)
			elif store.getConnectionState() == 0: store.startConnection()

func _connected() -> void:
	if not ids.is_empty(): store.queryProductDetails(ids, "inapp")
	store.queryPurchases("inapp", false)

func _products(result: Dictionary) -> void:
	var products := []
	options.clear()
	for item in result.get("product_details", []):
		var offers: Variant = item.get("one_time_purchase_offer_details_list")
		if offers == null: continue
		for offer in offers:
			if offer.get("offer_id") != null: continue
			var id := str(item.product_id)
			options[id] = str(offer.purchase_option_id)
			products.append({"id":id, "displayPrice":str(offer.formatted_price)})
			break
	response.emit("products", {"result":"success" if int(result.response_code)==0 else "error", "products":products})

func _failure(code: int) -> void:
	response.emit("purchase", {"productID":buying,"result":"userCancelled" if code==1 else "failed"})
	buying = ""

func _owned(result: Dictionary) -> void:
	_orders(result)
	if restoring:
		restoring = false
		response.emit("purchasedProducts", {"productIDs":[]})

func _orders(result: Dictionary) -> void:
	if int(result.response_code) != 0:
		if not buying.is_empty(): _failure(int(result.response_code))
		return
	for order in result.get("purchases", []):
		for id in order.product_ids:
			if not id in ids: continue
			var token := str(order.purchase_token)
			if token.is_empty(): continue
			match int(order.purchase_state):
				1: response.emit("purchase", {"productID":id, "transactionID":token, "result":"success", "productType":"consumable"})
				2: response.emit("purchase", {"productID":id, "result":"pending"})
			if buying == id: buying = ""

func finish(token: String) -> void:
	store.consumePurchase(token)
