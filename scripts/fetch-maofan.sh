#!/bin/sh
# 下载并注入 MaoFan（猫点饭）LuCI 主题包到 OpenWrt 源码树 package/maofan/。
#
# 为什么不进 fork：fork 的 sync 是 fast-forward，塞进 package/ 会被上游同步冲掉；
# 也不走 feeds——上游没有这个包。固定 commit + tarball SHA256 双重钉死，构建输入可复现。
# 上游 Releases 的 ipk 是给装机 opkg/apk 用的；固件源码编译集成走这里。
#
# 用法: scripts/fetch-maofan.sh <openwrt-dir>
#   build / pr-check 两个 workflow 都在 defconfig 之前调用，保证
#   CONFIG_PACKAGE_luci-theme-maofan 等键能被 make defconfig 识别。
#   stdout 会输出 MAOFAN_* 的 key=value 行（build workflow 写进 GITHUB_ENV / BUILD_INFO）。
set -eu

MAOFAN_REPO=huladabang/luci-theme-maofan
# v1.1.0（2026-12-04 发布，tag v1.1.0）
MAOFAN_VERSION=1.1.0
MAOFAN_COMMIT=fdb4a231da7fc8f1bf989ec2ff5b2da5ed925ec1
# tar -xzf 时确定归属后写死；上游更新版本时同步更新 commit 与本值。
MAOFAN_TARBALL_SHA256=b684a87d66985070d06f9945a0c928031e1b4b35987de1d880025fb2d6b7a6f9
# 注入后必须存在的包（缺一即失败，防止半截注入进编译）
MAOFAN_PACKAGES='luci-theme-maofan luci-app-maofan maofan-data maofan-stun'

OPENWRT="${1:?用法: fetch-maofan.sh <openwrt-dir>}"
DEST="$OPENWRT/package/maofan"

# sha256 兼容：CI 有 sha256sum，macOS 本地测试只有 shasum
if command -v sha256sum >/dev/null 2>&1; then
  sha256_of() { sha256sum "$1" | cut -d' ' -f1; }
else
  sha256_of() { shasum -a 256 "$1" | cut -d' ' -f1; }
fi
check_sha() { # check_sha <file> <expected>
  [ "$(sha256_of "$1")" = "$2" ]
}

if [ -f "$DEST/luci-theme-maofan/Makefile" ] && [ -f "$DEST/maofan-data/Makefile" ]; then
  echo "maofan 已注入: $DEST, 跳过下载"
else
  TARBALL="$OPENWRT/dl/maofan-$MAOFAN_COMMIT.tar.gz"
  URLS="
    https://github.com/${MAOFAN_REPO}/archive/${MAOFAN_COMMIT}.tar.gz
    https://codeload.github.com/${MAOFAN_REPO}/tar.gz/${MAOFAN_COMMIT}
  "
  mkdir -p "$OPENWRT/dl"
  # dl 里已有且校验通过就直接复用（重跑 / 断点续传场景）
  if ! check_sha "$TARBALL" "$MAOFAN_TARBALL_SHA256"; then
    ok=0
    for url in $URLS; do
      echo "下载 $url"
      # --max-time 限单次尝试，避免代理半死不活时把整个 job 卡死
      if curl -fsSL --retry 3 --connect-timeout 15 --max-time 180 \
           -o "$TARBALL.part" "$url"; then
        mv "$TARBALL.part" "$TARBALL"
        ok=1
        break
      fi
      rm -f "$TARBALL.part"
      echo "::warning::下载失败: $url"
    done
    [ "$ok" = 1 ] || { echo "FAIL: maofan tarball 两个源都下载失败" >&2; exit 1; }
  else
    echo "复用缓存: $TARBALL"
  fi
  check_sha "$TARBALL" "$MAOFAN_TARBALL_SHA256" || {
    echo "FAIL: maofan tarball SHA256 不匹配。上游若更新，需人工复核新 commit 内容后"
    echo "      再更新 scripts/fetch-maofan.sh 的 MAOFAN_COMMIT / MAOFAN_TARBALL_SHA256。" >&2
    exit 1
  }

  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT
  tar -xzf "$TARBALL" -C "$TMP"
  SRC="$(find "$TMP" -maxdepth 1 -type d -name "${MAOFAN_REPO#*/}-*")"
  [ -n "$SRC" ] || { echo "FAIL: tarball 里没有源码目录" >&2; exit 1; }
  mkdir -p "$DEST"
  # 只取 packages/（仓库里的 .github、docs、scripts 与固件编译无关）
  cp -a "$SRC"/packages/. "$DEST"/
fi

for p in $MAOFAN_PACKAGES; do
  [ -f "$DEST/$p/Makefile" ] || { echo "FAIL: $DEST/$p/Makefile 缺失，注入不完整" >&2; exit 1; }
done

# 上游仓库的 init 脚本带的是 644（GitHub tarball 原样保留），OpenWrt 打包不会补执行位，
# 装进固件后 maofan-collector 起不来（2026-12-06 run #31 上机踩坑）。注入后统一修权限。
find "$DEST" -path "*/root/etc/init.d/*" -type f -exec chmod 0755 {} +
find "$DEST" -path "*/root/etc/uci-defaults/*" -type f -exec chmod 0755 {} +
find "$DEST" -path "*/root/usr/libexec/*" -type f -exec chmod 0755 {} +

echo "OK: maofan v$MAOFAN_VERSION 已注入 $DEST (init/uci-defaults/libexec 权限已修正)"
echo "MAOFAN_THEME_VERSION=$MAOFAN_VERSION"
echo "MAOFAN_COMMIT=$MAOFAN_COMMIT"
echo "MAOFAN_TARBALL_SHA256=$MAOFAN_TARBALL_SHA256"
