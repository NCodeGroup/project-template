<#
.SYNOPSIS
    Print each row of a report's CSV file as one line: its name and its total.
#>
param([string]$Path)
if (-not $Path) { throw 'Export-Report.ps1: usage: Export-Report.ps1 -Path <file.csv>' }
if (-not (Test-Path -LiteralPath $Path)) { throw "Export-Report.ps1: couldn't read the report." }
$rows = @(Import-Csv -LiteralPath $Path)
if (-not $rows.Count) { Write-Warning 'No rows.' }
foreach ($row in $rows) { '{0}: {1}' -f $row.Name, $row.Total }
