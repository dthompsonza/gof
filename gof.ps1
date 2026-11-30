[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string] $Action,

    [Parameter(Position = 1)]
    [string] $Name
)

$ErrorActionPreference = 'Stop'
$mappingFile = Join-Path -Path $PSScriptRoot -ChildPath 'gof-mappings.txt'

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
        $installDirectory = $PSScriptRoot
        $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
        $machinePath = [Environment]::GetEnvironmentVariable('Path', 'Machine')

        if (Test-PathContainsDirectory -PathValue "$userPath;$machinePath" -Directory $installDirectory) {
            Write-Output ("{0} is already in your PATH configuration." -f $installDirectory)
        }
        else {
            $updatedUserPath = if ([string]::IsNullOrWhiteSpace($userPath)) {
                $installDirectory
            }
            else {
                "$userPath;$installDirectory"
            }

            [Environment]::SetEnvironmentVariable('Path', $updatedUserPath, 'User')
            Write-Output ("Added {0} to your user PATH." -f $installDirectory)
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
    default {
        if ([string]::IsNullOrWhiteSpace($Action)) {
            Show-Mappings
            Write-Output ''
            Write-Output 'Use ADD to map the current folder, DELETE to remove a mapping, or INSTALL to add gof.ps1 to your user PATH.'
            Write-Output 'Examples: gof.ps1 add work  |  gof.ps1 work  |  gof.ps1 delete work  |  gof.ps1 install'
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
