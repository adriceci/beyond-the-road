# Nombres de todas las animaciones, leídos de clips.py.
$text = Get-Content "$PSScriptRoot\clips.py" -Raw -Encoding UTF8
$names = [regex]::Matches($text, 'Clip\("([a-z_]+)", ') | ForEach-Object { $_.Groups[1].Value }
$names += [regex]::Matches($text, '(?m)^    "([a-z]+)": along') | ForEach-Object { "hold_" + $_.Groups[1].Value }
$names += [regex]::Matches($text, '(?m)^    \("([a-z_]+)", [\d.]+, (True|False), \{') | ForEach-Object { $_.Groups[1].Value } | Where-Object { $_ -notlike "vehicle_*" }
$names
