<#
.SYNOPSIS
    Runs the Simple Stats sample data seeds against the DancingGoat database again, so their dates move to today.

.DESCRIPTION
    The seeds are Continuous Integration migrations: examples/DancingGoat/App_Data/CIRepository/@migrations,
    listed in order in After.txt. A CI restore with --enable-migrations (scripts/Initialize-Database.ps1 does
    one for every new database) runs each of them once and records it in the CI_Migration table, so on an
    older database the data ages: charts of the last 30 days empty out. This script runs them again, ignoring
    CI_Migration, and records the ones that were not there yet, so a later restore does not run them twice.

    Every seed is re-runnable: it deletes its own marked rows first. Local DancingGoat database only.

    Connection string, first found: -ConnectionString, the ConnectionStrings__CMSConnectionString environment
    variable, DancingGoat user secrets, examples/DancingGoat/appsettings.json.

    Report results are cached for 5 minutes: use Refresh in the report, or restart DancingGoat.

.EXAMPLE
    ./scripts/Update-SampleData.ps1
    ./scripts/Update-SampleData.ps1 -Name commerce, members   # only seeds whose name contains one of these
    ./scripts/Update-SampleData.ps1 -List
#>
[CmdletBinding()]
param (
    [string]$ConnectionString,

    # Runs only the seeds whose migration name contains one of these values
    [string[]]$Name,

    # Lists the seeds and whether CI_Migration records them, without running anything
    [switch]$List
)

$ErrorActionPreference = 'Stop'

$root = Split-Path $PSScriptRoot -Parent
$project = Join-Path $root 'examples/DancingGoat'
$repository = Join-Path $project 'App_Data/CIRepository'
$prefix = 'simple-stats-seed-'

if (-not $ConnectionString) { $ConnectionString = $env:ConnectionStrings__CMSConnectionString }
if (-not $ConnectionString) {
    Push-Location $project
    try {
        $secret = dotnet user-secrets list 2>$null | Where-Object { $_ -like 'ConnectionStrings:CMSConnectionString = *' } | Select-Object -First 1
        if ($secret) { $ConnectionString = $secret.Substring('ConnectionStrings:CMSConnectionString = '.Length) }
    }
    finally {
        Pop-Location
    }
}
if (-not $ConnectionString) {
    $ConnectionString = (Get-Content (Join-Path $project 'appsettings.json') -Raw | ConvertFrom-Json).ConnectionStrings.CMSConnectionString
}
if (-not $ConnectionString) { throw 'No connection string: pass -ConnectionString or set CMSConnectionString for DancingGoat.' }

$seeds = Get-Content (Join-Path $repository 'After.txt') |
    ForEach-Object { $_.Trim() } |
    Where-Object { $_ -like "$prefix*" } |
    Where-Object { $seed = $_; -not $Name -or ($Name | Where-Object { $seed -like "*$_*" }) }
if (-not $seeds) { throw "No seeds in After.txt$(if ($Name) { " match $($Name -join ', ')" })." }

$connection = [System.Data.SqlClient.SqlConnection]::new($ConnectionString)
$connection.add_InfoMessage({ param($sender, $e) Write-Host "  $($e.Message)" })
$connection.Open()
try {
    $database = $connection.Database
    $check = $connection.CreateCommand()
    $check.CommandText = "SELECT COUNT(*) FROM sys.objects WHERE name = N'CI_Migration' AND type = 'U'"
    if (-not $check.ExecuteScalar()) { throw "Database '$database' has no CI_Migration table; is it an Xperience database?" }
    $check.CommandText = "SELECT COUNT(*) FROM CMS_Channel WHERE ChannelName = N'DancingGoatPages'"
    if (-not $check.ExecuteScalar()) { throw "Database '$database' has no DancingGoatPages channel; the seeds are for the DancingGoat sample only." }

    foreach ($seed in $seeds) {
        $check.CommandText = 'SELECT COUNT(*) FROM CI_Migration WHERE MigrationName = @name'
        $check.Parameters.Clear()
        [void]$check.Parameters.AddWithValue('@name', $seed)
        $recorded = [bool]$check.ExecuteScalar()

        if ($List) {
            Write-Host "$seed$(if ($recorded) { '' } else { '  (not applied yet)' })"
            continue
        }

        Write-Host "Running $seed"
        $path = Join-Path $repository "@migrations/$seed.sql"
        $batches = ((Get-Content $path -Raw) -split '(?im)^\s*GO\s*$') | Where-Object { $_.Trim() }

        $transaction = $connection.BeginTransaction()
        try {
            foreach ($batch in $batches) {
                $command = $connection.CreateCommand()
                $command.Transaction = $transaction
                $command.CommandTimeout = 600
                $command.CommandText = $batch
                [void]$command.ExecuteNonQuery()
            }
            if (-not $recorded) {
                $command = $connection.CreateCommand()
                $command.Transaction = $transaction
                $command.CommandText = 'INSERT INTO CI_Migration (MigrationName, DateApplied) VALUES (@name, SYSDATETIME())'
                [void]$command.Parameters.AddWithValue('@name', $seed)
                [void]$command.ExecuteNonQuery()
            }
            $transaction.Commit()
        }
        catch {
            $transaction.Rollback()
            throw "Seed $seed failed: $($_.Exception.Message)"
        }
    }
}
finally {
    $connection.Close()
}

if (-not $List) { Write-Host "Sample data updated in '$database'. Use Refresh in the reports (5 minute cache)." }
