param([string]$Master = "$PSScriptRoot/../ios/PoolDose/Assets.xcassets/AppIcon.appiconset/icon_1024.png")
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$source = [Drawing.Image]::FromFile((Resolve-Path $Master).Path)
try {
    foreach ($item in @{mdpi=48;hdpi=72;xhdpi=96;xxhdpi=144;xxxhdpi=192}.GetEnumerator()) {
        $dir = New-Item -ItemType Directory -Force "$PSScriptRoot/../android/app/src/main/res/mipmap-$($item.Key)"
        $n = $item.Value
        foreach ($name in 'ic_launcher','ic_launcher_round') {
            $bmp = [Drawing.Bitmap]::new($n,$n)
            $g = [Drawing.Graphics]::FromImage($bmp)
            $g.InterpolationMode = 'HighQualityBicubic'
            $g.PixelOffsetMode = 'HighQuality'
            $attrs = [Drawing.Imaging.ImageAttributes]::new()
            $attrs.SetWrapMode([Drawing.Drawing2D.WrapMode]::TileFlipXY)
            $dest = [Drawing.Rectangle]::new(0,0,$n,$n)
            $g.DrawImage($source,$dest,0,0,$source.Width,$source.Height,[Drawing.GraphicsUnit]::Pixel,$attrs)
            $attrs.Dispose()
            $g.Dispose()
            if ($name.EndsWith('round')) {
                for ($x=0;$x -lt $n;$x++) {
                    for ($y=0;$y -lt $n;$y++) {
                        $dx=$x+0.5-$n/2
                        $dy=$y+0.5-$n/2
                        $alpha=[int](255*[Math]::Min(1.0,[Math]::Max(0.0,$n/2+0.5-[Math]::Sqrt($dx*$dx+$dy*$dy))))
                        $bmp.SetPixel($x,$y,[Drawing.Color]::FromArgb($alpha,$bmp.GetPixel($x,$y)))
                    }
                }
            }
            $bmp.Save("$($dir.FullName)/$name.png",[Drawing.Imaging.ImageFormat]::Png)
            $bmp.Dispose()
        }
    }
} finally { $source.Dispose() }
