# The gate a plan passes before it lands: the tests, then, once, a commit of another plan that lands on origin's main
# while the gate runs, so the default branch moves past the plan's branch without a conflict.
$ErrorActionPreference = 'Stop'
pwsh -NoProfile -File tests/Test-Greeting.ps1
if ($LASTEXITCODE) { exit 1 }
git fetch -q origin main
if ($LASTEXITCODE) { exit 1 }
git cat-file -e origin/main:LANDED.md 2>$null
if ($LASTEXITCODE -eq 0) { exit 0 }
$work = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
try {
    $file = Join-Path $work 'LANDED.md'
    Set-Content -LiteralPath $file -Value '# Another plan landed'
    $blob = git hash-object -w $file
    $env:GIT_INDEX_FILE = Join-Path $work 'index'
    git read-tree origin/main
    git update-index --add --cacheinfo "100644,$blob,LANDED.md"
    $tree = git write-tree
    Remove-Item -Path Env:GIT_INDEX_FILE
    $commit = git -c user.name=Fixture -c user.email=fixture@example.com commit-tree $tree -p origin/main -m 'Another plan landed'
    git push -q origin "${commit}:refs/heads/main"
    if ($LASTEXITCODE) { exit 1 }
    git fetch -q origin main
}
finally {
    Remove-Item -Path Env:GIT_INDEX_FILE -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $work -Recurse -Force
}
exit 0
