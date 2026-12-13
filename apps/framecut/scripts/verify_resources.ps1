$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
function Read-FrameFile([string]$path) {
    [IO.File]::ReadAllText((Join-Path $root $path))
}
function Confirm-Frame([bool]$ok,[string]$label) {
    if (!$ok) { throw "FAILED $label" }
}
function Confirm-FramePng($path,$size) {
    $b = [IO.File]::ReadAllBytes((Join-Path $root $path))
    Confirm-Frame ([BitConverter]::ToString($b,0,8) -eq '89-50-4E-47-0D-0A-1A-0A') $path
    foreach ($offset in 16,20) {
        $value = 0
        for ($i=0;$i -lt 4;$i++) { $value = $value * 256 + $b[$offset+$i] }
        Confirm-Frame ($value -eq $size) "$path dimensions"
    }
    Confirm-Frame ($b[24] -eq 8 -and $b[25] -eq 2) "$path RGB"
}
$main = 'android/app/src/main'
$ios = 'ios/FrameCut'
$langs = [ordered]@{'en'='';'zh-Hans'='-zh-rCN';'zh-Hant'='-zh-rTW';es='-es';de='-de';fr='-fr';ja='-ja';ko='-ko';'pt-BR'='-pt-rBR';it='-it'}
$html = Read-FrameFile 'privacy/framecut/index.html'
$keys = @()
foreach ($l in $langs.Keys) {
    $strings = Read-FrameFile "$ios/$l.lproj/Localizable.strings"
    $table = @{}
    foreach ($line in ($strings -split '\r?\n')) {
        if (!$line.Trim()) { continue }
        Confirm-Frame ($line -cmatch '^"(\w+)" = "([^"]+)";$') "$l iOS syntax $line"
        $table.Add($Matches[1],$Matches[2])
    }
    $folder = "values"+$langs[$l]
    [xml]$android = Read-FrameFile "$main/res/$folder/strings.xml"
    $other = @{}
    foreach ($row in $android.resources.string) {
        $key = $row.GetAttribute('name')
        $other.Add($key,$row.InnerText)
        Confirm-Frame ($row.InnerText.Trim().Length -gt 0 -and $row.InnerText -ceq $table[$key]) "$l $key value parity"
    }
    if ($l -eq 'en') { $keys = @($table.Keys | Sort-Object) }
    Confirm-Frame ($keys.Count -ge 80 -and $keys.Count -eq $other.psbase.Count -and !(Compare-Object $keys @($table.Keys) -CaseSensitive)) "$l keys"
    Confirm-Frame ($html.Contains('<option value="'+$l+'">') -and $html -match ('(?s)<article lang="'+$l+'"[^>]*>\s*<h1>[^<]+</h1><h2>[^<]+</h2>\s*<p>[^<]+</p><p>[^<]+</p><p>[^<]+</p>')) "$l privacy"
}
$lookup = Read-FrameFile "$main/java/com/laura/framecut/Strings.kt"
foreach ($key in $keys) { Confirm-Frame ($lookup.Contains('"'+$key+'" to R.string.'+$key)) "Resource lookup $key" }
Write-Output "PASS 10/10 languages ($($keys.Count) keys each, iOS and Android values match)"
foreach ($pattern in 'Data Not Collected','URLSearchParams(location.search).get("lang")','picker.addEventListener("change"','https://256btc.com/support/') {
    Confirm-Frame ($html.Contains($pattern)) "privacy $pattern"
}
Confirm-Frame ($html -notmatch '<script[^>]+src=|<link |fetch\(|<iframe') 'self-contained privacy'
Write-Output 'PASS privacy HTML (10 policies, lang query and switcher)'
[xml]$manifest = Read-FrameFile "$main/AndroidManifest.xml"
$perms = $manifest.SelectNodes('//*[starts-with(local-name(),"uses-permission") or local-name()="permission"]')
Confirm-Frame ($perms.Count -eq 1 -and $perms[0].GetAttribute('android:name') -ceq 'com.android.vending.BILLING') 'BILLING only'
[xml]$overlay = Read-FrameFile 'android/app/src/permissions.xml'
foreach ($node in $overlay.manifest.ChildNodes) {
    Confirm-Frame ($node.GetAttribute('tools:node') -eq 'remove') 'removal only'
}
$gradle = Read-FrameFile 'android/app/build.gradle.kts'
foreach ($item in 'listOf("debug","release")','src/permissions.xml','compileSdk = 36','minSdk = 26','targetSdk = 36','versionCode = 1','versionName = "1.0.0"','com.laura.framecut','8.9.2','2.1.20','billing:8.') {
    Confirm-Frame ($gradle.Contains($item)) "Gradle $item"
}
Confirm-Frame ((Read-FrameFile 'android/gradle/wrapper/gradle-wrapper.properties').Contains('gradle-8.11.1-bin.zip')) 'wrapper'
Write-Output 'PASS Android BILLING-only manifest, removal overlay and pinned toolchain'
$files = Get-ChildItem -LiteralPath (Join-Path $root $ios),(Join-Path $root $main) -Recurse -File | Where-Object { $_.Extension -in '.swift','.kt','.xml','.strings','.xcprivacy' }
$padding = 0
foreach ($file in $files) {
    $content = [IO.File]::ReadAllText($file.FullName)
    Confirm-Frame ($content -notmatch '(?i)subscri|producttype\.subs\b|autoRenewable|nonRenewable|billingperiod') $file.Name
    if ($file.Extension -eq '.xml') { [xml]$parsed = $content }
    if ($file.Extension -eq '.kt') {
        foreach ($call in [regex]::Matches($content,'\.padding\(([^)]*)\)')) {
            $argsText = $call.Groups[1].Value -replace '\s',''
            Confirm-Frame ($argsText -match '^(\d+\.dp|horizontal=\d+\.dp(,vertical=\d+\.dp)?|vertical=\d+\.dp)$') $call.Value
            $padding++
        }
    }
}
foreach ($path in "$ios/Store.swift","$main/java/com/laura/framecut/Store.kt") {
    $content = Read-FrameFile $path
    Confirm-Frame ($content.Contains('com.laura.framecut.pro_unlock') -and $content.Contains('https://256btc.com/privacy/framecut/?lang=')) $path
}
Confirm-Frame ($html -notmatch 'subscri' -and $padding -gt 0) 'copy and padding'
Write-Output "PASS one-time product, zero subscription strings, $padding Compose padding calls"
$icon = "$ios/Assets.xcassets/AppIcon.appiconset"
$catalog = Read-FrameFile "$icon/Contents.json" | ConvertFrom-Json
Confirm-Frame ($catalog.images[0].filename -eq 'icon_1024.png') 'iOS icon catalog'
Confirm-FramePng "$icon/icon_1024.png" 1024
Confirm-Frame ((Get-FileHash (Join-Path $root "$icon/icon_1024.png")).Hash -eq '7D3CFEA624BD170CFA3F1397DA211357459AB458E4E27638FE8D41092508709B') 'winning icon hash'
foreach ($pair in @{mdpi=48;hdpi=72;xhdpi=96;xxhdpi=144;xxxhdpi=192}.GetEnumerator()) {
    foreach ($name in 'ic_launcher','ic_launcher_round') {
        Confirm-FramePng "$main/res/mipmap-$($pair.Key)/$name.png" $pair.Value
    }
}
Write-Output 'PASS winning iOS icon (1024 RGB SHA-256), 10/10 Android launcher PNGs'
