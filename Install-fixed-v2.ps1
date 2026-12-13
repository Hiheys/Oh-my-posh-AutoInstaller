#requires -Version 5.1
<#
.SYNOPSIS
    Oh My Posh Auto-Installer (PL/EN)
.DESCRIPTION
    Installs/checks PowerShell 7, Oh My Posh and Terminal-Icons.
    Repairs a broken Terminal-Icons installation and safely updates the profile.
.NOTES
    Run:
      Set-ExecutionPolicy Bypass -Scope Process -Force
      irm https://raw.githubusercontent.com/Hiheys/Oh-my-posh-AutoInstaller/main/Install.ps1 | iex

    If PowerShell reports a startup/profile error, run the installer without loading
    the profile:
      powershell -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1
#>

$ErrorActionPreference = 'Stop'
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

function Get-InstallerLanguage {
    if ($env:OMP_LANG -in @('pl','en')) { return $env:OMP_LANG }
    $detected = if ((Get-Culture).TwoLetterISOLanguageName -eq 'pl') { 'pl' } else { 'en' }
    if (-not [Environment]::UserInteractive) { return $detected }
    Write-Host ''
    Write-Host 'Select language / Wybierz jezyk:' -ForegroundColor Cyan
    Write-Host '  [1] Polski'
    Write-Host '  [2] English'
    $choice = Read-Host "Choice / Wybor (Enter = $detected)"
    switch ($choice) { '1' { 'pl' } '2' { 'en' } default { $detected } }
}

$Lang = Get-InstallerLanguage
$Strings = @{
    pl = @{
        start='Uruchamianie instalatora Oh My Posh...'
        psok='Wykryto PowerShell {0}.'
        psneed='Wymagany jest PowerShell 7 lub nowszy.'
        psdown='Pobieranie najnowszego PowerShell 7...'
        psinstall='Instalowanie PowerShell {0}...'
        psrestart='PowerShell 7 zostal zainstalowany. Zamknij to okno i uruchom ponownie terminal jako pwsh, a nastepnie ponownie uruchom instalator.'
        psfail='Nie udalo sie automatycznie zainstalowac PowerShell: {0}'
        manualps='Instrukcja: https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-windows'
        arch='Nieobslugiwana architektura systemu: {0}.'
        internet='Sprawdzanie polaczenia z internetem...'
        internetbad='Brak dostepu do wymaganych serwerow. Sprawdz internet/proxy i sprobuj ponownie.'
        wingetmissing='Nie znaleziono winget. Zainstaluj/zaktualizuj App Installer ze sklepu Microsoft Store albo uzyj instrukcji recznej: https://learn.microsoft.com/windows/package-manager/winget/'
        omp='Instalowanie Oh My Posh...'
        ompok='Oh My Posh jest dostepny.'
        ompfail='Nie udalo sie zainstalowac Oh My Posh. Zainstaluj recznie: https://ohmyposh.dev/docs/installation/windows'
        gallery='Przygotowywanie PowerShell Gallery / NuGet...'
        galleryfail='Nie udalo sie przygotowac PowerShell Gallery: {0}'
        ticheck='Sprawdzanie modulu Terminal-Icons...'
        tirepair='Terminal-Icons jest uszkodzony lub nie daje sie zaladowac. Naprawiam instalacje...'
        tiok='Terminal-Icons poprawnie zaladowany.'
        tifail='Nie udalo sie naprawic Terminal-Icons: {0}'
        profile='Aktualizowanie profilu PowerShell...'
        profileok='Profil PowerShell zostal zaktualizowany.'
        profilebackup='Kopia poprzedniego profilu: {0}'
        guide='Instrukcja reczna: 1) Otworz PowerShell 7 (pwsh). 2) Uruchom: Install-Module Terminal-Icons -Scope CurrentUser -Force. 3) Uruchom: Import-Module Terminal-Icons -Force. 4) Uruchom ponownie terminal.'
        done='Instalator zakonczyl prace.'
        next='Nastepne kroki: zamknij i otworz terminal. Upewnij sie, ze uzywasz PowerShell 7 (pwsh), a w ustawieniach terminala wybierz czcionke Nerd Font.'
        failed='Instalacja nie zostala zakonczona. Przeczytaj komunikat powyzej i wykonaj instrukcje.'
    }
    en = @{
        start='Starting Oh My Posh Installer...'
        psok='PowerShell {0} detected.'
        psneed='PowerShell 7 or newer is required.'
        psdown='Downloading the latest PowerShell 7...'
        psinstall='Installing PowerShell {0}...'
        psrestart='PowerShell 7 has been installed. Close this window, reopen your terminal as pwsh, then run the installer again.'
        psfail='Could not install PowerShell automatically: {0}'
        manualps='Instructions: https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-windows'
        arch='Unsupported system architecture: {0}.'
        internet='Checking internet connection...'
        internetbad='Cannot reach required servers. Check your internet/proxy and try again.'
        wingetmissing='winget was not found. Install/update App Installer from Microsoft Store or follow: https://learn.microsoft.com/windows/package-manager/winget/'
        omp='Installing Oh My Posh...'
        ompok='Oh My Posh is available.'
        ompfail='Could not install Oh My Posh. Install manually: https://ohmyposh.dev/docs/installation/windows'
        gallery='Preparing PowerShell Gallery / NuGet...'
        galleryfail='Could not prepare PowerShell Gallery: {0}'
        ticheck='Checking Terminal-Icons module...'
        tirepair='Terminal-Icons is broken or cannot be imported. Repairing installation...'
        tiok='Terminal-Icons imported successfully.'
        tifail='Could not repair Terminal-Icons: {0}'
        profile='Updating PowerShell profile...'
        profileok='PowerShell profile updated.'
        profilebackup='Previous profile backup: {0}'
        guide='Manual steps: 1) Open PowerShell 7 (pwsh). 2) Run: Install-Module Terminal-Icons -Scope CurrentUser -Force. 3) Run: Import-Module Terminal-Icons -Force. 4) Restart the terminal.'
        done='Installer finished.'
        next='Next: close and reopen the terminal. Make sure you are using PowerShell 7 (pwsh), and select a Nerd Font in terminal settings.'
        failed='Installation was not completed. Read the message above and follow the instructions.'
    }
}
$S = $Strings[$Lang]
function Say([string]$Key, [object[]]$Args = @(), [string]$Color = 'White') {
    $message = [string]$S[$Key]
    if ($Args.Count -gt 0) { $message = $message -f $Args }
    Write-Host $message -ForegroundColor $Color
}

Say 'start' @() 'Cyan'

# PowerShell 7 is required for the intended shell experience. Install it, then stop:
# a running Windows PowerShell 5.1 process cannot turn into PowerShell 7.
if ($PSVersionTable.PSVersion.Major -lt 7) {
    Say 'psneed' @() 'Yellow'
    Say 'psdown' @() 'Gray'
    try {
        $arch = [Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
        $asset = switch -Regex ($arch) {
            'X64' { 'win-x64' }
            'Arm64' { 'win-arm64' }
            'X86' { 'win-x86' }
            default { throw ($S.arch -f $arch) }
        }
        $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/PowerShell/PowerShell/releases/latest' -Headers @{ 'User-Agent'='OMP-AutoInstaller' }
        $version = $release.tag_name.TrimStart('v')
        $msi = Join-Path $env:TEMP "PowerShell-$version-$asset.msi"
        $url = "https://github.com/PowerShell/PowerShell/releases/download/v$version/PowerShell-$version-$asset.msi"
        Invoke-WebRequest -Uri $url -OutFile $msi
        Say 'psinstall' @($version) 'Cyan'
        $proc = Start-Process -FilePath 'msiexec.exe' -ArgumentList @('/i', "`"$msi`"", '/qn', '/norestart', 'ADD_PATH=1', 'REGISTER_MANIFEST=1', 'ENABLE_PSREMOTING=0') -Wait -PassThru
        Remove-Item $msi -Force -ErrorAction SilentlyContinue
        if ($proc.ExitCode -notin @(0,3010)) { throw "msiexec exit code: $($proc.ExitCode)" }
        Say 'psrestart' @() 'Green'
        Say 'manualps' @() 'Yellow'
        return
    } catch {
        Say 'psfail' @($_.Exception.Message) 'Red'
        Say 'manualps' @() 'Yellow'
        return
    }
}
Say 'psok' @($PSVersionTable.PSVersion) 'Green'

Say 'internet' @() 'Gray'
try {
    $null = Invoke-WebRequest -Uri 'https://github.com' -TimeoutSec 15
    $null = Invoke-WebRequest -Uri 'https://www.powershellgallery.com' -TimeoutSec 15
} catch {
    Say 'internetbad' @() 'Red'
    return
}

# Ensure NuGet provider and PSGallery are usable.
Say 'gallery' @() 'Gray'
try {
    if (-not (Get-PackageProvider -Name NuGet -ListAvailable -ErrorAction SilentlyContinue)) {
        Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Scope CurrentUser -Force -ErrorAction Stop | Out-Null
    }
    if (-not (Get-PSRepository -Name PSGallery -ErrorAction SilentlyContinue)) {
        Register-PSRepository -Default -ErrorAction Stop
    }
    Set-PSRepository -Name PSGallery -InstallationPolicy Trusted -ErrorAction Stop
} catch {
    Say 'galleryfail' @($_.Exception.Message) 'Red'
    Say 'guide' @() 'Yellow'
    return
}

# Install or locate Oh My Posh.
Say 'omp' @() 'Cyan'
$ompCommand = Get-Command oh-my-posh -ErrorAction SilentlyContinue
if (-not $ompCommand) {
    $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $winget) {
        Say 'wingetmissing' @() 'Yellow'
        Say 'ompfail' @() 'Yellow'
        return
    }
    & $winget.Source install JanDeDobbeleer.OhMyPosh --source winget --silent --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) {
        Say 'ompfail' @() 'Red'
        return
    }
    $env:PATH = [Environment]::GetEnvironmentVariable('PATH','Machine') + ';' + [Environment]::GetEnvironmentVariable('PATH','User')
    $ompCommand = Get-Command oh-my-posh -ErrorAction SilentlyContinue
    if (-not $ompCommand) {
        $candidate = Join-Path $env:LOCALAPPDATA 'Programs\oh-my-posh\bin'
        if (Test-Path (Join-Path $candidate 'oh-my-posh.exe')) { $env:PATH += ";$candidate" }
    }
}
if (-not (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
    Say 'ompfail' @() 'Red'
    return
}
Say 'ompok' @() 'Green'

# Theme
$themesFolder = Join-Path $env:USERPROFILE 'Documents\PowerShell\PoshThemes'
New-Item -ItemType Directory -Path $themesFolder -Force | Out-Null
$themePath = Join-Path $themesFolder 'jandedobbeleer.omp.json'
$themeUrl = 'https://raw.githubusercontent.com/JanDeDobbeleer/oh-my-posh/main/themes/jandedobbeleer.omp.json'
try {
    Invoke-WebRequest -Uri $themeUrl -OutFile $themePath
} catch {
    Write-Warning "Theme download failed: $($_.Exception.Message)"
}

# Terminal-Icons: test import, not just module presence. If broken, remove only
# Terminal-Icons copies in the current user's PowerShell module directories.
Say 'ticheck' @() 'Gray'
$tiHealthy = $false
try {
    Import-Module Terminal-Icons -Force -ErrorAction Stop
    $tiHealthy = $true
} catch {
    Say 'tirepair' @() 'Yellow'
}
if (-not $tiHealthy) {
    try {
        $userModuleRoots = @(
            (Join-Path $HOME 'Documents\PowerShell\Modules'),
            (Join-Path $HOME 'Documents\WindowsPowerShell\Modules'),
            (Join-Path $env:LOCALAPPDATA 'PowerShell\Modules')
        ) | Select-Object -Unique
        # Try normal uninstall first; tolerate a broken package manifest.
        try { Uninstall-Module -Name Terminal-Icons -AllVersions -Force -ErrorAction SilentlyContinue } catch {}
        foreach ($root in $userModuleRoots) {
            $moduleDir = Join-Path $root 'Terminal-Icons'
            if (Test-Path $moduleDir) {
                Remove-Item -LiteralPath $moduleDir -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
        Install-Module -Name Terminal-Icons -Repository PSGallery -Scope CurrentUser -Force -AllowClobber -ErrorAction Stop
        Import-Module Terminal-Icons -Force -ErrorAction Stop
        $tiHealthy = $true
    } catch {
        Say 'tifail' @($_.Exception.Message) 'Red'
        Say 'guide' @() 'Yellow'
    }
}
if ($tiHealthy) { Say 'tiok' @() 'Green' }

# Update profile. Back it up first; remove old standalone Terminal-Icons import
# lines (including the failing -DisableNameChecking form), then write one guarded block.
Say 'profile' @() 'Gray'
$profilePath = $PROFILE
$profileDir = Split-Path -Parent $profilePath
New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
if (-not (Test-Path $profilePath)) { New-Item -ItemType File -Path $profilePath -Force | Out-Null }
$profileText = Get-Content -LiteralPath $profilePath -Raw
if ([string]::IsNullOrWhiteSpace($profileText)) { $profileText = '' }
$backupPath = "$profilePath.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
Copy-Item -LiteralPath $profilePath -Destination $backupPath -Force
Say 'profilebackup' @($backupPath) 'DarkGray'

# Remove prior installer-managed section and simple direct Terminal-Icons import statements.
# Remove the legacy lazy-loader block: it overrides Get-ChildItem/ls/dir and
# triggers Terminal-Icons import on ordinary commands, even when the module is broken.
$profileText = [regex]::Replace($profileText, '(?s)\r?\n?### TERMINAL-ICONS LAZY LOAD ###.*?### TERMINAL-ICONS LAZY LOAD END ###\r?\n?', "`r`n")
$profileText = [regex]::Replace($profileText, '(?s)\r?\n?### OMP CONFIG START ###.*?### OMP CONFIG END ###\r?\n?', "`r`n")
$profileText = [regex]::Replace($profileText, '(?m)^\s*Import-Module\s+Terminal-Icons\b.*(?:\r?\n|$)', '')
$managed = @"

### OMP CONFIG START ###
if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    oh-my-posh init pwsh --config "$themePath" | Invoke-Expression
}
if (Get-Module -ListAvailable -Name Terminal-Icons) {
    try {
        Import-Module Terminal-Icons -ErrorAction Stop
    } catch {
        Write-Warning "Terminal-Icons could not be loaded. Run the OMP installer again to repair it. `$($_.Exception.Message)"
    }
}
### OMP CONFIG END ###
"@
Set-Content -LiteralPath $profilePath -Value ($profileText.TrimEnd() + $managed + "`r`n") -Encoding utf8
Say 'profileok' @() 'Green'

Write-Host ''
Say 'done' @() 'Green'
Say 'next' @() 'Cyan'
if (-not $tiHealthy) { Say 'failed' @() 'Yellow' }
