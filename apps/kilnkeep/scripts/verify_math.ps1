$ErrorActionPreference = 'Stop'
$cases = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot '../shared-spec/studio_vectors.json') | ConvertFrom-Json
# Regular self-supporting cones, 60 C/h and 150 C/h. Keep the printed F values.
$table = @{
    '06' = 998,1828,1013,1855
    '05' = 1031,1888,1044,1911
    '04' = 1063,1945,1077,1971
    '03' = 1086,1987,1104,2019
    '02' = 1102,2016,1122,2052
    '01' = 1119,2046,1138,2080
    '1' = 1137,2079,1154,2109
    '2' = 1142,2088,1164,2127
    '3' = 1152,2106,1170,2138
    '4' = 1162,2124,1183,2161
    '5' = 1186,2167,1207,2205
    '6' = 1222,2232,1243,2269
    '7' = 1239,2262,1257,2295
    '8' = 1249,2280,1271,2320
    '9' = 1260,2300,1280,2336
    '10' = 1285,2345,1305,2381
}
if ($cases.Count -ne 15) { throw 'Expected 15 vectors' }
$seen = @()
$checks = 0
$i = 0
foreach ($v in $cases) {
    $i++
    $op = @('fired','wet','measured','volume','volume','batch','batch') + @('cones') * 8
    if ($v.op -cne $op[$i-1]) { throw "Wrong coverage at $i" }
    if ($v.id -ne $i) { throw "Unexpected ID at $i" }
    $x,$y,$z,$extra,$sg = $v.input
    $actual = @(switch ($v.op) {
        'fired' { $x - $x * $y / 100 }
        'wet' { 100 * $x / (100 - $y) }
        'measured' { 100 - 100 * $y / $x }
        'volume' { $x * [Math]::Pow((100 - $y)/100,3) }
        'batch' {
            $g = @(($x*$y/($y+$z)), ($x*$z/($y+$z)), ($x*$extra/100))
            $g
            foreach ($weight in $g) { $weight * 16 / 453.59237 }
            $dry = $x + $g[2]
            ($dry - $sg * ($dry/2.5)) / ($sg - 1)
        }
        'cones' { foreach ($key in $v.labels) { $seen += $key; $table[$key] } }
        default { throw "Unknown operation $i" }
    })
    if (!$actual.Count -or $actual.Count -ne $v.expected.Count) { throw "Length mismatch $i" }
    for ($j=0; $j -lt $actual.Count; $j++) {
        if ($null -eq $v.expected[$j] -or !([Math]::Abs($actual[$j]-$v.expected[$j]) -lt 0.0000001)) { throw "Vector $i value $j failed" }
        $checks++
    }
}
if (Compare-Object ($table.Keys | Sort-Object) ($seen | Sort-Object)) { throw 'Missing cone' }
Write-Output "PASS math: $i/15 vectors, $checks numeric checks, 16 cones x 2 heating rates x 2 units."
