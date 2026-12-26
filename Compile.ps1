param (
    [switch]$Run
)

$OFS = "`r`n"

# Variable to sync between runspaces
$sync = [Hashtable]::Synchronized(@{})
$sync.configs = @{}
$ru = Get-Content -Encoding UTF8 -Path locales\ru-RU.json -Raw | ConvertFrom-Json

$script = (Get-Content -Encoding UTF8 -Path scripts\start.ps1) -replace '#{replaceme}', (Get-Date -Format 'yy.MM.dd')
$isLocalCompile = -not [string]::Equals($env:GITHUB_ACTIONS, "true", [StringComparison]::OrdinalIgnoreCase)
$script = $script -replace '#{islocalcompile}', $isLocalCompile.ToString().ToLowerInvariant()

$script += Get-ChildItem -Path functions -Recurse -File | ForEach-Object {
    Get-Content -Encoding UTF8 -Path $_.FullName -Raw
}

Get-ChildItem config -File -Filter *.json | ForEach-Object {
    $obj = Get-Content -Encoding UTF8 -Path $_.FullName -Raw | ConvertFrom-Json

    # Localize only display fields. Preserve category IDs, registry states and package names.
    $section = $_.BaseName
    if ($section -in @("tweaks", "feature", "appnavigation", "applications", "appx")) {
        foreach ($entry in $obj.PSObject.Properties) {
            $item = $entry.Value
            if ($section -in @("tweaks", "feature", "appnavigation") -and $item.Content) {
                $label = $ru.labels.($item.Content)
                if ($label) { $item.Content = $label }
                else { Write-Warning "Missing ru-RU label: $section/$($entry.Name)" }
            }
            if ($item.Description) {
                $description = $ru.descriptions.($item.Description)
                if ($description) { $item.Description = $description }
                else { Write-Warning "Missing ru-RU description: $section/$($entry.Name)" }
            }
        }
    }

    if ($_.Name -eq "applications.json") {
        $fixed = [ordered]@{}
        foreach ($p in $obj.PSObject.Properties) {
            $fixed["WPFInstall$($p.Name)"] = $p.Value
        }
        $obj = [pscustomobject]$fixed
    }

    $json = $obj | ConvertTo-Json -Depth 10

    $sync.configs[$_.BaseName] = $obj
    $script += "`$sync.configs.$($_.BaseName) = @'`r`n$json`r`n'@ | ConvertFrom-Json"
}

# Icons are one PNG per app in config\icons\<key>.png, named after the key in applications.json.
# They ship as a single key -> base64 map, which the Install tab reads from $sync.configs.icons.
$icons = [ordered]@{}
Get-ChildItem config\icons -File -Filter *.png | ForEach-Object {
    $icons[$_.BaseName] = [Convert]::ToBase64String([IO.File]::ReadAllBytes($_.FullName))
}
$iconsObject = [pscustomobject]$icons
$sync.configs["icons"] = $iconsObject
$script += "`$sync.configs.icons = @'`r`n$($iconsObject | ConvertTo-Json)`r`n'@ | ConvertFrom-Json"

$script += "`$sync.RussianCategories = @'`r`n$($ru.categories | ConvertTo-Json)`r`n'@ | ConvertFrom-Json"

$xaml = Get-Content -Encoding UTF8 -Path xaml\inputXML.xaml -Raw
# Hidden tab headers double as routing keys. Keep those in English.
$xaml = [regex]::Replace($xaml, '(Content|Text|Header|ToolTip|AutomationProperties.Name)="([^"]+)"', {
    param($match)
    $source = $match.Groups[2].Value
    $translated = $ru.interface.$source
    if ($translated) { return $match.Groups[1].Value + '="' + $translated + '"' }
    return $match.Value
})
$script += "`$inputXML = @'`r`n$xaml`r`n'@"

$autounattendXml = Get-Content -Encoding UTF8 -Path tools\autounattend.xml -Raw
$script += "`$WinUtilAutounattendXml = @'`r`n$autounattendXml`r`n'@"

$script += Get-Content -Encoding UTF8 -Path scripts\main.ps1 -Raw

# Windows PowerShell 5.1 needs the BOM to recognize Cyrillic on any system locale.
$encoding = if ($PSVersionTable.PSVersion.Major -ge 6) { "utf8BOM" } else { "UTF8" }
Set-Content -Encoding $encoding -Path winutil.ps1 -Value $script

if ($Run) {
    .\Winutil.ps1
}
