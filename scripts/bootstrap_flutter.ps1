flutter create --platforms=android,ios,web --project-name rhine_arts_hall .
python scripts/configure_pwa.py
New-Item -ItemType Directory -Force -Path "android/app/src/debug" | Out-Null
@'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application android:usesCleartextTraffic="true" />
</manifest>
'@ | Set-Content -Encoding utf8 "android/app/src/debug/AndroidManifest.xml"
Write-Host "Flutter platform projects generated. Run flutter pub get next."
