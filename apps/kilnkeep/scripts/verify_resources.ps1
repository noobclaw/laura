$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path $PSScriptRoot -Parent
$ios = Join-Path $root 'ios/KilnKeep'
$android = Join-Path $root 'android/app/src/main'
$policy = Get-Content "$root/privacy/kilnkeep/index.html" -Encoding UTF8 -Raw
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
    if ($left.Count -lt 96 -or $left.Count -ne $right.Count -or $left.Count -ne ($swift.Trim() -split '\r?\n').Count) { throw "Invalid resources for $tag" }
    if ($null -eq $reference) { $reference = @($left.Keys | Sort-Object) }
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
$map = Get-Content "$android/java/com/laura/kilnkeep/Strings.kt" -Raw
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
$billing = Get-Content "$android/java/com/laura/kilnkeep/Store.kt" -Raw -Encoding UTF8
$store = Get-Content "$ios/Store.swift" -Raw -Encoding UTF8
if (!$billing.Contains("ProductType.INAPP") -or !$billing.Contains("acknowledgePurchase") -or
    !$store.Contains(".nonConsumable") -or !$store.Contains("Transaction.currentEntitlements") -or !$store.Contains("AppStore.sync()")) {
    throw 'Missing store entitlement or product handling'
}
if ($hits) { throw "Unexpected recurring product text: $hits" }
foreach ($file in "$ios/Store.swift","$android/java/com/laura/kilnkeep/Store.kt") {
    if ((Get-Content $file -Raw) -cnotmatch '"com\.laura\.kilnkeep\.pro_unlock"') { throw "Missing product in $file" }
}
'PASS purchases: one Pro product ID on both platforms, 0 recurring product strings.'
if (!$billing.Contains('https://256btc.com/privacy/kilnkeep/?lang=') -or !$store.Contains('https://256btc.com/privacy/kilnkeep/?lang=')) {
    throw 'Missing locale-aware privacy URL'
}
if (!$policy.Contains('Data Not Collected') -or !$policy.Contains("get('lang')") -or !$policy.Contains('picker.onchange')) { throw 'Invalid policy' }
[xml]$privacy = Get-Content "$ios/PrivacyInfo.xcprivacy" -Raw
if (!$privacy.SelectSingleNode("//key[.='NSPrivacyCollectedDataTypes']/following-sibling::*[1][self::array and not(*)]")) { throw 'Invalid privacy manifest' }
'PASS privacy: 10/10 HTML translations, lang query, switcher and iOS privacy manifest.'
$master = "$ios/Assets.xcassets/AppIcon.appiconset/icon_1024.png"
if ((Get-FileHash $master).Hash -ne '26C1FEAFACE386B253B64FAF12E8A7BBD478D0DB66043C378391531C9FB0F39F') { throw 'Icon master changed' }
$iconHashes = @{
    mdpi="B5BA04EAEF68ECD0E2117B96450301FDC744117EAA21BB29BB14C66842B8CEA1"
    hdpi="7580B734508564362538FD2D95984B8B2C0C0570B8DEE4B758F35CDC682C6806"
    xhdpi="F0EB04E942A8193CF20C939260D0DCDCFCB676F57FF0844EE3B2C46DCF1D7B82"
    xxhdpi="ECACB167CF71A715C33A762C2DCDBA0BCD488ADE101F09C674B3592C5C7D7E5E"
    xxxhdpi="132737AC3403185114CEDF851C15C98DDD77020574012FCF458D7A9E6231A006"
}
foreach ($pair in @{mdpi=48;hdpi=72;xhdpi=96;xxhdpi=144;xxxhdpi=192}.GetEnumerator()) {
    foreach ($name in 'ic_launcher','ic_launcher_round') {
        $bytes = [IO.File]::ReadAllBytes("$android/res/mipmap-$($pair.Key)/$name.png")
        if ((Get-FileHash "$android/res/mipmap-$($pair.Key)/$name.png").Hash -ne $iconHashes[$pair.Key]) { throw "Incorrect icon $name" }
        if ($bytes[19] -ne $pair.Value -or $bytes[23] -ne $pair.Value -or ($bytes[16..18]+$bytes[20..22] | Measure-Object -Sum).Sum -ne 0) { throw "Wrong dimensions: $name" }
    }
}
'PASS icons: identical iOS master, 10/10 Android launcher sizes.'

$count = 0
foreach ($source in $files | Where-Object { $_.Extension -in '.kt','.swift' }) {
    $code = Get-Content $source.FullName -Encoding UTF8 -Raw
    foreach ($call in [regex]::Matches($code,'\b(?:t|notifyUser)\("(\w+)"')) {
        if ($reference -cnotcontains $call.Groups[1].Value) { throw "Unlocalized key $call" }
    }
    if ($source.Extension -ne '.kt') { continue }
    foreach ($padding in [regex]::Matches($code,'\.padding\((?<args>(?:[^()]|\((?<p>)|\)(?<-p>))*(?(p)(?!)))\)')) {
        $argsText = $padding.Groups['args'].Value
        if ($argsText -match '\b(horizontal|vertical)\s*=' -and $argsText -match '\b(top|bottom|start|end)\s*=') { throw "Mixed padding overload in $source" }
        $count++
    }
}
$build = Get-Content "$root/android/app/build.gradle.kts" -Raw
foreach ($required in 'compileSdk = 36','targetSdk = 36','minSdk = 26','versionCode = 1','versionName = "1.0.0"','applicationId = "com.laura.kilnkeep"','8.9.2','2.1.20','billing:8.0.0') {
    if (!$build.Contains($required)) { throw "Missing Android setting $required" }
}
if ((Get-FileHash "$root/android/gradle/wrapper/gradle-wrapper.jar").Hash -ne '2DB75C40782F5E8BA1FC278A5574BAB070ADCCB2D21CA5A6E5ED840888448046') { throw 'Bad Gradle wrapper' }
if ((Get-Content "$root/android/gradle/wrapper/gradle-wrapper.properties" -Raw) -notmatch 'gradle-8\.11\.1-bin') { throw 'Bad wrapper version' }
foreach ($name in 'dmsans','dmbold','fraunces','italic') {
    if ((Get-FileHash "$ios/Fonts/$name.ttf").Hash -ne (Get-FileHash "$android/res/font/$name.ttf").Hash) { throw "Font mismatch $name" }
}
$art = @(Get-ChildItem "$ios/Art" -Filter '*.png')
if ($art.Count -lt 26) { throw 'Missing studio art' }
foreach ($asset in $art) {
    if ((Get-FileHash $asset.FullName).Hash -ne (Get-FileHash "$android/res/drawable-nodpi/$($asset.Name)").Hash) { throw "Art mismatch $asset" }
}
"PASS native resources: $count Compose padding calls, SDK and wrapper pins, 4 fonts, $($art.Count) shared illustrations."
