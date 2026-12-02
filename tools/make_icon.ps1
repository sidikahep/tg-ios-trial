# Paints the Gravity home-screen icon: a hill and two wheels.
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
$path = Join-Path $root "Resources\Assets.xcassets\AppIcon.appiconset\icon.png"
$size = 1024
$bmp = New-Object System.Drawing.Bitmap $size, $size
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$sky = New-Object System.Drawing.Drawing2D.LinearGradientBrush (
    (New-Object System.Drawing.Point 0, 0),
    (New-Object System.Drawing.Point 0, $size),
    ([System.Drawing.Color]::FromArgb(255, 110, 176, 230)),
    ([System.Drawing.Color]::FromArgb(255, 214, 232, 196))
)
$g.FillRectangle($sky, 0, 0, $size, $size)
$ground = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 92, 64, 36))
$hill = New-Object System.Drawing.Drawing2D.GraphicsPath
$hill.AddBezier(0, 760, 180, 520, 420, 880, 700, 640)
$hill.AddBezier(700, 640, 860, 500, 980, 720, 1024, 690)
$hill.AddLine(1024, 1024, 0, 1024)
$hill.CloseFigure()
$g.FillPath($ground, $hill)
$lip = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255, 150, 186, 78), 28)
$g.DrawBezier($lip, 0, 760, 180, 520, 420, 880, 700, 640)
$g.DrawBezier($lip, 700, 640, 860, 500, 980, 720, 1024, 690)
$tire = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255, 28, 28, 28), 26)
$hub = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 245, 245, 245))
foreach ($center in @(@(250, 700), @(470, 640))) {
    $x = [int]$center[0]
    $y = [int]$center[1]
    $g.DrawEllipse($tire, $x - 70, $y - 70, 140, 140)
    $g.FillEllipse($hub, $x - 16, $y - 16, 32, 32)
}
$frame = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255, 196, 32, 28), 22)
$frame.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
$frame.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
$g.DrawLine($frame, 250, 700, 470, 640)
$g.Dispose()
$bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Output "wrote $path"
