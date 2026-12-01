extends SceneTree

# Claude 2026-11-30: StoreKit 2 tip purchases and the system review call, driven through a fake native
# singleton with the exact request()/response contract of hrk4649 godot_ios_plugin_iap 0.1.2.

const View = preload("res://code/bay_view.gd")
var checks: Array = []
var failures: int = 0

class FakeStore extends Object:
	signal response(name: String, data: Dictionary)
	var requests: Array = []
	func request(name: String, data: Dictionary) -> int:
		requests.append([name, data.duplicate(true)])
		return 0
	func names() -> Array:
		return requests.map(func(item): return item[0])

class FakeReview extends Object:
	var launched: int = 0
	func launch_review_flow() -> void:
		launched += 1

func check(label: String, passed: bool) -> void:
	checks.append({"name":label,"status":"passed" if passed else "failed"})
	if not passed: failures += 1

func _initialize() -> void:
	call_deferred("run_checks")

func settle() -> void:
	for i in 6: await process_frame

func labels(node: Node) -> Array:
	var texts: Array = []
	for item in node.find_children("*","Label",true,false): texts.append(item.text)
	return texts

func buy(store: FakeStore, store_id: String, transaction: String, result: String = "success") -> void:
	store.response.emit("purchase", {"request":"purchase","result":result,"productID":store_id,"productType":"Consumable","json":JSON.stringify({"transactionId":transaction,"productId":store_id})})

func run_checks() -> void:
	var path: String = "user://isolated-claude-iap.json"
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var store := FakeStore.new()
	var view = View.new()
	view.size = Vector2(720,1280)
	view.save_path = path
	view.auto_home = false
	view.profile.lesson_seen = true
	view.profile.language = "zh"
	view.profile.music = false
	view.profile.sound = false
	view.profile.motion = false
	view.commerce.attach_native(store)
	root.add_child(view)
	await settle()
	var tip_ids: Array = ["com.laura.lanternbay.tip.small","com.laura.lanternbay.tip.medium","com.laura.lanternbay.tip.large"]
	var product_request: Array = store.requests.filter(func(item): return item[0] == "products")
	check("iap-starts-transaction-listener-and-unfinished-pass", "startUpdateTask" in store.names() and "proceedUnfinishedTransactions" in store.names())
	check("iap-asks-only-for-ready-tips", product_request.size() == 1 and product_request[0][1].productIDs == tip_ids)
	check("iap-no-price-before-storekit-answers", view.commerce.catalog().all(func(item): return not item.available and item.localized_price == ""))

	view._shop()
	await settle()
	store.response.emit("products", {"request":"products","result":"success","products":[
		{"id":tip_ids[0],"displayPrice":"US$0.99","type":"Consumable"},
		{"id":tip_ids[1],"displayPrice":"US$2.99","type":"Consumable"},
		{"id":tip_ids[2],"displayPrice":"US$4.99","type":"Consumable"},
		{"id":"com.laura.lanternbay.theme.garden","displayPrice":"US$1.99","type":"NonConsumable"}]})
	await settle()
	var catalog: Dictionary = {}
	for item in view.commerce.catalog(): catalog[item.id] = item
	check("iap-uses-storekit-localized-price", catalog.tip_small.available and catalog.tip_small.localized_price == "US$0.99" and catalog.tip_large.localized_price == "US$4.99")
	check("iap-unfinished-theme-stays-unsellable-even-if-store-has-it", not catalog.garden_theme.available and catalog.garden_theme.localized_price == "")
	check("iap-shop-reopens-with-price-buttons", view.screen_mode == "shop" and view.modal.controls.has("purchase") and view.modal.controls.purchase.text == "US$0.99" and view.modal.controls.has("purchase_tip_large") and view.modal.controls.purchase_tip_large.text == "US$4.99")
	check("iap-shop-header-drops-no-charge-line-when-live", view.s("shop_tip_note") in labels(view.modal) and not view.s("r4_shop_beta") in labels(view.modal))

	view.modal.controls.purchase.pressed.emit()
	await settle()
	check("iap-buy-button-requests-storekit-purchase", store.requests.back()[0] == "purchase" and store.requests.back()[1].productID == tip_ids[0])
	check("iap-shows-waiting-not-success", view.modal.restore_label.text == view.s("shop_purchase_waiting") and view.profile.tips.is_empty())

	buy(store, tip_ids[0], "2000000111")
	await settle()
	check("iap-success-delivers-one-lantern", view.profile.tips.get("tip_lantern",0) == 1 and "2000000111" in view.profile.receipts)
	check("iap-success-thanks-in-shop", view.modal.restore_label.text == view.s("shop_thanks_tip_lantern"))
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check("iap-delivery-saved-with-receipt", saved.preferences.tips.tip_lantern == 1 and "2000000111" in saved.preferences.receipts)

	buy(store, tip_ids[0], "2000000111")
	await settle()
	check("iap-same-transaction-twice-grants-once", view.profile.tips.tip_lantern == 1)
	buy(store, tip_ids[2], "2000000222")
	buy(store, tip_ids[0], "2000000333")
	await settle()
	check("iap-each-new-transaction-grants", view.profile.tips.tip_lantern == 2 and view.profile.tips.get("tip_sailboat",0) == 1)

	var before: Dictionary = view.profile.tips.duplicate()
	for outcome in [["userCancelled","shop_purchase_cancelled"],["pending","shop_purchase_pending"],["error","shop_purchase_failed"],["unverified","shop_purchase_failed"]]:
		buy(store, tip_ids[1], "", outcome[0])
		await settle()
		check("iap-%s-message-and-no-grant" % outcome[0], view.modal.restore_label.text == view.s(outcome[1]) and view.profile.tips == before)
	buy(store, "com.example.other", "2000000444")
	await settle()
	check("iap-unknown-store-product-grants-nothing", view.profile.tips == before and not "2000000444" in view.profile.receipts)

	view.modal.controls.restore.pressed.emit()
	await settle()
	check("iap-restore-syncs-then-asks-entitlements", store.names().slice(-2) == ["appStoreSync","purchasedProducts"])
	store.response.emit("purchasedProducts", {"request":"purchasedProducts","result":"success","productIDs":[]})
	await settle()
	check("iap-restore-explains-tips-need-none", view.modal.restore_label.text == view.s("shop_restore_nothing"))

	view.profile.tips = {"tip_lantern":"lots","tip_seagull":-1,"bogus":4,"tip_sailboat":2.0}
	view.profile.receipts = [12, "", "ok-1", "x".repeat(80)]
	view._clean_profile()
	check("iap-damaged-tip-save-cleaned", view.profile.tips == {"tip_sailboat":2} and view.profile.receipts == ["ok-1"])
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/strings.json"))
	var complete: bool = true
	for language in words:
		for key in ["shop_tip_note","shop_purchase_waiting","shop_purchase_failed","shop_purchase_cancelled","shop_purchase_pending","shop_thanks_tip_lantern","shop_thanks_tip_seagull","shop_thanks_tip_sailboat","shop_restore_nothing","shop_restore_done"]:
			complete = complete and not str(words[language].get(key,"")).is_empty()
	check("iap-messages-in-all-ten-languages", complete and words.size() == 10)

	# System review: asks Apple's sheet at most per policy; never draws its own stars.
	var review := FakeReview.new()
	Engine.register_singleton("InappReviewPlugin", review)
	view.review_policy.first_seen = view._now() - 2 * 86400
	view.profile.best = {"0":100,"1":100,"2":100}
	view.logic.outcome = 1
	view._harbor()
	await settle()
	check("review-asks-system-sheet-after-third-first-win", review.launched == 1 and view.review_policy.requests == 1)
	view._harbor()
	await settle()
	check("review-not-again-within-30-days", review.launched == 1)
	Engine.unregister_singleton("InappReviewPlugin")
	review.free()

	view.queue_free()
	await settle()
	store.free()
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var report: Dictionary = {"version":"0.4.3+claude-iap","date":"2026-11-30","checks":checks,"count":checks.size(),"failures":failures,"scope":"StoreKit 2 tips through a fake IOSInAppPurchase; review via fake InappReviewPlugin; isolated save. Real sandbox purchase not run here."}
	var output := FileAccess.open("res://qa/results/claude-iap-report.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures}))
	quit(1 if failures else 0)
