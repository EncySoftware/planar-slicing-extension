# Smoke of Planar slicing in Windows Sandbox, run by the ENCY Extension Store's smoke runner beside its own scenarios:
#   sandbox_run.py cura --scenarios <this folder> --timeout 90
# The runner brings the night ENCY, its licence, a signed-in test account and the store to install from, and the
# library common.ps1 this script dot-sources; nothing here names a host, an account or a machine of its own.
# The road: the store installs the extension with its subfolders, the operation without Cura says where to set the
# path instead of failing, UltiMaker Cura is installed, and the operation calculates a toolpath for a cube.
. (Join-Path $PSScriptRoot 'common.ps1')

$packageId = 'EncySoftware.CuraEngineOperation'
$slug = 'encysoftware-curaengineoperation'
$operationType = 'TCuraEngineToolpathOp'
$pathWarning = 'Cura not found installed'

# the release the extension is tested with, pinned by its bytes and its signer: it runs beside the test account
$curaInstallerUrl = 'https://github.com/Ultimaker/Cura/releases/download/5.7.1/UltiMaker-Cura-5.7.1-win64-X64.exe'
$curaInstallerSha256 = '7059BAD95EFC47579E2AF6B4F6D6127D8AA65CD722F9078DBC4002BEB07287BD'
$curaSigner = 'CN=UltiMaker B.V.,*'
$curaFolder = 'C:\Program Files\UltiMaker Cura 5.7.1'
$curaDownloadSeconds = 900
$curaInstallSeconds = 900

$installSeconds = 300
$calculateSeconds = 600
$dialogSeconds = 120

# what the store lays into the extension folder: the module, its libraries, ENCY's files, and the translations' subfolder
$expectedFiles = @(
    'CuraEngineOperation.dll', 'CuraEngineNetWrapper.dll', 'CuraEngineParametersLibrary.dll', 'CuraConnectionInterface.dll',
    'NCalc.dll', 'Antlr4.Runtime.Standard.dll', 'CuraEngineConnection.dll', 'CuraEngineOperation.settings.json',
    'CuraEngineToolpath_ExtOp.xml', 'CuraSettings.json', 'CuraPath_icon.png', 'UltimakerCuraPlugin_icon.png',
    'package.info.json', 'UserLocalization\en-US.po', 'UserLocalization\ru_RU.po')

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

/// <summary>The dialogs a process shows: its visible top-level windows other than the ones it had before.</summary>
public static class CuraDialogs
{
    private delegate bool EnumProc(IntPtr hwnd, IntPtr parameter);
    [DllImport("user32.dll")] private static extern bool EnumWindows(EnumProc proc, IntPtr parameter);
    [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetClassName(IntPtr hwnd, StringBuilder name, int size);
    [DllImport("user32.dll")] private static extern bool PostMessage(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam);

    public static List<IntPtr> Of(int pid)
    {
        var found = new List<IntPtr>();
        EnumWindows((hwnd, _) =>
        {
            uint owner;
            GetWindowThreadProcessId(hwnd, out owner);
            if (owner == (uint)pid && IsWindowVisible(hwnd)) found.Add(hwnd);
            return true;
        }, IntPtr.Zero);
        return found;
    }

    public static string ClassOf(IntPtr hwnd)
    {
        var name = new StringBuilder(256);
        GetClassName(hwnd, name, name.Capacity);
        return name.ToString();
    }

    /// <summary>Presses Enter on the window: the default button of a message box.</summary>
    public static void Confirm(IntPtr hwnd)
    {
        PostMessage(hwnd, 0x0100, (IntPtr)0x0D, IntPtr.Zero);
        PostMessage(hwnd, 0x0101, (IntPtr)0x0D, IntPtr.Zero);
    }
}
'@

$launcher = Join-Path $bin64 'ency.exe'

function Write-CamcliSettings {
    @{ LaunchCamTimeoutInSeconds = $camcliSeconds; OpenProjectTimeoutInSeconds = $camcliSeconds } | ConvertTo-Json |
        Set-Content $camcliSettings -Encoding UTF8
}

# One camcli command against the running ENCY: its output and why it failed, if it did.
function Invoke-Cam([string]$name, [string]$command, [string[]]$arguments = @(), $seconds = $camcliSeconds) {
    $run = Start-Camcli (@($command, '--cam-path', $launcher, '--settings', $camcliSettings) + $arguments) $name
    $failure = Wait-Camcli $run $name $seconds
    $out = "$(Get-Content (Join-Path $results "camcli-$name-out.txt") -Raw -Encoding UTF8 -ErrorAction SilentlyContinue)"
    [pscustomobject]@{ Failure = $failure; Out = $out; Process = $run }
}

# The JSON camcli prints between its own log lines, which open with a "[hh:mm:ss]" stamp.
function Get-CamJson([string]$text) {
    $lines = @($text -split "`r?`n")
    $first = [Array]::FindIndex($lines, [Predicate[string]] { param($l) $l -match '^\s*(\{|\[\s*([\[{"\]]|$))' })
    if ($first -lt 0) { return $null }
    $close = if ($lines[$first].Trim().StartsWith('[')) { '^\s*\]' } else { '^\s*\}' }
    $last = [Array]::FindLastIndex($lines, [Predicate[string]] { param($l) $l -match $close })
    if ($last -lt $first) { return $null }
    try { ($lines[$first..$last] -join "`n") | ConvertFrom-Json } catch { $null }
}

function Wait-ProductReady {
    Write-CamcliSettings
    try {
        $null = Get-ProductUtilities
        $true
    } catch {
        Save-Screenshot 'ency-not-ready'
        Write-Summary "INFO ENCY does not answer camcli: $($_.Exception.Message)"
        $false
    }
}

function Install-FromStore {
    Step "installing $packageId from the store's link"
    Open-StoreLink "install/$slug"
    $received = Wait-StartPageLog "deep-link pipe: received 'install/$slug" 90
    Check 'the start page receives the install link' ([bool]$received) "no 'deep-link pipe: received' for $slug"
    $outcome = Wait-InstallOutcome $packageId $installSeconds
    Save-Screenshot 'install-outcome'
    if ($outcome) {
        Write-Summary "INFO install outcome $($outcome | ConvertTo-Json -Compress)"
    }
    Check 'the store installs the extension' ($outcome -and "$($outcome.state)" -match 'Registered|^0$') `
        "outcome: $(if ($outcome) { $outcome | ConvertTo-Json -Compress } else { "none within $installSeconds s" })"
}

function Test-ExtensionFolder {
    Step 'reading the extension folder'
    $folder = Get-ExtensionFolder $packageId
    $laid = @(Get-ChildItem $folder -Recurse -File -ErrorAction SilentlyContinue |
        ForEach-Object { $_.FullName.Substring($folder.Length + 1) })
    Write-Summary "INFO $folder holds: $($laid -join ', ')"
    $missing = @($expectedFiles | Where-Object { -not (Test-Path (Join-Path $folder $_)) })
    Check 'the extension folder holds every file of the build, the translations in UserLocalization' ($missing.Count -eq 0) `
        "missing: $($missing -join ', ')"
    $flat = @('en-US.po', 'ru_RU.po' | Where-Object { Test-Path (Join-Path $folder $_) })
    Check 'no translation lies flat next to the dll' ($flat.Count -eq 0) "flat: $($flat -join ', ')"
    $info = Get-Content (Join-Path $folder 'package.info.json') -Raw -ErrorAction SilentlyContinue | ConvertFrom-Json
    Write-Summary "INFO installed version $($info.version), SDK $($info.sdkVersion)"
}

# Machines of the installed library that carry an additive tool holder, the kind the operation needs: each schema's
# file, the name it registers and its GUID.
function Get-AdditiveMachines {
    $libraries = @(Get-ChildItem (Join-Path $env:ProgramData 'ENCY Software') -Directory -Recurse -Filter 'Machines' -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -match 'Version 3\\Machines$' })
    foreach ($library in $libraries) {
        Get-ChildItem $library.FullName -Recurse -Filter '*.xml' -File -ErrorAction SilentlyContinue |
            Where-Object { Select-String -Path $_.FullName -Pattern '<AdditiveTool DefaultValue="true"' -SimpleMatch -Quiet } |
            ForEach-Object {
                $text = Get-Content $_.FullName -Raw
                [pscustomobject]@{
                    File = $_.FullName
                    Name = [regex]::Match($text, '<TypeName DefaultValue="([^"]+)"').Groups[1].Value
                    Guid = [regex]::Match($text, '<GUID DefaultValue="(\{[^"]+\})"').Groups[1].Value
                }
            }
    }
}

function Set-Machine($name, $machine) {
    $arguments = @('--machine-file', $machine.File)
    if ($machine.Name) { $arguments += @('--machine-name', $machine.Name) }
    if ($machine.Guid) { $arguments += @('--machine-guid', $machine.Guid) }
    Invoke-Cam $name 'set-machine' $arguments
}

# A new project on a machine that offers the operation; the machine, or null when none does.
function New-AdditiveProject {
    Step 'finding a machine that offers Planar slicing'
    $candidates = @(Get-AdditiveMachines)
    Write-Summary "INFO machines with an additive tool: $(($candidates | ForEach-Object { "$($_.Name) $($_.Guid)" }) -join ', ')"
    $index = 0
    foreach ($machine in $candidates) {
        $index++
        $created = Invoke-Cam "new-project-$index" 'new-project'
        if ($created.Failure) {
            Write-Summary "INFO new project: $($created.Failure)"
            continue
        }
        $set = Set-Machine "set-machine-$index" $machine
        if ($set.Failure) {
            Write-Summary "INFO set-machine $($machine.Name): $($set.Failure)"
            continue
        }
        $types = Invoke-Cam "types-$index" 'list-operation-types' @('--format', 'json')
        $listed = "$($types.Out)" -match [regex]::Escape($operationType)
        Write-Summary "INFO $($machine.Name) offers $operationType`: $listed"
        if ($listed) {
            return $machine
        }
    }
    $null
}

# Creates the operation; a message box it raises is read from ENCY's log, pictured and confirmed.
function New-CuraOperation($name) {
    $product = Get-Process ency -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$installFolder*" } | Select-Object -First 1
    $before = if ($product) { @([CuraDialogs]::Of($product.Id)) } else { @() }
    $run = Start-Camcli @('create-operation', '--cam-path', $launcher, '--settings', $camcliSettings, '--type-id', $operationType) $name
    $dialog = $null
    $deadline = (Get-Date).AddSeconds($dialogSeconds)
    while (-not $run.HasExited -and (Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 2
        if ($product) {
            $dialog = @([CuraDialogs]::Of($product.Id)) | Where-Object { $before -notcontains $_ } | Select-Object -First 1
            if ($dialog) { break }
        }
    }
    if ($dialog) {
        Start-Sleep -Seconds 2
        Save-Screenshot "dialog-$name"
        Write-Summary "INFO ENCY shows a $([CuraDialogs]::ClassOf($dialog)) window while the operation is created"
        [CuraDialogs]::Confirm($dialog)
    }
    $failure = Wait-Camcli $run $name $camcliSeconds
    $out = "$(Get-Content (Join-Path $results "camcli-$name-out.txt") -Raw -Encoding UTF8 -ErrorAction SilentlyContinue)"
    $guid = [regex]::Match($out, '\{[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\}').Value
    [pscustomobject]@{ Failure = $failure; Guid = $guid; Dialog = [bool]$dialog }
}

function Get-ProductLogText {
    (Get-ChildItem (Join-Path $profileFolder 'Log') -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -ge $script:productLaunchedAt } |
        ForEach-Object { Get-Content $_.FullName -Raw -ErrorAction SilentlyContinue }) -join "`n"
}

function Install-Cura {
    Step "downloading $curaInstallerUrl"
    $setup = Join-Path $env:TEMP (Split-Path $curaInstallerUrl -Leaf)
    $ProgressPreference = 'SilentlyContinue'
    try {
        Invoke-WebRequest -UseBasicParsing -Uri $curaInstallerUrl -OutFile $setup -TimeoutSec $curaDownloadSeconds
    } catch {
        Stop-Environment "UltiMaker Cura did not download: $($_.Exception.Message)"
    }
    $hash = (Get-FileHash $setup -Algorithm SHA256).Hash
    $signature = Get-AuthenticodeSignature $setup
    $genuine = $hash -eq $curaInstallerSha256 -and $signature.Status -eq 'Valid' -and $signature.SignerCertificate.Subject -like $curaSigner
    Check 'the Cura installer is the pinned release' $genuine "SHA-256 $hash, signature $($signature.Status) by $($signature.SignerCertificate.Subject)"
    if (-not $genuine) {
        Remove-Item $setup -Force -ErrorAction SilentlyContinue
        return $false
    }
    Step 'installing UltiMaker Cura silently'
    $process = Start-Process -FilePath $setup -ArgumentList '/S' -PassThru
    $null = $process.Handle
    if (-not $process.WaitForExit($curaInstallSeconds * 1000)) {
        Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
    }
    $engine = Join-Path $curaFolder 'CuraEngine.exe'
    Check 'UltiMaker Cura is installed' (Test-Path $engine) "exit code $($process.ExitCode), no $engine"
    Test-Path $engine
}

# A 20 mm cube standing on the table: Cura gives a part above the table a skirt of its own.
function New-Cube($path) {
    $s = 20
    $v = @{ a = "0 0 0"; b = "$s 0 0"; c = "$s $s 0"; d = "0 $s 0"; e = "0 0 $s"; f = "$s 0 $s"; g = "$s $s $s"; h = "0 $s $s" }
    $faces = @(@('a','c','b'), @('a','d','c'), @('e','f','g'), @('e','g','h'), @('a','b','f'), @('a','f','e'),
               @('b','c','g'), @('b','g','f'), @('c','d','h'), @('c','h','g'), @('d','a','e'), @('d','e','h'))
    $text = @('solid cube')
    foreach ($face in $faces) {
        $text += '  facet normal 0 0 0', '    outer loop'
        $text += $face | ForEach-Object { "      vertex $($v[$_])" }
        $text += '    endloop', '  endfacet'
    }
    $text += 'endsolid cube'
    Set-Content $path $text -Encoding ASCII
}

Invoke-Scenario {
    Initialize-Sandbox
    Install-Product
    Use-TestContour
    Set-Persona
    Use-NetworkLicence
    Check 'the start page comes up' (Start-Product) "no CAMStartPage within $launchSeconds s"
    Test-ProductLicensed

    Install-FromStore
    Test-ExtensionFolder

    # ENCY takes a new operation in at its start
    Stop-Product
    Check 'the start page comes up after the install' (Start-Product) "no CAMStartPage within $launchSeconds s"
    if (-not (Wait-ProductReady)) {
        Check 'ENCY answers camcli' $false 'see ency-not-ready.png'
        return
    }
    $machine = New-AdditiveProject
    Check 'a machine of the library offers Planar slicing' ([bool]$machine) "no machine with an additive tool lists $operationType"
    if ($machine) {
        Write-Summary "INFO the machine: $($machine.Name) $($machine.Guid) in $($machine.File)"
    }
    if (-not $machine) { return }

    Step 'adding Planar slicing without Cura on the machine'
    $bare = New-CuraOperation 'create-bare'
    $said = (Get-ProductLogText) -match [regex]::Escape($pathWarning)
    Write-Summary "INFO without Cura: operation $($bare.Guid), dialog $($bare.Dialog), camcli $($bare.Failure)"
    Check 'without Cura the operation says where to set the path' $said "ENCY's log has no '$pathWarning'"
    Check 'ENCY keeps running after the warning' (-not $script:product.HasExited) 'ency.exe exited'

    if (-not (Install-Cura)) { return }

    Stop-Product
    Check 'the start page comes up after Cura' (Start-Product) "no CAMStartPage within $launchSeconds s"
    if (-not (Wait-ProductReady)) {
        Check 'ENCY answers camcli after Cura' $false 'see ency-not-ready.png'
        return
    }
    Step 'calculating Planar slicing for a cube'
    $null = Invoke-Cam 'new-project-cura' 'new-project'
    $null = Set-Machine 'set-machine-cura' $machine
    $cube = Join-Path $env:TEMP 'cube20.stl'
    New-Cube $cube
    $imported = Invoke-Cam 'import-cube' 'import-geometry' @('--file', $cube)
    Check 'the cube is imported' (-not $imported.Failure) "$($imported.Failure)"
    $operation = New-CuraOperation 'create-cura'
    Write-Summary "INFO with Cura: operation $($operation.Guid), dialog $($operation.Dialog), camcli $($operation.Failure)"
    Check 'with Cura the operation is created without a dialog' ($operation.Guid -and -not $operation.Dialog) `
        "operation '$($operation.Guid)', dialog $($operation.Dialog), $($operation.Failure)"
    if (-not $operation.Guid) { return }

    $calculated = Invoke-Cam 'calculate' 'calculate' @('--operation', $operation.Guid, '--format', 'json') $calculateSeconds
    Save-Screenshot 'calculated'
    Write-Summary "INFO calculate: $($calculated.Failure) $((Get-CamJson $calculated.Out) | ConvertTo-Json -Compress -Depth 6)"
    $status = Invoke-Cam 'status' 'status' @('--format', 'json', '--stats')
    $tree = Get-CamJson $status.Out
    Write-Summary "INFO status: $($tree | ConvertTo-Json -Compress -Depth 8)"
    $lengths = @([regex]::Matches(($tree | ConvertTo-Json -Compress -Depth 12), '"(?:[A-Za-z]*Length[A-Za-z]*)"\s*:\s*([0-9.]+)') |
        ForEach-Object { [double]$_.Groups[1].Value })
    Check 'Planar slicing calculates a toolpath for the cube' ((-not $calculated.Failure) -and ($lengths | Where-Object { $_ -gt 0 })) `
        "calculate: $($calculated.Failure); toolpath lengths: $($lengths -join ', ')"
    Save-Screenshot 'toolpath'
    Stop-Product
}
