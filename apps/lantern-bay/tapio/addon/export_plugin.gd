@tool
extends EditorExportPlugin

const TAP_VERSION := "4.10.1"

func _get_name() -> String:
	return "LanternTapio"

func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid

func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray(["lantern_tapio/bin/lantern-tapio-release.aar"])

func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray([
		"com.taptap.sdk:tap-core:" + TAP_VERSION,
		"com.taptap.android.payment:iap:" + TAP_VERSION,
		"com.taptap.android.payment:base:" + TAP_VERSION,
		"com.taptap.android.payment:stripe:" + TAP_VERSION,
		"com.taptap.android.payment:braintree:" + TAP_VERSION,
		"com.taptap.android.payment:alipay:" + TAP_VERSION,
		"androidx.core:core:1.13.1",
		"androidx.collection:collection:1.4.0",
	])
