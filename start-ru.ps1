# ASCII for Windows PowerShell 5.1. Download the UTF-8 BOM script as bytes.
& {
    $ErrorActionPreference = 'Stop'
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    if (-not ([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Open PowerShell as Administrator and run the command again.'
    }
    $repo = 'jonasnaoki316-pixel/winutil-ru'
    $release = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest"
    $folder = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
    $null = New-Item -ItemType Directory -Path $folder
    try {
        $path = Join-Path $folder 'winutil.ps1'
        if ($release.tag_name -eq 'ru-1') {
            $zip = Join-Path $folder 'WinUtil-RU.zip'
            Invoke-WebRequest -UseBasicParsing -Uri "https://raw.githubusercontent.com/$repo/b95b180520ad6bedf94e94b58d733d3eb8103a44/WinUtil-RU.zip" -OutFile $zip
            if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ne '418bf455bcf34e0bf5013279b2e627ae30dd25b10e9052b7b2b7320b3c8c7a67') {
                throw 'Archive checksum mismatch.'
            }
            Expand-Archive -LiteralPath $zip -DestinationPath $folder
            $digest = 'sha256:92c44c9b70fec6d1abaf9de80a32f0c26ca73c4d8b00d17f67faec5628b9e53d'
        } else {
            $asset = $release.assets | Where-Object name -eq 'winutil.ps1'
            $digest = $asset.digest
            if ($digest -notmatch '^sha256:[0-9a-f]{64}$') { throw 'Missing release checksum.' }
            Invoke-WebRequest -UseBasicParsing -Uri $asset.browser_download_url -OutFile $path
        }
        if ("sha256:$((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash)" -ne $digest) {
            throw 'WinUtil checksum mismatch.'
        }
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $path
    } finally {
        Remove-Item -LiteralPath $folder -Recurse -ErrorAction SilentlyContinue
    }
}
