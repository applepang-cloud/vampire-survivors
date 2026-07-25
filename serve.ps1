param([int]$Port = 8858)
$ErrorActionPreference = "Stop"
$root = Join-Path $PSScriptRoot "build\web"
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "Serving $root on http://localhost:$Port/"
$mime = @{
  ".html"="text/html"; ".css"="text/css"; ".js"="application/javascript";
  ".mjs"="application/javascript"; ".json"="application/json"; ".wasm"="application/wasm";
  ".png"="image/png"; ".ico"="image/x-icon"; ".webp"="image/webp";
  ".jpg"="image/jpeg"; ".jpeg"="image/jpeg"; ".svg"="image/svg+xml";
  ".otf"="font/otf"; ".ttf"="font/ttf"; ".woff"="font/woff"; ".woff2"="font/woff2";
  ".bin"="application/octet-stream"; ".map"="application/json"; ".symbols"="text/plain"
}
try {
  while ($listener.IsListening) {
    # Per-request try/catch so a single bad request (e.g. a file being
    # rewritten during a rebuild) never tears down the whole server.
    try {
      $ctx = $listener.GetContext()
      $path = [System.Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath)
      if ($path -eq "/" -or $path -eq "") { $path = "/index.html" }
      $file = Join-Path $root ($path.TrimStart("/"))
      if (Test-Path $file -PathType Leaf) {
        # retry briefly if the file is momentarily locked by a build
        $bytes = $null
        for ($i = 0; $i -lt 5; $i++) {
          try { $bytes = [System.IO.File]::ReadAllBytes($file); break }
          catch { Start-Sleep -Milliseconds 120 }
        }
        if ($null -eq $bytes) { throw "locked: $file" }
        $ext = [System.IO.Path]::GetExtension($file).ToLower()
        $ctx.Response.ContentType = if ($mime.ContainsKey($ext)) { $mime[$ext] } else { "application/octet-stream" }
        $ctx.Response.ContentLength64 = $bytes.Length
        if ($ctx.Request.HttpMethod -ne "HEAD") {
          $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
        }
      } else {
        $ctx.Response.StatusCode = 404
      }
      $ctx.Response.Close()
    } catch {
      try { $ctx.Response.StatusCode = 500; $ctx.Response.Close() } catch {}
    }
  }
} finally {
  $listener.Stop()
}
