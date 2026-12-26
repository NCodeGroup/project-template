function Get-Discounted {
    param([double]$Total, [double]$Percent)
    $Total * (100 - $Percent) / 100
}
