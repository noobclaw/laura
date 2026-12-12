$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$cases = Get-Content -Raw -Encoding UTF8 "$PSScriptRoot/golden_test_cases.json" | ConvertFrom-Json
$catalog = Get-Content -Raw -Encoding UTF8 "$PSScriptRoot/asme_pipe_specs.json" | ConvertFrom-Json
if ($cases.Count -ne 15 -or ($cases.id -join ',') -ne (1..15 -join ',')) { throw 'Invalid case inventory' }
function Round-Inches([double]$value,[int]$scale) {
    [Math]::Round($value*$scale, [MidpointRounding]::AwayFromZero)/$scale
}
function Convert-Entry([string]$value) {
    if ($value -notmatch '^(?:(\d+)'')?(?:(\d+)")?(?:(\d+)/(\d+))?$') {
        return [double]$value
    }
    $v = 12*[double]$Matches[1]+[double]$Matches[2]
    if ($Matches[4]) { $v += [double]$Matches[3]/[double]$Matches[4] }
    $v
}
$four = $catalog.pipes | Where-Object nps -eq 4
if ($four.lr45 -ne 2.5 -or $four.lr90 -ne 6 -or $four.sr90 -ne 4 -or $four.wall.'40' -ne 0.237) {throw '4 inch catalog mismatch'}
$rad = [Math]::PI/180
foreach ($c in $cases) {
    $x,$y,$z,$d = $c.args
    $a = [double]$x
    $b = [double]$y
    if ($c.id -le 4) {
        $a = Convert-Entry $c.entry[0]
        $b = Convert-Entry $c.entry[1]
        if ($x -ne $a -or $y -ne $b) {throw 'Invalid input conversion'}
    }
    $actual = @(switch ($c.kind) {
        add { $a+$b }
        subtract { $a-$b }
        multiply { $a*$b }
        divide { $a/$b }
        round {
            $rounded = Round-Inches $a $b
            $rounded
            [decimal]::Round(([decimal]$rounded * 25.4d),1,[MidpointRounding]::AwayFromZero)
        }
        offset {
            $rise = $a*[Math]::Tan($b*$rad)
            $travel = [Math]::Sqrt($a*$a+$rise*$rise)
            $take = if ($b -eq 45 -and $z -eq 4) {2.5} else {1.5*$z*[Math]::Tan($b*$rad/2)}
            $cut = $travel-2*$take
            $rise
            $travel
            $take
            $cut
            Round-Inches $travel $d
            $rounded = Round-Inches $cut $d
            $rounded
            [decimal]::Round(([decimal]$rounded * 25.4d),1,[MidpointRounding]::AwayFromZero)
        }
        rolling {
            $offset = [Math]::Sqrt($a*$a+$b*$b)
            $travel = $offset/[Math]::Sin($z*$rad)
            $take = if ($z -eq 45 -and $d -eq 4) {2.5} else {1.5*$d*[Math]::Tan($z*$rad/2)}
            $offset
            $travel
            $travel-2*$take
        }
        cutback {
            $a*[Math]::Sin($b*$rad)/(1+[Math]::Cos($b*$rad))
            2*[Math]::PI*$a*$b/360
        }
        coping {
            for ($i=0;$i -lt $z;$i++) {
                [Math]::PI*$b*$i/$z
                $lateral = ($b/2)*[Math]::Sin(360*$rad*$i/$z)
                $a/2-[Math]::Sqrt($a*$a/4-$lateral*$lateral)
            }
        }
        slope { 100*$b/$a; 12*$b/$a; [Math]::Atan2($b,$a)/$rad }
        stair { $a/$z; $b/($z-1); $z-1 }
        rafter { [Math]::Sqrt($a*$a+$b*$b) }
        default {throw "Unknown kind $($c.kind)"}
    })
    if ($actual.Count -ne $c.expected.Count) {throw "Output count $($c.id)"}
    for ($i=0;$i -lt $actual.Count;$i++) {
        $delta = [Math]::Abs($actual[$i]-$c.expected[$i])
        if ([double]::IsNaN($delta) -or $delta -gt 1e-9) {
            throw "Case $($c.id) result $i got $($actual[$i]) expected $($c.expected[$i])"
        }
    }
    Write-Output "PASS $($c.id) $($c.kind) ($($actual.Count))"
}
Write-Output '15/15 passed'
