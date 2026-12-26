function Get-Total {
    param([double[]]$Price)
    ($Price | Measure-Object -Sum).Sum
}
