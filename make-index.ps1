$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$docs = Join-Path $root 'docs'
if (-not (Test-Path $docs)) { New-Item -ItemType Directory -Path $docs | Out-Null }

$files = Get-ChildItem -Path $docs -Filter *.html |
         Where-Object { $_.Name -ne 'index.html' } |
         Sort-Object LastWriteTime -Descending

$rows = ''
foreach ($f in $files) {
    $title = $f.BaseName
    try {
        $raw = Get-Content -Path $f.FullName -Raw -Encoding UTF8
        if ($raw -match '(?is)<title>(.*?)</title>') { $title = $matches[1].Trim() }
    } catch { }
    $date = $f.LastWriteTime.ToString('yyyy-MM-dd')
    $rows += "      <li><a href=`"$($f.Name)`">$title</a><time>$date</time></li>`r`n"
}

if ($rows -eq '') {
    $rows = "      <li class=`"empty`">docs 資料夾裡還沒有 HTML 檔案</li>`r`n"
}

$built = Get-Date -Format 'yyyy-MM-dd HH:mm'

$html = @"
<!DOCTYPE html>
<html lang="zh-Hant">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>目錄</title>
<style>
:root{--paper:#E4E7E1;--card:#F6F7F3;--ink:#171C16;--muted:#5C645A;--rule:#C3C9BF}
*{box-sizing:border-box}
html{font-size:clamp(15px,0.42vw + 13.4px,19px)}
body{margin:0;background:var(--paper);color:var(--ink);line-height:1.7;
  font-family:"PingFang TC","Microsoft JhengHei","Noto Sans TC",system-ui,sans-serif;
  -webkit-font-smoothing:antialiased}
.wrap{max-width:52rem;margin:0 auto;padding:clamp(3rem,8vw,6rem) clamp(1rem,4vw,3rem)}
.eyebrow{font-family:ui-monospace,"Menlo",monospace;font-size:.72rem;letter-spacing:.18em;
  text-transform:uppercase;color:var(--muted);margin:0 0 .6rem}
h1{font-family:"Noto Serif TC","Songti TC",serif;font-weight:900;
  font-size:clamp(2.2rem,6vw,3.6rem);line-height:1.05;letter-spacing:-.02em;margin:0 0 2.5rem}
ul{list-style:none;margin:0;padding:0;border-top:1px solid var(--rule)}
li{border-bottom:1px solid var(--rule);display:flex;align-items:baseline;
  justify-content:space-between;gap:1.5rem;padding:1.05rem .2rem}
li a{color:inherit;text-decoration:none;font-size:1.06rem;font-weight:600;
  border-bottom:2px solid transparent;transition:border-color .15s}
li a:hover,li a:focus-visible{border-bottom-color:var(--ink)}
li time{font-family:ui-monospace,"Menlo",monospace;font-size:.78rem;
  color:var(--muted);white-space:nowrap}
li.empty{color:var(--muted);font-size:.95rem}
footer{margin-top:3rem;font-family:ui-monospace,"Menlo",monospace;
  font-size:.72rem;color:var(--muted)}
:focus-visible{outline:2px solid var(--ink);outline-offset:3px}
</style>
</head>
<body>
<div class="wrap">
  <p class="eyebrow">Index</p>
  <h1>目錄</h1>
  <ul>
$rows  </ul>
  <footer>Built $built</footer>
</div>
</body>
</html>
"@

Set-Content -Path (Join-Path $docs 'index.html') -Value $html -Encoding UTF8
Write-Host ("      Index rebuilt with {0} page(s)." -f $files.Count)
