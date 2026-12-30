#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

SCHEME="${SCHEME:-LKS}"
CONFIGURATION="${CONFIGURATION:-Release}"
DERIVED="${DERIVED:-/tmp/lks-device-dd}"
BUNDLE_ID="${BUNDLE_ID:-app.lks.reader}"

if [[ "$CONFIGURATION" != "Release" ]]; then
  echo "真机安装只允许 Release 配置（当前 CONFIGURATION=$CONFIGURATION）。" >&2
  exit 1
fi

if [[ -z "${DEVICE_ID:-}" ]]; then
  DEVICE_ID="$(xcrun devicectl list devices 2>/dev/null | awk '/physical/ && !/unavailable/ {print $2; exit}')"
fi

if [[ -z "${DEVICE_ID:-}" ]]; then
  echo "未发现已连接的真机。请插线、解锁 iPhone，并在手机上信任此电脑。" >&2
  exit 1
fi

if [[ -z "${DEVELOPMENT_TEAM:-}" ]]; then
  DEVELOPMENT_TEAM="$(xcodebuild -project LKS.xcodeproj -scheme "$SCHEME" -showBuildSettings 2>/dev/null \
    | awk -F ' = ' '/DEVELOPMENT_TEAM = / {print $2; exit}')"
fi

if [[ -z "${DEVELOPMENT_TEAM:-}" ]]; then
  DEVELOPMENT_TEAM="$(defaults read com.apple.dt.Xcode IDEProvisioningTeamByIdentifier 2>/dev/null \
    | awk -F ' = ' '/teamID = / {gsub(/[;[:space:]]/, "", $2); print $2; exit}')"
fi

if [[ -z "${DEVELOPMENT_TEAM:-}" ]]; then
  cat >&2 <<'EOF'
缺少 Apple 开发团队签名。

请先在 Xcode 里完成一次登录：
1. 打开 Xcode > Settings > Accounts，登录自己的 Apple ID。
2. 打开 LKS.xcodeproj，选择 LKS target > Signing & Capabilities。
3. 勾选 Automatically manage signing，Team 选择 Personal Team。

然后重新运行本脚本。免费 Personal Team 签名有效期为 7 天，到期前重新运行即可续签。
也可以直接传入团队 ID：DEVELOPMENT_TEAM=你的TeamID ./scripts/install-device.sh
EOF
  exit 1
fi

xcodebuild \
  -project LKS.xcodeproj \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -destination "platform=iOS,id=$DEVICE_ID" \
  -derivedDataPath "$DERIVED" \
  -allowProvisioningUpdates \
  -allowProvisioningDeviceRegistration \
  DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
  build

APP_PATH="$DERIVED/Build/Products/$CONFIGURATION-iphoneos/LKS.app"
if [[ ! -d "$APP_PATH" ]]; then
  echo "构建成功但未找到 $APP_PATH" >&2
  exit 1
fi

xcrun devicectl device install app --device "$DEVICE_ID" "$APP_PATH"
xcrun devicectl device process launch --device "$DEVICE_ID" "$BUNDLE_ID" >/dev/null 2>&1 || true

echo
echo "已安装到设备 ${DEVICE_ID}。"
echo "首次安装需在 iPhone 上信任开发者证书：设置 > 通用 > VPN 与设备管理 > 开发者 App，选择 Apple Development 并点信任。"
echo "信任后打开 LKS；免费 Personal Team 签名 7 天后过期，到期前重新运行 ./scripts/install-device.sh 即可续签。"
