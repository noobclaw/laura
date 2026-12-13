$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path $PSScriptRoot -Parent
$ios = "$root/ios/SpeedCut"
$main = "$root/android/app/src/main"
$res = "$main/res"
$src = "$main/java/com/laura/speedcut"
function Read-SpeedCutText([string]$path) { Get-Content -LiteralPath $path -Raw -Encoding UTF8 }
function Assert-SpeedCut([bool]$ok, [string]$reason) { if (!$ok) { throw $reason } }
function Test-SpeedCutPng([string]$path,[int]$side) {
    $bytes = [IO.File]::ReadAllBytes($path)
    Assert-SpeedCut ([BitConverter]::ToString($bytes,0,8) -eq '89-50-4E-47-0D-0A-1A-0A') "Not PNG: $path"
    foreach ($offset in 16,20) {
        $size = $bytes[$offset+2]*256+$bytes[$offset+3]
        Assert-SpeedCut ($size -eq $side -and !$bytes[$offset] -and !$bytes[$offset+1]) "Bad dimensions: $path"
    }
    Assert-SpeedCut ($bytes[24] -eq 8 -and $bytes[25] -eq 2) "Expected RGB24: $path"
}
$tags = 'en','zh-Hans','zh-Hant','es','de','fr','ja','ko','pt-BR','it'
$folders = 'values','values-zh-rCN','values-zh-rTW','values-es','values-de','values-fr','values-ja','values-ko','values-pt-rBR','values-it'
$map = Read-SpeedCutText "$src/Strings.kt"
$ids = @([regex]::Matches($map,'"(\w+)" to R\.string\.\1,') | ForEach-Object { $_.Groups[1].Value })
Assert-SpeedCut ($ids.Count -ge 80 -and @($ids | Sort-Object -Unique).Count -eq $ids.Count) 'Incomplete string index'
$html = Read-SpeedCutText "$root/privacy/speedcut/index.html"
for ($i=0; $i -lt 10; $i++) {
    $lang = $tags[$i]
    $apple = Read-SpeedCutText "$ios/$lang.lproj/Localizable.strings"
    $rows = [regex]::Matches($apple,'(?m)^"(\w+)" = "((?:[^"\\]|\\.)*)";\r?$')
    $strings = @{}
    foreach ($row in $rows) { $strings.Add($row.Groups[1].Value, $row.Groups[2].Value.Replace('\"','"')) }
    [xml]$xml = Read-SpeedCutText "$res/$($folders[$i])/strings.xml"
    $android = @{}
    foreach ($entry in $xml.resources.string) { $android.Add($entry.name, $entry.InnerText.Replace('\"','"')) }
    Assert-SpeedCut ($strings.Count -eq $ids.Count -and $android.Count -eq $ids.Count) "Key count mismatch $lang"
    foreach ($id in $ids) {
        Assert-SpeedCut (![string]::IsNullOrWhiteSpace($strings[$id]) -and $android[$id] -ceq $strings[$id]) "Missing or different $lang/$id"
    }
    $article = [regex]::Match($html,'(?s)<article lang="'+$lang+'"[^>]*>(.+?)</article>')
    Assert-SpeedCut ($article.Success -and $article.Value.Contains("<h1>$($strings['privacy'])</h1>") -and
        [regex]::Matches($article.Value,'<p>[^<]+</p>').Count -eq 3 -and $html.Contains("<option value=""$lang"">")) "Policy missing $lang"
}
Assert-SpeedCut ($html.Contains('Data Not Collected') -and $html.Contains("get('lang')") -and
    $html.Contains("addEventListener('change'") -and $html -notmatch '(?i)<script[^>]*src=|<link |<iframe|fetch\(') 'Policy dependencies or switcher'
[xml]$privacy = Read-SpeedCutText "$ios/PrivacyInfo.xcprivacy"
Assert-SpeedCut ($null -ne $privacy.SelectSingleNode("//key[.='NSPrivacyTracking']/following-sibling::*[1][self::false]") -and
    $null -ne $privacy.SelectSingleNode("//key[.='NSPrivacyCollectedDataTypes']/following-sibling::*[1][self::array and not(*)]") -and
    $null -ne $privacy.SelectSingleNode("//dict[string='NSPrivacyAccessedAPICategoryUserDefaults']/array/string[.='CA92.1']")) 'PrivacyInfo must disclose UserDefaults and no tracking or collection'
[xml]$manifest = Read-SpeedCutText "$main/AndroidManifest.xml"
$grants = $manifest.SelectNodes("//*[contains(local-name(),'permission')]")
Assert-SpeedCut ($grants.Count -eq 1 -and $grants[0].LocalName -eq 'uses-permission' -and
    $grants[0].GetAttribute('name','http://schemas.android.com/apk/res/android') -ceq 'com.android.vending.BILLING') 'Unexpected permission'
[xml]$strip = Read-SpeedCutText "$main/../permissions.xml"
foreach ($node in $strip.manifest.ChildNodes) {
    Assert-SpeedCut ($node.GetAttribute('node','http://schemas.android.com/tools') -eq 'remove') 'Overlay must only remove declarations'
}
$required = 'com.laura.speedcut.pro_unlock','https://256btc.com/privacy/speedcut/?lang=','$14.99','Made with SpeedCut'
foreach ($dir in $ios,$src) {
    $code = (Get-ChildItem $dir -File | Where-Object Extension -in '.kt','.swift' | ForEach-Object { Read-SpeedCutText $_.FullName }) -join [Environment]::NewLine
    foreach ($token in $required) { Assert-SpeedCut ($code.Contains($token)) "Missing $token in $dir" }
    $products = [regex]::Matches($code,'com\.laura\.speedcut\.\w+')
    Assert-SpeedCut ($products.Count -eq 1 -and $products[0].Value -ceq $required[0]) 'Unexpected store product'
    if ($dir -eq $src) { $kotlin = $code }
}
$files = Get-ChildItem -Path $ios,$main,"$root/privacy" -File -Recurse |
    Where-Object Extension -in '.kt','.swift','.strings','.xml','.html','.json'
foreach ($file in $files) {
    Assert-SpeedCut ((Read-SpeedCutText $file.FullName) -notmatch '(?i)subscri|ProductType\.SUBS|autoRenew|consumeAsync') "Unexpected purchase model: $file"
}
Assert-SpeedCut ((Read-SpeedCutText "$src/Store.kt").Contains('ProductType.INAPP') -and
    (Read-SpeedCutText "$ios/Shop.swift").Contains('.nonConsumable')) 'Wrong product type'
$padding = [regex]::Matches($kotlin,'\.padding\(([^()]*)\)')
Assert-SpeedCut ($padding.Count -gt 0 -and $padding.Count -eq [regex]::Matches($kotlin,'\.padding\(').Count) 'Unrecognized padding syntax'
foreach ($call in $padding) {
    $argsText = $call.Groups[1].Value
    $axes = $argsText -match '(horizontal|vertical)\s*='
    $edges = $argsText -match '(start|end|top|bottom)\s*='
    Assert-SpeedCut (!($axes -and $edges) -and ($axes -or $edges -or $argsText -match '^\d+\.dp$')) "Check padding $argsText"
}
$iconSet = "$ios/Assets.xcassets/AppIcon.appiconset"
$icon = "$iconSet/icon_1024.png"
Test-SpeedCutPng $icon 1024
Assert-SpeedCut ((Get-FileHash $icon).Hash -eq '2DA9B514ED0453471B5688A294F6BB1AF11398C130E7815D8B82A93B21EB06FE') 'Master icon changed'
$metadata = Read-SpeedCutText "$iconSet/Contents.json" | ConvertFrom-Json
Assert-SpeedCut ($metadata.images[0].filename -eq 'icon_1024.png' -and $metadata.images[0].size -eq '1024x1024') 'AppIcon metadata'
$sizes = @{mdpi=48;hdpi=72;xhdpi=96;xxhdpi=144;xxxhdpi=192}
foreach ($d in $sizes.Keys) {
    foreach ($name in 'ic_launcher','ic_launcher_round') { Test-SpeedCutPng "$res/mipmap-$d/$name.png" $sizes[$d] }
}
foreach ($font in 'inter500','inter700','jet700') {
    Assert-SpeedCut ((Get-FileHash "$ios/$font.ttf").Hash -eq (Get-FileHash "$res/font/$font.ttf").Hash) "Font mismatch $font"
}
$catalog = Read-SpeedCutText "$ios/catalog.json"
Assert-SpeedCut ($catalog -ceq (Read-SpeedCutText "$main/assets/catalog.json")) 'Catalog mismatch'
$threadCount = ($catalog | ConvertFrom-Json).threads.Count
Assert-SpeedCut ($threadCount -ge 200) 'Catalog incomplete'
Write-Output "PASS L10N: 10/10 languages, $($ids.Count) keys each, iOS/Android key and value parity."
Write-Output "PASS Android: BILLING only in source, removal-only overlay, $($padding.Count) Compose padding calls."
Write-Output 'PASS purchases: one Pro SKU, zero subscription strings in app resources and code.'
Write-Output 'PASS privacy: 10/10 policies, language parameter and switcher, Data Not Collected, iOS privacy manifest.'
Write-Output "PASS assets: original RGB24 iOS master, 10 Android launcher PNGs, 3 fonts, $threadCount matching thread entries."
