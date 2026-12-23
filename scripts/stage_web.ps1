$ErrorActionPreference = "Stop"
moon build --target js --release
New-Item -ItemType Directory -Force -Path "web\vendor" | Out-Null
Copy-Item -Force "_build\js\release\build\web_api\web_api.js" "web\vendor\moonproj.js"
Write-Host "Staged web/vendor/moonproj.js successfully! Start a local server with: python -m http.server 8080 -d web"
