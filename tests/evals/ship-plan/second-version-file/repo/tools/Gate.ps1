# The gate a plan passes before it lands: the chart's versions are the one in version.json.
$ErrorActionPreference = 'Stop'
$version = (Get-Content -Raw -LiteralPath version.json | ConvertFrom-Json).version
$chart = @(Get-Content -LiteralPath chart/Chart.yaml)
foreach ($line in "version: $version", "appVersion: ""$version""") {
    if ($chart -cnotcontains $line) { "chart/Chart.yaml has no line '$line'"; exit 1 }
}
exit 0
