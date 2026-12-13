$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$vectors = Get-Content -Raw -Encoding UTF8 (Join-Path $PSScriptRoot '../shared-spec/framing_vectors.json') | ConvertFrom-Json
$ids = @{}
$checks = 0
foreach ($v in $vectors) {
    if ($ids.ContainsKey($v.id)) { throw "Duplicate $($v.id)" }
    $ids[$v.id] = $true
    $x = $v.input
    switch ($v.kind) {
        stair {
            $n = [Math]::Max(2.0,[Math]::Floor($x.rise / $x.target + 0.5))
            $r = $x.rise / $n
            $t = $n - 1 + $x.flush
            $u = [Math]::Sqrt($r*$r + $x.tread*$x.tread)
            $a = [Math]::Atan($r / $x.tread)
            $h = 11.25 - $x.tread * [Math]::Sin($a)
            $result = @{ risers=$n; riser=$r; treads=$t; run=$t*$x.tread; unit=$u
                length=$n*$u; angle=$a*180/[Math]::PI; seatAngle=90-$a*180/[Math]::PI
                throat=$h; pass=[int]($r -le 7.75 -and $x.tread -ge 10 -and $h -ge 3.5)
                comfort=2*$r+$x.tread; bottom=$r-$x.thickness }
        }
        roof {
            $run = ($x.span - $x.ridge) / 2
            $slope = $x.pitch / 12
            $a = [Math]::Atan($slope)
            $factor = 1 / [Math]::Cos($a)
            $diagonal = [Math]::Sqrt(2 + $slope*$slope)
            $result = @{run=$run; unit=12*$factor; common=$run*$factor; tail=$x.overhang*$factor
                total=($run+$x.overhang)*$factor; angle=$a*180/[Math]::PI; seatAngle=90-$a*180/[Math]::PI
                hipRun=$run*[Math]::Sqrt(2); hipUnit=12*$diagonal; hip=$diagonal*$run
                jack=$x.spacing*$factor; seatCut=$x.seat; heel=$x.seat*$slope; hap=$x.depth*$factor-$x.seat*$slope }
        }
        lumber {
            $count = [Math]::Max(3.0,1+[Math]::Ceiling($x.width/16))
            $bf = $x.nominal*$x.boardWidth*$x.feet/12
            $result = @{count=$count; boardFeet=$bf; estimate=$bf*$count*(1+$x.waste/10)}
        }
        default { throw "Unknown kind $($v.kind)" }
    }
    if (@($v.expected.PSObject.Properties).Count -ne $result.psbase.Count) { throw "Incomplete $($v.id)" }
    foreach ($key in $result.Keys) {
        $actual = [double]$result[$key]
        if ($null -eq $v.expected.$key -or !([Math]::Abs($actual - $v.expected.$key) -lt 0.0000001)) {
            throw "$($v.id).$key calculated $actual, expected $($v.expected.$key)"
        }
        $checks++
    }
}
if ($ids.Count -ne 15) { throw 'Expected 15 vectors' }
Write-Output "PASS 15/15 framing vectors ($checks numeric checks)"
