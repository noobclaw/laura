$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$spec = Get-Content -Encoding UTF8 -Raw "$PSScriptRoot/../shared-spec/chemistry_vectors.json" | ConvertFrom-Json
if ($spec.vectors.Count -ne 15 -or $spec.tolerance -ne 0.02) { throw 'Invalid suite' }
function Get-Interpolated([double]$x,$xs,$ys) {
    for ($i=0; $i -lt $xs.Count; $i++) {
        if ($x -le $xs[$i]) {
            if (!$i) {return $ys[0]}
            $t=($x-$xs[$i-1])/($xs[$i]-$xs[$i-1])
            return $ys[$i]*$t+$ys[$i-1]*(1-$t)
        }
    }
    return $ys[-1]
}
function Get-Result($op,[double[]]$a) {
    $v,$d,$h,$w,$cy,$s=$a
    $scale=$v*$d/10000
    switch ($op) {
        {$_ -in 'lsi','zone','carbonate'} {
            $correction=Get-Interpolated $v @(7,7.2,7.4,7.6,7.8,8) @(.22,.26,.30,.33,.35,.36)
            $ca=[Math]::Max(1.0,($w-$cy*$correction))
            if ($op -eq 'carbonate') {return $ca}
            $temp=Get-Interpolated $d @(32,53,66,76,84,94,105) @(0,.3,.5,.6,.7,.8,.9)
            $tds=12.1
            foreach ($cut in 1000,3000,6000) {if ($s -ge $cut) {$tds+=0.1}}
            $index=$v+$temp+[Math]::Log10($ca*[Math]::Max(1.0,$h))-0.4-$tds
            if ($op -eq 'lsi') {return $index}
            if ([Math]::Abs($index) -le .30) {return 0}
            return [Math]::Sign($index)
        }
        liquid10 {return $scale*12.8}
        liquid125 {return $scale*10.24}
        hypo65 {return $scale*2.05}
        hypo73 {return $scale*1.83}
        acid31 {return $scale/.2*12*[Math]::Min(2.0,[Math]::Max(.5,($h/100)))}
        acid14 {return $scale/.2*24*[Math]::Min(2.0,[Math]::Max(.5,($h/100)))}
        ta31 {return $scale/10*25.6}
        ta14 {return $scale/10*51.2}
        baking {return $scale/10*22.4}
        ash {return $scale/.2*6*$h/100}
        calcium77 {return $scale/10*20}
        calcium100 {return $scale/10*.93*16}
        stabilizer {return $scale/10*13}
        boric {return $scale/50*24}
        salt {return $scale/1000*83.5}
        rect {return $v*$d*$h*7.48052}
        roundpool {return [Math]::PI*[Math]::Pow($v/2,2)*$h*7.48052}
        oval {return [Math]::PI*($v/2)*($d/2)*$h*7.48052}
        kidney {return .45*($d+$w)*$v*$h*7.48052}
        minimum {return [Math]::Max((2.0+$d),[Math]::Floor(.5+$v*@(.075,.05)[$d]))}
        target {return [Math]::Max((4.0+$d),[Math]::Floor(.5+$v*@(.115,.075)[$d]))}
        slam {return [Math]::Max(10.0,[Math]::Floor(.5+$v*.4))}
        default {throw "Unknown operation $op"}
    }
}
$count=0
$ids='balanced','corrosive','scaling','swg','spa102','liquid','hypo','acidPH','acidTA','bases','hardness','stabilizer','salt','shapes','targets'
foreach ($id in $ids) {
    $item=@($spec.vectors | Where-Object id -eq $id)
    if ($item.Count -ne 1 -or !$item[0].checks.Count) {throw "Missing or duplicate $id"}
    foreach ($check in $item[0].checks) {
        $result=Get-Result $check.op $check.args
        if ($null -eq $result -or [Math]::Abs($result-$check.expected) -gt .000001 -or [double]::IsNaN($result)) {
            throw "$id $($check.op) got $result, expected $($check.expected)"
        }
        $count++
    }
}
if ($count -ne 49) { throw "Unexpected check count $count" }
"PASS math: 15/15 vectors, $count/$count checks, absolute tolerance 0.000001."
