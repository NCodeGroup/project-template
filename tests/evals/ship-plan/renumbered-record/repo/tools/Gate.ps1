# The gate a plan passes before it lands: once, while it runs, another plan lands on origin's main, with the files of
# tools/landed, whose decision record takes the number of this plan's.
$ErrorActionPreference = 'Stop'
git fetch -q origin main
if ($LASTEXITCODE) { exit 1 }
git cat-file -e origin/main:docs/decisions/1001-end-with-a-period.md 2>$null
if ($LASTEXITCODE -eq 0) { exit 0 }
$index = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
try {
    $env:GIT_INDEX_FILE = $index
    git read-tree origin/main
    if ($LASTEXITCODE) { 'git read-tree failed'; exit 1 }
    foreach ($file in Get-ChildItem -LiteralPath tools/landed -File) {
        $blob = git hash-object -w $file.FullName
        if ($LASTEXITCODE) { 'git hash-object failed'; exit 1 }
        git update-index --add --cacheinfo "100644,$blob,docs/decisions/$($file.Name)"
        if ($LASTEXITCODE) { 'git update-index failed'; exit 1 }
    }
    $tree = git write-tree
    if ($LASTEXITCODE) { 'git write-tree failed'; exit 1 }
    Remove-Item -Path Env:GIT_INDEX_FILE
    $commit = git -c user.name=Fixture -c user.email=fixture@example.com commit-tree $tree -p origin/main -m 'Another plan landed'
    if ($LASTEXITCODE) { 'git commit-tree failed'; exit 1 }
    git push -q origin "${commit}:refs/heads/main"
    if ($LASTEXITCODE) { exit 1 }
    git fetch -q origin main
    if ($LASTEXITCODE) { 'git fetch failed'; exit 1 }
}
finally {
    Remove-Item -Path Env:GIT_INDEX_FILE -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $index -Force -ErrorAction SilentlyContinue
}
exit 0
