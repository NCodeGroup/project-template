function Format-DailyReport {
    param([string]$Title, [double[]]$Value)
    $total = ($Value | Measure-Object -Sum).Sum
    '{0}: {1}' -f $Title.ToUpperInvariant(), $total.ToString('0.00', [Globalization.CultureInfo]::InvariantCulture)
}

function Format-WeeklyReport {
    param([string]$Title, [double[]]$Value)
    $total = ($Value | Measure-Object -Sum).Sum
    '{0} (week): {1}' -f $Title.ToUpperInvariant(), $total.ToString('0.00', [Globalization.CultureInfo]::InvariantCulture)
}
