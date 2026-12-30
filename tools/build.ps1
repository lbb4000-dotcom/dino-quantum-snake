[CmdletBinding()]
param(
    [switch]$FirstBuild,
    [ValidateSet('local', 'github', 'rustore', 'all')]
    [string]$Profile = 'local',
    [string]$Kit = $env:DINO_KIT,
    [string]$Godot = $env:DINO_GODOT,
    [string]$Python = $env:DINO_PYTHON,
    [string]$ManifestUrl = $env:DINO_MANIFEST_URL,
    [string]$FallbackManifestUrl = $env:DINO_FALLBACK_MANIFEST_URL,
    [string]$DonateUrl = $env:DINO_DONATE_URL,
    [string]$ReleaseApkUrl = $env:DINO_RELEASE_APK_URL
)
# Portable local/CI build for the Godot 4.4.1 Android export.
# Tool locations come from parameters or DINO_* environment variables; nothing is tied to a user profile.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot

if ([string]::IsNullOrWhiteSpace($Kit)) {
    $base = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { $HOME }
    $Kit = Join-Path $base 'DinoQuantumKit'
}
if ([string]::IsNullOrWhiteSpace($Godot)) { $Godot = Join-Path $Kit 'Godot_v4.4.1-stable_win64_console.exe' }
if (!(Test-Path -LiteralPath $Godot -PathType Leaf)) {
    throw "Godot 4.4.1 console executable not found at '$Godot'. Pass -Godot or set DINO_GODOT."
}
if ([string]::IsNullOrWhiteSpace($Python)) {
    foreach ($candidate in @('python', 'python3', 'py')) {
        $command = Get-Command $candidate -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($command -and $command.Source -and (Test-Path -LiteralPath $command.Source -PathType Leaf)) { $Python = $command.Source; break }
    }
}
if ([string]::IsNullOrWhiteSpace($Python) -or !(Test-Path -LiteralPath $Python -PathType Leaf)) {
    throw "Python 3 was not found. Pass -Python or set DINO_PYTHON to a Python with Pillow installed."
}
if ([string]::IsNullOrWhiteSpace($env:JAVA_HOME) -or !(Test-Path -LiteralPath (Join-Path $env:JAVA_HOME 'bin/java.exe'))) {
    $jdk = Get-ChildItem (Join-Path $Kit 'jdk-17*') -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
    if (!$jdk) { throw "JDK 17 not found in '$Kit'. Set JAVA_HOME or -Kit." }
    $env:JAVA_HOME = $jdk.FullName
}
if ([string]::IsNullOrWhiteSpace($env:ANDROID_HOME) -or !(Test-Path -LiteralPath $env:ANDROID_HOME)) {
    $sdk = Join-Path $Kit 'sdk'
    if (!(Test-Path -LiteralPath $sdk)) { throw "Android SDK not found in '$Kit'. Set ANDROID_HOME or -Kit." }
    $env:ANDROID_HOME = $sdk
}
$env:PYTHONIOENCODING = 'utf-8'

$primaryManifest = 'https://mamazanuda.ru/dino-snake/version.json'
$githubManifest = 'https://github.com/lbb4000-dotcom/dino-quantum-snake/releases/latest/download/version.json'
$donateDefault = 'https://mamazanuda.ru/dino-snake/'
$config = Join-Path $root 'project.godot'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$originalBytes = [IO.File]::ReadAllBytes($config)
$hadReleaseUrl = Test-Path Env:RELEASE_APK_URL
$previousReleaseUrl = $env:RELEASE_APK_URL

function Invoke-BuildTool([string]$program, [string[]]$arguments) {
    # Godot prints harmless ObjectDB/resource notices to stderr on exit with code 0.
    # Keep native stderr as diagnostics instead of letting Windows PowerShell turn it into a terminating error.
    $ErrorActionPreference = 'Continue'
    & $program @arguments 2>&1 | ForEach-Object { Write-Host ($_ | Out-String).TrimEnd() }
    if ($LASTEXITCODE -ne 0) { throw "Failed $program ($LASTEXITCODE)" }
}

function Set-QuotedSetting([string]$text, [string]$key, [string]$value) {
    if ($value -match '["\r\n]') { throw "Unsupported character in $key" }
    $pattern = '(?m)^' + [regex]::Escape($key) + '="[^"\r\n]*"'
    $found = [regex]::Matches($text, $pattern)
    if ($found.Count -ne 1) { throw "project.godot: expected exactly one $key setting, found $($found.Count)" }
    $m = $found[0]
    return $text.Substring(0, $m.Index) + $key + '="' + $value + '"' + $text.Substring($m.Index + $m.Length)
}

function Set-ProjectProfile([string]$channel, [string]$manifest, [string]$fallback, [string]$donate) {
    # Always start from the byte-exact clean source so one profile cannot leak into the next one.
    # Both release channels embed the fast RF mirror as primary and GitHub Releases as fallback.
    [IO.File]::WriteAllBytes($config, $originalBytes)
    $text = [IO.File]::ReadAllText($config, [Text.Encoding]::UTF8)
    $text = Set-QuotedSetting $text 'store_channel' $channel
    $text = Set-QuotedSetting $text 'manifest_url' $manifest
    $text = Set-QuotedSetting $text 'fallback_manifest_url' $fallback
    $text = Set-QuotedSetting $text 'donate_url' $donate
    [IO.File]::WriteAllText($config, $text, $utf8)
}

foreach ($dir in 'build', 'keystore') {
    [void][IO.Directory]::CreateDirectory("$root/$dir")
    [IO.File]::WriteAllText("$root/$dir/.gdignore", '')
}

# Regression tests always run on the clean default source (github channel, no manifest URL).
Invoke-BuildTool $Godot @('--headless', '--path', $root, '--import')
Invoke-BuildTool $Godot @('--headless', '--path', $root, '--script', 'res://tests/run.gd')

$secret = Join-Path $root 'keystore/pass.dpapi'
if (!(Test-Path -LiteralPath $secret)) {
    if (!$FirstBuild -or (Test-Path -LiteralPath (Join-Path $root 'keystore/release.p12'))) { throw 'Restore keystore/pass.dpapi or use -FirstBuild with a new keystore.' }
    $bytes = [byte[]]::new(32)
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    [Convert]::ToBase64String($bytes) | ConvertTo-SecureString -AsPlainText -Force | ConvertFrom-SecureString | Set-Content -Encoding ascii $secret
}

$profiles = switch ($Profile) {
    'all' { @('github', 'rustore') }
    default { @($Profile) }
}

try {
    if ($FirstBuild) { $env:DINO_FIRST_BUILD = 'yes' }
    $sec = Get-Content -LiteralPath $secret | ConvertTo-SecureString
    $env:DINO_PASS = [Net.NetworkCredential]::new('', $sec).Password
    foreach ($name in $profiles) {
        $donate = if ([string]::IsNullOrWhiteSpace($DonateUrl)) { $donateDefault } else { $DonateUrl }
        $manifest = if ([string]::IsNullOrWhiteSpace($ManifestUrl)) { $primaryManifest } else { $ManifestUrl }
        $fallback = if ([string]::IsNullOrWhiteSpace($FallbackManifestUrl)) { $githubManifest } else { $FallbackManifestUrl }
        if ($name -eq 'github') {
            Set-ProjectProfile 'github' $manifest $fallback $donate
            if ([string]::IsNullOrWhiteSpace($ReleaseApkUrl)) { Remove-Item Env:RELEASE_APK_URL -ErrorAction SilentlyContinue } else { $env:RELEASE_APK_URL = $ReleaseApkUrl }
        } elseif ($name -eq 'rustore') {
            # RuStore also checks the manifests quietly and manually; its update button opens only the store page.
            Set-ProjectProfile 'rustore' $manifest $fallback $donate
            Remove-Item Env:RELEASE_APK_URL -ErrorAction SilentlyContinue
        } else {
            # local: export the clean checked-in defaults exactly as they are in Git.
            [IO.File]::WriteAllBytes($config, $originalBytes)
            Remove-Item Env:RELEASE_APK_URL -ErrorAction SilentlyContinue
        }
        Write-Host "=== DinoQuantum v2.6.0 build profile: $name ==="
        Invoke-BuildTool $Godot @('--headless', '--path', $root, '--export-release', 'Android', "$root/build/unsigned.apk")
        Invoke-BuildTool $Python @("$root/tools/package_android.py", '--profile', $name)
        [IO.File]::WriteAllBytes($config, $originalBytes)
    }
} finally {
    [IO.File]::WriteAllBytes($config, $originalBytes)
    $env:DINO_PASS = $null
    $env:DINO_FIRST_BUILD = $null
    if ($hadReleaseUrl) { $env:RELEASE_APK_URL = $previousReleaseUrl } else { Remove-Item Env:RELEASE_APK_URL -ErrorAction SilentlyContinue }
}
