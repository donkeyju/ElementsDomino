#!/bin/bash
# APK 만들기 준비 (이 작업 환경용). 구글 SDK 내려받기(dl.google.com)가 막혀 있어서
# 고도가 찾는 'Android SDK' 자리를 /tmp/sdk 에 흉내 내고, apksigner 대신 Sign.java(공식 apksig 라이브러리)로 서명함.
#  1) 고도 안드로이드 틀: github 릴리스의 export_templates.tpz 에서 android_debug.apk / android_release.apk 만 꺼내
#     ~/.local/share/godot/export_templates/4.7.2.stable/ 에 넣기
#  2) 이 스크립트 실행 → 편집기 설정 export/android/android_sdk_path = "/tmp/sdk"
#  3) godot --headless --export-debug "Android" build/ElementsDomino.apk
# 서명은 v2만 (안드로이드 7.0 이상, 고도 최소 버전과 같음). 디버그 키: ~/.local/share/godot/keystores/debug.keystore
set -e
D=$(cd "$(dirname "$0")" && pwd)
mkdir -p /tmp/signer /tmp/sdk/build-tools/35.0.0 /tmp/sdk/platform-tools
curl -sL -o /tmp/signer/apksig.jar https://repo1.maven.org/maven2/com/android/tools/build/apksig/2.3.0/apksig-2.3.0.jar
javac -cp /tmp/signer/apksig.jar -d /tmp/signer "$D/Sign.java"
cat > /tmp/sdk/build-tools/35.0.0/apksigner <<'S'
#!/bin/sh
exec java --add-exports java.base/sun.security.x509=ALL-UNNAMED --add-exports java.base/sun.security.pkcs=ALL-UNNAMED --add-exports java.base/sun.security.util=ALL-UNNAMED -cp /tmp/signer/apksig.jar:/tmp/signer Sign "$@"
S
printf '#!/bin/sh\necho "adb not available"\nexit 1\n' > /tmp/sdk/platform-tools/adb
chmod +x /tmp/sdk/build-tools/35.0.0/apksigner /tmp/sdk/platform-tools/adb
