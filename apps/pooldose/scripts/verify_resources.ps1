$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path $PSScriptRoot -Parent
$ios = Join-Path $root 'ios/PoolDose'
$android = Join-Path $root 'android/app/src/main'
$policy = Get-Content "$root/privacy/pooldose/index.html" -Encoding UTF8 -Raw
$tags = 'en','zh-Hans','zh-Hant','es','de','fr','ja','ko','pt-BR','it'
$folders = 'values','values-zh-rCN','values-zh-rTW','values-es','values-de','values-fr','values-ja','values-ko','values-pt-rBR','values-it'
$reference = $null
for ($i=0; $i -lt $tags.Count; $i++) {
    $tag = $tags[$i]
    $swift = Get-Content "$ios/$tag.lproj/Localizable.strings" -Encoding UTF8 -Raw
    [xml]$xml = Get-Content "$android/res/$($folders[$i])/strings.xml" -Encoding UTF8 -Raw
    $left = @{}
    foreach ($pair in [regex]::Matches($swift,'(?m)^"(\w+)"\s*=\s*"([^"]+)";\s*$')) {
        $left.Add($pair.Groups[1].Value,$pair.Groups[2].Value)
    }
    $right = @{}
    foreach ($node in $xml.resources.string) {
        $right.Add($node.name,$node.InnerText)
    }
    if (!$left.Count -or $left.Count -ne $right.Count -or $left.Count -ne ($swift.Trim() -split '\r?\n').Count) { throw "Invalid resources for $tag" }
    if (!$reference) { $reference = @($left.Keys | Sort-Object) }
    if (Compare-Object $reference @($left.Keys | Sort-Object) -CaseSensitive) { throw "Mismatched keys for $tag" }
    foreach ($key in $reference) {
        if ($right.Keys -cnotcontains $key -or [string]::IsNullOrWhiteSpace($right[$key]) -or $left[$key] -cne $right[$key]) {
            throw "Missing or inconsistent $tag/$key"
        }
    }
    if (!$policy.Contains("<article lang=""$tag""") -or !$policy.Contains("<option value=""$tag""") -or !$policy.Contains("<h1>$($left['privacy'])</h1>")) {
        throw "Privacy language missing: $tag"
    }
}
$map = Get-Content "$android/java/com/laura/pooldose/Strings.kt" -Raw
foreach ($key in $reference) {
    if (!$map.Contains("""$key"" to R.string.$key")) { throw "Unmapped key: $key" }
}
"PASS localization: 10/10 languages, $($reference.Count) keys each, iOS/Android parity 100%."
[xml]$manifest = Get-Content "$android/AndroidManifest.xml" -Raw
$grants = $manifest.SelectNodes("//*[starts-with(local-name(),'uses-permission') or local-name()='permission']")
if ($grants.Count -ne 1 -or $grants[0].GetAttribute('name','http://schemas.android.com/apk/res/android') -cne 'com.android.vending.BILLING') {
    throw 'Unexpected manifest permissions'
}
[xml]$overlay = Get-Content "$android/../permissions.xml" -Raw
foreach ($n in $overlay.SelectNodes('/manifest/*')) {
    if ($n.GetAttribute('node','http://schemas.android.com/tools') -ne 'remove') { throw 'Overlay may only remove declarations' }
}
'PASS manifest: com.android.vending.BILLING only. Build overlays remove grants only.'
$files = Get-ChildItem -Path "$root/ios","$root/android/app/src","$root/privacy" -Recurse -File |
    Where-Object { $_.Extension -in '.kt','.swift','.xml','.strings','.html','.plist','.yml','.xcprivacy' }
$pattern = 'subscri'+'(be|ption)|ProductType\.SUBS\b|autoRenewable|nonRenewable'
$hits = $files | Select-String -Pattern $pattern -Encoding UTF8
if ($hits) { throw "Unexpected recurring product text: $hits" }
foreach ($file in "$ios/Store.swift","$android/java/com/laura/pooldose/Store.kt") {
    if ((Get-Content $file -Raw) -cnotmatch '"com\.laura\.pooldose\.pro_unlock"') { throw "Missing product in $file" }
}
'PASS purchases: one Pro product ID on both platforms, 0 recurring product strings.'
if (!$policy.Contains('Data Not Collected') -or !$policy.Contains("get('lang')") -or !$policy.Contains('picker.onchange')) { throw 'Invalid policy' }
[xml]$privacy = Get-Content "$ios/PrivacyInfo.xcprivacy" -Raw
if (!$privacy.SelectSingleNode("//key[.='NSPrivacyCollectedDataTypes']/following-sibling::*[1][self::array and not(*)]")) { throw 'Invalid privacy manifest' }
'PASS privacy: 10/10 HTML translations, lang query, switcher and iOS privacy manifest.'
$master = "$ios/Assets.xcassets/AppIcon.appiconset/icon_1024.png"
if ((Get-FileHash $master).Hash -ne 'DDD2BC5675E4D369B39A1D280DB68991C8C390175A01FC82F8F9D3301C67C0BE') { throw 'Icon master changed' }
foreach ($pair in @{mdpi=48;hdpi=72;xhdpi=96;xxhdpi=144;xxxhdpi=192}.GetEnumerator()) {
    foreach ($name in 'ic_launcher','ic_launcher_round') {
        $bytes = [IO.File]::ReadAllBytes("$android/res/mipmap-$($pair.Key)/$name.png")
        if ($bytes[19] -ne $pair.Value -or $bytes[23] -ne $pair.Value -or ($bytes[16..18]+$bytes[20..22] | Measure-Object -Sum).Sum -ne 0) { throw "Wrong dimensions: $name" }
    }
}
'PASS icons: identical iOS master, 10/10 Android launcher sizes.'
