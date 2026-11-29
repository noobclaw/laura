extends SceneTree
const Gateway=preload("res://code/commerce_gateway.gd")
var checks: Array=[]
var failures: int=0
func check(label: String, value: bool) -> void:
	checks.append({"name":label,"status":"passed" if value else "failed"})
	if not value:failures+=1
func _initialize() -> void:call_deferred("run_checks")
func run_checks() -> void:
	var gateway=Gateway.new()
	var catalog: Array=gateway.catalog()
	var tips: Array=catalog.filter(func(item):return item.role=="tip")
	check("three-tip-slots-and-two-future-products",catalog.size()==5 and tips.size()==3)
	var ids: Array=[]
	for item in catalog:
		if item.platform_ids.ios not in ids: ids.append(item.platform_ids.ios)
	check("all-apple-product-ids-unique",ids.size()==5)
	check("no-active-payment-or-price-in-test-build",not gateway.settings.payments_enabled and catalog.all(func(item):return not item.available and item.localized_price==""))
	var loaded: Array=[]
	gateway.products_loaded.connect(func(items):loaded.append(items))
	gateway.load_products()
	for i in 3:await process_frame
	check("catalog-load-callback-arrives",loaded.size()==1 and loaded[0].size()==5 and gateway.catalog_requested)
	var errors: Array=[]
	var successes: Array=[]
	gateway.purchase_failed.connect(func(id,reason):errors.append([id,reason]))
	gateway.purchase_succeeded.connect(func(id,transaction):successes.append([id,transaction]))
	for tier in ["small","medium","large"]:
		var result: Dictionary=gateway.purchase("tip_"+tier)
		check("tip-"+tier+"-does-not-charge-or-grant",result.status=="not_configured" and result.entitlements.is_empty())
	gateway.purchase("unknown")
	for i in 3:await process_frame
	check("failed-callback-identifies-unknown-product",errors.size()==4 and errors.back()==["unknown","unknown_product"])
	check("no-fake-success-event",successes.is_empty())
	var restores: Array=[]
	gateway.restored.connect(func(result):restores.append(result))
	var restored: Dictionary=gateway.restore_purchases()
	for i in 3:await process_frame
	check("restore-interface-is-explicitly-unconfigured",restored.status=="not_configured" and restores.size()==1 and restores[0].entitlements.is_empty())
	check("unfinished-theme-and-chapter-not-sellable",catalog.filter(func(item):return item.role in ["theme","chapter"]).all(func(item):return not item.content_ready and not item.available))
	gateway.settings.payments_enabled=true
	check("config-toggle-alone-cannot-enable-charging",gateway.catalog().all(func(item):return not item.available and item.localized_price=="") and gateway.purchase("tip_small").entitlements.is_empty())
	var file:=FileAccess.open("res://qa/results/store-entry-report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"count":checks.size(),"failures":failures,"billing_adapter":"not_included_by_user_scope","sandbox_transactions":"not_run"},"  "))
	print(JSON.stringify({"count":checks.size(),"failures":failures}))
	quit(1 if failures else 0)
