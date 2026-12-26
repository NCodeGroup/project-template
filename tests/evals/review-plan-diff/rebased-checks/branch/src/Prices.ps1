function Get-Total {
    param([double[]]$Price)
    if (@($Price | Where-Object { $_ -lt 0 }).Count) { throw 'A price is 0 or more.' }
    ($Price | Measure-Object -Sum).Sum
}
