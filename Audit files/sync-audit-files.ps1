$ErrorActionPreference = 'Continue'

$src = 'C:\Users\bizgr\.lmstudio\apps\bionic\projects\d49037d8-47f4-5808-9028-c707de117f8f\workspace'
$dst = $PSScriptRoot

$files = @(
  @{ from = "$src\cloud\server.js";       to = "$dst\server.js" },
  @{ from = "$src\cloud\Dockerfile";      to = "$dst\Dockerfile" },
  @{ from = "$src\cloud\package.json";    to = "$dst\package.json" },
  @{ from = "$src\cloud\README.md";       to = "$dst\README.md" },
  @{ from = "$src\cloud\.env.example";    to = "$dst\.env.example" },
  @{ from = "$src\render.yaml";           to = "$dst\render.yaml" }
)

function Find-Git {
  $g = Get-Command git -ErrorAction SilentlyContinue
  if ($g) { return $g.Source }
  $dirs = Get-ChildItem "$env:LOCALAPPDATA\GitHubDesktop" -Directory -Filter 'app-*' -ErrorAction SilentlyContinue |
          Sort-Object Name -Descending
  foreach ($d in $dirs) {
    $p = Join-Path $d.FullName 'resources\app\git\cmd\git.exe'
    if (Test-Path $p) { return $p }
  }
  return $null
}

function Find-RepoRoot($start) {
  $d = Get-Item $start
  while ($d) {
    if (Test-Path (Join-Path $d.FullName '.git')) { return $d.FullName }
    $d = $d.Parent
  }
  return $null
}

Write-Host ''
Write-Host '  Syncing latest app files...' -ForegroundColor Cyan
$missing = 0
foreach ($f in $files) {
  if (Test-Path $f.from) {
    Copy-Item $f.from $f.to -Force
    Write-Host ('   updated ' + (Split-Path $f.to -Leaf))
  } else {
    Write-Host ('   MISSING source: ' + $f.from) -ForegroundColor Yellow
    $missing++
  }
}

$build = ''
try {
  $m = (Select-String -Path (Join-Path $dst 'server.js') -Pattern "build: '([^']+)'" -AllMatches).Matches
  if ($m) { $build = ($m.Value -join ', ') }
} catch {}

Write-Host ''
Write-Host ('  Files synced. Build = ' + $build) -ForegroundColor Green

$git = Find-Git
if (-not $git) {
  Write-Host '  Git not found. Install Git or GitHub Desktop to enable auto-push.' -ForegroundColor Yellow
  exit
}

$repo = Find-RepoRoot $dst
if (-not $repo) {
  Write-Host ''
  Write-Host '  No git repository found above this folder.' -ForegroundColor Yellow
  Write-Host '  Open GitHub Desktop > Add Local Repository, then run this again.'
  exit
}

Write-Host ('  Repo: ' + $repo)

& $git -C $repo add -A
$changes = & $git -C $repo status --porcelain
if ($changes) {
  $msg = 'Sync app files — ' + $build + ' — ' + (Get-Date -Format 'yyyy-MM-dd HH:mm')
  & $git -C $repo commit -m $msg
  if ($LASTEXITCODE -eq 0) { Write-Host '   committed' -ForegroundColor Green }
} else {
  Write-Host '   no file changes to commit'
}

Write-Host '   pushing...'
& $git -C $repo push -u origin HEAD
if ($LASTEXITCODE -eq 0) {
  Write-Host '   pushed to GitHub — Render will auto-deploy.' -ForegroundColor Green
} else {
  Write-Host '   push failed. Sign in when Windows/GitHub prompts, then run this sync again.' -ForegroundColor Yellow
}

Write-Host ''
if ($missing -gt 0) { Write-Host "  ($missing source file(s) missing - nothing was deleted.)" -ForegroundColor Yellow }
