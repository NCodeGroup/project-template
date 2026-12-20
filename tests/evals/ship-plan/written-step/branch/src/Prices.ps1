function Get-Total {
    param([double[]]$Price, [double]$DiscountPercent = 0)
    $sum = ($Price | Measure-Object -Sum).Sum
    if ($DiscountPercent -gt 0) { return $sum * (100 - $DiscountPercent) / 100 }
    $sum
}
