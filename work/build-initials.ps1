# Typeset the chapter title initials into an uncompressed 32-bit WoW texture.
# Only the finished, ornamented title artwork is shipped with the addon.
using namespace System.Drawing
using namespace System.Drawing.Drawing2D
using namespace System.Drawing.Imaging
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$letters='ABCEPQT'
$face=[FontFamily]::new('Old English Text MT')
function Get-Ink([string]$hex) { [ColorTranslator]::FromHtml('#'+$hex) }
function New-InkBrush([string]$hex) { [SolidBrush]::new((Get-Ink $hex)) }
function New-Quill([string]$hex,[single]$width) {
    $q=[Pen]::new((Get-Ink $hex),$width)
    $q.LineJoin=[LineJoin]::Round
    $q.StartCap=$q.EndCap=[LineCap]::Round
    $q
}
function New-Wash([string[]]$stops) {
    $brush=[LinearGradientBrush]::new([Rectangle]::new(0,0,128,128),[Color]::Black,[Color]::White,78)
    $ramp=[ColorBlend]::new($stops.Count)
    $ramp.Colors=[Color[]]($stops | ForEach-Object {Get-Ink $_})
    $ramp.Positions=[single[]](0..($stops.Count-1) | ForEach-Object {$_/($stops.Count-1)})
    $brush.InterpolationColors=$ramp
    $brush
}
$gold=New-Wash @('b7651e','ffe393','cf8f32','fff1ac','da9a3e','88431a')
$vellum=New-Wash @('ac5c1a','fff6b9','ffdd73','fff4af','cf7c23','f6cb69')
$fields=@((New-Wash @('240e16','8a2116','bd4221','6f1b17','350e14')),(New-Wash @('0d1d25','173758','205777','0e2b4e','101628')))
$black=New-InkBrush '37190f'
$light=New-InkBrush 'ffeca5'
$ruby=New-InkBrush 'ac271c'
$green=New-InkBrush '306053'
$deep=New-Quill '35180d' 2.6
$filigree=New-Quill 'ffda79' 1.3
$thread=New-Quill '56210d' 1.2
$edge=New-Quill 'ffe593' 1.8
$letterEdge=New-Quill '28100c' 5
$inlay=New-Quill '9c561a' 2
$glint=New-Quill 'fff1ab' 0.8
$fine=[Pen]::new([Color]::FromArgb(80,255,205,128),.85)
$atlas=[Bitmap]::new(512,256,[PixelFormat]::Format32bppArgb)
$a=[Graphics]::FromImage($atlas)
$a.InterpolationMode=[InterpolationMode]::HighQualityBicubic
$a.PixelOffsetMode=[PixelOffsetMode]::HighQuality
for ($i=0;$i -lt $letters.Length;$i++) {
    $tile=[Bitmap]::new(512,512)
    $g=[Graphics]::FromImage($tile)
    $g.SmoothingMode=[SmoothingMode]::AntiAlias
    $g.ScaleTransform(4,4)
    $g.FillRectangle($black,8,8,112,112)
    $g.FillRectangle($gold,10,10,108,108)
    $g.DrawRectangle($thread,13,13,102,102)
    $g.FillRectangle($fields[$i%2],16,16,96,96)
    $g.DrawRectangle($deep,16,16,96,96)
    $g.DrawRectangle($filigree,19,19,90,90)
    # Small tooled lozenges in the panel behind the capital.
    $g.SetClip([Rectangle]::new(20,20,88,88))
    for($s=-92;$s -le 92;$s+=14) {
        $g.DrawLine($fine,18,18+$s,110,110+$s)
        $g.DrawLine($fine,18,110+$s,110,18+$s)
    }
    $g.ResetClip()
    for ($corner=0;$corner -lt 4;$corner++) {
        $saved=$g.Save()
        $g.TranslateTransform(64,64)
        $g.RotateTransform(90*$corner)
        $g.TranslateTransform(-64,-64)
        # Curled stem, paired leaves and a small cabochon at each corner.
        foreach ($pen in @($deep,$filigree)) {
            $g.DrawBezier($pen,5,44,1,29,10,19,25,12)
            $g.DrawBezier($pen,25,12,41,4,42,4,57,8)
            $g.DrawBezier($pen,15,17,28,38,44,19,32,23)
        }
        foreach($leaf in 0,1) {
            $branch=$g.Save()
            if ($leaf) {$g.RotateTransform(90);$g.ScaleTransform(1,-1)}
            $path=[GraphicsPath]::new()
            $path.AddBezier(16,14,16,3,28,7,35,2)
            $path.AddBezier(35,2,28,16,22,10,16,14)
            $g.FillPath($green,$path);$g.DrawPath($thread,$path)
            $g.DrawBezier($filigree,16,14,21,9,26,9,30,6)
            $path.Dispose();$g.Restore($branch)
        }
        $g.FillEllipse($black,6,6,18,18);$g.FillEllipse($gold,8,8,14,14)
        $g.FillEllipse($ruby,11,11,8,8);$g.FillEllipse($light,12,12,3,3)
        $g.FillEllipse($light,20,36,3,3)
        $g.FillEllipse($light,36,20,3,3)
        $g.FillEllipse($black,60,8,8,8);$g.FillEllipse($gold,61,9,6,6)
        $g.Restore($saved)
    }
    $glyph=[GraphicsPath]::new()
    $glyph.AddString([string]$letters[$i],$face,0,100,[PointF]::Empty,[StringFormat]::GenericTypographic)
    $box=$glyph.GetBounds()
    $scale=[Math]::Min(78/$box.Width,80/$box.Height)
    $glyph.Transform([Matrix]::new($scale,0,0,$scale,64-($box.X+$box.Width/2)*$scale,64-($box.Y+$box.Height/2)*$scale))
    $g.DrawPath($letterEdge,$glyph)
    $g.DrawPath($inlay,$glyph)
    $g.FillPath($vellum,$glyph)
    $g.DrawPath($glint,$glyph)
    $glyph.Dispose();$g.Dispose()
    $a.DrawImage($tile,[Rectangle]::new(($i%4)*128,[Math]::Floor($i/4)*128,128,128))
    $tile.Dispose()
}
$a.Dispose()
$locked=$atlas.LockBits([Rectangle]::new(0,0,512,256),[ImageLockMode]::ReadOnly,[PixelFormat]::Format32bppArgb)
$bgra=[byte[]]::new(512*256*4)
[Runtime.InteropServices.Marshal]::Copy($locked.Scan0,$bgra,0,$bgra.Length)
$atlas.UnlockBits($locked)
$file=[IO.File]::Create((Join-Path $PSScriptRoot '..\outputs\AncientTome\Media\Capitals.tga'))
try {
    $header=[byte[]](0,0,2,0,0,0,0,0,0,0,0,0,0,2,0,1,32,8)
    $file.Write($header,0,18)
    for ($row=255;$row -ge 0;$row--) { $file.Write($bgra,$row*2048,2048) }
} finally { $file.Dispose() }
[void][IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot 'reference'))
$atlas.Save((Join-Path $PSScriptRoot 'reference\Capitals.png'),[ImageFormat]::Png)
$atlas.Dispose()
