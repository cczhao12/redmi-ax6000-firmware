# Changelog
## 2026-12-24 — 上游跟进 475b0929：内核 6.12.122 + 安全补丁批次 + MTK feeds 12-18

用户 Sync fork 后 fork 25.12 HEAD = `475b0929`（= chasey-dev 上游同 commit）。
相对上一次发布使用的 `419ca3e1`：**154 个提交 / 300 个文件**。

**内核与基线**
- ImmortalWrt `openwrt-25.12` 推进到 `8ad73ba681`（12-23 Merge），内核 6.12.118 → **6.12.122**
- `config/feeds.lock` 按 2026-12-23T13:25:06Z 重锁：packages `61cdb9f0`、luci `3724a7e1`（原 `3f37537a` / `289da3f6`）；routing / telephony / video 未变

**安全补丁**
- dnsmasq：016~036 等大量上游 CVE 回移（TCP 竞态、relay UAF、DNSSEC bypass、多处 OOB）
- busybox：17 个补丁（tar 路径/硬链接/归档、udhcpc、nslookup、awk 溢出）
- procd：热插拔分发只接受已知变量/内核 uevent
- hostapd：SAE H2E 空指针崩溃、PMK/AKMP 匹配、AMPE MIC、RADIUS 校验、FT VLAN
- odhcp6c：4 个 DHCPv6 续租/前缀变更修复
- openssl 3.5.10、mbedtls 3.6.8、uclient / ustream-ssl 修复

**dropbear**
- 升级到 2026.95，默认 P-384；`6b6cb49` 的 ECDSA timing 三条回移已由 `0c2e3fe2` revert
  （2026.95 已包含，重复 apply 会失败）

**MTK OpenWrt Feeds（2026-12-18）**
- hnat.c：新增 `foe_bind_bitmap`，`entry_delete_by_mac/ip` 只扫 BIND 位图
- ephy as21xxx 驱动 → v2.6.0；HNAT debugfs 调整；GRE tap offload；WED 稳定性补丁
- 移除 mt7530 两条 DSA backport

**不受影响**
- `mt_wifi` 驱动未变动（patches-7673 仍 001~064），本地 `041x-fix-mgmt-txpwr.patch` 不冲突
- 无实质性能提升；HNAT 改动涉及转发路径，升级后需验证端口转发与 HNAT 卸载

**配套**
- `config/upstream.lock` → `475b0929907b2fbc85420efc7ad4fcf588c8fc57`
- `config/feeds.lock` 重锁（见上）
- README / docs/validation.md 同步更新

## 2026-12-15 — 上游跟进 419ca3e1：mt_wifi 新增 8 个安全补丁（057~064）

上游 `chasey-dev/25.12` 从 `b011f5a`（上一次实际构建用的 SHA）前进到 `419ca3e1`，
11 个提交，全部落在 `package/mtk/drivers/mt_wifi/patches-7673/`，不动内核 / feeds / 配置。

**新增补丁 057~064**

| 编号 | 修复 | 目标 | 性质 |
|---|---|---|---|
| 057 | 信道切换 wrapper 改逐子元素无符号长度遍历（原先遇未知子元素直接跳过整个 wrapper，会藏掉带宽切换子元素） | `cmm_sanity.c` | 解析正确性 |
| 058 | GAS 请求先校验长度并分配事件，再替换 peer（原先失败路径无锁摘链表、定时器遗留） | `gas.c` | 竞态/资源泄漏 |
| 059 | GAS 初始响应为非 ANQP 协议也写 6 字节固定字段，但原先只为 ANQP 预留空间 | `gas.c` | **堆溢出** |
| 060 | RRM 邻居报告请求先校验 dialog token 与长度，BSSID 查找限制在已配置 BSS 内 | `rrm.c` `rrm_sanity.c` | 越界 |
| 061 | `PeerWNMAction()` 先查帧长再读 action code（原先顺序相反） | `wnm.c` | **越界读** |
| 062 | WNM/GAS 事件缓冲校验 16 位长度回绕与剩余空间 | `gas.c` `wnm.c` | 长度回绕 |
| 063 | SAE 丢弃 commit 后清本地实例指针（原先站点卡在 `AUTH_FSM_WAIT_SAE` 且无重试定时器） | `sae.c` | **WPA3 连接失败** |
| 064 | SAE comeback token 哈希允许 index 0（原先把首字节 0 的摘要整个拒掉） | `sae.c` | **WPA3 拿不到 token** |

其中 057/059/062 等取自 hanwckf 的公共补丁（提交信息引用了其 commit），属社区验证过的问题。

**其他 3 个提交**
- `3940f14`：回退 045/046/050/051/053/054 六个补丁夹带的**纯格式改动**（重缩进、改注释），净 -65 行，功能不变，便于与原始源码 diff
- `8ec6d67`：FT socket 事件按已配置 BSS 范围校验 `ApIdx`
- `57ad747`：MBO cellular data capability 元素多需 1 字节，元素在 type 字节结束则跳过

**配套**
- `config/upstream.lock` 更新为 `419ca3e139f3052a243fed30ae2795552910ac59`。
  上一次 Release `v2026.12.14-b011f5a-edbbb6b` 用 `b011f5a` 构建但当时未更新 lock，
  本次一并修正，避免 `pinned` 模式回退到更老的 `974dbf44`（会丢掉 12-13 那 16 个补丁）。
- `ImmortalWrt` 基线 `openwrt-25.12` 仍为 `7e9c221a`，内核 6.12.118 未变，
  **`config/feeds.lock` 无需重锁**。
- 与本地补丁无冲突：`patches/mt_wifi/041x-fix-mgmt-txpwr.patch` 只改
  `ap_cfg.c` / `cmm_cfg.c`，新补丁改 `cmm_sanity/gas/rrm/wnm/sae`。

## 2026-12-14 — nas-v6-firewall v6：修 awk 分号 bug + 委派前缀感知

上机定位并修复 NAS IPv6 放行脚本（`files/usr/sbin/nas-v6-firewall`）两个真实问题，
修复已先在路由器上部署验证（五轮干跑），本次同步进仓库随固件分发：

1. **`lan_prefixes` 的 awk 分号 bug（严重，曾致 13 小时失联）**
   `'$1 == "inet6"; $0 !~ /deprecated/ {...}'` 的 `;` 把两条 pattern 拆成独立规则，
   第二条对每一行都执行，`2: br-lan:` / `valid_lft 183069sec` 等垃圾行被"归一化"成
   伪前缀混进 `PREFIXES`。2026-12-12 前缀更换时兜底分支拼出 `br-l:an00:0:0:…`
   写进 `dest_ip`，36353-36354 对外失联约 13 小时（设备日志留有两条记录）。
   → 改为 `&&` 合取。
2. **前缀匹配写死 /64，忽略委派块真实掩码**
   PD 是 /56、LAN 切块是 /60，设备落在第一个 /64 之外时前缀校验必失败、错走兜底。
   → 新增 `delegated_prefixes()`（ubus 读 `ipv6-prefix` / `ipv6-prefix-assignment`
   的 address+mask），`PREFIX_KEYS` 按真实掩码变长（/64=16位、/60=15位、/56=14位），
   `addr_of_mac` 改前缀通配匹配。

实现踩坑（文档已记）：ubus JSON 键名（如 `"local-address"`）也是十六进制合法字符，
`gsub` 清洗会污染值，必须 `match()/RSTART` 截取；`<address> <mask>` 两词行不能用
`for` 逐行消费，需 `set -- $DP` 成对取。

同时确认两件事（不改代码）：
- NAS 侧 **EUI-64 保持开启**（兜底推导依赖 MAC；stable-privacy 后缀随前缀变，兜底会失效）。
- NAS 邻居条目带 `router` 标志来自其内核 `forwarding=1`（Docker），280s 被动抓包零 RA，
  非路由器行为，无实际影响。

`docs/ipv6-port-forwarding.md` 新增 §5.2 与 v6 演进条目；README 实现细节节同步。

## 2026-12-12 — MaoFan 主题改跟最新 tag（v1.1.0 → v1.2.0）

- `scripts/fetch-maofan.sh` 版本策略从"钉死 v1.1.0 commit+SHA256"改为
  **默认跟最新 tag**（楠哥定的规矩）：构建时解析 origin 最新 tag、
  下载注入、tag/commit/tarball SHA256 写进 GITHUB_ENV 与 BUILD_INFO 可追溯；
  想钉死版本把脚本里 `MAOFAN_TAG` 写死即可。
- 注入后 chmod 0755 逻辑保留（init/uci-defaults/libexec 执行位修复，坑 #2）。
- validate-config.sh 的 maofan 静态检查相应更新（检查 MAOFAN_TAG/resolve_tag/chmod，
  不再找钉死的 COMMIT/SHA256 行）。
- 本次构建注入 v1.2.0（tag 54b7452）：Web 一键升级、Wi-Fi 7 CLI 回退、IPv6 归属、
  进度条/菜单/UI 修复、自定义访问与 15 图标、4K Bing 壁纸等（+1897 行）。
- 配套：上游同步 974dbf4404（mtwifi-cfg-ucode 5 commits）在同一构建里完成。


## 2026-12-06 — 上机修复：MaoFan 主题两个集成 bug（run #31 发现）

上机发现界面不对劲，SSH 排查定位两处，均已修复到仓库：

1. **主题注册值变成重复列表**：maofan 包自带 uci-defaults 已 `set luci.themes.Maofan`，
   `99-ax6000-defaults` 又 `add_list` 追加了一次，值变成两元素列表，
   LuCI 主题解析失败回退 bootstrap（表现为 maofan 仪表盘 + bootstrap 外壳）。
   → 改为 `uci -q set`（单值字符串）；`mediaurlbase` 覆盖条件里移除已含 maofan 的分支。
2. **maofan-collector 起不来**：上游仓库的 init 脚本带 644 权限（tarball 原样保留），
   OpenWrt 打包不补执行位，装进固件后 `Permission denied`，实时速率/流量无数据。
   → `scripts/fetch-maofan.sh` 注入后统一 `chmod 0755` init.d / uci-defaults / libexec。

当前路由器已手动修复（uci 单值化 + collector 权限修正并 enable）。
**v2026.12.06-573c5cd-6c7deaf Release 含这两个 bug**，恢复出厂/新刷会复现；修复版需重编译。

## 2026-12-06 — 流程简化：指定 SHA 构建也直接发 Release

- `upstream_ref` 填 40 位 SHA 的模式从"只产 artifact"改为**编译成功直接发 Release**。
  原因：本仓库个人自用，编译成功即用，没必要走"先测后发"两步。
- `pinned` / `latest` / 指定 SHA 三种模式行为统一：编译失败不发（release job 依赖 build 成功），成功即发包。
- 同步更新：workflow 注释与 input 描述、README 手动触发与升级流程、
  upstream.lock 升级流程注释、upstream-watch issue 模板、docs/validation.md、docs/changes.md。
- 上游跟进确认：run #31（573c5cd2 + MaoFan v1.1.0）编译成功，产物已上机确认。

## 2026-12-06 — 上游跟进 + LuCI 主题换 MaoFan

**上游跟进（upstream.lock 458d2f7e → 573c5cd2）**

- ImmortalWrt 跟到 openwrt-25.12 官方 tip（7e9c221a）：内核 6.12.113 → 6.12.118、
  dnsmasq CVE 修复（两次 cherry-pick）、linux-firmware 20261019、px5g 证书扩展修复。
- MTK feeds merge 到 2026-12-04：mt7986 / mt7981 eMMC 支持、eth 驱动
  （FE 杂项中断重构消除 NETSYS SER 误触发、GDM Tx hang 覆盖更多 TXPAR 状态、
  RX 统计与 DIM 并发修复）、HNAT WiFi TID 跟随 DSCP、memdump 大系列（~20 commits）、
  WiFi8/mac80211 autobuild 准备。
- feeds.lock 重锁到 2026-12-04T13:35:24Z 时刻；luci feed 内 luci-theme-argon
  仍有维护（PKG_RELEASE 20261113），本仓库按需求不再使用。

**LuCI 主题：Argon → MaoFan（猫点饭）**

- 新增 `scripts/fetch-maofan.sh`：huladabang/luci-theme-maofan v1.1.0
  （tag v1.1.0 = fdb4a231），固定 commit + tarball SHA256 双重校验，
  注入 `package/maofan/` 四个包（theme / app / data / stun），
  build 与 pr-check workflow 都在 defconfig 前调用。
- config：`luci-theme-argon=y` 换成 maofan 四件套；argon 移入禁止清单
  （含 luci-app-argon-config——它打包在主题包内，随主题一并消失）。
- `99-ax6000-defaults` 新增主题段：首启/升级把 argon/bootstrap 系默认切到
  `/luci-static/maofan`，用户手选的主题不覆盖；清理 Argon 注册项与
  `/etc/config/argon` 残留。
- `validate-config.sh`：maofan 加关键键硬断言；config 选了 maofan 时
  静态检查注入脚本与钉死信息完整。
- nlbwmon 不装（仪表盘自动回退内核 conntrack 统计）；maofan-data 依赖的
  ucode/fs/ubus/uci/rpcd 固件里都有。


## 2026-11-18 — 修正前缀解析与并发（脚本重写）

上一版上机后又发现两个问题：

1. **压缩地址解析错位**：`cut -d: -f1-4` 遇到 `::` 会出错。实测
   `fd31:a5df:b924::1` 算出的是 `fd31:a5df:b924:`（末尾多一个空段）。
   公网前缀恰好没有 0 段所以没暴露；ISP 一旦下发带 0 段的前缀（如 `240e:1:2:0`），
   前缀校验就会静默失效、规则卡在旧地址上。
   → 新增 `norm6()`，把地址展开成 32 位十六进制再比较。
2. **没有并发保护**：hotplug 与 10 分钟定时器可能同时执行，重复 commit + reload。
   → 加 `flock`。

另外两处改进：

- **当前地址仍然有效就退出**（前缀 + ping 都过），避免多前缀或排序变化导致来回改写；
- **比较用归一化值**，避免 `240e:0341:...` 与 `240e:341:...` 同义异写反复 reload。

> 过程中踩到一个坑：`awk` 程序不写 `BEGIN` 时会去读 stdin，脚本会挂死。
> 现在所有独立 awk 都用 `BEGIN` 包裹。

上机验证：旧前缀地址 → 纠正；清空邻居 → EUI-64 兜底；零填充值 → 不改写（幂等）。

## 2026-11-18 — NAS 放行地址：加两道校验 + 10 分钟兜底

### 起因

上机验证时发现，同一台 NAS 在 IPv6 邻居表里有 4 条记录，**包含上一轮 PD 的旧前缀**：

```
240e:...:9b00:9e00:e63a:6eff:fe86:476e  STALE   ← 当前前缀
240e:...:9b4d:c300:e63a:6eff:fe86:476e  STALE   ← 上一轮前缀，已废弃
```

而原脚本是"取第一个匹配的全局地址"。邻居表是缓存，旧条目不会自动消失、排序也不保证，
一旦取到旧前缀的地址，规则会被钉在死地址上；更糟的是写入"成功"之后就不会再自纠。

### 改动

1. **前缀校验**：候选地址的 /64 必须属于 `br-lan` 当前持有的公网前缀（跳过 ULA）。
2. **连通校验**：候选地址必须 `ping6` 有回应。
3. **EUI-64 兜底**：两道都不过时，用「当前前缀 + 由 MAC 推导的后缀」直接算出地址再 ping。
   这样即使邻居表为空或全是旧前缀也能恢复。
4. **10 分钟兜底定时器** `files/etc/init.d/ax6000-nas-v6-watch`：
   防「前缀变了但没触发接口事件」以及「事件来了但 NAS 还没完成 SLAAC」。
   单次约 0.3 秒，地址没变时不做任何写操作。

### 上机验证

- 把规则故意指向旧前缀地址 `240e:...:9b4d:c300:...`，执行脚本后立即纠正到当前前缀；
- 清空 NAS 的全部 IPv6 邻居条目，执行脚本后靠 EUI-64 兜底算出正确地址并 ping 通。

## 2026-11-18 — IPv6 放行改为按 MAC 动态跟随、取消 DNS 强制缓存

### 1. IPv6 只有公网、前缀会变，规则不能绑死地址

现状：`fn` 这条 v6 放行规则（tcp/udp 36353-36354）是 `dest='*'`，
等于给内网**每台**设备都开了这两个端口。

目标：只放行 NAS 一台。但这条线路只有 IPv6 公网，前缀由 ISP 经 PD 下发，
重拨/续租后可能变化 —— 写死地址过几天就失效。

方案：**不记地址，记 MAC**。

- NAS 用 EUI-64 接口标识，后 64 位由 MAC 固定推导
  （`52:54:00:12:34:56` → `5054:00ff:fe12:3456`，示例值），只有前缀会变；
- `files/usr/sbin/nas-v6-firewall`：每次从邻居表按 MAC 查出当前全局地址
  （查不到就先 `ping6 ff02::1` 触发邻居发现再查，最多 3 轮），
  写回 `firewall.nas_v6_ports.dest_ip` 后 `fw4 reload`；
  地址没变直接退出，不做无谓的防火墙重载；规则不存在时只记日志不建残段；
- `files/etc/hotplug.d/iface/90-nas-v6`：`wan` / `wan_6` 的 `ifup`、`ifupdate`
  都会调用上面的脚本 —— 前缀变化必然伴随这两个事件，**不需要定时任务**；
- 规则从匿名 `@rule[9]` 改名为具名 `nas_v6_ports`，脚本才有稳定的引用点。

上机验证：把 `dest_ip` 故意写成 `240e:ffff:ffff:ffff::dead` 模拟前缀变化，
触发 `ACTION=ifupdate INTERFACE=wan_6` 后自动纠回真实地址，
`nft` 规则同步变为 `ip6 daddr <NAS> tcp/udp dport 36353-36354 accept`。

### 2. 取消 DNS 强制缓存 1 小时

`/rom/etc/config/dhcp:12` 的 `min_cache_ttl 3600` 是固件默认值，会覆盖上游 TTL，
把 CDN/GSLB 的结果钉在旧节点。`99-defaults` 在它仍为 3600 时删除该选项，
回落到 dnsmasq 默认（尊重上游 TTL）。`use_stale_cache=3600` 保留 ——
上游失败时继续用旧记录，这个是好事。

## 2026-11-18 — 上机体检：修正 CPU 调频误导、DHCP 池与静态 IP 脱开

上机核对后发现两处「文档/脚本与现实不符」，只改运行时脚本与默认值，**不动编译输入**。

### 1. CPU 调频其实不存在

```
/sys/devices/system/cpu/cpufreq/                            # 空
ls /sys/devices/system/cpu/cpu0/ | grep -E 'cpufreq|opp'    # 无输出
lsmod | grep cpufreq                                        # 无模块
```

本内核（6.12.116 / mediatek filogic）没有编 cpufreq/OPP，CPU 定频运行。
因此 `ax6000-perf` 之前的 `[ -w "$f" ] || continue` 每次都是空转，
README 里「默认 schedutil，可手动切 performance」也是错的。

改动：

- `files/etc/init.d/ax6000-perf`：改为「能写才写」——先探测任一可写的
  `scaling_governor`，探测不到就 `logger` 记一条后 `return 0`；
  以后若打开 `CONFIG_CPU_FREQ`，脚本自动生效，无需再改。
- `README.md` / `config/ax6000.config`：删掉可切档位的说法，改为如实描述。

### 2. DHCP 池与静态绑定重叠

静态表里有 `192.168.6.101`（dbmm），默认池子 100-249 覆盖了它。
dnsmasq 会避开已绑定地址，但池子与静态段混在一起容易看错、也不便排查。

改动：`files/etc/uci-defaults/99-ax6000-defaults` 在池子仍为默认 100/150 时改成
`start=150`、`limit=100`（范围 150-249）。已手改过的池子不会被覆盖。

## 2026-11-18 — 跟进上游 59 个提交（`dde141f9` → `458d2f7e`）

上游 `chasey-dev/immortalwrt-mt798x-rebase` 的 `25.12` 在 11-13 之后前进 59 个提交，主体是一次
三方同步：`Merge Official Source`（11-11）+ `Merge MTK OpenWrt Feeds (2026-11-11)` +
`mediatek: refresh repo patches`。大部分改动落在 airoha / qualcommax / ramips / bcm27xx 等
其它芯片，**对 AX6000 真正生效的只有下面这些**：

- 内核 `6.12.112` → `6.12.116`（四个稳定版）；`mac80211`、`nat46` 随之补了 6.12.114+ 的适配；
- `mtk_hnat` 净 **+692/−203** 行：per-SoC QDMA TX 队列数与寄存器分页、DSA 用户口 → QDMA 队列映射、
  PPPoE 桥接规则模式、hash 冲突统计、L3 长度溢出丢包；
- `mtk_eth_soc` 新增 eth-56/57/58/59/60：拆分 `mtk_ppe` start/stop、xfrm 解密 CDRT 句柄等；
- DSA `mt7531`：`get_stats64`、CPU 口 VLAN 复位、VLAN-aware PVID untag、regmap IRQ 串行化、总线读错误检查；
- `mt_wifi` 源码**未变**（`package/mtk` 下仅 `luci-app-eqos-mtk` 有改动，本仓库已禁用该包），
  `patches/mt_wifi/042` 的注入点 `patches-7672/7673` 依然有效；
- 通用修复：`musl` regcomp 整数溢出、`hostapd` ubus beacon report 缓冲区溢出、
  `dnsmasq` SIGHUP 重载过慢、`uhttpd`/`libubox`/`ucode` 更新、
  `set_netdev_label` 改两阶段改名（修 eth0↔eth1 互换时的名字冲突）。

**验证**（run #21，`upstream_ref=458d2f7e...`，`hardening=on`，只产 artifact）：

- 编译 50 分钟通过，未产生 Release；
- artifact 上机：内核 `6.12.116`；HNAT 驱动横幅 `wan=eth1 lan=lan lan2=eth2 ppd=eth0 rx-ppd=rxppd`、
  `hook_toggle=enabled`；`qdma_txq0..63` 共 64 个 TX 队列全部存在；
- WED/WHNAT `chip_id=7986 is in WHNAT support list` → `create wed ok`，ring 初始化成功；
- `pppoe-wan` 收发 0 丢包 0 错误；`eth0` 硬件队列 `TxDrop/TxCrcErr/TxDeferred/RxDrop` 全为 0；
- NAPT 表项正常绑定（PPE0 BIND 计数 3→4）；12 路并发 53 Mbps 时 CPU 98% 空闲，瓶颈在上游；
- 无线 `rax0` HE160 上 5G 客户端 2401 Mbps PHY；温度 41.1°C、load 0.01；`dmesg` 无 oops；
- `mt7530 ... -517`（EPROBE_DEFER）、`warp_dev0 ... wed2: error -1`（MT7986 无第二个 WED）、
  `flowtable=0`（脚本显式关闭）均为已知正常现象。

**改动**：

- `config/upstream.lock`：`dde141f9` → `458d2f7e`；
- `config/feeds.lock`：注释里的上游引用与 `until` 时刻更新为 `2026-11-15T14:56:43Z`；
  五个 feed 自 11-13 起未前进，**SHA 值与上一版完全相同**（已逐个用 API 复核）；
- `config/ax6000.config` 注释里的上游引用同步更新。

## 2026-11-14 — 加回 wireless-tools（修 WiFi 温度）与 tcpdump

**症状**：LuCI 概览只剩 `CPU: 41.4°C`，`WiFi: xx°C/xx°C` 消失。

**根因**：`/sbin/tempinfo`（由 `ubus call luci getTempInfo` 调用）在 `mediatek/filogic`
分支用 `iwpriv <if> stat` 读 `CurrentTemperature`，而 `iwpriv` 属于 `wireless-tools`——
3d34af8 把它精简掉了，导致 `wifi_temp` 为空、界面自动省略该段。

**修复**：

- `CONFIG_PACKAGE_wireless-tools=y`，并加入 `config/required-packages.txt` 硬断言；
- 从 `config/forbidden-packages.txt` 移除；
- 记录到 `docs/known-issues.md` 第 7 条。

> 临时可用 `apk add wireless-tools` 恢复，但它装在 overlay，刷机/恢复出厂后丢失。

**同时加回 `tcpdump`**（约 800KB，含 `libpcap`）：纯排障工具，
`tcpdump -i br-lan -n host <ip>` / `port 53` / `port 67 or 68`。
注意 HNAT 加速的连接会绕过协议栈，抓不到；排障时临时
`uci set turboacc.config.fastpath='none'` + restart。
已从 `forbidden-packages.txt` 移除 `tcpdump`/`libpcap`/`libcap-ng`，并写入 `required-packages.txt`。

## 2026-11-14 — 修复 mt_wifi 的 ICS_* 编译错误（恢复厂商调试项）

run #18 在 `编译` 71 分钟后失败在 `package/mtk/drivers/mt_wifi`，但错误已不是
`wtbl_update_pwr_offset`（**补丁生效了**），而是 `cmm_info.c` 里一串 `ICS_*` 未声明：

```
error: unknown type name 'PHY_ICS_START_T'
error: 'ICS_MODE' undeclared
error: 'PHY_ICS_MODE' undeclared
```

根因：之前为“减小驱动体积”关掉了 `CONFIG_MTK_ICAP_SUPPORT` / `CONFIG_MTK_SPECTRUM_SUPPORT`，
而 `ICS_*` 的定义只在它们打开时才存在，使用处没有对应的 `#ifdef`。

修复：6 个厂商调试项（`WARP_DBG` / `WARP_MEMORY_LEAK_DBG` / `ATE` / `AIR_MONITOR` /
`ICAP` / `SPECTRUM`）全部恢复成上游默认 `=y`，等于放弃这项优化——收益本来就很小，
代价却是直接编译失败。详见 `docs/known-issues.md`。

保留：驱动补丁（`MGMT_TXPWR_CTRL` 仍需要）、禁 `kmod-nft-compat`、包精简、
运行时脚本、tag pinned 修复、失败包单独 `V=s` 兜底。

## 2026-11-14 — 修复 mt_wifi 驱动编译失败 + 流程整改

### 根因

run #14 在 `编译` 步骤失败，`package/mtk/drivers/mt_wifi` 报
`ap_cfg.c:3903: error: implicit declaration of function 'wtbl_update_pwr_offset'`。
上游 7672/7673 的 `ap_cfg.c`、`cmm_cfg.c` 在 `#ifdef MGMT_TXPWR_CTRL` 下调用了该函数，
却没有 include 声明它的 `mt_fmac.h`。详见 `docs/known-issues.md`。

### 改动

1. **驱动补丁**：新增 `patches/mt_wifi/041x-fix-mgmt-txpwr.patch`，workflow 在 checkout
   上游后注入 `patches-7672/` 与 `patches-7673/`；补丁 sha256 写入 `BUILD_INFO`。
2. **驱动 smoke**：`make defconfig` 后先单独跑
   `make package/mtk/drivers/mt_wifi/compile V=s`，把同类错误从「80 分钟后」提前到
   内核编完即暴露；后续 `make world` 复用这些产物。
3. **关键配置硬失败**：`validate-config.sh` 新增断言——`MGMT_TXPWR_CTRL=y` 必须有补丁，
   且目标机型 / `MTK_MT_WIFI_DRIVER_VERSION_7673` / `MGMT_TXPWR_CTRL` 三项漂移即 fail。
4. **tag 不再绕过 pinned**：`REF="${UPSTREAM_REF:-pinned}"`，原 `''` 分支改为 `latest`。
   此前打 `v*` tag 时 `inputs` 为空会走 latest，等于拿未验证的上游直接发 Release。
5. **失败重试收窄**：只有 `Killed` / `OOM` / `No space` / `signal terminated` / `Error 137`
   这类 transient 才整体 `-j1 V=s` 重试；真实编译错误只对失败包单独 `V=s` 重编拿日志，
   不再白跑十几分钟、把同一个错误打两遍。
6. **文档**：新增 `docs/known-issues.md`；README 补 PR 检查边界；config 头部同步 pinned 说明。

## 2026-11-13 — 上游改为自己的 fork + 默认 pinned

构建输入彻底固定：

- `SOURCE_REPO`：`chasey-dev/immortalwrt-mt798x-rebase` → `cczhao12/immortalwrt-mt798x-rebase`（自己的 fork）
- `upstream_ref` 默认值：空（跟最新）→ `pinned`（读 `config/upstream.lock`）
- `config/upstream.lock`：钉 `dde141f9`（2026-11-13 同步 fork 后的 `25.12` HEAD，与 chasey-dev 完全一致）
- `config/feeds.lock`：按同一提交时刻 `until=2026-11-13T15:18:45Z` 重新锁，
  得到 `luci 8f18275b` / `routing 625f9d84` / `packages fa25995d` / `telephony c58ec5a6` / `video 094bf58d`
- `config/ax6000.config`：恢复 `kmod-nft-fullcone=y`（`dde141f9` 起有这个 kmod 包）
- `pr-check.yml`：改为读 `upstream.lock`，与默认构建同一套输入
- `upstream-watch.yml`：改为「对比 fork 分支与 lock，不一致就开 issue 提醒升级」，
  并补上 `checkout`（之前没有 checkout，读不到仓库文件）

效果：同一份仓库代码每次构建都拿相同的上游 + feeds，产物可复现；
升级需要手动 sync fork → 测试构建 → 改 lock，不会悄悄漂移。

## 2026-11-13 — 修复 `ip_tables.ko` 缺失（两轮）

第一轮修法（`c128027`）用 `CONFIG_KERNEL_NETFILTER_XTABLES=m` / `CONFIG_KERNEL_IP_NF_IPTABLES=m`
去补内核符号，**无效**：OpenWrt 的 `CONFIG_KERNEL_*` 在 `make defconfig` 时按 bool 归一化，
`=m` 会被直接丢掉。run #11 在「应用并校验配置」的提前断言处就红了（约 40 秒，没白跑 50 分钟）。

最终修法：**禁掉 `kmod-nft-compat`**。已核对上游 Makefile：`firewall4` 的 DEPENDS 只有
`+kmod-nft-core +kmod-nft-fib +kmod-nft-offload +kmod-nft-nat +kmod-nft-fullcone +nftables-json +ucode*`，
`nftables` 只有 `+kmod-nft-core +libnftnl`，**都不依赖 nft-compat**；fw4 生成 native nft 表达式，
不需要 xtables 兼容层。所以 `# CONFIG_PACKAGE_kmod-nft-compat is not set`，并把它和
`kmod-nf-ipt` 一起写进 `forbidden-packages.txt`，断言兜底。



run #10（`85f6532`，上游 `daa7695e`）在 `编译` step 失败，真实报错（由 `-j1 V=s` 重试给出）：

```
ERROR: module '.../net/ipv4/netfilter/ip_tables.ko' is missing.
make[3]: *** [modules/netfilter.mk:62: .../kmod-nf-ipt-6.12.112-r1.apk] Error 1
```

根因链条（**不是**关调试项导致的，是 config 与上游内核配置的矛盾）：

1. `config/ax6000.config` 有 `CONFIG_PACKAGE_kmod-nft-compat=y`（`714b898` 起就有）；
2. 上游 `package/kernel/linux/modules/netfilter.mk` 里 `kmod-nft-compat` 的
   `DEPENDS:=+kmod-nft-core +kmod-nf-ipt`（`9f397975` 与 `daa7695e` 完全相同）；
3. `kmod-nf-ipt` 的 `FILES` 要求 `net/ipv4/netfilter/ip_tables.ko` 与 `net/netfilter/x_tables.ko`；
4. 但上游 `target/linux/generic/config-6.12` 里
   `# CONFIG_IP_NF_IPTABLES is not set`、`# CONFIG_NETFILTER_XTABLES is not set`，
   两个 `.ko` 根本没编出来，于是打包 `kmod-nf-ipt` 时 `exit 1`。

修复：

- 显式 `CONFIG_PACKAGE_kmod-nf-ipt=y`；
- 显式 `CONFIG_KERNEL_NETFILTER_XTABLES=m`、`CONFIG_KERNEL_IP_NF_IPTABLES=m`；
- workflow 在 `make defconfig` 后立刻断言 `CONFIG_PACKAGE_kmod-nf-ipt=y` 与
  `CONFIG_KERNEL_IP_NF_IPTABLES=m`，避免再跑 50 分钟才发现。

> run #7（`3892b02`）也停在 `ERROR: package/kernel/linux failed to build.`，但那次没有
> `V=s` 日志，无法确认是否同一根因。本轮的 `make -j1 V=s` 重试才拿到确切错误行。

## 2026-11-13 — 激进最终版（不做保守回退）

上一版「平衡最终版」为成功率回退了 4 项编译输入，被指出仍保守。本版把这 4 项全部恢复，
默认就跑最激进的组合：

- 上游：每次 run 解析 `25.12` 最新 HEAD
- feeds：2026-11-13 各 feed HEAD
- `CONFIG_PKG_CHECK_FORMAT_SECURITY=y`、`CONFIG_PKG_RELRO_FULL=y`、`CONFIG_CCACHE=y`
- 显式 `CONFIG_PACKAGE_kmod-nft-fullcone=y`
- 关闭厂商调试/诊断：`WARP_DBG_SUPPORT`、`WARP_MEMORY_LEAK_DBG`、`MTK_ATE_SUPPORT`、
  `MTK_AIR_MONITOR`、`MTK_ICAP_SUPPORT`、`MTK_SPECTRUM_SUPPORT`
- 关闭内核调试：`KERNEL_DEBUG_INFO`、`KERNEL_DEBUG_MISC`、`KERNEL_LOCK_DEBUGGING_SUPPORT`、`KERNEL_PCI_DEBUG`
- CPU 调频默认 `schedutil`（按反馈：7x24 家用不常驻满频，需要时手动切 `performance`）
- sysctl 提到激进档：conntrack `131072`、backlog `32768`、`rmem_max`/`wmem_max` 4MB

保留：包精简、移除 WOL、`hnat-detect`/`mtk-smp`、BBR cubic、全部运行时脚本与工程化。

### 失败时不用改代码

- `upstream_ref`：留空=最新；`pinned`=`config/upstream.lock`（`9f397975`）；40 位 SHA=测试构建
- `hardening=off`：临时关 `CHECK_FORMAT_SECURITY` / `RELRO_FULL` / `CCACHE`
- 编译失败自动打印错误摘要 + `make -j1 V=s`

这两个开关只用于失败排查，不改变默认配置。

## 2026-11-13 — 平衡最终版（已废弃，仅作历史记录）

上一版为追求成功率把编译输入整体退回 `714b898`，等于把用户要的改进全砍了。本版重做：
**除下列 4 项外，所有改进都编入固件**。

### 只回退的 4 项

| 项 | 回退到 | 硬理由 |
|---|---|---|
| 上游「每次解析 `25.12` 最新 HEAD」 | 钉死 `9f397975...`（run #5 成功出包那次） | 主仓库代码直接决定 `package/kernel/linux`；run #7 换成 `daa7695e` 后失败在 `ERROR: package/kernel/linux failed to build.` |
| feeds 锁到 2026-11-13 HEAD | 锁到 run #5 触发时刻（`luci c38e5665`、`routing 48c80803`） | 与钉死上游配套；这两个 feed 前进过 |
| `CONFIG_PKG_CHECK_FORMAT_SECURITY=y` | 关闭 | 给所有包（含内核模块）加 `-Werror=format-security`，失败首要嫌疑 |
| 显式 `CONFIG_PACKAGE_kmod-nft-fullcone=y` | 不写 | 用上游 tree 核实 `9f397975` 里**没有这个包**，写了也会被 defconfig 丢弃；`fullcone=1` 靠 uci-defaults + fw4/libnftnl |

### 编入固件的改进（编译侧）

- **包精简、移除 WOL**（3d34 的核心诉求）全部恢复。
- `hnat-detect` / `mtk-smp` 显式锁定（已核实 `9f397975` 的 `package/mtk/applications/` 下两者都有；
  run #5 的 build.log 里 `hnat-detect` 本来就被编译过）。
- `CONFIG_CCACHE=y`、`CONFIG_PKG_RELRO_FULL=y`、`CONFIG_PKG_FORTIFY_SOURCE_2=y` 保留。
- 删除上游已不存在的 `TURBOACC_INCLUDE_*` 残留选项；不注入 BBR sysctl，`tcpcca=cubic`。
- 必需 / 禁止清单恢复到 39 / 39（去掉上游不存在的 `kmod-nft-fullcone`）。

### 编入固件的改进（运行时 + 工程化）

- `files/` 下 4 个脚本：首启无口令保护、幂等默认值、显式 `flow_offloading=0` / `fullcone=1`、
  WAN REJECT `family=any`、LED、`/etc/sysctl.conf` 四键、可选 CPU governor 档位、build-info。
- 脚本抽成仓库文件 + `cmp` 注入校验、断言统一、build/release 拆分与 `GH_REPO`、
  `SHA256SUMS.txt` 排除自身、`SOURCE_DATE_EPOCH`、逐键 config 差异、`jobs` 校验、
  失败错误摘要 + `-j1 V=s` 增量重试、无定时触发、全套文档。

### 校验

39 项必需包 / 39 项禁止包断言通过；三个 workflow 的 YAML 与 18 个 run 块 `bash -n` 通过；
5 个 shell 文件 `sh -n` 通过；上游 SHA、feeds.lock、`-j1 V=s` 均有断言覆盖。

## 2026-11-13 — 稳定优先版（已废弃，仅作历史记录）

### 为什么

用户要的是「极有可能编译成功的最终版」，不是诊断版。run #7 已确认失败在
`ERROR: package/kernel/linux failed to build.`；而 run #5（`714b898`）在同样的
`ubuntu-22.04` runner 上完整跑到 `make[2] checksum` 成功出包。
所以把**全部编译输入**原样搬回那次成功构建，只保留不参与编译的改进。

### 编译输入对照

| 项 | 本版（最终版） | 上一版（失败） |
|---|---|---|
| 上游 | 钉死 `9f397975c7b47ce6986a6e39529d2f72fd5c729d` | 每次解析 `25.12` HEAD `daa7695e...` |
| feeds | 锁到 run #5 时刻：`luci c38e5665`、`routing 48c80803`（另 3 个相同） | 锁到 2026-11-13：`luci 8f18275b`、`routing 625f9d84` |
| `config/ax6000.config` | 逐行回退到 `714b898` 的成功配置 | 3d34/3892 改动版 |
| 编译硬化 | 全关：无 `CCACHE`、无 `CHECK_FORMAT_SECURITY`、无 `RELRO_FULL` | 三项全开 |
| 包集合 | 成功基线原样（含 WOL、ATA/SCSI/VFAT/NLS、ebtables、tcpdump 等） | 精简版 |
| 必需 / 禁止清单 | 37 / 9（与基线 config 一致） | 40 / 39 |
| 编译命令 | `make -j$(nproc)` + 同 step 内 `make -j1 V=s` 增量重试 | 无重试 |

feed SHA 用 GitHub API `commits?sha=openwrt-25.12&until=2026-11-06T06:46:33Z` 还原到 run #5 触发时刻。
`pr-check.yml` 改用同一个钉死 SHA；`upstream-watch.yml` 降级为纯健康提示，不再暗示默认构建依赖分支 HEAD。

### 保留的改进（全部不参与编译）

- `files/` 下 4 个运行时脚本：幂等 uci-defaults（显式 `flow_offloading=0` / `fullcone=1`）、
  首启无口令保护（ttyd + dropbear + WiFi）、LED interval、可选 CPU governor 档位。
- 性能 / 稳定性：`mtk_smp` enable 兜底、`/etc/sysctl.conf` 4 个键、`ax6000-perf`。
- 工程化：脚本抽成仓库文件 + `cmp` 注入校验、断言统一到 `validate-config.sh`、
  build/release 拆分与 `GH_REPO`、`SHA256SUMS.txt` 排除自身、`SOURCE_DATE_EPOCH`、
  逐键 config 差异检查、`jobs` 校验、失败错误摘要 + `-j1 V=s` 重试、无定时触发。
- 全部文档与评审记录。

### 暂缓的改动（编译通过后逐项 A/B 恢复）

1. 先跑一次完整构建确认出包；
2. 单独开 `CONFIG_PKG_CHECK_FORMAT_SECURITY=y`，验证它是不是 `package/kernel/linux` 的元凶；
3. 再依次试 `RELRO_FULL` → `CCACHE` → 上游新 HEAD + 对应 feeds.lock → 包精简 / 移除 WOL。
   每项单独提交、单独完整编译，失败即可定位。回退方法见 `docs/validation.md`。

## 2026-11-13 — 针对真实构建失败 run 43415503297 的加固（日志已拿到，结论更新）

### 真实报错

用仓库所有者的只读 PAT 下载到了失败 `build.log`（6143 字节）和完整 job logs，最后三行是：

```
    ERROR: package/kernel/linux failed to build.
make -r world: build failed. Please re-run make with -j1 V=s or V=sc for a higher verbosity level to see what's going on
make: *** [.../include/toplevel.mk:233: world] Error 1
```

`编译` step 跑了 49.1 分钟后 `exit 2`，前 11 个 step 全绿。失败包是 **`package/kernel/linux`**（所有内核模块）；非 verbose 模式下看不到是哪个 kmod 出错，**必须 `-j1 V=s` 重跑才有完整报错**。

### 与成功构建的量化对照

| 指标 | 成功 run #5（`714b898` / `9f397975`） | 失败 run #7（`3892b02` / `daa7695e`） |
|---|---|---|
| `make[1] world` 轮数 | 1 | 1 |
| `arm-trusted-firmware-mediatek compile` 次数 | 8 | 8 |
| `tools/ccache compile` | 0 | **1** |
| `package/kernel/linux` | 1（成功） | 2（1 次 compile + 1 次 ERROR） |
| `ERROR:` | 0 | 1 |
| `make[2] checksum` | 1（完整跑到出包） | 0 |

- ATF 重复 8 次在成功/失败里**都有**，不是并行竞态特有；`world` 都是 1 轮，说明 **run #5 并没有触发 `714b898` workflow 里的 `-j1` 重试就成功了**。
  → 修正上一版推断：不能说「成功是靠重试救回来的」。重试是容错 / 诊断手段，不是已验证的修复。
- 6 处 `tmp/.config-package.in: recursive dependency detected!` 两次构建都有（来自 feeds，`docs/validation.md` 早已记录），不是本次失败原因。
- 原版那条 `config/ax6000.config 与 make defconfig 输出有差异` warning 的 `head -200` 全是 defconfig 补的 `CONFIG_BUSYBOX_CONFIG_*` 默认值，纯噪声。逐键比对（上一轮已改）才有诊断价值。
- 真正的编译侧差异：`CONFIG_CCACHE=y`（失败日志里多了 `tools/ccache compile`）、上游换成 `25.12` HEAD + 锁定 feeds、`CHECK_FORMAT_SECURITY` / `RELRO_FULL` 硬化、包精简。
- 首要嫌疑：`CONFIG_PKG_CHECK_FORMAT_SECURITY=y`（`-Werror=format-security`，厂商 / 内核模块最容易踩）与上游 `25.12` HEAD 的 kmod 兼容性。**未经 V=s 日志确认，不下定论。**

### 本轮改动（诊断优先）

- **恢复 `make -j1 V=s` 增量重试**：`3d34af8` 以「全量 -j1 重试做不完」为由删掉，但 OpenWrt `make` 是增量的，重试只继续未完成的包；更关键的是 **make 自己就提示 `re-run with -j1 V=s`**，这一步能在失败时自动产出定位所需的详细日志。重试必须放在**同一个 step 内**——单开 `if: failure()` 的 step 即使成功也无法撤销 job 的失败状态。
- 失败时先 grep 错误摘要（`error:` / `Error N` / `No rule` / `Killed` / `undefined reference` / `failed`），再 `tail -200`，再重试；`编译` step 超时 300 → 335 分钟。

### 结论

**本改进版仍会在 `package/kernel/linux` 处失败**（编译输入与 #7 一致，重试修不了确定性编译错误），但会产出 `V=s` 详细日志。下一步：跑一次改进版构建拿 V=s 日志定位具体 kmod；或按 README「编译失败排查」先 `jobs=1`、临时关 3 个硬化选项做 A/B。

## 2026-11-13 — 追加调整（移除定时构建 + 性能/稳定性）

### 按需求移除定时构建

- 删除 `build-ax6000.yml` 的 `on: schedule` 触发，以及 `src` 步骤里定时 run 专属的 `RELEASE=false` 逻辑。
- 同步删掉 README / CHANGELOG / docs 里的定时构建描述。**构建只由手动 `workflow_dispatch` 和 `v*` tag 发起**；`upstream-watch.yml` 仍只做可达性告警，不触发构建。
- artifact 的 `retention-days` 与定时无关，保留。

### 性能 / 稳定性（实验性，未上机验证）

依据来自上游 `25.12` 源码，不是凭空加参数：

- `package/mtk/applications/mtk-smp/files/smp.sh` 的 `setup_model()` 有 `*mediatek,mt7986*)` → `MT7986_whnat` 分支，做 IRQ 亲和性 + RPS 多核分担。核实 `default_postinst` 会自动 enable 包内 init 脚本，所以 `99-ax6000-defaults` 里的 `/etc/init.d/mtk_smp enable` 是**兜底**而非"修复白装"，防止上游改包结构后静默失效。
- 上游 `package/base-files/files/etc/sysctl.conf` 明确写着自定义 sysctl 应写该文件、不要写 `/etc/sysctl.d/*`（后者默认不备份、`10-default.conf` 升级会被覆盖）。据此用 awk 按 key 幂等替换 4 个值：
  - `net.netfilter.nf_conntrack_max=65536`（HNAT + 多连接，表满会丢新建连接）
  - `net.core.netdev_max_backlog=16384`（四核 + RPS 下小包突发）
  - `net.netfilter.nf_conntrack_tcp_timeout_established=86400`（僵死连接从 5 天缩到 1 天）
  - `vm.swappiness=100`（配合已装 `zram-swap`，降低 OOM 概率）
  - 首次启动 `sysctl -p` 立即应用；之后由 `/etc/init.d/sysctl` 负责。
- **不**加 `kernel.panic_on_oops`：上游 `10-default.conf` 已有 `kernel.panic=3`，内核也有 `CONFIG_MEDIATEK_WATCHDOG=y`，把 oops 变 panic 容易让驱动偶发异常变成循环重启。
- 上游 `target/linux/mediatek/filogic/config-6.12` 同时编了 `CONFIG_CPU_FREQ_GOV_PERFORMANCE=y` 和默认 `CONFIG_CPU_FREQ_DEFAULT_GOV_SCHEDUTIL=y`。新增 `files/etc/init.d/ax6000-perf`，每次 boot 读 `ax6000.perf.cpu_governor`，**默认 `schedutil`（零行为变化）**，可改 `performance` 并一键回退；governor 名做白名单校验，sysfs 不可写时静默跳过。
- `scripts/validate-config.sh` 与 build workflow 的 `chmod` / `cmp` 列表同步纳入新脚本，并断言 `mtk_smp enable`、4 个 sysctl key、`scaling_governor`、`return 0`。
- `config/ax6000.config` **不动任何编译选项**：MTK 厂商调试开关（WARP_DBG / WARP_MEMORY_LEAK_DBG / ATE / AIR_MONITOR / ICAP / SPECTRUM）会影响闭源 WiFi 驱动编译，只在注释里记为「下一步可选优化，需单独一轮完整编译 + 上机验证」。

## 2026-11-13 — review 修订（基于 `3892b02`）

### 修复

- `release` / `upstream-watch` 两个 job 没有 `actions/checkout`，显式设置 `GH_REPO` 并给所有 `gh` 命令传 `--repo`；`gh release create` 补 `--target "${GITHUB_SHA}"`。
- `SHA256SUMS.txt` 生成时排除清单自身，避免复用 `out/` 时把旧清单算进去、随后被覆写导致 `sha256sum -c` 失败。
- `BUILD_INFO.txt` 和 `/etc/ax6000-build-info` 的 `BUILD_DATE` 改用 `SOURCE_DATE_EPOCH`，同一组输入重建产物一致，tag 幂等 / `--clobber` 才成立。
- 首启保护补 `dropbear disable`；空密码判定扩展到 `!` / `*` 锁定标记和 `/etc/shadow` 缺失；uci-defaults 首次启动也执行 `wifi down`。
- 显式写入 `flow_offloading=0` / `flow_offloading_hw=0`。`3892b02` 删除了上游早已不存在的 `TURBOACC_INCLUDE_*` 残留选项后，这两个值实际没有任何代码落地，只靠 fw4 默认值；`docs/defaults.md` 却仍引用已删除的选项。
- `block-wan-mgmt` 加 `family=any`，覆盖 IPv6。
- `ledinterval` / `ax6000-firstboot-guard` 的 `boot()` 显式 `return 0`，避免最后一次 `[ -d ] && ...` 短路返回 1。

### 工程化

- 三个注入脚本从 workflow heredoc 抽到 `files/`：build 用 `cp -a` 注入 + `cmp` 校验一致性，PR 可以 `sh -n` 校验语法与关键内容，避免再现 `3892b02` 里“脚本写了但忘了 enable”的问题。
- 断言逻辑统一到 `scripts/validate-config.sh`：删掉 build workflow 里重复且已漂移的必需/禁止包循环；新增清单末行换行、包名格式、required/forbidden 冲突、`feeds.lock` 格式与数量校验；包匹配改用 `grep -Fx` 避免正则通配。
- `config` 与 `make defconfig` 的差异检查改为只比对仓库显式声明的键，不再每次因 defconfig 补默认值而刷屏。
- `jobs` 输入校验 1-64；`预下载源码` 加 45 分钟上限；编译失败打印 `build.log` 尾部；artifact 加 `retention-days`。
- `pr-check` 增加 `files/**` 路径与 push main 触发；`upstream-watch` 的 issue 查重加 `--state all`；`pr-check` 的 feed 锁定补上 HEAD 一致性断言（此前只有 build workflow 有）。
- 按需求**不引入定时触发**，构建入口保持手动 + `v*` tag 两个。

### 文档

- 补记 `3892b02` 的改动；修正 `docs/validation.md` 里 37/37 的过时数字并标注未重新做完整 defconfig；同步默认值、目录、首启说明和已知边界。

## 2026-11-13 — `3892b02`（原仓库，补记）

- 首启保护脚本补 `/etc/init.d/ax6000-firstboot-guard enable`（此前脚本存在但从未被启用，保护逻辑等于没跑）。
- 必需/禁止包 `while read` 加 `|| [ -n "$p" ]`，修复清单末行无换行时漏检最后一个包。
- `pr-check.yml` 从钉死 `9f397975...` 改为解析 `25.12` 最新 HEAD；`upstream-watch.yml` 的 jq 加 `// empty`。
- config 新增 `hnat-detect` / `mtk-smp`（上游 25.12 的 HNAT 检测与 SMP 调优），移除上游已不存在的 `TURBOACC_INCLUDE_*` 残留选项；required 清单同步加 `hnat-detect` / `mtk-smp` / `ip-bridge`。
- 未同步：CHANGELOG、README、`docs/validation.md`（仍写 37/37）、`docs/defaults.md`（仍引用已删除选项）。

## 2026-11-13 — one-shot (`3d34af8`)

### 构建 / 发布
- 拆分 build（`contents: read`）与 release（`contents: write` + `environment: release`）两个 job。
- 默认跟进上游 `25.12` 分支 HEAD；每次 run 解析最新 40 位 SHA，实际 SHA 写入 `BUILD_INFO` 和 tag。
- `source_ref` 留空 = 跟进最新；填 40 位小写 commit SHA = 钉死测试构建，不发 Release。
- `jobs` 输入走 env，不再直接拼进 shell。
- tag 增加本仓库 commit：`vYYYY.MM.DD-<上游sha7>-<本仓库sha7>`。
- `BUILD_INFO.txt` 先生成，再 `sha256sum ./*`；BUILD_INFO 纳入校验。
- 收集 `*ax6000-mtkuboot*`、`.manifest`、`config.buildinfo`、`profiles.json`、`feeds.lock`。
- 注入 `/etc/ax6000-build-info`，镜像可自证上游/本仓库/config/feeds 版本。
- 去掉全量 `-j1` 重试；build step 300 分钟，失败保留 `build.log`。
- 新增 ccache 缓存、`SOURCE_DATE_EPOCH`、`feeds.lock` 锁定。

### 配置
- 保留 `CONFIG_PACKAGE_kmod-tcp-bbr`（`luci-app-turboacc-mtk` 的 select 依赖），但删除 BBR sysctl；`tcpcca` 保持 cubic。
- 显式 `CONFIG_PACKAGE_kmod-nft-fullcone=y`。
- 新增 `CONFIG_CCACHE=y`、`CONFIG_PKG_CHECK_FORMAT_SECURITY=y`、`CONFIG_PKG_RELRO_FULL=y`。
- 保留 `CONFIG_DEVEL`/`CONFIG_TOOLCHAINOPTS`，避免工具链变化。
- 精简 ATA/SCSI/VFAT/NLS、ebtables、tcpdump/libpcap/libcap-ng、htop/nano/libncurses/terminfo、openssh-keygen/libfido2/libcbor/libevdev/libudev-zero、wireless-tools、`luci-theme-bootstrap-mod`、`kmod-ifb`、WOL（`luci-app-wol`/`luci-i18n-wol-zh-cn`/`etherwake`）。
- 保留 `blockd`/`kmod-fs-autofs4`（依赖）、`libblkid`、`tc-tiny`/`kmod-sched-core`、zram、ttyd、autoreboot、sftp-server。

### 默认值 / 安全
- `99-ax6000-defaults` 改为幂等：只在值为空/上游默认时写 hostname、LED、uhttpd、WiFi country/ch1、TurboACC、fullcone。
- 首启 root 密码为空：ttyd disable + 所有 wifi-device disable + `wifi down`；`ax6000-firstboot-guard` 每次 boot 兜底。
- 自动加 WAN 管理面 `block-wan-mgmt`（22/80/7681 REJECT）。
- 保留 `fullcone=1`、`fullcone6=0`、`flow_offloading=0`、`fastpath=mediatek_hnat`。
- 保留 235/255/0 双灯、ledinterval 150ms、2.4G ch1、uhttpd 双栈。

### 仓库
- 新增 README、LICENSE、NOTICE、CHANGELOG、docs/flashing、docs/recovery、docs/defaults、docs/changes。
- 新增 `scripts/validate-config.sh`、`pr-check.yml`、`upstream-watch.yml`、`dependabot.yml`、`.gitignore`。
- 新增 `docs/validation.md`：记录 `make defconfig` 验证结果与 `kmod-tcp-bbr` 的 select 依赖。
- feeds 锁定到 2026-11-13 的 5 个 SHA。
