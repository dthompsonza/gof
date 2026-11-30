[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string] $Action,

    [Parameter(Position = 1)]
    [string] $Name
)

$ErrorActionPreference = 'Stop'
$globalInstallDirectory = Join-Path -Path $env:ProgramData -ChildPath 'GotoFolder'
$globalInstallPath = [IO.Path]::GetFullPath($globalInstallDirectory).TrimEnd([char[]]@('\', '/'))
$scriptDirectoryPath = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd([char[]]@('\', '/'))
$mappingDirectory = if ([string]::Equals($scriptDirectoryPath, $globalInstallPath, [StringComparison]::OrdinalIgnoreCase)) {
    Join-Path -Path $env:LOCALAPPDATA -ChildPath 'GotoFolder'
}
else {
    $PSScriptRoot
}
$mappingFile = Join-Path -Path $mappingDirectory -ChildPath 'gof-mappings.txt'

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
        Write-Output 'No folder mappings found.'
        return
    }

    Write-Output ("{0}`t{1}" -f 'NAME', 'FOLDER')
    foreach ($mapping in $mappings) {
        Write-Output ("{0}`t{1}" -f $mapping.Name, $mapping.Path)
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
            Write-Output ("{0} already mapped to {1}" -f $Name, $existing.Path)
            Write-Output ("Run 'gof.ps1 delete {0}' if you would like to remove it." -f $Name)
            break
        }

        $mappings += [pscustomobject]@{
            Name = $Name
            Path = (Get-Location).Path
        }
        Save-Mappings -Mappings $mappings
        Write-Output ("Mapped {0} to {1}" -f $Name, (Get-Location).Path)
    }
    'delete' {
        if ([string]::IsNullOrWhiteSpace($Name)) {
            throw 'Please provide a name: gof.ps1 delete NAME'
        }

        $mappings = @(Get-Mappings)
        $remaining = @($mappings | Where-Object { $_.Name -ne $Name })
        if ($remaining.Count -eq $mappings.Count) {
            Write-Output ("{0} is not mapped." -f $Name)
            break
        }

        Save-Mappings -Mappings $remaining
        Write-Output ("Deleted mapping for {0}." -f $Name)
    }
    'list' {
        Show-Mappings
    }
    'install' {
        $installMode = $Name
        if ([string]::IsNullOrWhiteSpace($installMode)) {
            Write-Output 'Choose how to configure Goto Folder:'
            Write-Output '  here   - Use this script location and add it to your user PATH.'
            Write-Output '           This may cause problems if you move or delete the script.'
            Write-Output '  global - Copy the script to a shared location and add it to the machine PATH.'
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

            $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
            $updatedUserPath = Remove-PathDirectory -PathValue $userPath -Directory $PSScriptRoot
            if (-not ([string]::IsNullOrEmpty($userPath) -and [string]::IsNullOrEmpty($updatedUserPath)) -and
                -not [string]::Equals($userPath, $updatedUserPath, [StringComparison]::Ordinal)) {
                [Environment]::SetEnvironmentVariable('Path', $updatedUserPath, 'User')
                Write-Output ("Removed {0} from your user PATH." -f $PSScriptRoot)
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
                Write-Output ("Added {0} to the machine PATH." -f $globalInstallDirectory)
            }
            else {
                Write-Output ("{0} is already in the machine PATH." -f $globalInstallDirectory)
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

            Write-Output ("Installed gof.ps1 to {0} for all users." -f $globalInstallDirectory)
        }
        else {
            $installDirectory = $PSScriptRoot
            $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
            $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')

            $updatedMachinePath = Remove-PathDirectory -PathValue $machinePath -Directory $installDirectory
            if (-not ([string]::IsNullOrEmpty($machinePath) -and [string]::IsNullOrEmpty($updatedMachinePath)) -and
                -not [string]::Equals($machinePath, $updatedMachinePath, [StringComparison]::Ordinal)) {
                [Environment]::SetEnvironmentVariable('Path', $updatedMachinePath, 'Machine')
                Write-Output ("Removed {0} from the machine PATH." -f $installDirectory)
            }

            if (-not (Test-PathContainsDirectory -PathValue $userPath -Directory $installDirectory)) {
                $updatedUserPath = if ([string]::IsNullOrWhiteSpace($userPath)) {
                    $installDirectory
                }
                else {
                    "$userPath;$installDirectory"
                }

                [Environment]::SetEnvironmentVariable('Path', $updatedUserPath, 'User')
                Write-Output ("Added {0} to your user PATH." -f $installDirectory)
            }
            else {
                Write-Output ("{0} is already in your user PATH." -f $installDirectory)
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
            Write-Output ''
            Write-Output 'Use ADD to map the current folder, DELETE to remove a mapping, or INSTALL [here|global] to configure gof.'
            Write-Output 'Examples: gof.ps1 add work  |  gof.ps1 work  |  gof.ps1 delete work  |  gof.ps1 install [here|global]'
            Write-Output 'INSTALL without an option prompts you to choose. HERE adds this location to your user PATH and removes it from the machine PATH; moving or deleting the script may cause problems.'
            Write-Output 'GLOBAL copies the script to ProgramData, adds it to the machine PATH, and removes its current location from your user PATH; it requires elevation.'
            break
        }

        $mapping = Get-Mappings | Where-Object { $_.Name -eq $Action } | Select-Object -First 1
        if ($null -eq $mapping) {
            Write-Output ("{0} is not mapped. Run 'gof.ps1 add {0}' to map the current folder." -f $Action)
            break
        }

        Set-Location -LiteralPath $mapping.Path
    }
}
