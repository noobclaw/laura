$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$root = Split-Path $PSScriptRoot -Parent
$locales = @('en','zh-Hans','zh-Hant','ja','ko','de','fr','es','pt','it')
$folders = @('values','values-zh-rCN','values-zh-rTW','values-ja','values-ko','values-de','values-fr','values-es','values-pt','values-it')
$page = Get-Content -Encoding UTF8 -Raw "$root/privacy/piperule/index.html"
$en = @{}
foreach ($i in 0..9) {
    $tag = $locales[$i]
    $swift = Get-Content -Encoding UTF8 -Raw "$root/ios/PipeRule/L10n/$tag.lproj/Localizable.strings"
    [xml]$xml = Get-Content -Encoding UTF8 -Raw "$root/android/app/src/main/res/$($folders[$i])/strings.xml"
    $values = @{}
    foreach ($match in [regex]::Matches($swift,'(?m)^"([a-z_0-9]+)" = "([^"]+)";\s*$')) {
        $values.Add($match.Groups[1].Value,$match.Groups[2].Value)
    }
    if ($i -eq 0) { $en = $values }
    if ($values.Count -lt 70 -or $values.Count -ne $en.Count -or $xml.resources.string.Count -ne $values.Count) {throw "$tag resource count"}
    $seen = @{}
    foreach ($item in $xml.resources.string) {
        $key = $item.name
        $seen.Add($key,$true)
        if (!$en.ContainsKey($key) -or !$values.ContainsKey($key) -or $item.InnerText -cne $values[$key]) { throw "$tag mismatch $key" }
        if ($i -gt 0 -and $values[$key] -ceq $en[$key]) { throw "$tag unchanged $key" }
    }
    if (!$page.Contains(('<option value="{0}">' -f $tag)) -or !$page.Contains(('"{0}": [' -f $tag))) { throw "$tag policy" }
    Write-Output "$tag $($values.Count) matching keys"
}
$catalog = Get-Content -Encoding UTF8 -Raw "$PSScriptRoot/asme_pipe_specs.json" | ConvertFrom-Json
if ($catalog.pipes.Count -ne 21) { throw 'Missing sizes' }
foreach ($p in $catalog.pipes) {
    if ($p.lr90 -ne (1.5*$p.nps) -or $p.sr90 -ne $p.nps -or $p.lr45 -le 0) {throw 'Invalid elbow'}
    foreach ($s in '10','40','80','160') {
        $w = $p.wall.$s
        $missing = ($p.nps -eq 3.5 -and $s -eq '160') -or ($p.nps -eq 22 -and $s -eq '40')
        if ($missing -ne ($null -eq $w) -or (!$missing -and ($w -le 0 -or 2*$w -ge $p.od))) {throw "Wall $($p.nps) $s"}
    }
    foreach ($c in '150','300') {
        $f = $p.flanges.$c
        if ($f.boltCount % 4 -or $f.boltCount -lt 4 -or $f.boltDiameter -le 0 -or $f.boltCircle -ge $f.od -or $f.boltCircle -le $p.od) { throw "Flange $($p.nps) $c" }
    }
}
Write-Output 'Catalog structure passed'
