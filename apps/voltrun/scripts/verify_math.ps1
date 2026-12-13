$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path $PSScriptRoot -Parent
$vectors = Get-Content "$root/shared-spec/nec_vectors.json" -Encoding UTF8 -Raw | ConvertFrom-Json
$ids = @('offset-10','offset-22.5','offset-30','offset-45','saddle','stub','drop-1-Cu','drop-3-Al','drop-1-Al','fill-EMT','fill-PVC40','fill-RMC','amp-Cu','amp-Al','power')
if ($vectors.Count -ne 15 -or (Compare-Object $ids @($vectors.id))) { throw 'Unexpected vector coverage' }
# Compute all vector results independently of the apps.
$cm = @{'8'=16510;'10'=10380;'2/0'=133100}
$area = @{'1'=0.1562;'4'=0.0824;'8'=0.0366}
$race = @{'EMT 1/2'=0.304;'PVC40 3/4'=0.508;'RMC 3/4'=0.549}
$ratings = @{'Cu 14'=@(15,20,25);'Al 500'=@(260,310,350)}
$factors = @{40=@(.82,.88,.91);45=@(.71,.82,.87)}
$checks = 0
foreach ($v in $vectors) {
    $x = $v.input
    $a = @{}
    switch -Wildcard ($v.id) {
        'offset-*' {
            $r = [Math]::PI * $x.angle / 180
            $a.travel = $x.height / [Math]::Sin($r)
            $a.shrink = $a.travel - $x.height / [Math]::Tan($r)
        }
        saddle { $a.travel = 2.5 * $x.height; $a.shrink = 3 * $x.height / 16 }
        stub { $a.travel = $x.height - $x.deduct; $a.gain = 2 * $x.radius - [Math]::PI * $x.radius / 2 }
        'drop-*' {
            $k = @{Cu=12.9;Al=21.2}[$x.metal]
            $mult = if ($x.phase -eq 1) { 2 } else { 1.7320508 }
            $n = $mult * $k * $x.feet * $x.load
            $a.drop = $n / $cm[$x.gauge]
            $a.percent = $a.drop * 100 / $x.volts
            $a.branch = [int]($a.percent -le 3)
            $a.total = [int]($a.percent -le 5)
            $a.min3 = $n * 100 / (3 * $x.volts)
            $a.min5 = $n * 100 / (5 * $x.volts)
        }
        'fill-*' {
            $a.fill = $area[$x.gauge] * $x.count * 100 / $race["$($x.race)$([char]32)$($x.trade.TrimEnd([char]0x2033))"]
            $a.limit = if ($x.count -eq 1) {53} elseif ($x.count -eq 2) {31} else {40}
            $a.fits = [int]($a.fill -le $a.limit)
        }
        'amp-*' {
            $bundle = if ($x.ccc -in 4..6) {.8} elseif ($x.ccc -in 7..9) {.7} else {throw 'Unexpected bundle'}
            $row = $ratings["$($x.metal) $($x.gauge)"]
            foreach ($i in 0..2) {
                $temp = 60 + $i * 15
                $a["base$temp"] = $row[$i]
                $a["adjusted$temp"] = $row[$i] * $bundle * $factors[[int]$x.ambient][$i]
            }
        }
        power {
            $scale = $x.volts * $x.pf * 1.7320508
            $a.kw = $scale * $x.load / 1000
            $a.fla = $x.hp * 746 / $x.eff / $scale
        }
    }
    if (Compare-Object @($a.Keys) @($v.expected.PSObject.Properties.Name)) { throw "$($v.id) output keys" }
    foreach ($key in $a.Keys) {
        $delta = [Math]::Abs([double]$a[$key] - [double]$v.expected.$key)
        if ($null -eq $v.expected.$key -or [double]::IsNaN($delta) -or $delta -gt 1e-7) { throw "$($v.id) $key expected $($v.expected.$key), calculated $($a[$key])" }
        $checks++
    }
}
Write-Output "PASS math | 15/15 vectors | $checks numeric checks | tolerance 1e-7"

# Compare the numeric constants shipped in both engines to the audited reference rows.
$reference = @{
    amps = '15 20 25 0 0 0 20 25 30 15 20 25 30 35 40 25 30 35 40 50 55 35 40 45 55 65 75 40 50 55 70 85 95 55 65 75 85 100 115 65 75 85 95 115 130 75 90 100 110 130 145 85 100 115 125 150 170 100 120 135 145 175 195 115 135 150 165 200 225 130 155 175 195 230 260 150 180 205 215 255 290 170 205 230 240 285 320 195 230 260 260 310 350 210 250 280 280 335 380 225 270 305 320 380 430 260 310 350'
    cm = '4110 6530 10380 16510 26240 41740 52620 66360 83690 105600 133100 167800 211600 250000 300000 350000 400000 500000'
    thhn = '0.0097 0.0133 0.0211 0.0366 0.0507 0.0824 0.0973 0.1158 0.1562 0.1855 0.2223 0.2679 0.3237 0.397 0.4608 0.5242 0.5863 0.7073'
    areas = '0.304 0.533 0.864 1.496 2.036 3.356 0.342 0.586 0.959 1.647 2.225 3.63 0.314 0.549 0.887 1.526 2.071 3.408 0.285 0.508 0.832 1.453 1.986 3.291 0.217 0.409 0.688 1.237 1.711 2.874'
    correction = '129 120 115 122 115 112 115 111 108 108 105 104 100 100 100 91 94 96 82 88 91 71 82 87 58 75 82 41 67 76 0 58 71 0 47 65 0 33 58 0 0 50 0 0 41 0 0 29'
}
$values = 0
foreach ($engine in 'ios/VoltRun/Run.swift','android/app/src/main/java/com/laura/voltrun/Run.kt') {
    $code = Get-Content "$root/$engine" -Raw -Encoding UTF8
    foreach ($key in $reference.Keys) {
        $pattern = '(?ms)^(?:let|val) ' + $key + ' = (.+?)(?=^(?:let|val) )'
        $section = [regex]::Match($code,$pattern).Groups[1].Value
        $numbers = [regex]::Matches($section,'[0-9]+(?:\.[0-9]+)?')
        if (($numbers.Value -join ' ') -ne $reference[$key]) { throw "Unexpected $key data in $engine" }
        $values += $numbers.Count
    }
}
Write-Output "PASS native tables | $values constants across Swift and Kotlin | 18 gauge rows per platform"
