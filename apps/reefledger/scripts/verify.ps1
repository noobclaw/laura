$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
function Assert-ReefCheck($ok, $message) {
    if (!$ok) { throw $message }
}
function Test-ReefPng($path, $size) {
    $data = [IO.File]::ReadAllBytes((Resolve-Path $path))
    $width = 256*$data[18] + $data[19]
    $height = 256*$data[22] + $data[23]
    Assert-ReefCheck ($width -eq $size -and $height -eq $size -and $data[24] -eq 8 -and $data[25] -eq 2) "Expected RGB $size px at $path"
}
$res = "android/app/src/main/res"
$ios = "ios/ReefLedger"
Test-ReefPng "$ios/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" 1024
Test-ReefPng "store/icon_google_play_512.png" 512
foreach ($density in @{mdpi=48;hdpi=72;xhdpi=96;xxhdpi=144;xxxhdpi=192}.GetEnumerator()) {
    foreach ($suffix in @('','_round')) {
        Test-ReefPng "$res/mipmap-$($density.Key)/ic_launcher$suffix.png" $density.Value
    }
}
foreach ($n in 0..2) {
    $imageSet = "$ios/Assets.xcassets/reef$n.imageset"
    Assert-ReefCheck ((Get-FileHash "$res/drawable-nodpi/reef$n.png").Hash -eq (Get-FileHash "$imageSet/reef$n.png").Hash) "Artwork mismatch $n"
}
$expected = @(([xml](Get-Content -Raw -Encoding UTF8 "$res/values/strings.xml")).resources.string | ForEach-Object { $_.name.Substring(3) } | Sort-Object)
$map = @{en='';'zh-Hans'='-zh-rCN';es='-es';de='-de';fr='-fr';ja='-ja';ko='-ko';pt='-pt';it='-it';'zh-Hant'='-zh-rTW'}
$page = Get-Content -Encoding UTF8 -Raw privacy/reefledger/index.html
foreach ($lang in $map.Keys) {
    $xml = [xml](Get-Content -Raw -Encoding UTF8 "$res/values$($map[$lang])/strings.xml")
    $keys = @($xml.resources.string | Where-Object { $_.InnerText } | ForEach-Object { $_.name.Substring(3) } | Sort-Object)
    $strings = Get-Content -Raw -Encoding UTF8 "$ios/$lang.lproj/Localizable.strings"
    $swift = @([regex]::Matches($strings,'(?m)^"([^"]+)" = ".+";') | ForEach-Object { $_.Groups[1].Value.ToLowerInvariant() } | Sort-Object)
    Assert-ReefCheck (!(Compare-Object $expected $keys)) "Android keys differ for $lang"
    Assert-ReefCheck (!(Compare-Object $expected $swift)) "Swift keys differ for $lang"
    Assert-ReefCheck ($page.Contains('<article lang="' + $lang + '">')) "Missing privacy text $lang"
}
$manifest = [xml](Get-Content android/app/src/main/AndroidManifest.xml -Raw)
$perms = @($manifest.manifest.'uses-permission')
Assert-ReefCheck ($perms.Count -eq 1 -and $perms[0].name -eq 'com.android.vending.BILLING') 'Unexpected manifest permission'
Assert-ReefCheck (!(Get-ChildItem $ios -Filter *.swift | Select-String -CaseSensitive -Pattern '(func|struct|class)\s+badge\b')) 'Reserved SwiftUI name'
Write-Output "Verified RGB launcher icons, matching marine art, billing-only manifest, 10 locales ($($expected.Count) keys), and privacy sections."
