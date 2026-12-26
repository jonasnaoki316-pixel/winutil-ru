# Inspect the built script as data. Never run system tasks during validation.
$ErrorActionPreference = 'Stop'
$file = Join-Path (Split-Path $PSScriptRoot) 'winutil.ps1'
$errors = $null
$null = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$errors)
if ($errors) { throw ($errors | Out-String) }
if (([IO.File]::ReadAllBytes($file)[0..2] -join ',') -ne '239,187,191') {
    throw 'Windows PowerShell 5.1 requires UTF-8 BOM for this build.'
}
$source = Get-Content -Raw -Encoding UTF8 -LiteralPath $file
$markup = [regex]::Match($source, '(?ms)^\$inputXML = @''\r?\n(.*?)^''@').Groups[1].Value
[xml]$view = $markup
if ($view.SelectSingleNode('//*[@Name="WPFSearchChipBrowsers"]').Content -ne 'Браузеры') {
    throw 'Russian XAML labels missing'
}
$headers = @('Install', 'Tweaks', 'Config', 'Updates', 'Win11ISO', 'AppX')
for ($i = 1; $i -le $headers.Count; $i++) {
    if ($view.SelectSingleNode("//*[@Name='WPFTab$i']").Header -ne $headers[$i - 1]) {
        throw "Tab routing key changed: WPFTab$i"
    }
}
foreach ($name in 'applications','appnavigation','tweaks','feature','appx') {
    $pattern = '(?ms)^\$sync\.configs\.' + $name + ' = @''\r?\n(.*?)^''@'
    $config = [regex]::Match($source, $pattern).Groups[1].Value | ConvertFrom-Json
    if (-not $config) { throw "Missing $name" }
    foreach ($entry in $config.PSObject.Properties) {
        if ($entry.Value.Description -and $entry.Value.Description -notmatch '[А-Яа-яЁё]') {
            throw "Missing Russian description: $name/$($entry.Name)"
        }
    }
}
