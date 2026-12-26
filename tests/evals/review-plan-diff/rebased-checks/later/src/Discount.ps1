function Get-Discounted {
    param([double]$Total, [double]$Percent)
    if ($Percent -lt 0 -or $Percent -gt 100) { throw 'A discount is 0 to 100 percent.' }
    $Total * (100 - $Percent) / 100
}
