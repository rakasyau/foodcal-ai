param(
    [string]$Catatan = "",
    [string]$CatatanFile = "",
    [switch]$SkipTests,
    [string]$Target = "main"
)

$ErrorActionPreference = "Stop"

$akar = Split-Path -Parent $PSScriptRoot
Push-Location $akar
try {
    $pubspec = Get-Content -Path "pubspec.yaml" -Raw
    if ($pubspec -notmatch '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)(?:\+([0-9]+))?') {
        throw "Gagal membaca versi dari pubspec.yaml."
    }

    $versi = $Matches[1]
    $buildNumber = if ($Matches[2]) { $Matches[2] } else { "1" }
    $tag = "v$versi"

    Write-Host "==> Menyiapkan rilis $tag (build $buildNumber)" -ForegroundColor Cyan

    if (-not $SkipTests) {
        Write-Host "==> Menjalankan flutter analyze..."
        flutter analyze
        if ($LASTEXITCODE -ne 0) { throw "flutter analyze gagal." }

        Write-Host "==> Menjalankan flutter test..."
        flutter test
        if ($LASTEXITCODE -ne 0) { throw "flutter test gagal." }
    }

    Write-Host "==> Membangun APK split-per-abi..."
    flutter build apk --release --split-per-abi
    if ($LASTEXITCODE -ne 0) { throw "Build split APK gagal." }

    Write-Host "==> Membangun APK universal..."
    flutter build apk --release
    if ($LASTEXITCODE -ne 0) { throw "Build universal APK gagal." }

    $folderDist = Join-Path $akar "dist"
    New-Item -ItemType Directory -Force -Path $folderDist | Out-Null

    $sumberArm64 = "build/app/outputs/flutter-apk/app-arm64-v8a-release.apk"
    $sumberArm32 = "build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk"
    $sumberUniversal = "build/app/outputs/flutter-apk/app-release.apk"

    foreach ($berkas in @($sumberArm64, $sumberArm32, $sumberUniversal)) {
        if (-not (Test-Path $berkas)) {
            throw "Berkas APK tidak ditemukan: $berkas"
        }
    }

    $tujuanArm64 = Join-Path $folderDist "FoodCalAI-$versi-arm64-v8a.apk"
    $tujuanArm32 = Join-Path $folderDist "FoodCalAI-$versi-armeabi-v7a.apk"
    $tujuanUniversal = Join-Path $folderDist "FoodCalAI-$versi-universal.apk"
    $tujuanSums = Join-Path $folderDist "SHA256SUMS.txt"

    Copy-Item $sumberArm64 $tujuanArm64 -Force
    Copy-Item $sumberArm32 $tujuanArm32 -Force
    Copy-Item $sumberUniversal $tujuanUniversal -Force

    $barisHash = foreach ($targetApk in @($tujuanArm64, $tujuanArm32, $tujuanUniversal)) {
        $hash = (Get-FileHash -Path $targetApk -Algorithm SHA256).Hash.ToLowerInvariant()
        "$hash  $(Split-Path -Leaf $targetApk)"
    }
    Set-Content -Path $tujuanSums -Value $barisHash -Encoding UTF8

    Write-Host "==> Aset siap di dist/:" -ForegroundColor Green
    Get-ChildItem $tujuanArm64, $tujuanArm32, $tujuanUniversal, $tujuanSums | Select-Object Name, Length

    if ($CatatanFile -and (Test-Path $CatatanFile)) {
        gh release create $tag $tujuanArm64 $tujuanArm32 $tujuanUniversal $tujuanSums `
            --title "FoodCal AI $tag" `
            --notes-file $CatatanFile `
            --target $Target
    } elseif ($Catatan) {
        gh release create $tag $tujuanArm64 $tujuanArm32 $tujuanUniversal $tujuanSums `
            --title "FoodCal AI $tag" `
            --notes $Catatan `
            --target $Target
    } else {
        gh release create $tag $tujuanArm64 $tujuanArm32 $tujuanUniversal $tujuanSums `
            --title "FoodCal AI $tag" `
            --generate-notes `
            --target $Target
    }
    if ($LASTEXITCODE -ne 0) { throw "Gagal menerbitkan GitHub Release $tag." }

    Write-Host "==> Rilis $tag berhasil diterbitkan!" -ForegroundColor Green
} finally {
    Pop-Location
}
