#!/bin/sh
# 仓库静态断言 + 可选的 defconfig 结果断言。
# 用法:
#   sh scripts/validate-config.sh                  # 只校验仓库内文件（秒级，用于 PR）
#   sh scripts/validate-config.sh openwrt/.config  # 额外校验 make defconfig 结果
set -eu
# 不依赖 dirname：任意目录下都能定位到仓库根。
case "$0" in
  */*) cd "${0%/*}/.." ;;
  *)   cd .. ;;
esac
CONFIG="${1:-}"

fail() { echo "FAIL: $*" >&2; exit 1; }
ok() { echo "OK: $*"; }

# ---------------------------------------------------------------- 1. 固件脚本
FIRMWARE_FILES="files/etc/uci-defaults/99-ax6000-defaults
files/etc/init.d/ledinterval
files/etc/init.d/ax6000-firstboot-guard
files/etc/init.d/ax6000-perf
files/usr/sbin/nas-v6-firewall
files/etc/hotplug.d/iface/90-nas-v6
files/etc/init.d/ax6000-nas-v6-watch"

for f in $FIRMWARE_FILES; do
  [ -f "$f" ] || fail "缺少固件脚本 $f"
  sh -n "$f" || fail "shell 语法错误: $f"
done

DEFAULTS=files/etc/uci-defaults/99-ax6000-defaults
GUARD=files/etc/init.d/ax6000-firstboot-guard
for needle in 'system.network_led' 'tcpcca=cubic' 'fullcone=1' \
              'flow_offloading=0' 'block-wan-mgmt' 'ax6000-firstboot-guard enable' \
              'mtk_smp enable' 'ax6000-perf enable' 'ax6000-nas-v6-watch enable' \
              'net.netfilter.nf_conntrack_max' 'net.core.netdev_max_backlog' \
              'nf_conntrack_tcp_timeout_established' 'vm.swappiness'; do
  grep -Fq "$needle" "$DEFAULTS" || fail "99-ax6000-defaults 缺少 $needle"
done
for needle in 'ttyd' 'dropbear' 'wifi down'; do
  grep -Fq "$needle" "$GUARD" || fail "ax6000-firstboot-guard 缺少 $needle"
done
grep -Fq 'return 0' files/etc/init.d/ledinterval \
  || fail 'ledinterval 缺少 return 0'
grep -Fq 'return 0' files/etc/init.d/ax6000-perf \
  || fail 'ax6000-perf 缺少 return 0'
grep -Fq 'scaling_governor' files/etc/init.d/ax6000-perf \
  || fail 'ax6000-perf 缺少 CPU governor 处理'
grep -Fq "nas_v6_ports" files/usr/sbin/nas-v6-firewall \
  || fail 'nas-v6-firewall 缺少目标规则名 nas_v6_ports'
grep -Fq 'ifupdate' files/etc/hotplug.d/iface/90-nas-v6 \
  || fail '90-nas-v6 缺少 ifupdate 触发'
ok '固件脚本静态校验'

# ---------------------------------------------------------------- 1b. MaoFan 主题集成
# config 显式选了 maofan 时，注入脚本必须存在且版本策略完整（defconfig 之前注入是硬前提）。
if grep -Fxq 'CONFIG_PACKAGE_luci-theme-maofan=y' config/ax6000.config; then
  [ -f scripts/fetch-maofan.sh ] || fail 'config 选了 maofan 但缺少 scripts/fetch-maofan.sh'
  sh -n scripts/fetch-maofan.sh || fail 'fetch-maofan.sh 语法错误'
  grep -Eq "^MAOFAN_TAG=.*" scripts/fetch-maofan.sh \
    || fail 'fetch-maofan.sh 缺少 MAOFAN_TAG（留空=跟最新 tag，写死=钉死版本）'
  grep -Fq 'resolve_tag' scripts/fetch-maofan.sh \
    || fail 'fetch-maofan.sh 缺少 resolve_tag（最新 tag 解析）'
  grep -Fq 'chmod 0755' scripts/fetch-maofan.sh \
    || fail 'fetch-maofan.sh 缺少注入后 chmod 0755（init 脚本执行位修复）'
  ok 'MaoFan 集成静态校验'
fi

# ---------------------------------------------------------------- 2. 包清单
for f in config/required-packages.txt config/forbidden-packages.txt; do
  [ -f "$f" ] || fail "缺少 $f"
  [ -z "$(tail -c 1 "$f")" ] \
    || fail "$f 末行没有换行（while read 会漏掉最后一个包）"
done
for f in config/required-packages.txt config/forbidden-packages.txt; do
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    [ "${p#\#}" = "$p" ] || continue
    printf '%s' "$p" | grep -Eq '^[a-zA-Z0-9][a-zA-Z0-9._+-]*$' \
      || fail "$f 里有非法包名: $p"
  done < "$f"
done
while IFS= read -r p; do
  [ -n "$p" ] || continue
  [ "${p#\#}" = "$p" ] || continue
  if grep -Fxq "$p" config/forbidden-packages.txt; then
    fail "$p 同时出现在必需和禁止清单"
  fi
done < config/required-packages.txt
ok '包清单格式校验'

# ---------------------------------------------------------------- 3. feeds.lock
[ -f config/feeds.lock ] || fail '缺少 config/feeds.lock'
[ -z "$(tail -c 1 config/feeds.lock)" ] \
  || fail 'config/feeds.lock 末行没有换行'
feed_count=0
while IFS=' ' read -r name sha rest; do
  [ -n "$name" ] || continue
  [ "${name#\#}" = "$name" ] || continue
  [ -n "$sha" ] || fail "feeds.lock 行缺少 SHA: $name"
  printf '%s' "$sha" | grep -Eq '^[0-9a-f]{40}$' \
    || fail "feeds.lock 的 $name SHA 不是 40 位小写 hex: $sha"
  [ -z "$rest" ] || fail "feeds.lock 的 $name 有多余字段"
  feed_count=$((feed_count + 1))
done < config/feeds.lock
[ "$feed_count" -ge 1 ] || fail 'feeds.lock 没有有效条目'
ok "feeds.lock 校验（${feed_count} 个 feed）"

# ---------------------------------------------------------------- 4. defconfig
if [ -n "$CONFIG" ]; then
  [ -f "$CONFIG" ] \
    || fail "找不到 $CONFIG（先 cp config/ax6000.config openwrt/.config && make defconfig）"
  grep -Fxq 'CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-mtkuboot=y' "$CONFIG" \
    || fail '没有选中 xiaomi_redmi-router-ax6000-mtkuboot'
  grep -Fxq 'CONFIG_PACKAGE_luci=y' "$CONFIG" \
    || fail 'LuCI 没有被显式选中'

  while IFS= read -r p; do
    [ -n "$p" ] || continue
    [ "${p#\#}" = "$p" ] || continue
    grep -Fxq "CONFIG_PACKAGE_${p}=y" "$CONFIG" || fail "缺少必需包: $p"
  done < config/required-packages.txt

  while IFS= read -r p; do
    [ -n "$p" ] || continue
    [ "${p#\#}" = "$p" ] || continue
    if grep -Fxq "CONFIG_PACKAGE_${p}=y" "$CONFIG"; then
      fail "不应出现的包: $p"
    fi
  done < config/forbidden-packages.txt

  # 上游 mt_wifi（7672 / 7673）的 ap_cfg.c / cmm_cfg.c 在 MGMT_TXPWR_CTRL 下调用了
  # wtbl_update_pwr_offset()，却没有 include 声明它的 mt_fmac.h。
  # 开了这个选项就必须带本地补丁，否则会在全量编译末期报 implicit declaration。
  if grep -Fxq 'CONFIG_MTK_MGMT_TXPWR_CTRL=y' "$CONFIG" \
     && [ ! -f patches/mt_wifi/041x-fix-mgmt-txpwr.patch ]; then
    fail 'CONFIG_MTK_MGMT_TXPWR_CTRL=y 需要 patches/mt_wifi/041x-fix-mgmt-txpwr.patch'
  fi

  # 关键键从 warning 升级为硬失败：这几项一旦漂移，问题都要到编译末期才暴露。
  for key in \
    'CONFIG_TARGET_DEVICE_mediatek_filogic_DEVICE_xiaomi_redmi-router-ax6000-mtkuboot=y' \
    'CONFIG_MTK_MT_WIFI_DRIVER_VERSION_7673=y' \
    'CONFIG_MTK_MGMT_TXPWR_CTRL=y' \
    'CONFIG_PACKAGE_luci-theme-maofan=y'; do
    grep -Fxq "$key" "$CONFIG" || fail "关键配置漂移: ${key} 不在 ${CONFIG}"
  done

  ok "defconfig 断言: $CONFIG"
fi

echo 'OK: 全部校验通过'
