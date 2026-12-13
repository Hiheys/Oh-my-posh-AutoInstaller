
#requires -Version 5.1
<#
    Oh My Posh AutoInstaller
    Windows PowerShell 5.1 / PowerShell 7+
    
    Features:
    - Automatic PowerShell 7 installation and relaunch
    - Automatic Oh My Posh installation
    - Automatic Terminal-Icons installation and validation
    - Automatic theme download
    - Safe PowerShell profile configuration
    - Backup of existing profile
    - Removal of old broken Terminal-Icons lazy loader
    - Installation verification
#>

$ErrorActionPreference = 'Stop'

# ============================================================
# CONFIGURATION
# ============================================================

$ScriptVersion = '3.0.0'

$ThemeName = 'jandedobbeleer.omp.json'

$ThemeUrl = 'https://raw.githubusercontent.com/JanDeDobbeleer/oh-my-posh/main/themes/jandedobbeleer.omp.json'

$PowerShellReleaseApi = 'https://api.github.com/repos/PowerShell/PowerShell/releases/latest'

$InstallerUrl = 'https://raw.githubusercontent.com/Hiheys/Oh-my-posh-AutoInstaller/main/Install.ps1'

$ModuleName = 'Terminal-Icons'

$ProfilePath = $PROFILE

$BaseDirectory = Join-Path $HOME 'Documents\PowerShell'

$ThemeDirectory = Join-Path $BaseDirectory 'PoshThemes'

$ThemePath = Join-Path $ThemeDirectory $ThemeName

$StartMarker = '# >>> OMP-AUTOINSTALLER START >>>'

$EndMarker = '# <<< OMP-AUTOINSTALLER END <<<'

# ============================================================
# UI
# ============================================================

function Write-Title {
    param([string]$Message)

    Write-Host ''
    Write-Host '====================================================' -ForegroundColor DarkCyan
    Write-Host " $Message" -ForegroundColor Cyan
    Write-Host '====================================================' -ForegroundColor DarkCyan
    Write-Host ''
}

function Write-Step {
    param([string]$Message)

    Write-Host '[INFO] ' -ForegroundColor Cyan -NoNewline
    Write-Host $Message
}

function Write-Success {
    param([string]$Message)

    Write-Host '[OK]   ' -ForegroundColor Green -NoNewline
    Write-Host $Message
}

function Write-WarningMessage {
    param([string]$Message)

    Write-Host '[WARN] ' -ForegroundColor Yellow -NoNewline
    Write-Host $Message
}

function Write-Failure {
    param([string]$Message)

    Write-Host '[ERROR] ' -ForegroundColor Red -NoNewline
    Write-Host $Message
}

function Pause-Installer {
    Write-Host ''
    Read-Host 'Nacisnij Enter, aby zakonczyc'
}

# ============================================================
# ADMINISTRATOR
# ============================================================

function Test-Administrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()

    $principal = New-Object Security.Principal.WindowsPrincipal($identity)

    return $principal.IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator
    )
}

# ============================================================
# POWERSHELL 7 BOOTSTRAP
# ============================================================

function Get-PowerShellArchitecture {

    if (
        $env:PROCESSOR_ARCHITEW6432 -eq 'ARM64' -or
        $env:PROCESSOR_ARCHITECTURE -eq 'ARM64'
    ) {
        return 'win-arm64'
    }

    if ([Environment]::Is64BitOperatingSystem) {
        return 'win-x64'
    }

    return 'win-x86'
}

function Find-PowerShell7 {

    $Candidates = @(
        "$env:ProgramFiles\PowerShell\7\pwsh.exe",
        "${env:ProgramFiles(x86)}\PowerShell\7\pwsh.exe",
        "$env:LOCALAPPDATA\Programs\PowerShell\7\pwsh.exe"
    )

    foreach ($Candidate in $Candidates) {

        if (
            $Candidate -and
            (Test-Path -LiteralPath $Candidate)
        ) {
            return $Candidate
        }
    }

    $Command = Get-Command pwsh.exe -ErrorAction SilentlyContinue

    if ($Command) {
        return $Command.Source
    }

    return $null
}

function Install-PowerShell7 {

    Write-Title 'POWERHELL 7 INSTALLATION'

    Write-Step 'Detecting system architecture...'

    $Architecture = Get-PowerShellArchitecture

    Write-Success "Architecture: $Architecture"

    Write-Step 'Checking latest stable PowerShell release...'

    $Release = Invoke-RestMethod `
        -Uri $PowerShellReleaseApi `
        -Headers @{
            'User-Agent' = 'OhMyPosh-AutoInstaller'
        }

    $Version = $Release.tag_name.TrimStart('v')

    $Asset = $Release.assets |
        Where-Object {
            $_.name -match "-$Architecture\.msi$"
        } |
        Select-Object -First 1

    if (-not $Asset) {
        throw "Could not find PowerShell MSI for $Architecture."
    }

    $MsiPath = Join-Path $env:TEMP "PowerShell-$Version-$Architecture.msi"

    Write-Step "Downloading PowerShell $Version..."

    Invoke-WebRequest `
        -Uri $Asset.browser_download_url `
        -OutFile $MsiPath `
        -UseBasicParsing

    if (-not (Test-Path $MsiPath)) {
        throw 'PowerShell installer download failed.'
    }

    Write-Step 'Installing PowerShell 7...'

    $MsiArguments = "/i `"$MsiPath`" /qn /norestart ADD_PATH=1 REGISTER_MANIFEST=1"

    $Process = Start-Process `
        -FilePath "$env:SystemRoot\System32\msiexec.exe" `
        -ArgumentList $MsiArguments `
        -Verb RunAs `
        -Wait `
        -PassThru

    if ($Process.ExitCode -notin @(0, 3010)) {
        throw "PowerShell installation failed. MSI exit code: $($Process.ExitCode)"
    }

    Write-Success "PowerShell $Version installed."

    Remove-Item $MsiPath -Force -ErrorAction SilentlyContinue

    $PwshPath = Find-PowerShell7

    if (-not $PwshPath) {
        throw 'PowerShell 7 was installed but pwsh.exe could not be found.'
    }

    return $PwshPath
}

function Restart-InPowerShell7 {

    Write-Step 'Preparing automatic continuation...'

    $PwshPath = Find-PowerShell7

    if (-not $PwshPath) {
        $PwshPath = Install-PowerShell7
    }

    $RestartScript = Join-Path $env:TEMP 'OMP-AutoInstaller-Resume.ps1'

    if (
        $PSCommandPath -and
        (Test-Path -LiteralPath $PSCommandPath)
    ) {
        Copy-Item -LiteralPath $PSCommandPath -Destination $RestartScript -Force
    }
    else {
        Write-Step 'Downloading installer for the new PowerShell process...'

        Invoke-WebRequest `
            -Uri $InstallerUrl `
            -OutFile $RestartScript `
            -UseBasicParsing
    }

    Write-Success 'Starting PowerShell 7 and resuming installation.'

    $Arguments = "-NoLogo -NoProfile -ExecutionPolicy Bypass -File `"$RestartScript`""

    $Process = Start-Process `
        -FilePath $PwshPath `
        -ArgumentList $Arguments `
        -Wait `
        -PassThru

    if ($Process.ExitCode -ne 0) {
        throw "Resumed installer returned exit code $($Process.ExitCode)."
    }

    Remove-Item $RestartScript -Force -ErrorAction SilentlyContinue

    exit 0
}

# ============================================================
# LANGUAGE
# ============================================================

function Select-Language {

    Write-Host ''
    Write-Host 'Select language / Wybierz jezyk:'
    Write-Host ' [1] Polski'
    Write-Host ' [2] English'

    $Choice = Read-Host 'Choice / Wybor (Enter = pl)'

    if ($Choice -eq '2') {
        return 'en'
    }

    return 'pl'
}

function Get-Text {

    param(
        [string]$Key
    )

    $Texts = @{
        pl = @{
            Title = 'INSTALATOR OH MY POSH'
            Checking = 'Sprawdzanie wymagan...'
            PS7 = 'PowerShell 7 jest juz dostepny.'
            OMP = 'Sprawdzanie Oh My Posh...'
            OMPInstall = 'Instalowanie Oh My Posh przez WinGet...'
            OMPDone = 'Oh My Posh jest zainstalowany.'
            Module = 'Sprawdzanie Terminal-Icons...'
            ModuleInstall = 'Instalowanie Terminal-Icons...'
            ModuleDone = 'Terminal-Icons zostal poprawnie zaladowany.'
            Theme = 'Pobieranie motywu...'
            Profile = 'Konfigurowanie profilu PowerShell...'
            Backup = 'Utworzono kopie zapasowa profilu.'
            Done = 'Instalacja zakonczona pomyslnie!'
            Error = 'Wystapil blad instalatora.'
        }

        en = @{
            Title = 'OH MY POSH INSTALLER'
            Checking = 'Checking requirements...'
            PS7 = 'PowerShell 7 is available.'
            OMP = 'Checking Oh My Posh...'
            OMPInstall = 'Installing Oh My Posh using WinGet...'
            OMPDone = 'Oh My Posh is installed.'
            Module = 'Checking Terminal-Icons...'
            ModuleInstall = 'Installing Terminal-Icons...'
            ModuleDone = 'Terminal-Icons imported successfully.'
            Theme = 'Downloading theme...'
            Profile = 'Configuring PowerShell profile...'
            Backup = 'Profile backup created.'
            Done = 'Installation completed successfully!'
            Error = 'Installer encountered an error.'
        }
    }

    return $Texts[$script:Language][$Key]
}

# ============================================================
# NETWORK
# ============================================================

function Test-InternetConnection {

    Write-Step 'Checking internet connection...'

    try {
        $null = Invoke-WebRequest `
            -Uri 'https://www.microsoft.com' `
            -Method Head `
            -TimeoutSec 15 `
            -UseBasicParsing

        Write-Success 'Internet connection available.'
        return $true
    }
    catch {
        Write-Failure 'No internet connection.'
        return $false
    }
}

# ============================================================
# WINGET
# ============================================================

function Install-OhMyPosh {

    Write-Step (Get-Text 'OMP')

    $Command = Get-Command oh-my-posh.exe -ErrorAction SilentlyContinue

    if ($Command) {
        Write-Success (Get-Text 'OMPDone')
        return
    }

    $Winget = Get-Command winget.exe -ErrorAction SilentlyContinue

    if (-not $Winget) {
        throw 'WinGet is unavailable. Install Microsoft App Installer first.'
    }

    Write-Step (Get-Text 'OMPInstall')

    $Process = Start-Process `
        -FilePath $Winget.Source `
        -ArgumentList @(
            'install',
            '--id',
            'JanDeDobbeleer.OhMyPosh',
            '--exact',
            '--source',
            'winget',
            '--silent',
            '--accept-package-agreements',
            '--accept-source-agreements'
        ) `
        -Wait `
        -PassThru

    if ($Process.ExitCode -ne 0) {
        throw "Oh My Posh installation failed. WinGet exit code: $($Process.ExitCode)"
    }

    # Refresh PATH in current process.
    $env:PATH = [Environment]::GetEnvironmentVariable('PATH', 'Machine') +
        ';' +
        [Environment]::GetEnvironmentVariable('PATH', 'User')

    $Command = Get-Command oh-my-posh.exe -ErrorAction SilentlyContinue

    if (-not $Command) {

        $Candidates = @(
            "$env:LOCALAPPDATA\Programs\oh-my-posh\bin\oh-my-posh.exe",
            "$env:ProgramFiles\oh-my-posh\bin\oh-my-posh.exe"
        )

        foreach ($Candidate in $Candidates) {

            if (Test-Path $Candidate) {
                $env:PATH += ";$(Split-Path $Candidate)"
                break
            }
        }
    }

    if (-not (Get-Command oh-my-posh.exe -ErrorAction SilentlyContinue)) {
        throw 'Oh My Posh was installed but executable could not be located.'
    }

    Write-Success (Get-Text 'OMPDone')
}

# ============================================================
# TERMINAL ICONS
# ============================================================

function Install-TerminalIcons {

    Write-Step (Get-Text 'Module')

    $Loaded = $false

    try {
        Import-Module Terminal-Icons -Force -ErrorAction Stop
        $Loaded = $true
    }
    catch {
        Write-WarningMessage 'Existing Terminal-Icons installation cannot be imported.'
    }

    if ($Loaded) {
        Write-Success (Get-Text 'ModuleDone')
        return
    }

    Write-Step (Get-Text 'ModuleInstall')

    # Ensure NuGet provider exists.
    if (-not (Get-PackageProvider -Name NuGet -ListAvailable -ErrorAction SilentlyContinue)) {

        Install-PackageProvider `
            -Name NuGet `
            -MinimumVersion 2.8.5.201 `
            -Force `
            -Scope CurrentUser | Out-Null
    }

    # Ensure PSGallery is available.
    $Gallery = Get-PSRepository -Name PSGallery -ErrorAction SilentlyContinue

    if (-not $Gallery) {
        Register-PSRepository -Default
    }

    Set-PSRepository -Name PSGallery -InstallationPolicy Trusted

    # Remove broken user installation only.
    $UserModulePath = Join-Path $HOME 'Documents\PowerShell\Modules\Terminal-Icons'

    if (Test-Path $UserModulePath) {
        Remove-Item $UserModulePath -Recurse -Force
    }

    Install-Module `
        -Name Terminal-Icons `
        -Repository PSGallery `
        -Scope CurrentUser `
        -Force `
        -AllowClobber

    Import-Module Terminal-Icons -Force -ErrorAction Stop

    if (-not (Get-Command Format-TerminalIcons -ErrorAction SilentlyContinue)) {
        throw 'Terminal-Icons imported but its expected command is unavailable.'
    }

    Write-Success (Get-Text 'ModuleDone')
}

# ============================================================
# THEME
# ============================================================

function Install-Theme {

    Write-Step (Get-Text 'Theme')

    if (-not (Test-Path $ThemeDirectory)) {
        New-Item -ItemType Directory -Path $ThemeDirectory -Force | Out-Null
    }

    $TemporaryTheme = "$ThemePath.download"

    Invoke-WebRequest `
        -Uri $ThemeUrl `
        -OutFile $TemporaryTheme `
        -UseBasicParsing

    if (
        -not (Test-Path $TemporaryTheme) -or
        (Get-Item $TemporaryTheme).Length -lt 100
    ) {
        throw 'Theme download failed or file is incomplete.'
    }

    # Validate JSON before replacing existing theme.
    $ThemeContent = Get-Content $TemporaryTheme -Raw
    $null = ConvertFrom-Json $ThemeContent -ErrorAction Stop

    Move-Item -LiteralPath $TemporaryTheme -Destination $ThemePath -Force

    Write-Success 'Theme downloaded and validated.'
}

# ============================================================
# PROFILE BACKUP AND REPAIR
# ============================================================

function Configure-Profile {

    Write-Step (Get-Text 'Profile')

    $ProfileDirectory = Split-Path $ProfilePath

    if (-not (Test-Path $ProfileDirectory)) {
        New-Item -ItemType Directory -Path $ProfileDirectory -Force | Out-Null
    }

    if (-not (Test-Path $ProfilePath)) {
        New-Item -ItemType File -Path $ProfilePath -Force | Out-Null
    }

    $Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'

    $BackupPath = "$ProfilePath.backup-$Timestamp"

    Copy-Item -LiteralPath $ProfilePath -Destination $BackupPath -Force

    Write-Success (Get-Text 'Backup')

    $ProfileContent = Get-Content $ProfilePath -Raw

    if ($null -eq $ProfileContent) {
        $ProfileContent = ''
    }

    # Remove previous installer-managed block.
    $ManagedPattern = '(?s)# >>> OMP-AUTOINSTALLER START >>>.*?# <<< OMP-AUTOINSTALLER END <<<'

    $ProfileContent = [regex]::Replace(
        $ProfileContent,
        $ManagedPattern,
        ''
    )

    # Remove old Terminal-Icons lazy loader.
    $LazyPattern = '(?s)### TERMINAL-ICONS LAZY LOAD ###.*?### TERMINAL-ICONS LAZY LOAD END ###'

    $ProfileContent = [regex]::Replace(
        $ProfileContent,
        $LazyPattern,
        ''
    )

    # Remove previous direct Terminal-Icons imports.
    $ProfileContent = [regex]::Replace(
        $ProfileContent,
        '(?m)^\s*Import-Module\s+Terminal-Icons.*(?:\r?\n|$)',
        ''
    )

    $ManagedBlock = @"

$StartMarker

# Terminal-Icons
try {
    Import-Module Terminal-Icons -ErrorAction Stop
}
catch {
    Write-Warning "Terminal-Icons could not be loaded: `$(`$_.Exception.Message)"
}

# Oh My Posh
`$ompConfig = "$ThemePath"

if (Get-Command oh-my-posh.exe -ErrorAction SilentlyContinue) {
    if (Test-Path -LiteralPath `$ompConfig) {
        oh-my-posh init pwsh --config `$ompConfig | Invoke-Expression
    }
}

$EndMarker

"@

    $NewContent = $ProfileContent.TrimEnd() + "`r`n" + $ManagedBlock

    Set-Content `
        -LiteralPath $ProfilePath `
        -Value $NewContent `
        -Encoding UTF8

    Write-Success 'PowerShell profile updated.'
}

# ============================================================
# VERIFICATION
# ============================================================

function Test-Installation {

    Write-Title 'INSTALLATION VERIFICATION'

    $Failed = $false

    # PowerShell
    if ($PSVersionTable.PSVersion.Major -ge 7) {
        Write-Success "PowerShell $($PSVersionTable.PSVersion)"
    }
    else {
        Write-Failure 'PowerShell version is lower than 7.'
        $Failed = $true
    }

    # Oh My Posh
    if (Get-Command oh-my-posh.exe -ErrorAction SilentlyContinue) {
        Write-Success 'Oh My Posh executable found.'

        try {
            $VersionOutput = & oh-my-posh.exe version 2>&1
            Write-Host "       $VersionOutput" -ForegroundColor Gray
        }
        catch {
            Write-WarningMessage 'Could not read Oh My Posh version.'
        }
    }
    else {
        Write-Failure 'Oh My Posh executable missing.'
        $Failed = $true
    }

    # Terminal Icons
    try {
        Import-Module Terminal-Icons -Force -ErrorAction Stop

        if (Get-Command Format-TerminalIcons -ErrorAction SilentlyContinue) {
            Write-Success 'Terminal-Icons imported successfully.'
        }
        else {
            throw 'Expected command not found.'
        }
    }
    catch {
        Write-Failure "Terminal-Icons error: $($_.Exception.Message)"
        $Failed = $true
    }

    # Theme
    if (Test-Path $ThemePath) {
        try {
            $null = ConvertFrom-Json (Get-Content $ThemePath -Raw)
            Write-Success 'Theme JSON valid.'
        }
        catch {
            Write-Failure 'Theme JSON is invalid.'
            $Failed = $true
        }
    }
    else {
        Write-Failure 'Theme file missing.'
        $Failed = $true
    }

    # Profile
    if (Test-Path $ProfilePath) {
        Write-Success "Profile found: $ProfilePath"
    }
    else {
        Write-Failure 'PowerShell profile missing.'
        $Failed = $true
    }

    return (-not $Failed)
}

# ============================================================
# MAIN
# ============================================================

try {

    $Language = Select-Language

    Write-Title (Get-Text 'Title')

    Write-Step (Get-Text 'Checking')

    # Bootstrap PowerShell 7 if necessary.
    if ($PSVersionTable.PSVersion.Major -lt 7) {

        Write-WarningMessage 'Windows PowerShell 5.1 detected.'

        if (-not (Test-InternetConnection)) {
            throw 'Internet connection is required to install PowerShell 7.'
        }

        $PwshPath = Install-PowerShell7

        Restart-InPowerShell7
    }

    Write-Success (Get-Text 'PS7')

    # Make sure execution is happening in PowerShell 7.
    if ($PSVersionTable.PSVersion.Major -lt 7) {
        throw 'PowerShell 7 bootstrap failed.'
    }

    if (-not (Test-InternetConnection)) {
        throw 'Internet connection is required.'
    }

    # Install components.
    Install-OhMyPosh

    Install-TerminalIcons

    Install-Theme

    Configure-Profile

    # Final verification.
    $Result = Test-Installation

    if (-not $Result) {
        throw 'One or more installation checks failed.'
    }

    Write-Title (Get-Text 'Done')

    Write-Host 'Installation summary:' -ForegroundColor Cyan
    Write-Host " PowerShell:    $($PSVersionTable.PSVersion)"
    Write-Host ' Oh My Posh:    Installed'
    Write-Host ' Terminal-Icons: Installed'
    Write-Host " Theme:         $ThemeName"
    Write-Host " Profile:       $ProfilePath"

    Write-Host ''
    Write-Success 'Restart PowerShell to load the new profile.'
    Write-Host ''

    Pause-Installer

}
catch {

    Write-Host ''
    Write-Title (Get-Text 'Error')

    Write-Failure $_.Exception.Message

    Write-Host ''
    Write-Host 'Detailed error:' -ForegroundColor Yellow

    $_ | Format-List * -Force

    if ($_.ScriptStackTrace) {
        Write-Host $_.ScriptStackTrace -ForegroundColor DarkGray
    }

    Pause-Installer

    exit 1
}
