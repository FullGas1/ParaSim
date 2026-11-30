# Builds the ParaSimNative distribution package (used locally and by the CI).
#   1. compiles src/native/paranative.cpp into paranative.dll (MSVC x64, /MD);
#   2. assembles the tree to copy into "Saved Games\DCS...\" (Mods\tech\ParaSimNative, Scripts\Hooks);
#   3. injects src/missions/ParaSimNative_demo.lua into the demo mission;
#   4. adds Examples\ and the README files (English and French), then zips everything.
# Usage: powershell -ExecutionPolicy Bypass -File tools\package.ps1 [-Label rc.12] [-OutDir build]
# The product version is read from src/mod/Mods/tech/ParaSimNative/Scripts/ParaSimNative.lua.
param(
    [string]$Label = '',          # optional suffix, e.g. "rc.12" -> ParaSimNative-0.3.0-rc.12.zip
    [string]$OutDir = 'build'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$root = Resolve-Path (Join-Path $PSScriptRoot '..')
$api  = Join-Path $root 'src/mod/Mods/tech/ParaSimNative/Scripts/ParaSimNative.lua'
$m = Select-String -Path $api -Pattern "ParaSimNative\.version\s*=\s*'([^']+)'" | Select-Object -First 1
if (-not $m) { throw "version not found in $api" }
$version = $m.Matches[0].Groups[1].Value
$full = if ($Label) { "$version-$Label" } else { $version }
$name = "ParaSimNative-$full"

# removal with retries: right after a build, the antivirus may briefly lock the new files
function Remove-WithRetry([string]$path) {
    for ($i = 1; (Test-Path $path); $i++) {
        try { Remove-Item $path -Recurse -Force -ErrorAction Stop }
        catch { if ($i -ge 15) { throw } ; Start-Sleep -Seconds 1 }
    }
}

$out   = Join-Path $root $OutDir
$obj   = Join-Path $out 'obj'
$stage = Join-Path $out $name
Remove-WithRetry $stage
New-Item -ItemType Directory -Force $obj, $stage | Out-Null

# 1. native module
$src = Join-Path $root 'src/native/paranative.cpp'
$dll = Join-Path $obj 'paranative.dll'
$clArgs = "/nologo /O2 /MD /EHa /W3 /LD `"$src`" /Fo`"$obj\\`" /Fe:`"$dll`" /link /NOLOGO"
if (Get-Command cl.exe -ErrorAction SilentlyContinue) {
    cmd /c "cl $clArgs"
} else {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    $vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if (-not $vs) { throw 'MSVC (x64) not found: install Visual Studio Build Tools' }
    $vcvars = Join-Path $vs 'VC\Auxiliary\Build\vcvars64.bat'
    cmd /c "call `"$vcvars`" >nul && cl $clArgs"
}
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $dll)) { throw 'paranative.dll build failed' }

# 2. tree to install
Copy-Item -Recurse (Join-Path $root 'src/mod/*') $stage
$bin = Join-Path $stage 'Mods/tech/ParaSimNative/bin'
New-Item -ItemType Directory -Force $bin | Out-Null
Copy-Item $dll $bin

# 3. demo mission: template + current demo script
$missions = Join-Path $stage 'Missions'
New-Item -ItemType Directory -Force $missions | Out-Null
$miz = Join-Path $missions 'ParaSimNative_Test.miz'
Copy-Item (Join-Path $root 'src/missions/ParaSimNative_Test_template.miz') $miz
$demo = [IO.File]::ReadAllBytes((Join-Path $root 'src/missions/ParaSimNative_demo.lua'))
$zip = [IO.Compression.ZipFile]::Open($miz, 'Update')
try {
    $entry = $zip.Entries | Where-Object { $_.FullName -ieq 'l10n/DEFAULT/ParaSimNative_demo.lua' } | Select-Object -First 1
    if (-not $entry) { throw 'demo script entry not found in the mission template' }
    $entryName = $entry.FullName
    $entry.Delete()
    $new = $zip.CreateEntry($entryName)
    $s = $new.Open(); $s.Write($demo, 0, $demo.Length); $s.Close()
} finally { $zip.Dispose() }

# 4. examples, README, zip
$examples = Join-Path $stage 'Examples'
New-Item -ItemType Directory -Force $examples | Out-Null
Copy-Item (Join-Path $root 'examples/*') $examples
Copy-Item (Join-Path $root 'dist/README.md') (Join-Path $stage 'README.md')
Copy-Item (Join-Path $root 'dist/README_fr.md') (Join-Path $stage 'README_fr.md')

$zipPath = Join-Path $out "$name.zip"
Remove-WithRetry $zipPath
# entry names with '/' (CreateFromDirectory writes '\' under Windows PowerShell 5.1)
$zip = [IO.Compression.ZipFile]::Open($zipPath, 'Create')
try {
    $base = (Resolve-Path $stage).Path.TrimEnd('\') + '\'
    Get-ChildItem $stage -Recurse -File | ForEach-Object {
        $rel = $_.FullName.Substring($base.Length).Replace('\', '/')
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $_.FullName, $rel)
    }
} finally { $zip.Dispose() }

Write-Host "package: $zipPath"
if ($env:GITHUB_OUTPUT) {
    "version=$version" | Out-File -FilePath $env:GITHUB_OUTPUT -Append -Encoding utf8
    "name=$name"       | Out-File -FilePath $env:GITHUB_OUTPUT -Append -Encoding utf8
    "zip=$zipPath"     | Out-File -FilePath $env:GITHUB_OUTPUT -Append -Encoding utf8
}
