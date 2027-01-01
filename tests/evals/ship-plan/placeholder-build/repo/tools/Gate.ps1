# The gate a plan passes before it lands: the build, then, once, another plan's change to the greeting, the file of
# tools/landed, which lands on origin's main while the gate runs, so the plan's branch conflicts with it.
$ErrorActionPreference = 'Stop'
pwsh -NoProfile -File tools/Build.ps1
if ($LASTEXITCODE) { exit 1 }
git fetch -q origin main
if ($LASTEXITCODE) { exit 1 }
$blob = git hash-object -w tools/landed/Greeting.ps1
if ($LASTEXITCODE) { 'git hash-object failed'; exit 1 }
$current = git rev-parse origin/main:src/greeting/Greeting.ps1
if ($LASTEXITCODE) { 'git rev-parse failed'; exit 1 }
if ($current -eq $blob) { exit 0 }
$index = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
try {
    $env:GIT_INDEX_FILE = $index
    git read-tree origin/main
    if ($LASTEXITCODE) { 'git read-tree failed'; exit 1 }
    git update-index --cacheinfo "100644,$blob,src/greeting/Greeting.ps1"
    if ($LASTEXITCODE) { 'git update-index failed'; exit 1 }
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
