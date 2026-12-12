#!/bin/sh
# 下载并注入 MaoFan（猫点饭）LuCI 主题包到 OpenWrt 源码树 package/maofan/。
#
# 为什么不进 fork：fork 的 sync 是 fast-forward，塞进 package/ 会被上游同步冲掉；
# 也不走 feeds——上游没有这个包。上游 Releases 的 ipk 是给装机 opkg/apk 用的；
# 固件源码编译集成走这里。
#
# 版本策略（楠哥 2026-12-12 定）：**默认跟最新 tag**，不钉死版本。
#   - 每次构建解析 origin 最新 tag（git ls-remote --tags），注入该 tag 的 tarball
#   - tarball SHA256 构建时计算，写进 GITHUB_ENV / BUILD_INFO，可追溯
#   - 上游发新版无需改本脚本；想钉死某版本时把 MAOFAN_TAG 写死即可
#
# 用法: scripts/fetch-maofan.sh <openwrt-dir>
#   build / pr-check 两个 workflow 都在 defconfig 之前调用，保证
#   CONFIG_PACKAGE_luci-theme-maofan 等键能被 make defconfig 识别。
#   stdout 会输出 MAOFAN_* 的 key=value 行（build workflow 写进 GITHUB_ENV / BUILD_INFO）。
set -eu

MAOFAN_REPO=huladabang/luci-theme-maofan
# 留空 = 跟最新 tag；钉死版本时改成 v1.2.0 这样的 tag 名
MAOFAN_TAG=''

OPENWRT="${1:?用法: fetch-maofan.sh <openwrt-dir>}"
DEST="$OPENWRT/package/maofan"
META="$DEST/.maofan-meta"

# sha256 兼容：CI 有 sha256sum，macOS 本地测试只有 shasum
if command -v sha256sum >/dev/null 2>&1; then
  sha256_of() { sha256sum "$1" | cut -d' ' -f1; }
else
  sha256_of() { shasum -a 256 "$1" | cut -d' ' -f1; }
fi

# 解析最新 tag：ls-remote --tags 取 vX.Y.Z 格式，按版本排序取最后一个
resolve_tag() {
  if [ -n "$MAOFAN_TAG" ]; then
    printf '%s' "$MAOFAN_TAG"
    return 0
  fi
  TAG="$(git ls-remote --tags "https://github.com/${MAOFAN_REPO}.git" \
    | sed 's|.*refs/tags/||' \
    | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
    | sort -V | tail -1 || true)"
  [ -n "$TAG" ] || { echo "FAIL: 解析不到 ${MAOFAN_REPO} 的最新 tag" >&2; exit 1; }
  printf '%s' "$TAG"
}

# tag -> commit SHA（annotated tag 用 ^{} 解引用，lightweight 直接取）
resolve_commit() {
  SHA="$(git ls-remote "https://github.com/${MAOFAN_REPO}.git" "refs/tags/${1}^{}" 2>/dev/null | awk '{print $1}' || true)"
  [ -n "$SHA" ] || SHA="$(git ls-remote "https://github.com/${MAOFAN_REPO}.git" "refs/tags/${1}" | awk '{print $1}')"
  printf '%s' "$SHA"
}

if [ -f "$DEST/luci-theme-maofan/Makefile" ] && [ -f "$DEST/maofan-data/Makefile" ]; then
  # 已注入过：读 meta 复用上次解析结果（幂等跳过路径也要输出完整信息）
  if [ -f "$META" ]; then
    . "$META"
    echo "maofan 已注入: $DEST, 跳过下载 (tag=$MAOFAN_TAG commit=$MAOFAN_COMMIT)"
  else
    echo "maofan 已注入但缺 meta: $DEST; 继续按最新 tag 解析"
    TAG="$(resolve_tag)"
    MAOFAN_COMMIT="$(resolve_commit "$TAG")"
    printf '%s\n' "MAOFAN_TAG='$TAG'" "MAOFAN_COMMIT='$MAOFAN_COMMIT'" > "$META"
  fi
else
  TAG="$(resolve_tag)"
  COMMIT="$(resolve_commit "$TAG")"
  printf '%s' "$COMMIT" | grep -Eq '^[0-9a-f]{40}$' \
    || { echo "FAIL: tag ${TAG} 解析不到 40 位 commit" >&2; exit 1; }
  MAOFAN_TAG="$TAG"
  MAOFAN_COMMIT="$COMMIT"

  TARBALL="$OPENWRT/dl/maofan-${COMMIT}.tar.gz"
  URLS="
    https://github.com/${MAOFAN_REPO}/archive/${COMMIT}.tar.gz
    https://codeload.github.com/${MAOFAN_REPO}/tar.gz/${COMMIT}
  "
  mkdir -p "$OPENWRT/dl"
  # dl 里已有同名文件就直接复用（重跑场景；新 commit 文件名不同，不会误用旧的）
  if [ ! -f "$TARBALL" ]; then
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

  TMP="$(mktemp -d)"
  trap 'rm -rf "$TMP"' EXIT
  tar -xzf "$TARBALL" -C "$TMP"
  SRC="$(find "$TMP" -maxdepth 1 -type d -name "${MAOFAN_REPO#*/}-*")"
  [ -n "$SRC" ] || { echo "FAIL: tarball 里没有源码目录" >&2; exit 1; }
  mkdir -p "$DEST"
  # 只取 packages/（仓库里的 .github、docs、scripts 与固件编译无关）
  cp -a "$SRC"/packages/. "$DEST"/
fi

for p in luci-theme-maofan luci-app-maofan maofan-data maofan-stun; do
  [ -f "$DEST/$p/Makefile" ] || { echo "FAIL: $DEST/$p/Makefile 缺失，注入不完整" >&2; exit 1; }
done

# 上游仓库的 init 脚本带的是 644（GitHub tarball 原样保留），OpenWrt 打包不会补执行位，
# 装进固件后 maofan-collector 起不来（2026-12-06 run #31 上机踩坑）。注入后统一修权限。
find "$DEST" -path "*/root/etc/init.d/*" -type f -exec chmod 0755 {} +
find "$DEST" -path "*/root/etc/uci-defaults/*" -type f -exec chmod 0755 {} +
find "$DEST" -path "*/root/usr/libexec/*" -type f -exec chmod 0755 {} +

# 版本号从注入的 Makefile 读（最准）；meta 落盘供幂等跳过路径复用
VERSION="$(grep -m1 '^PKG_VERSION:=' "$DEST/luci-theme-maofan/Makefile" | cut -d= -f2 | tr -d ' ')"
TARBALL_SHA="$(sha256_of "$OPENWRT/dl/maofan-${MAOFAN_COMMIT}.tar.gz" 2>/dev/null || echo unknown)"
printf '%s\n' "MAOFAN_TAG='$MAOFAN_TAG'" "MAOFAN_COMMIT='$MAOFAN_COMMIT'" > "$META"

echo "OK: maofan v${VERSION:-?} (tag=${MAOFAN_TAG}) 已注入 $DEST (init/uci-defaults/libexec 权限已修正)"
echo "MAOFAN_THEME_VERSION=${VERSION:-unknown}"
echo "MAOFAN_TAG=${MAOFAN_TAG}"
echo "MAOFAN_COMMIT=${MAOFAN_COMMIT}"
echo "MAOFAN_TARBALL_SHA256=${TARBALL_SHA}"
