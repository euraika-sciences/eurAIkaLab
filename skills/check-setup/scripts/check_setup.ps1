<#
.SYNOPSIS
  Read-only check of an eurAIkaLab setup: which optional components are installed,
  which work, and whether the links between them work.

.DESCRIPTION
  Every component is optional. Each row reports one of:
    INSTALLED      found and answered normally
    NOT INSTALLED  not found (fine if you don't use it)
    BROKEN         found, but it failed or did not answer in time
    SKIP           not checked; the Detail column says why
  Links (Julia -> Wolfram, Wolfram -> Lean) are checked only when both ends are installed.

  Changes nothing: it installs nothing, edits no settings, and deletes the temporary
  scripts it writes to %TEMP%. Windows only; runs in Windows PowerShell 5.1 and PowerShell 7.

.PARAMETER Deep
  Also run a live Julia -> Wolfram test through MathLink.jl (starts a Wolfram kernel; slower).

.PARAMETER LeanProject
  Path to a Lean project; checks that it depends on Paperproof and reports its toolchain.

.PARAMETER ExtensionsDir
  Antigravity's extensions folder. Default: the first that exists of
  %USERPROFILE%\.antigravity-ide\extensions and %USERPROFILE%\.antigravity\extensions.

.PARAMETER TimeoutSec
  Seconds to wait for each tool before marking it BROKEN. Default 60.

.PARAMETER Json
  Print JSON instead of a table.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File check_setup.ps1 -Deep -LeanProject C:\lean\MyProofs
#>
[CmdletBinding()]
param(
  [switch]$Deep,
  [string]$LeanProject = "",
  [string]$ExtensionsDir = "",
  [int]$TimeoutSec = 60,
  [switch]$Json
)

$ErrorActionPreference = 'Stop'
$results = New-Object System.Collections.Generic.List[object]

function Add-Result([string]$Component, [string]$Status, [string]$Version, [string]$Detail) {
  $results.Add([pscustomobject]@{
      Component = $Component; Status = $Status; Version = $Version; Detail = $Detail })
}

# Run an executable (name on PATH or full path) with a timeout; never throws.
function Invoke-Tool([string]$Exe, [string]$Arguments, [int]$Timeout = $TimeoutSec) {
  $none = [pscustomobject]@{ Found = $false; Path = $null; ExitCode = $null; Out = ''; Err = ''; TimedOut = $false }
  $cmd = Get-Command $Exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $cmd) { return $none }
  try {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $cmd.Source
    $psi.Arguments = $Arguments
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $p = [System.Diagnostics.Process]::Start($psi)
    $outTask = $p.StandardOutput.ReadToEndAsync()
    $errTask = $p.StandardError.ReadToEndAsync()
    if (-not $p.WaitForExit($Timeout * 1000)) {
      try { $p.Kill() } catch { }
      return [pscustomobject]@{ Found = $true; Path = $cmd.Source; ExitCode = $null; Out = ''; Err = ''; TimedOut = $true }
    }
    $p.WaitForExit()
    return [pscustomobject]@{
      Found = $true; Path = $cmd.Source; ExitCode = $p.ExitCode
      Out = $outTask.Result.Trim(); Err = $errTask.Result.Trim(); TimedOut = $false }
  } catch {
    return [pscustomobject]@{ Found = $true; Path = $cmd.Source; ExitCode = -1; Out = ''; Err = $_.Exception.Message; TimedOut = $false }
  }
}

# Write code to a temp file and run it; avoids PowerShell's quoting of native arguments.
function Invoke-ScriptFile([string]$Exe, [string]$Prefix, [string]$Ext, [string]$Code) {
  $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("eurAIkaLab_check_" + [guid]::NewGuid().ToString('N') + $Ext)
  Set-Content -Path $tmp -Value $Code -Encoding ASCII
  try { return Invoke-Tool $Exe (($Prefix + ' "' + $tmp + '"').Trim()) }
  finally { Remove-Item $tmp -ErrorAction SilentlyContinue }
}

function FirstLine([string]$Text) { return ($Text -split "`r?`n")[0] }

# The useful line of an error stream: the first "ERROR" line, else the last non-empty line.
function ErrorLine([string]$Text) {
  $lines = @($Text -split "`r?`n" | Where-Object { $_.Trim() -ne '' })
  if ($lines.Count -eq 0) { return '' }
  $hit = $lines | Where-Object { $_ -match 'ERROR' } | Select-Object -First 1
  if ($hit) { return $hit.Trim() }
  return $lines[-1].Trim()
}

# Report a tool's version row. Returns $true when the tool is installed and working.
function Test-Version([string]$Component, [string]$Exe, [string]$Arguments, [string]$WhereFound = '') {
  $r = Invoke-Tool $Exe $Arguments
  if (-not $r.Found) { Add-Result $Component 'NOT INSTALLED' '' "$Exe not on PATH"; return $false }
  if ($r.TimedOut)   { Add-Result $Component 'BROKEN' '' "no answer in $TimeoutSec s"; return $false }
  $text = $r.Out
  if (-not $text) { $text = $r.Err }
  $detail = $r.Path
  if ($WhereFound) { $detail = $WhereFound }
  if ($r.ExitCode -eq 0) { Add-Result $Component 'INSTALLED' (FirstLine $text) $detail; return $true }
  Add-Result $Component 'BROKEN' (FirstLine $text) "exit code $($r.ExitCode)"
  return $false
}

# Parse "Key=Value" lines printed by a helper script.
function Read-Pairs([string]$Text) {
  $h = @{}
  foreach ($line in ($Text -split "`r?`n")) {
    $i = $line.IndexOf('=')
    if ($i -gt 0) { $h[$line.Substring(0, $i).Trim()] = $line.Substring($i + 1).Trim() }
  }
  return $h
}

# Report one row per package from Key=Value output; "missing" means NOT INSTALLED.
function Add-PackageRows([string]$Prefix, [string[]]$Names, [hashtable]$Pairs, [string]$Where) {
  foreach ($n in $Names) {
    $v = $Pairs[$n]
    if (-not $v -or $v -eq 'missing') { Add-Result "${Prefix}: $n" 'NOT INSTALLED' '' "not in $Where" }
    else { Add-Result "${Prefix}: $n" 'INSTALLED' $v $Where }
  }
}

# Newest match of a wildcard path such as "C:\Program Files\R\R-*\bin\Rscript.exe", or $null.
function Find-Newest([string]$Pattern) {
  $hit = Get-Item -Path $Pattern -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
  if ($hit) { return $hit.FullName }
  return $null
}

$have = @{ Julia = $false; Python = $false; R = $false; Wolfram = $false; Lean = $false }
$juliaPkgs = @{}
$leanLink = $null

# ---------------------------------------------------------------- Julia
$null = Test-Version 'juliaup' 'juliaup' '--version'
$have.Julia = Test-Version 'Julia' 'julia' '--startup-file=no --version'

if ($have.Julia) {
  $pkgCode = @'
import Pkg
deps = Pkg.dependencies()
for n in ("Revise", "Symbolics", "CairoMakie", "GLMakie", "MathLink")
    v = [d.version for d in values(deps) if d.name == n]
    println(n, "=", isempty(v) ? "missing" : string(first(v)))
end
println("ActiveProject=", Base.active_project())
'@
  $r = Invoke-ScriptFile 'julia' '--startup-file=no' '.jl' $pkgCode
  if ($r.TimedOut) { Add-Result 'Julia packages' 'BROKEN' '' "no answer in $TimeoutSec s" }
  elseif ($r.ExitCode -ne 0) { Add-Result 'Julia packages' 'BROKEN' '' (ErrorLine $r.Err) }
  else {
    $juliaPkgs = Read-Pairs $r.Out
    # MathLink is reported with the Julia -> Wolfram link below.
    Add-PackageRows 'Julia' @('Revise', 'Symbolics', 'CairoMakie', 'GLMakie') $juliaPkgs $juliaPkgs['ActiveProject']
  }
}

# ---------------------------------------------------------------- Python
# On Windows, "python" may be the Microsoft Store alias, which only offers to install Python.
$pyExe = $null; $pyPrefix = ''
foreach ($cand in @(@('python', ''), @('py', '-3'))) {
  $r = Invoke-Tool $cand[0] (($cand[1] + ' --version').Trim())
  if ($r.Found -and -not $r.TimedOut -and $r.ExitCode -eq 0) { $pyExe = $cand[0]; $pyPrefix = $cand[1]; break }
}
if (-not $pyExe) {
  $r = Invoke-Tool 'python' '--version'
  if ($r.Found -and $r.Path -match 'WindowsApps') {
    Add-Result 'Python' 'NOT INSTALLED' '' 'only the Microsoft Store alias was found'
  } elseif ($r.Found) {
    Add-Result 'Python' 'BROKEN' '' ("python: " + (ErrorLine ($r.Err + "`n" + $r.Out)))
  } else {
    Add-Result 'Python' 'NOT INSTALLED' '' 'python and py not on PATH'
  }
} else {
  $have.Python = Test-Version 'Python' $pyExe (($pyPrefix + ' --version').Trim())
}

if ($have.Python) {
  $pyCode = @'
import sys
from importlib import metadata
for n in ("numpy", "scipy", "sympy", "matplotlib"):
    try:
        print(n + "=" + metadata.version(n))
    except metadata.PackageNotFoundError:
        print(n + "=missing")
print("Exe=" + sys.executable)
'@
  $r = Invoke-ScriptFile $pyExe $pyPrefix '.py' $pyCode
  if ($r.TimedOut) { Add-Result 'Python packages' 'BROKEN' '' "no answer in $TimeoutSec s" }
  elseif ($r.ExitCode -ne 0) { Add-Result 'Python packages' 'BROKEN' '' (ErrorLine $r.Err) }
  else {
    $pairs = Read-Pairs $r.Out
    Add-PackageRows 'Python' @('numpy', 'scipy', 'sympy', 'matplotlib') $pairs $pairs['Exe']
  }
}

# ---------------------------------------------------------------- R
# The R installer usually does not put R on PATH; look in Program Files too.
if (Get-Command 'Rscript' -CommandType Application -ErrorAction SilentlyContinue) {
  $have.R = Test-Version 'R' 'Rscript' '--version'
} else {
  $rs = Find-Newest (Join-Path $env:ProgramFiles 'R\R-*\bin\Rscript.exe')
  if ($rs) { $have.R = Test-Version 'R' $rs '--version' "$rs (not on PATH)" }
  else { Add-Result 'R' 'NOT INSTALLED' '' 'Rscript not on PATH or in Program Files\R' }
}

# ---------------------------------------------------------------- Octave (optional, MATLAB-compatible)
# The Windows installer does not put Octave on PATH; look in its usual install folders too.
if (Get-Command 'octave-cli' -CommandType Application -ErrorAction SilentlyContinue) {
  $null = Test-Version 'Octave' 'octave-cli' '--version'
} else {
  $oc = $null
  foreach ($root in @($env:ProgramFiles, (Join-Path $env:LOCALAPPDATA 'Programs'))) {
    if (-not $root) { continue }
    $oc = Find-Newest (Join-Path $root 'GNU Octave\Octave-*\mingw64\bin\octave-cli.exe')
    if ($oc) { break }
  }
  if ($oc) { $null = Test-Version 'Octave' $oc '--version' "$oc (not on PATH)" }
  else { Add-Result 'Octave' 'NOT INSTALLED' '' 'octave-cli not on PATH or in the usual GNU Octave folders' }
}

# ---------------------------------------------------------------- Wolfram
$have.Wolfram = Test-Version 'wolframscript' 'wolframscript' '-version'
if ($have.Wolfram) {
  $wlCode = @'
Print["Version=", First[StringSplit[$Version]]];
p = PacletFind["Wolfram/LeanLink"];
Print["LeanLink=", If[p === {}, "missing", p[[1]]["Version"]]];
'@
  $r = Invoke-ScriptFile 'wolframscript' '-file' '.wls' $wlCode
  if ($r.TimedOut) { $have.Wolfram = $false; Add-Result 'Wolfram kernel' 'BROKEN' '' "no answer in $TimeoutSec s (licence activation?)" }
  elseif ($r.ExitCode -ne 0) { $have.Wolfram = $false; Add-Result 'Wolfram kernel' 'BROKEN' '' (ErrorLine $r.Err) }
  else {
    $pairs = Read-Pairs $r.Out
    Add-Result 'Wolfram kernel' 'INSTALLED' $pairs['Version'] 'started via wolframscript'
    $leanLink = $pairs['LeanLink']
  }
}

# ---------------------------------------------------------------- Lean
# elan installs to %USERPROFILE%\.elan\bin; a shell started before the install may not have it on PATH.
$elanBin = Join-Path $env:USERPROFILE '.elan\bin'
foreach ($t in @(@('elan', 'elan', '--version'), @('Lean (default toolchain)', 'lean', '--version'), @('lake', 'lake', '--version'))) {
  $component = $t[0]; $exe = $t[1]; $arg = $t[2]
  if (Get-Command $exe -CommandType Application -ErrorAction SilentlyContinue) {
    $ok = Test-Version $component $exe $arg
  } else {
    $full = Join-Path $elanBin ($exe + '.exe')
    if (-not (Test-Path $full)) { Add-Result $component 'NOT INSTALLED' '' "not on PATH and not in $elanBin"; continue }
    $ok = Test-Version $component $full $arg "$full (not on this shell's PATH)"
  }
  if ($exe -eq 'lean' -and $ok) { $have.Lean = $true }
}

if ($LeanProject) {
  if (-not (Test-Path $LeanProject)) { Add-Result 'Lean project' 'SKIP' '' "path not found: $LeanProject" }
  else {
    $tc = Join-Path $LeanProject 'lean-toolchain'
    $toolchain = ''
    if (Test-Path $tc) { $toolchain = (Get-Content $tc -TotalCount 1).Trim() }
    $found = $false
    foreach ($f in @('lake-manifest.json', 'lakefile.lean', 'lakefile.toml')) {
      $p = Join-Path $LeanProject $f
      if ((Test-Path $p) -and (Select-String -Path $p -Pattern 'paperproof' -SimpleMatch -Quiet)) { $found = $true }
    }
    if ($found) { Add-Result 'Lean project: Paperproof' 'INSTALLED' $toolchain $LeanProject }
    else { Add-Result 'Lean project: Paperproof' 'NOT INSTALLED' $toolchain "no 'paperproof' in lakefile or manifest" }
  }
}

# ---------------------------------------------------------------- Links (only when both ends are installed)
$mlRow = 'Link: Julia -> Wolfram (MathLink.jl)'
if (-not ($have.Julia -and $have.Wolfram)) {
  Add-Result $mlRow 'SKIP' '' 'needs both Julia and a working Wolfram kernel'
} elseif (-not $juliaPkgs['MathLink'] -or $juliaPkgs['MathLink'] -eq 'missing') {
  Add-Result $mlRow 'NOT INSTALLED' '' 'MathLink not in the Julia environment'
} elseif (-not $Deep) {
  Add-Result $mlRow 'INSTALLED' $juliaPkgs['MathLink'] 'package present; run with -Deep to test it live'
} else {
  # Unverified API: assumes MathLink.jl exports weval and the W"..." string macro.
  $mlCode = @'
using MathLink
println("MathLink=", weval(W"Plus"(1, 1)))
'@
  $r = Invoke-ScriptFile 'julia' '--startup-file=no' '.jl' $mlCode
  if ($r.TimedOut) { Add-Result $mlRow 'BROKEN' $juliaPkgs['MathLink'] "no answer in $TimeoutSec s (licence prompt, or both kernel licences in use?)" }
  elseif ($r.ExitCode -eq 0 -and (Read-Pairs $r.Out)['MathLink'] -eq '2') { Add-Result $mlRow 'INSTALLED' $juliaPkgs['MathLink'] '1+1 = 2 via MathLink.jl' }
  else {
    $msg = ErrorLine $r.Err
    if (-not $msg) { $msg = ErrorLine $r.Out }
    Add-Result $mlRow 'BROKEN' $juliaPkgs['MathLink'] ("exit $($r.ExitCode): " + $msg)
  }
}

$llRow = 'Link: Wolfram -> Lean (LeanLink)'
if (-not ($have.Wolfram -and $have.Lean)) {
  Add-Result $llRow 'SKIP' '' 'needs both a working Wolfram kernel and Lean'
} elseif ($leanLink -and $leanLink -ne 'missing') {
  Add-Result $llRow 'INSTALLED' $leanLink 'paclet installed (not tested live)'
} else {
  Add-Result $llRow 'NOT INSTALLED' '' 'PacletFind["Wolfram/LeanLink"] is empty'
}

# ---------------------------------------------------------------- Antigravity extensions
if (-not $ExtensionsDir) {
  foreach ($cand in @('.antigravity-ide\extensions', '.antigravity\extensions')) {
    $d = Join-Path $env:USERPROFILE $cand
    if (Test-Path $d) { $ExtensionsDir = $d; break }
  }
}
if (-not $ExtensionsDir -or -not (Test-Path $ExtensionsDir)) {
  Add-Result 'Antigravity extensions' 'SKIP' '' 'extensions folder not found (pass -ExtensionsDir)'
} else {
  # Regexes on folder names (publisher.name-version...). The version must follow the name directly,
  # so that e.g. reditorsupport.r-syntax-* (syntax colouring only) is not taken for the full R extension.
  $wanted = [ordered]@{
    'Extension: Julia'      = '^julialang\.language-julia-\d'
    'Extension: Python'     = '^ms-python\.python-\d'
    'Extension: R'          = '^reditorsupport\.r-\d'
    'Extension: Lean 4'     = '^leanprover\.lean4-\d'
    'Extension: Paperproof' = 'paperproof'
    'Extension: Wolfbook'   = 'wolfbook'
  }
  $dirs = @(Get-ChildItem -Path $ExtensionsDir -Directory -ErrorAction SilentlyContinue)
  foreach ($k in $wanted.Keys) {
    $d = $dirs | Where-Object { $_.Name -match $wanted[$k] } | Sort-Object Name -Descending | Select-Object -First 1
    if ($d) { Add-Result $k 'INSTALLED' $d.Name $ExtensionsDir; continue }
    $note = "no folder matching $($wanted[$k])"
    if ($k -eq 'Extension: R' -and ($dirs | Where-Object { $_.Name -match '^reditorsupport\.r-syntax-' })) {
      $note = 'only reditorsupport.r-syntax (colouring) found; the full R extension is reditorsupport.r'
    }
    Add-Result $k 'NOT INSTALLED' '' $note
  }
}

# ---------------------------------------------------------------- Report
if ($Json) { $results | ConvertTo-Json -Depth 3 }
else { $results | Format-Table -AutoSize -Wrap | Out-String -Width 220 }
