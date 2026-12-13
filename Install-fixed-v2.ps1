
#requires -Version 5.1

<#
    OH MY POSH AUTOINSTALLER
    Version: 3.1.0

    Supported:
      - Windows PowerShell 5.1
      - PowerShell 7+

    Features:
      - Automatic PowerShell 7 installation
      - Automatic restart and continuation in PowerShell 7
      - Automatic Oh My Posh installation using WinGet
      - Terminal-Icons installation and import verification
      - Theme download and JSON validation
      - Safe PowerShell profile modification
      - Profile and broken module backups
      - Removal of previous broken lazy-loader configuration
      - Final installation verification
#>

param(
    [ValidateSet('pl', 'en')]
    [string]$Language
)

$ErrorActionPreference = 'Stop'

# ============================================================
# CONFIGURATION
# ============================================================

$ScriptVersion = '3.1.0'

$ThemeName = 'jandedobbeleer.omp.json'

$ThemeUrl = 'https://raw.githubusercontent.com/JanDeDobbeleer/oh-my-posh/main/themes/jandedobbeleer.omp.json'

$ReleaseApi = 'https://api.github.com/repos/PowerShell/PowerShell/releases/latest'

$InstallerUrl = 'https://raw.githubusercontent.com/Hiheys/Oh-my-posh-AutoInstaller/main/Install.ps1'

$ThemeDirectory = Join-Path $HOME 'Documents\PowerShell\PoshThemes'

$ThemePath = Join-Path $ThemeDirectory $ThemeName

$ModuleName = 'Terminal-Icons'

$ProfilePath = $PROFILE

$StartMarker = '# >>> OMP-AUTOINSTALLER START >>>'
$EndMarker = '# <<< OMP-AUTOINSTALLER END <<<'

# ============================================================
# TLS
# ============================================================

try {
    [Net.ServicePointManager]::SecurityProtocol = `
        [Net.ServicePointManager]::SecurityProtocol -bor `
        [Net.SecurityProtocolType]::Tls12
}
catch {
    # PowerShell 7 may use a different networking stack.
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

if (-not $Language) {
    $Language = Select-Language
}

# ============================================================
# MESSAGES
# ============================================================

$Messages = @{
    pl = @{
        Title = 'INSTALATOR OH MY POSH'
        Version = 'Wersja instalatora'
        Checking = 'Sprawdzanie wymagan systemowych...'
        Internet = 'Sprawdzanie polaczenia internetowego...'
        InternetOK = 'Polaczenie internetowe dziala.'
        InternetError = 'Brak polaczenia internetowego.'
        OldPS = 'Wykryto Windows PowerShell 5.1 lub starszy.'
        DownloadPS = 'Pobieranie najnowszego PowerShell 7...'
        InstallPS = 'Instalowanie PowerShell 7...'
        RestartPS = 'Uruchamianie PowerShell 7 i automatyczne wznawianie instalacji...'
        PSOK = 'PowerShell 7 jest gotowy.'
        OMP = 'Sprawdzanie Oh My Posh...'
        OMPInstall = 'Instalowanie Oh My Posh przez WinGet...'
        OMPOK = 'Oh My Posh jest zainstalowany.'
        Module = 'Sprawdzanie Terminal-Icons...'
        ModuleInstall = 'Instalowanie Terminal-Icons...'
        ModuleOK = 'Terminal-Icons zostal poprawnie zaladowany.'
        Theme = 'Pobieranie motywu...'
        ThemeOK = 'Motyw zostal pobrany i sprawdzony.'
        Profile = 'Konfigurowanie profilu PowerShell...'
        Backup = 'Utworzono kopie zapasowa profilu.'
        ProfileOK = 'Profil zostal skonfigurowany.'
        Verify = 'Weryfikacja instalacji...'
        Done = 'INSTALACJA ZAKONCZONA POMYSLNIE'
        Error = 'WYSTAPIL BLAD INSTALATORA'
        RestartTerminal = 'Uruchom ponownie terminal, aby zaladowac konfiguracje.'
        PressEnter = 'Nacisnij Enter, aby zakonczyc'
    }

    en = @{
        Title = 'OH MY POSH INSTALLER'
        Version = 'Installer version'
        Checking = 'Checking system requirements...'
        Internet = 'Checking internet connection...'
        InternetOK = 'Internet connection available.'
        InternetError = 'No internet connection.'
        OldPS = 'Windows PowerShell 5.1 or older detected.'
        DownloadPS = 'Downloading latest PowerShell 7...'
        InstallPS = 'Installing PowerShell 7...'
        RestartPS = 'Starting PowerShell 7 and automatically resuming installation...'
        PSOK = 'PowerShell 7 is ready.'
        OMP = 'Checking Oh My Posh...'
        OMPInstall = 'Installing Oh My Posh using WinGet...'
        OMPOK = 'Oh My Posh is installed.'
        Module = 'Checking Terminal-Icons...'
        ModuleInstall = 'Installing Terminal-Icons...'
        ModuleOK = 'Terminal-Icons imported successfully.'
        Theme = 'Downloading theme...'
        ThemeOK = 'Theme downloaded and validated.'
        Profile = 'Configuring PowerShell profile...'
        Backup = 'Profile backup created.'
        ProfileOK = 'Profile configured.'
        Verify = 'Verifying installation...'
        Done = 'INSTALLATION COMPLETED SUCCESSFULLY'
        Error = 'INSTALLER ERROR'
        RestartTerminal = 'Restart the terminal to load the configuration.'
        PressEnter = 'Press Enter to exit'
    }
}

function Get-Message {
    param([string]$Key)
    return $Messages[$Language][$Key]
}

# ============================================================
# CONSOLE
# ============================================================

function Write-Title {
    param([string]$Text)

    Write-Host ''
    Write-Host '============================================================' -ForegroundColor DarkCyan
    Write-Host " $Text" -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor DarkCyan
    Write-Host ''
}

function Write-Step {
    param([string]$Text)

    Write-Host '[INFO] ' -ForegroundColor Cyan -NoNewline
    Write-Host $Text
}

function Write-OK {
    param([string]$Text)

    Write-Host '[ OK ] ' -ForegroundColor Green -NoNewline
    Write-Host $Text
}

function Write-Warn {
    param([string]$Text)

    Write-Host '[WARN] ' -ForegroundColor Yellow -NoNewline
    Write-Host $Text
}

function Write-Err {
    param([string]$Text)

    Write-Host '[ERROR] ' -ForegroundColor Red -NoNewline
    Write-Host $Text
}

function Pause-Installer {
    Write-Host ''
    Read-Host (Get-Message 'PressEnter') | Out-Null
}

# ============================================================
# ADMINISTRATOR
# ============================================================

function Test-Administrator {

    $Identity = [Security.Principal.WindowsIdentity]::GetCurrent()

    $Principal = New-Object Security.Principal.WindowsPrincipal($Identity)

    return $Principal.IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator
    )
}

# ============================================================
# INTERNET
# ============================================================

function Test-Internet {

    Write-Step (Get-Message 'Internet')

    try {
        $Response = Invoke-WebRequest `
            -Uri 'https://api.github.com' `
            -Method Get `
            -TimeoutSec 20 `
            -UseBasicParsing

        if ($Response.StatusCode -ge 200 -and $Response.StatusCode -lt 400) {
            Write-OK (Get-Message 'InternetOK')
            return $true
        }
    }
    catch {
        Write-Err (Get-Message 'InternetError')
        Write-Err $_.Exception.Message
        return $false
    }

    return $false
}

# ============================================================
# POWERSHELL ARCHITECTURE
# ============================================================

function Get-PowerShellArchitecture {

    $Architecture = $env:PROCESSOR_ARCHITEW6432

    if (-not $Architecture) {
        $Architecture = $env:PROCESSOR_ARCHITECTURE
    }

    switch -Regex ($Architecture) {
        '^ARM64$' {
            return 'win-arm64'
        }

        '^AMD64$' {
            return 'win-x64'
        }

        '^x86$' {
            return 'win-x86'
        }
    }

    if ([Environment]::Is64BitOperatingSystem) {
        return 'win-x64'
    }

    return 'win-x86'
}

# ============================================================
# FIND POWERSHELL 7
# ============================================================

function Find-PowerShell7 {

    $Candidates = @(
        "$env:ProgramFiles\PowerShell\7\pwsh.exe",
        "${env:ProgramFiles(x86)}\PowerShell\7\pwsh.exe",
        "$env:LOCALAPPDATA\Programs\PowerShell\7\pwsh.exe"
    )

    foreach ($Candidate in $Candidates) {

        if (
            -not [string]::IsNullOrWhiteSpace($Candidate) -and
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

# ============================================================
# DOWNLOAD POWERSHELL MSI
# ============================================================

function Install-PowerShell7 {

    Write-Title 'POWERSHELL 7 BOOTSTRAP'

    $Architecture = Get-PowerShellArchitecture

    Write-OK "Architecture: $Architecture"

    Write-Step (Get-Message 'DownloadPS')

    $Headers = @{
        'User-Agent' = 'OhMyPosh-AutoInstaller'
        'Accept' = 'application/vnd.github+json'
    }

    $Release = Invoke-RestMethod `
        -Uri $ReleaseApi `
        -Headers $Headers `
        -TimeoutSec 30

    if (-not $Release.tag_name) {
        throw 'GitHub API did not return a release version.'
    }

    $Version = $Release.tag_name -replace '^v', ''

    $MsiName = "PowerShell-$Version-$Architecture.msi"

    $MsiUrl = $null

    # First: find exact MSI in GitHub release assets.
    if ($Release.assets) {

        $Asset = $Release.assets |
            Where-Object {
                $_.name -ieq $MsiName
            } |
            Select-Object -First 1

        if ($Asset) {
            $MsiUrl = $Asset.browser_download_url
        }
    }

    # Second: construct official download URL.
    if (-not $MsiUrl) {

        $MsiUrl = "https://github.com/PowerShell/PowerShell/releases/download/v$Version/$MsiName"

        Write-Warn 'Exact MSI asset not found in API response. Trying direct release URL.'
    }

    $MsiPath = Join-Path $env:TEMP $MsiName

    if (Test-Path $MsiPath) {
        Remove-Item $MsiPath -Force
    }

    Write-Step "Downloading: $MsiName"

    Write-Host "URL: $MsiUrl" -ForegroundColor DarkGray

    try {
        Invoke-WebRequest `
            -Uri $MsiUrl `
            -OutFile $MsiPath `
            -UseBasicParsing `
            -TimeoutSec 300
    }
    catch {
        throw "PowerShell MSI download failed. URL: $MsiUrl. Details: $($_.Exception.Message)"
    }

    if (-not (Test-Path $MsiPath)) {
        throw 'Downloaded MSI file does not exist.'
    }

    $File = Get-Item $MsiPath

    if ($File.Length -lt 1MB) {
        throw "Downloaded MSI is too small: $($File.Length) bytes."
    }

    # Verify file signature.
    $Signature = Get-AuthenticodeSignature -FilePath $MsiPath

    if ($Signature.Status -ne 'Valid') {
        throw "PowerShell MSI signature verification failed: $($Signature.Status)"
    }

    if ($Signature.SignerCertificate.Subject -notmatch 'Microsoft') {
        throw 'Downloaded MSI is not signed by Microsoft.'
    }

    Write-OK "Downloaded and verified PowerShell $Version MSI."

    Write-Step (Get-Message 'InstallPS')

    $MsiArguments = "/i `"$MsiPath`" /qn /norestart ADD_PATH=1 REGISTER_MANIFEST=1"

    $Process = Start-Process `
        -FilePath "$env:SystemRoot\System32\msiexec.exe" `
        -ArgumentList $MsiArguments `
        -Verb RunAs `
        -Wait `
        -PassThru

    if ($Process.ExitCode -notin @(0, 3010)) {
        throw "PowerShell MSI installation failed. Exit code: $($Process.ExitCode)"
    }

    Remove-Item $MsiPath -Force -ErrorAction SilentlyContinue

    $PwshPath = Find-PowerShell7

    if (-not $PwshPath) {
        throw 'PowerShell 7 installation completed but pwsh.exe could not be found.'
    }

    $InstalledVersion = & $PwshPath -NoProfile -Command '$PSVersionTable.PSVersion.ToString()'

    Write-OK "PowerShell $InstalledVersion installed."
    
    return $PwshPath
}

# ============================================================
# AUTOMATIC RESTART AND CONTINUATION
# ============================================================

function Restart-InPowerShell7 {

    $PwshPath = Find-PowerShell7

    if (-not $PwshPath) {
        throw 'Cannot find PowerShell 7 executable.'
    }

    $RestartScript = Join-Path $env:TEMP 'OMP-AutoInstaller-Resume.ps1'

    # Prefer copying the currently executing script.
    if (
        $PSCommandPath -and
        (Test-Path -LiteralPath $PSCommandPath)
    ) {
        Copy-Item `
            -LiteralPath $PSCommandPath `
            -Destination $RestartScript `
            -Force
    }
    else {
        Write-Step 'Downloading installer for continuation...'

        Invoke-WebRequest `
            -Uri $InstallerUrl `
            -OutFile $RestartScript `
            -UseBasicParsing
    }

    if (-not (Test-Path $RestartScript)) {
        throw 'Could not prepare installer continuation script.'
    }

    Write-Step (Get-Message 'RestartPS')

    $Arguments = @(
        '-NoLogo'
        '-NoProfile'
        '-ExecutionPolicy'
        'Bypass'
        '-File'
        "`"$RestartScript`""
        '-Language'
        $Language
    )

    $Process = Start-Process `
        -FilePath $PwshPath `
        -ArgumentList $Arguments `
        -Wait `
        -PassThru

    Remove-Item $RestartScript -Force -ErrorAction SilentlyContinue

    if ($Process.ExitCode -ne 0) {
        throw "Resumed installer failed with exit code $($Process.ExitCode)."
    }

    exit 0
}

# ============================================================
# INSTALL OH MY POSH
# ============================================================

function Refresh-ProcessPath {

    $MachinePath = [Environment]::GetEnvironmentVariable('PATH', 'Machine')
    $UserPath = [Environment]::GetEnvironmentVariable('PATH', 'User')

    $env:PATH = "$MachinePath;$UserPath"
}

function Install-OhMyPosh {

    Write-Step (Get-Message 'OMP')

    $Command = Get-Command oh-my-posh.exe -ErrorAction SilentlyContinue

    if ($Command) {
        Write-OK (Get-Message 'OMPOK')
        return
    }

    $Winget = Get-Command winget.exe -ErrorAction SilentlyContinue

    if (-not $Winget) {
        throw 'WinGet is unavailable. Install Microsoft App Installer and run the installer again.'
    }

    Write-Step (Get-Message 'OMPInstall')

    $Process = Start-Process `
        -FilePath $Winget.Source `
        -ArgumentList @(
            'install'
            '--id'
            'JanDeDobbeleer.OhMyPosh'
            '--exact'
            '--source'
            'winget'
            '--silent'
            '--accept-package-agreements'
            '--accept-source-agreements'
        ) `
        -Wait `
        -PassThru

    if ($Process.ExitCode -ne 0) {
        throw "WinGet installation of Oh My Posh failed. Exit code: $($Process.ExitCode)"
    }

    Refresh-ProcessPath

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
        throw 'Oh My Posh installation reported success but executable is missing from PATH.'
    }

    Write-OK (Get-Message 'OMPOK')
}

# ============================================================
# INSTALL TERMINAL-ICONS
# ============================================================

function Install-TerminalIcons {

    Write-Step (Get-Message 'Module')

    # First try importing the existing module.
    try {

        Import-Module Terminal-Icons -Force -ErrorAction Stop

        if (Get-Command Format-TerminalIcons -ErrorAction SilentlyContinue) {
            Write-OK (Get-Message 'ModuleOK')
            return
        }
    }
    catch {
        Write-Warn "Existing Terminal-Icons import failed: $($_.Exception.Message)"
    }

    Write-Step (Get-Message 'ModuleInstall')

    # Install NuGet provider if needed.
    if (-not (Get-PackageProvider -Name NuGet -ListAvailable -ErrorAction SilentlyContinue)) {

        Install-PackageProvider `
            -Name NuGet `
            -MinimumVersion 2.8.5.201 `
            -Scope CurrentUser `
            -Force | Out-Null
    }

    # Ensure PSGallery exists.
    if (-not (Get-PSRepository -Name PSGallery -ErrorAction SilentlyContinue)) {
        Register-PSRepository -Default
    }

    Set-PSRepository `
        -Name PSGallery `
        -InstallationPolicy Trusted

    # Preserve old installation instead of deleting it.
    $UserModuleDirectory = Join-Path $HOME 'Documents\PowerShell\Modules\Terminal-Icons'

    if (Test-Path $UserModuleDirectory) {

        $BackupName = 'Terminal-Icons.backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss')

        $BackupPath = Join-Path (Split-Path $UserModuleDirectory) $BackupName

        Write-Warn 'Backing up existing Terminal-Icons installation.'

        Move-Item `
            -LiteralPath $UserModuleDirectory `
            -Destination $BackupPath `
            -Force
    }

    Install-Module `
        -Name Terminal-Icons `
        -Repository PSGallery `
        -Scope CurrentUser `
        -Force `
        -AllowClobber

    Import-Module Terminal-Icons -Force -ErrorAction Stop

    if (-not (Get-Command Format-TerminalIcons -ErrorAction SilentlyContinue)) {
        throw 'Terminal-Icons installed but Format-TerminalIcons command is missing.'
    }

    Write-OK (Get-Message 'ModuleOK')
}

# ============================================================
# INSTALL THEME
# ============================================================

function Install-Theme {

    Write-Step (Get-Message 'Theme')

    if (-not (Test-Path $ThemeDirectory)) {
        New-Item `
            -ItemType Directory `
            -Path $ThemeDirectory `
            -Force | Out-Null
    }

    $TemporaryPath = "$ThemePath.download"

    Invoke-WebRequest `
        -Uri $ThemeUrl `
        -OutFile $TemporaryPath `
        -UseBasicParsing `
        -TimeoutSec 60

    if (-not (Test-Path $TemporaryPath)) {
        throw 'Theme file was not downloaded.'
    }

    $ThemeContent = Get-Content $TemporaryPath -Raw

    if ($ThemeContent.Length -lt 100) {
        throw 'Downloaded theme is unexpectedly small.'
    }

    try {
        $null = ConvertFrom-Json $ThemeContent -ErrorAction Stop
    }
    catch {
        Remove-Item $TemporaryPath -Force -ErrorAction SilentlyContinue
        throw "Theme JSON validation failed: $($_.Exception.Message)"
    }

    Move-Item `
        -LiteralPath $TemporaryPath `
        -Destination $ThemePath `
        -Force

    Write-OK (Get-Message 'ThemeOK')
}

# ============================================================
# PROFILE CONFIGURATION
# ============================================================

function Configure-Profile {

    Write-Step (Get-Message 'Profile')

    $ProfileDirectory = Split-Path $ProfilePath

    if (-not (Test-Path $ProfileDirectory)) {
        New-Item `
            -ItemType Directory `
            -Path $ProfileDirectory `
            -Force | Out-Null
    }

    if (-not (Test-Path $ProfilePath)) {
        New-Item `
            -ItemType File `
            -Path $ProfilePath `
            -Force | Out-Null
    }

    $Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'

    $BackupPath = "$ProfilePath.backup-$Timestamp"

    Copy-Item `
        -LiteralPath $ProfilePath `
        -Destination $BackupPath `
        -Force

    Write-OK (Get-Message 'Backup')

    $ProfileContent = Get-Content $ProfilePath -Raw

    if ($null -eq $ProfileContent) {
        $ProfileContent = ''
    }

    # Remove previous installer-managed block.
    $ProfileContent = [regex]::Replace(
        $ProfileContent,
        '(?s)# >>> OMP-AUTOINSTALLER START >>>.*?# <<< OMP-AUTOINSTALLER END <<<',
        ''
    )

    # Remove the old custom lazy loader.
    $ProfileContent = [regex]::Replace(
        $ProfileContent,
        '(?s)### TERMINAL-ICONS LAZY LOAD ###.*?### TERMINAL-ICONS LAZY LOAD END ###',
        ''
    )

    # Remove old OMP configuration block.
    $ProfileContent = [regex]::Replace(
        $ProfileContent,
        '(?s)### OMP CONFIG START ###.*?### OMP CONFIG END ###',
        ''
    )

    # Remove direct old Terminal-Icons imports.
    $ProfileContent = [regex]::Replace(
        $ProfileContent,
        '(?m)^\s*Import-Module\s+Terminal-Icons\b.*(?:\r?\n|$)',
        ''
    )

    # Escape single quotes in file path.
    $SafeThemePath = $ThemePath.Replace("'", "''")

    $ManagedBlock = @'

# >>> OMP-AUTOINSTALLER START >>>

# Terminal-Icons
try {
    Import-Module Terminal-Icons -ErrorAction Stop
}
catch {
    Write-Warning "Terminal-Icons could not be loaded: $($_.Exception.Message)"
}

# Oh My Posh
$ompConfig = '__THEME_PATH__'

if (Get-Command oh-my-posh.exe -ErrorAction SilentlyContinue) {
    if (Test-Path -LiteralPath $ompConfig) {
        oh-my-posh init pwsh --config $ompConfig | Invoke-Expression
    }
}

# <<< OMP-AUTOINSTALLER END <<<

'@

    $ManagedBlock = $ManagedBlock.Replace('__THEME_PATH__', $SafeThemePath)

    $NewContent = $ProfileContent.TrimEnd() + "`r`n`r`n" + $ManagedBlock

    Set-Content `
        -LiteralPath $ProfilePath `
        -Value $NewContent `
        -Encoding UTF8

    # Check profile syntax without executing it.
    $Tokens = $null
    $ParseErrors = $null

    $null = [System.Management.Automation.Language.Parser]::ParseFile(
        $ProfilePath,
        [ref]$Tokens,
        [ref]$ParseErrors
    )

    if ($ParseErrors.Count -gt 0) {
        $Details = ($ParseErrors | ForEach-Object { $_.Message }) -join '; '
        throw "PowerShell profile contains syntax errors: $Details"
    }

    Write-OK (Get-Message 'ProfileOK')
}

# ============================================================
# FINAL VERIFICATION
# ============================================================

function Test-Installation {

    Write-Title (Get-Message 'Verify')

    $Failed = $false

    # PowerShell version.
    if ($PSVersionTable.PSVersion.Major -ge 7) {
        Write-OK "PowerShell $($PSVersionTable.PSVersion)"
    }
    else {
        Write-Err 'PowerShell 7 not detected.'
        $Failed = $true
    }

    # Oh My Posh.
    $OMP = Get-Command oh-my-posh.exe -ErrorAction SilentlyContinue

    if ($OMP) {
        Write-OK 'Oh My Posh executable found.'

        try {
            $OMPVersion = & $OMP.Source version 2>&1
            Write-Host "       $OMPVersion" -ForegroundColor Gray
        }
        catch {
            Write-Warn 'Could not read Oh My Posh version.'
        }
    }
    else {
        Write-Err 'Oh My Posh executable not found.'
        $Failed = $true
    }

    # Terminal-Icons.
    try {
        Import-Module Terminal-Icons -Force -ErrorAction Stop

        if (Get-Command Format-TerminalIcons -ErrorAction SilentlyContinue) {
            Write-OK 'Terminal-Icons import verified.'
        }
        else {
            throw 'Format-TerminalIcons command not found.'
        }
    }
    catch {
        Write-Err "Terminal-Icons: $($_.Exception.Message)"
        $Failed = $true
    }

    # Theme.
    if (Test-Path $ThemePath) {
        try {
            $null = ConvertFrom-Json (Get-Content $ThemePath -Raw) -ErrorAction Stop
            Write-OK 'Theme JSON valid.'
        }
        catch {
            Write-Err 'Theme JSON invalid.'
            $Failed = $true
        }
    }
    else {
        Write-Err 'Theme file missing.'
        $Failed = $true
    }

    # Profile syntax.
    if (Test-Path $ProfilePath) {

        $Tokens = $null
        $ParseErrors = $null

        $null = [System.Management.Automation.Language.Parser]::ParseFile(
            $ProfilePath,
            [ref]$Tokens,
            [ref]$ParseErrors
        )

        if ($ParseErrors.Count -eq 0) {
            Write-OK 'Profile syntax valid.'
        }
        else {
            Write-Err 'Profile contains syntax errors.'
            $Failed = $true
        }
    }
    else {
        Write-Err 'Profile missing.'
        $Failed = $true
    }

    return (-not $Failed)
}

# ============================================================
# MAIN
# ============================================================

try {

    Write-Title (Get-Message 'Title')

    Write-Host "$(Get-Message 'Version'): $ScriptVersion" -ForegroundColor DarkGray
    Write-Host "PowerShell: $($PSVersionTable.PSVersion)" -ForegroundColor DarkGray

    Write-Step (Get-Message 'Checking')

    if (-not (Test-Internet)) {
        throw 'Internet connection is required.'
    }

    # PowerShell 7 bootstrap.
    if ($PSVersionTable.PSVersion.Major -lt 7) {

        Write-Warn (Get-Message 'OldPS')

        $null = Install-PowerShell7

        Restart-InPowerShell7
    }

    Write-OK (Get-Message 'PSOK')

    # Install required components.
    Install-OhMyPosh

    Install-TerminalIcons

    Install-Theme

    Configure-Profile

    # Verify everything.
    $InstallationOK = Test-Installation

    if (-not $InstallationOK) {
        throw 'One or more installation checks failed.'
    }

    Write-Title (Get-Message 'Done')

    Write-Host "PowerShell:     $($PSVersionTable.PSVersion)" -ForegroundColor Green
    Write-Host 'Oh My Posh:     Installed' -ForegroundColor Green
    Write-Host 'Terminal-Icons: Installed' -ForegroundColor Green
    Write-Host "Theme:          $ThemeName" -ForegroundColor Green
    Write-Host "Profile:        $ProfilePath" -ForegroundColor Green

    Write-Host ''
    Write-OK (Get-Message 'RestartTerminal')

    Pause-Installer
}
catch {

    Write-Host ''
    Write-Title (Get-Message 'Error')

    Write-Err $_.Exception.Message

    Write-Host ''
    Write-Host 'Detailed error information:' -ForegroundColor Yellow

    $_ | Format-List * -Force

    if ($_.ScriptStackTrace) {
        Write-Host ''
        Write-Host 'Stack trace:' -ForegroundColor DarkGray
        Write-Host $_.ScriptStackTrace -ForegroundColor DarkGray
    }

    Pause-Installer

    exit 1
}
