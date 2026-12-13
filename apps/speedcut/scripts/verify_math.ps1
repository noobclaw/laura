$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path $PSScriptRoot -Parent
$cases = Get-Content "$root/shared-spec/cnc_vectors.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$catalog = Get-Content "$root/ios/SpeedCut/catalog.json" -Raw -Encoding UTF8 | ConvertFrom-Json
if ($cases.Count -ne 15 -or ($cases.id | Sort-Object -Unique).Count -ne 15) { throw 'Expected 15 unique cases' }
$checks = 0
foreach ($case in $cases) {
    $v = $case.input
    $actual = @{}
    switch ($case.kind) {
        cut {
            $u = if ($v.metric) {25.4} else {1.0}
            $sfm = if ($v.metric) {$v.speed/0.3048} else {$v.speed}
            $diam = $v.d/$u
            $ideal = if ($v.metric) {12000*$sfm/([math]::PI*$diam*1000)} else {3.81971863*$sfm/$diam}
            $rpm = [math]::Min([double]$ideal,[double]$v.maxRPM)
            $r = $v.woc/$v.d
            $factor = 1.0
            if ($v.mode -eq 0 -and $r -lt 0.5) { $factor = 1/[math]::Sqrt(1-[math]::Pow(1-2*$r,2)) }
            $perRev = $v.chip/$u
            if ($v.mode -ne 2) { $perRev *= $v.z }
            if ($v.thin) { $perRev *= $factor }
            $area = switch ($v.mode) {
                0 { $v.woc*$v.doc/($u*$u) }
                1 { [math]::PI*$diam*$diam/4 }
                2 { 12*$sfm/$ideal*$v.doc/$u }
                default { throw 'Unknown operation' }
            }
            $hp = [double]$v.maxHP
            if ($v.torque -gt 0) { $hp = [math]::Min($hp,($v.torque*$rpm/5252.0)) }
            $limit = $hp/($area*$v.k)
            $feed = [math]::Min([double]($rpm*$perRev),[double]$limit)
            $mrr = $feed*$area
            $p = if ($v.metric) {0.7457} else {1.0}
            $actual = @{
                rpm=$rpm; feed=$feed*$u; factor=$factor; power=$mrr*$v.k*$p
                displayPower=[math]::Round($mrr,2,[MidpointRounding]::AwayFromZero)*$v.k*$p
                mrr=if ($v.metric) {$mrr*[math]::Pow(2.54,3)} else {$mrr}
                rpmLimited=[int]($ideal -gt $rpm); powerLimited=[int]($rpm*$perRev -gt $limit)
            }
        }
        thread {
            $row = @($catalog.threads | Where-Object name -eq $case.id)
            if ($row.Count -ne 1) {throw "Thread missing or duplicated $($case.id)"}
            foreach ($property in $v.PSObject.Properties) {
                if ($row[0].($property.Name) -ne $property.Value) {throw "Catalog mismatch $($case.id)"}
            }
            $p = $v.pitch
            $d = $v.major
            if ($v.e1 -gt 0) {
                $actual = @{pitchDiameter=$d-0.8*$p; minor=$d-1.6*$p; drill=23/32}
            } else {
                $h = [math]::Sqrt(3)*$p/2
                $actual = @{
                    pitchDiameter=$d-0.75*$h; minor=$d-5*$h/4
                    cut75=if ($v.metric) {$d-$p} else {$d-0.9742785*$p}
                    cut50=$d-0.649519*$p; form75=$d-0.51*$p; form50=$d-0.34*$p
                }
            }
        }
        bolt {
            $theta = $v.start*[math]::PI/180
            $step = 2*[math]::PI/$v.count
            for ($i=0; $i -lt $v.count; $i++) {
                $actual["x$i"] = $v.x+$v.d/2*[math]::Cos($theta)
                $actual["y$i"] = $v.y+$v.d/2*[math]::Sin($theta)
                $theta += $step
            }
        }
        default { throw 'Unknown vector' }
    }
    if ($actual.Count -ne @($case.expected.PSObject.Properties).Count) {throw "Incomplete results $($case.id)"}
    foreach ($key in $actual.Keys) {
        $errorValue = [math]::Abs($case.expected.$key-$actual[$key])
        if (![double]::IsNaN($errorValue) -and $errorValue -le 1e-8) { $checks++ }
        else { throw "$($case.id) $key expected $($case.expected.$key), got $($actual[$key])" }
    }
}
Write-Output "PASS math: 15/15 vectors, $checks independent numeric checks (tolerance 1e-8)."
