$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path $PSScriptRoot -Parent
$android = "$root/android/app/src/main"
$ios = "$root/ios/VoltRun"
function Assert-VoltRun($ok,[string]$message) {
    if (!$ok) { throw $message }
}
function Read-VoltRunText($path) { Get-Content -LiteralPath $path -Encoding UTF8 -Raw }
function Test-VoltRunIcon($path,$pixels) {
    $bytes = [IO.File]::ReadAllBytes($path)
    Assert-VoltRun ($bytes.Length -gt 100 -and [BitConverter]::ToString($bytes,0,8) -eq '89-50-4E-47-0D-0A-1A-0A') "PNG $path"
    foreach ($offset in 16,20) {
        $size = [Net.IPAddress]::NetworkToHostOrder([BitConverter]::ToInt32($bytes,$offset))
        Assert-VoltRun ($size -eq $pixels) "Dimension $path"
    }
    Assert-VoltRun ($bytes[24] -eq 8 -and $bytes[25] -eq 2) "Expected RGB8 $path"
}
$tags = @('en','zh-Hans','zh-Hant','es','de','fr','ja','ko','pt-BR','it')
$folders = @('','-zh-rCN','-zh-rTW','-es','-de','-fr','-ja','-ko','-pt-rBR','-it')
$html = Read-VoltRunText "$root/privacy/voltrun/index.html"
$storeURL = 'https://256btc.com/privacy/voltrun/?lang='
$sku = 'com.laura.voltrun.pro_unlock'
$native = "$android/java/com/laura/voltrun"
$keys = @()
$runtime = Read-VoltRunText "$native/Strings.kt"
foreach ($i in 0..9) {
    $tag = $tags[$i]
    $lproj = Read-VoltRunText "$ios/$tag.lproj/Localizable.strings"
    $xml = [xml](Read-VoltRunText "$android/res/values$($folders[$i])/strings.xml")
    $iosStrings = @{}
    $matchesIOS = [regex]::Matches($lproj,'(?m)^"([a-z_]+)" = "([^"\r\n]+)";\r?$')
    Assert-VoltRun ($matchesIOS.Count -eq @($lproj.Trim() -split '\n').Count) "$tag malformed iOS resource"
    foreach ($m in $matchesIOS) { $iosStrings.Add($m.Groups[1].Value,$m.Groups[2].Value) }
    $seen = @{}
    foreach ($node in $xml.resources.string) {
        $k = $node.name
        $seen.Add($k,$true)
        Assert-VoltRun ($iosStrings[$k] -ceq $node.InnerText -and $node.InnerText.Trim().Length -gt 0) "$tag mismatch $k"
        Assert-VoltRun ($runtime.Contains(('"{0}" to R.string.{0}' -f $k))) "Missing Android binding for $k"
    }
    if (!$i) { $keys = @($iosStrings.Keys); Assert-VoltRun ($keys.Count -ge 77) 'Incomplete English catalog' }
    Assert-VoltRun (!(Compare-Object $keys @($iosStrings.Keys) -CaseSensitive)) "$tag iOS parity"
    Assert-VoltRun (!(Compare-Object $keys @($seen.Keys) -CaseSensitive)) "$tag Android parity"
    Assert-VoltRun ($html.Contains(('<option value="{0}">' -f $tag)) -and $html.Contains(('<article lang="{0}"' -f $tag))) "Privacy $tag"
}
Write-Output "PASS L10N | 10/10 languages | $($keys.Count) keys each | iOS and Android values match"
Assert-VoltRun ($html.Contains('Data Not Collected') -and $html.Contains("get('lang')") -and $html.Contains("addEventListener('change'") -and $html -notmatch '<(script|link|img)[^>]+(src|href)=') 'Privacy page'
Assert-VoltRun (([regex]::Matches($html,'<p>')).Count -eq 30) 'Missing privacy sections'
[xml]$privacy = Read-VoltRunText "$ios/PrivacyInfo.xcprivacy"
Assert-VoltRun ($privacy.OuterXml -match 'NSPrivacyTracking</key><false\s*/>' -and $privacy.OuterXml -match 'NSPrivacyCollectedDataTypes</key><array\s*/>') 'Privacy manifest'
Write-Output 'PASS privacy | 10/10 policies | query and switcher | Data Not Collected'
[xml]$manifest = Read-VoltRunText "$android/AndroidManifest.xml"
$nodes = $manifest.SelectNodes('//*[starts-with(local-name(),"uses-permission") or local-name()="permission"]')
Assert-VoltRun ($nodes.Count -eq 1 -and $nodes[0].GetAttribute('name','http://schemas.android.com/apk/res/android') -ceq 'com.android.vending.BILLING') 'Unexpected Android permission'
[xml]$overlay = Read-VoltRunText "$android/../permissions.xml"
foreach ($node in $overlay.manifest.ChildNodes) {
    Assert-VoltRun ($node.GetAttribute('node','http://schemas.android.com/tools') -eq 'remove') 'Permission overlay must only remove'
}
Write-Output 'PASS manifest | com.android.vending.BILLING only | removal-only overlay'
foreach ($store in @("$native/Store.kt","$ios/Store.swift")) {
    $src = Read-VoltRunText $store
    Assert-VoltRun ($src.Contains($storeURL) -and $src.Contains($sku)) "SKU or privacy URL $store"
}
$files = @(Get-ChildItem $ios,$android -File -Recurse -Include *.swift,*.kt,*.strings,*.xml)
$files += Get-Item "$root/android/app/build.gradle.kts"
foreach ($file in $files) {
    $src = Read-VoltRunText $file.FullName
    $src = $src -replace '(?i)ZERO ADS',''
    Assert-VoltRun ($src -notmatch '(?i)\b(ads?|admob|ad_id|subscriptions?|subscribe|subs|GADMobileAds|AdView|MobileAds|autoRenewable|nonRenewable)\b|play-services-ads|googlemobileads|ca-app-pub-') "Advertising or recurring product in $file"
    foreach ($m in [regex]::Matches($src,'com\.laura\.voltrun\.[a-z_]+')) {
        Assert-VoltRun ($m.Value -ceq $sku) "Unexpected product $($m.Value)"
    }
}
Assert-VoltRun ((Read-VoltRunText "$native/Store.kt").Contains('ProductType.INAPP') -and (Read-VoltRunText "$ios/Store.swift").Contains('.nonConsumable')) 'Purchase type'
Write-Output 'PASS commerce | one lifetime SKU | 0 ad or recurring product matches'
$set = "$ios/Assets.xcassets/AppIcon.appiconset"
$meta = Read-VoltRunText "$set/Contents.json" | ConvertFrom-Json
$icon = "$set/$($meta.images[0].filename)"
Test-VoltRunIcon $icon 1024
Assert-VoltRun ((Get-FileHash $icon).Hash -eq 'B0E4089BA43DB18E95317F97A9D22C3A09E9930B1C52610E9426E55FA6C7BD90') 'Master icon differs'
$density = @{mdpi=48;hdpi=72;xhdpi=96;xxhdpi=144;xxxhdpi=192}
foreach ($key in $density.Keys) {
    foreach ($name in 'ic_launcher','ic_launcher_round') {
        Test-VoltRunIcon "$android/res/mipmap-$key/$name.png" $density[$key]
    }
}
Write-Output 'PASS icons | verified 1024 RGB master | 10/10 Android launchers'

$gradle = Read-VoltRunText "$root/android/app/build.gradle.kts"
foreach ($line in @('compileSdk = 36','targetSdk = 36','minSdk = 26','versionCode = 1','versionName = "1.0.0"','applicationId = "com.laura.voltrun"','version "8.9.2"','version "2.1.20"','billing:8.0.0')) {
    Assert-VoltRun ($gradle.Contains($line)) "Gradle configuration $line"
}
$wrapper = Read-VoltRunText "$root/android/gradle/wrapper/gradle-wrapper.properties"
Assert-VoltRun ($wrapper.Contains('gradle-8.11.1-bin.zip') -and (Test-Path "$root/android/gradle/wrapper/gradle-wrapper.jar")) 'Gradle wrapper'
$workflows = "$root/.github/workflows"
if (!(Test-Path -LiteralPath $workflows -PathType Container)) {
    $workflows = "$root/../../.github/workflows"
}
$testflight = Read-VoltRunText "$workflows/voltrun-testflight.yml"
$ci = Read-VoltRunText "$workflows/voltrun-ci.yml"
foreach ($workflow in $ci,$testflight) {
    Assert-VoltRun ($workflow.Contains('app/voltrun') -and $workflow.Contains('apps/voltrun/') -and !$workflow.Contains('pooldose')) 'Workflow paths'
}
Assert-VoltRun ($ci.Contains('ANDROID_KEYSTORE_BASE64') -and $ci.Contains('VoltRun-Android-Release-AAB') -and $ci.Contains('android-36')) 'Android signing or target'
Assert-VoltRun ($testflight.Contains('ASC_API_KEY_P8') -and $testflight.Contains('noobclaw/laura') -and $testflight.Contains('CODE_SIGN_STYLE=Automatic')) 'TestFlight signing'
foreach ($source in @("$native/Export.kt","$ios/Export.swift")) {
    Assert-VoltRun ((Read-VoltRunText $source).Contains('Made with VoltRun')) "PDF attribution $source"
}
Write-Output 'PASS configuration | Android 36/36/26 | Gradle 8.11.1 | monorepo CI and TestFlight | PDF attribution'
