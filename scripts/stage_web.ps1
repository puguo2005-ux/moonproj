$ErrorActionPreference = "Stop"
moon build --target js --release
moon build --target wasm-gc --release
New-Item -ItemType Directory -Force -Path "web\vendor" | Out-Null
Copy-Item -Force "_build\js\release\build\web_api\web_api.js" "web\vendor\moonproj.js"
Copy-Item -Force "_build\wasm-gc\release\build\web_api\web_api.wasm" "web\vendor\moonproj.wasm"
Write-Host "Staged web/vendor/moonproj.js & web/vendor/moonproj.wasm successfully!"
