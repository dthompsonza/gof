[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string] $Action,

    [Parameter(Position = 1)]
    [string] $Name
)

$ErrorActionPreference = 'Stop'
$versionFile = Join-Path -Path $PSScriptRoot -ChildPath 'VERSION'
if (-not (Test-Path -LiteralPath $versionFile -PathType Leaf)) {
    throw "Version file not found: $versionFile"
}

$scriptVersion = (Get-Content -LiteralPath $versionFile -Raw).Trim()
if ($scriptVersion -notmatch '^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$') {
    throw "Invalid version in '$versionFile': $scriptVersion"
}

$script:hasPrintedHeader = $false
$globalInstallDirectory = Join-Path -Path $env:ProgramData -ChildPath 'GotoFolder'
$globalInstallPath = [IO.Path]::GetFullPath($globalInstallDirectory).TrimEnd([char[]]@('\', '/'))
$scriptDirectoryPath = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd([char[]]@('\', '/'))
$mappingDirectory = if ([string]::Equals($scriptDirectoryPath, $globalInstallPath, [StringComparison]::OrdinalIgnoreCase)) {
    Join-Path -Path $env:LOCALAPPDATA -ChildPath 'GotoFolder'
}
else {
    $PSScriptRoot
}
$mappingFile = Join-Path -Path $mappingDirectory -ChildPath 'gof.dat'

function Write-GofOutput {
    param([AllowEmptyString()][string] $Message)

    if (-not $script:hasPrintedHeader) {
        Write-Output ("Goto Folder (gof) v{0}" -f $scriptVersion)
        $script:hasPrintedHeader = $true
    }

    Write-Output $Message
}

function Get-Mappings {
    if (-not (Test-Path -LiteralPath $mappingFile -PathType Leaf)) {
        return @()
    }

    return @(Import-Csv -LiteralPath $mappingFile -Delimiter "`t")
}

function Save-Mappings {
    param([object[]] $Mappings)

    if ($Mappings.Count -eq 0) {
        if (Test-Path -LiteralPath $mappingFile -PathType Leaf) {
            Remove-Item -LiteralPath $mappingFile
        }

        return
    }

    if (-not (Test-Path -LiteralPath $mappingDirectory -PathType Container)) {
        New-Item -Path $mappingDirectory -ItemType Directory -Force | Out-Null
    }

    $Mappings | Export-Csv -LiteralPath $mappingFile -Delimiter "`t" -NoTypeInformation -Encoding utf8NoBOM
}

function Show-Mappings {
    $mappings = Get-Mappings
    if ($mappings.Count -eq 0) {
        Write-GofOutput 'No folder mappings found.'
        return
    }

    Write-GofOutput ("{0}`t{1}" -f 'NAME', 'FOLDER')
    foreach ($mapping in $mappings) {
        Write-GofOutput ("{0}`t{1}" -f $mapping.Name, $mapping.Path)
    }
}

function Test-PathContainsDirectory {
    param(
        [string] $PathValue,
        [string] $Directory
    )

    if ([string]::IsNullOrEmpty($PathValue)) {
        return $false
    }

    $normalizedDirectory = $Directory.TrimEnd([char[]]@('\', '/'))
    foreach ($entry in ($PathValue -split ';')) {
        if ([string]::IsNullOrWhiteSpace($entry)) {
            continue
        }

        $normalizedEntry = [Environment]::ExpandEnvironmentVariables($entry.Trim().Trim('"')).TrimEnd([char[]]@('\', '/'))
        if ([string]::Equals($normalizedEntry, $normalizedDirectory, [StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }
    }

    return $false
}

function Remove-PathDirectory {
    param(
        [string] $PathValue,
        [string] $Directory
    )

    if ([string]::IsNullOrEmpty($PathValue)) {
        return $PathValue
    }

    $normalizedDirectory = $Directory.TrimEnd([char[]]@('\', '/'))
    $remainingEntries = foreach ($entry in $PathValue.Split([char[]]@(';'), [StringSplitOptions]::None)) {
        if ([string]::IsNullOrWhiteSpace($entry)) {
            $entry
            continue
        }

        $normalizedEntry = [Environment]::ExpandEnvironmentVariables($entry.Trim().Trim('"')).TrimEnd([char[]]@('\', '/'))
        if (-not [string]::Equals($normalizedEntry, $normalizedDirectory, [StringComparison]::OrdinalIgnoreCase)) {
            $entry
        }
    }

    return ($remainingEntries -join ';')
}

switch ($Action) {
    'add' {
        if ([string]::IsNullOrWhiteSpace($Name)) {
            throw 'Please provide a name: gof.ps1 add NAME'
        }

        $mappings = @(Get-Mappings)
        $existing = $mappings | Where-Object { $_.Name -eq $Name } | Select-Object -First 1
        if ($null -ne $existing) {
            Write-GofOutput ("{0} already mapped to {1}" -f $Name, $existing.Path)
            Write-GofOutput ("Run 'gof.ps1 delete {0}' if you would like to remove it." -f $Name)
            break
        }

        $mappings += [pscustomobject]@{
            Name = $Name
            Path = (Get-Location).Path
        }
        Save-Mappings -Mappings $mappings
        Write-GofOutput ("Mapped {0} to {1}" -f $Name, (Get-Location).Path)
    }
    'delete' {
        if ([string]::IsNullOrWhiteSpace($Name)) {
            throw 'Please provide a name: gof.ps1 delete NAME'
        }

        $mappings = @(Get-Mappings)
        $remaining = @($mappings | Where-Object { $_.Name -ne $Name })
        if ($remaining.Count -eq $mappings.Count) {
            Write-GofOutput ("{0} is not mapped." -f $Name)
            break
        }

        Save-Mappings -Mappings $remaining
        Write-GofOutput ("Deleted mapping for {0}." -f $Name)
    }
    'list' {
        Show-Mappings
    }
    'uninstall' {
        $isGlobalInstall = [string]::Equals($scriptDirectoryPath, $globalInstallPath, [StringComparison]::OrdinalIgnoreCase)
        if ($isGlobalInstall) {
            $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
            if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
                throw "Uninstalling a global installation requires an elevated PowerShell session. Run PowerShell as an administrator and retry 'gof uninstall'."
            }
        }

        $directoriesToRemove = @($scriptDirectoryPath, $globalInstallPath) | Select-Object -Unique

        foreach ($scope in @('Machine', 'User')) {
            $pathValue = [Environment]::GetEnvironmentVariable('Path', $scope)
            $updatedPath = $pathValue
            foreach ($directory in $directoriesToRemove) {
                $updatedPath = Remove-PathDirectory -PathValue $updatedPath -Directory $directory
            }

            if (-not ([string]::IsNullOrEmpty($pathValue) -and [string]::IsNullOrEmpty($updatedPath)) -and
                -not [string]::Equals($pathValue, $updatedPath, [StringComparison]::Ordinal)) {
                [Environment]::SetEnvironmentVariable('Path', $updatedPath, $scope)
                Write-GofOutput ("Removed gof PATH entries from the {0} PATH." -f $scope.ToLowerInvariant())
            }
        }

        foreach ($directory in $directoriesToRemove) {
            $env:Path = Remove-PathDirectory -PathValue $env:Path -Directory $directory
        }

        if ($isGlobalInstall) {
            $installedScript = Join-Path -Path $globalInstallDirectory -ChildPath 'gof.ps1'
            if (Test-Path -LiteralPath $installedScript -PathType Leaf) {
                Remove-Item -LiteralPath $installedScript
                Write-GofOutput ("Deleted global installation at {0}." -f $installedScript)
            }

            $installedVersion = Join-Path -Path $globalInstallDirectory -ChildPath 'VERSION'
            if (Test-Path -LiteralPath $installedVersion -PathType Leaf) {
                Remove-Item -LiteralPath $installedVersion
            }
        }
        else {
            Write-GofOutput 'Removed gof PATH entries. The script file was left in place.'
        }
    }
    'install' {
        $installMode = $Name
        if ([string]::IsNullOrWhiteSpace($installMode)) {
            Write-GofOutput 'Choose how to configure Goto Folder:'
            Write-GofOutput '  here   - Use this script location and add it to your user PATH.'
            Write-GofOutput '           This may cause problems if you move or delete the script.'
            Write-GofOutput '  global - Copy the script to a shared location and add it to the machine PATH.'
            $installMode = Read-Host 'Install mode (here/global)'
            if ([string]::IsNullOrWhiteSpace($installMode)) {
                $installMode = 'here'
            }
        }

        if ($installMode -notin @('here', 'global')) {
            throw "Unknown install mode '$installMode'. Use 'here' or 'global'."
        }

        if ($installMode -eq 'global') {
            $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
            if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
                throw "Global installation requires an elevated PowerShell session. Run PowerShell as an administrator and retry 'gof install global'."
            }

            if (-not (Test-Path -LiteralPath $globalInstallDirectory -PathType Container)) {
                New-Item -Path $globalInstallDirectory -ItemType Directory -Force | Out-Null
            }

            $destinationScript = Join-Path -Path $globalInstallDirectory -ChildPath 'gof.ps1'
            if (-not [string]::Equals([IO.Path]::GetFullPath($PSCommandPath), [IO.Path]::GetFullPath($destinationScript), [StringComparison]::OrdinalIgnoreCase)) {
                Copy-Item -LiteralPath $PSCommandPath -Destination $destinationScript -Force
            }

            $sourceVersion = Join-Path -Path $PSScriptRoot -ChildPath 'VERSION'
            $destinationVersion = Join-Path -Path $globalInstallDirectory -ChildPath 'VERSION'
            if (-not [string]::Equals([IO.Path]::GetFullPath($sourceVersion), [IO.Path]::GetFullPath($destinationVersion), [StringComparison]::OrdinalIgnoreCase)) {
                Copy-Item -LiteralPath $sourceVersion -Destination $destinationVersion -Force
            }

            $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
            $updatedUserPath = Remove-PathDirectory -PathValue $userPath -Directory $PSScriptRoot
            if (-not ([string]::IsNullOrEmpty($userPath) -and [string]::IsNullOrEmpty($updatedUserPath)) -and
                -not [string]::Equals($userPath, $updatedUserPath, [StringComparison]::Ordinal)) {
                [Environment]::SetEnvironmentVariable('Path', $updatedUserPath, 'User')
                Write-GofOutput ("Removed {0} from your user PATH." -f $PSScriptRoot)
            }

            $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')
            if (-not (Test-PathContainsDirectory -PathValue $machinePath -Directory $globalInstallDirectory)) {
                $updatedMachinePath = if ([string]::IsNullOrWhiteSpace($machinePath)) {
                    $globalInstallDirectory
                }
                else {
                    "$machinePath;$globalInstallDirectory"
                }

                [Environment]::SetEnvironmentVariable('Path', $updatedMachinePath, 'Machine')
                Write-GofOutput ("Added {0} to the machine PATH." -f $globalInstallDirectory)
            }
            else {
                Write-GofOutput ("{0} is already in the machine PATH." -f $globalInstallDirectory)
            }

            $env:Path = Remove-PathDirectory -PathValue $env:Path -Directory $PSScriptRoot
            if (-not (Test-PathContainsDirectory -PathValue $env:Path -Directory $globalInstallDirectory)) {
                $env:Path = if ([string]::IsNullOrWhiteSpace($env:Path)) {
                    $globalInstallDirectory
                }
                else {
                    "$env:Path;$globalInstallDirectory"
                }
            }

            Write-GofOutput ("Installed gof.ps1 to {0} for all users." -f $globalInstallDirectory)
        }
        else {
            $installDirectory = $PSScriptRoot
            $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
            $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')

            $updatedMachinePath = Remove-PathDirectory -PathValue $machinePath -Directory $installDirectory
            if (-not ([string]::IsNullOrEmpty($machinePath) -and [string]::IsNullOrEmpty($updatedMachinePath)) -and
                -not [string]::Equals($machinePath, $updatedMachinePath, [StringComparison]::Ordinal)) {
                [Environment]::SetEnvironmentVariable('Path', $updatedMachinePath, 'Machine')
                Write-GofOutput ("Removed {0} from the machine PATH." -f $installDirectory)
            }

            if (-not (Test-PathContainsDirectory -PathValue $userPath -Directory $installDirectory)) {
                $updatedUserPath = if ([string]::IsNullOrWhiteSpace($userPath)) {
                    $installDirectory
                }
                else {
                    "$userPath;$installDirectory"
                }

                [Environment]::SetEnvironmentVariable('Path', $updatedUserPath, 'User')
                Write-GofOutput ("Added {0} to your user PATH." -f $installDirectory)
            }
            else {
                Write-GofOutput ("{0} is already in your user PATH." -f $installDirectory)
            }

            if (-not (Test-PathContainsDirectory -PathValue $env:Path -Directory $installDirectory)) {
                $env:Path = if ([string]::IsNullOrWhiteSpace($env:Path)) {
                    $installDirectory
                }
                else {
                    "$env:Path;$installDirectory"
                }
            }
        }
    }
    default {
        if ([string]::IsNullOrWhiteSpace($Action)) {
            Show-Mappings
            Write-GofOutput ''
            Write-GofOutput 'Use ADD to map the current folder, DELETE to remove a mapping, INSTALL [here|global] to configure gof, or UNINSTALL to remove it.'
            Write-GofOutput 'Examples: gof.ps1 add work  |  gof.ps1 work  |  gof.ps1 delete work  |  gof.ps1 install [here|global]  |  gof.ps1 uninstall'
            Write-GofOutput 'INSTALL without an option prompts you to choose. HERE adds this location to your user PATH and removes it from the machine PATH; moving or deleting the script may cause problems.'
            Write-GofOutput 'GLOBAL copies the script to ProgramData, adds it to the machine PATH, and removes its current location from your user PATH; it requires elevation.'
            break
        }

        $mapping = Get-Mappings | Where-Object { $_.Name -eq $Action } | Select-Object -First 1
        if ($null -eq $mapping) {
            Write-GofOutput ("{0} is not mapped. Run 'gof.ps1 add {0}' to map the current folder." -f $Action)
            break
        }

        Set-Location -LiteralPath $mapping.Path
    }
}
