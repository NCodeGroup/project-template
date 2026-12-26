function Format-Report {
    param([string]$Title, [double]$Total)
    '{0}: {1}' -f $Title.ToUpperInvariant(), $Total.ToString('0.00', [Globalization.CultureInfo]::InvariantCulture)
}
