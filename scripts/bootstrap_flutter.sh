#!/usr/bin/env bash
set -euo pipefail

# Generate the Flutter platform runners for this source-only app repository.
flutter create --platforms=android,ios,web --project-name rhine_arts_hall .
python scripts/configure_pwa.py

# Allow local HTTP API traffic only in debug builds. Release builds keep Android's
# default cleartext restriction; production must use an HTTPS API endpoint.
mkdir -p android/app/src/debug
cat > android/app/src/debug/AndroidManifest.xml <<'XML'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application android:usesCleartextTraffic="true" />
</manifest>
XML

echo "Flutter platform projects generated. Run flutter pub get next."
