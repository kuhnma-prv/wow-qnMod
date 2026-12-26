<#
.SYNOPSIS
	Generates the texture of qnInventory (qnInventory\Media\NoSale.tga).
.DESCRIPTION
	NoSale.tga  32x32: sign on items marked as unsellable, modeled on the German "no stopping" sign
	            (Zeichen 286): blue disk, red ring, one red bar from the top left to the bottom
	            right, thin white rim
	Written as uncompressed 32-bit TGA (BGRA, origin bottom left), smoothed with 8x8 samples
	per pixel.
.EXAMPLE
	pwsh tools\New-QnInventoryArt.ps1
#>
param(
	[string]$OutDir = (Join-Path $PSScriptRoot '..\AddOns\qnInventory\Media')
)

$ErrorActionPreference = 'Stop'

$size, $n = 32, 8
$white, $red, $blue = @(255, 255, 255), @(28, 16, 214), @(170, 82, 0)   # B, G, R

$pixels = [byte[]]::new($size * $size * 4)
for ($y = 0; $y -lt $size; $y++) {
	for ($x = 0; $x -lt $size; $x++) {
		$b = $g = $r = $hits = 0
		for ($s = 0; $s -lt $n * $n; $s++) {
			# u, v from -1 to 1, v upwards
			$u = ($x + (($s % $n) + 0.5) / $n) / $size * 2 - 1
			$v = ($y + ([math]::Floor($s / $n) + 0.5) / $n) / $size * 2 - 1
			$radius = [math]::Sqrt($u * $u + $v * $v)
			if ($radius -gt 0.98) { continue }
			$color = if ($radius -gt 0.9) { $white }
				elseif ($radius -gt 0.66 -or [math]::Abs($u + $v) / [math]::Sqrt(2) -lt 0.13) { $red }
				else { $blue }
			$b += $color[0]; $g += $color[1]; $r += $color[2]; $hits++
		}
		if ($hits) {
			$i = ($y * $size + $x) * 4
			$pixels[$i] = [byte][math]::Round($b / $hits)
			$pixels[$i + 1] = [byte][math]::Round($g / $hits)
			$pixels[$i + 2] = [byte][math]::Round($r / $hits)
			$pixels[$i + 3] = [byte][math]::Round(255 * $hits / ($n * $n))
		}
	}
}

$header = [byte[]]::new(18)
$header[2] = 2                          # uncompressed, true color
$header[12] = $size; $header[14] = $size
$header[16] = 32                        # bits per pixel
$header[17] = 8                         # 8 alpha bits, origin bottom left
New-Item -ItemType Directory -Force $OutDir | Out-Null
[System.IO.File]::WriteAllBytes((Join-Path $OutDir 'NoSale.tga'), [byte[]]($header + $pixels))
Write-Host "Written: NoSale.tga to $OutDir"
