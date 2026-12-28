# 经验教训与规则库 (Lessons Learned & Rules)

## 1. Xray XHTTP xmux 参数互斥红线 (2026-10-18)
- **错误现象**：客户端导入 `VLESS-TLS+PQ+XHTTP+CDN` 或 `VLESS-TLS+PQ+Vision+XHTTP+CDN` 后，v2rayN 启动内核崩溃，提示 `Failed to start: main: failed to load config files: [...] > infra/conf: maxConnections cannot be specified together with maxConcurrency`。
- **根本原因**：Xray 源码（`infra/conf`）明确限制：`xmux` 中的 `maxConnections`（最大底层物理连接数）与 `maxConcurrency`（单连接最大多路复用并发流数）属于互斥逻辑。若同时设置二者，Xray 在初始化 outbound streamSettings 时会直接拦截报错退出。
- **治理与防范规则**：
  1. **CDN 节点**：使用 `maxConnections: 16`，由客户端维护多条物理连接并行突破 Cloudflare 边缘单流限速；**严禁在 CDN 节点的 `extra.xmux` 中同时注入 `maxConcurrency`**。
  2. **直连节点**：使用 `maxConcurrency: "16-32"`，在单条物理长连接中多路复用并进行流控混淆。
  3. **完成前验证（Verification Before Done）**：每次修改客户端链接参数或生成脚本后，必须运行测试脚本，调用 `/usr/local/bin/xray -test -config` 模拟客户端 outbound 完整 JSON 结构进行内核配置语法与语义校验，确保 100% 通过方可标记完成。

## 2. iptables 端口重定向、CDN IP 还原与协议族绑定规范 (2026-10-18)
- **iptables 规则覆盖与清理**：向 PREROUTING 注入 `-j REDIRECT --to-ports` 时，必须预先检测并清除旧端口历史规则，严禁直接使用 `-A` 盲目追加，否则按顺序匹配会导致旧端口持续命中产生黑洞。
- **Cloudflare 真实 IP 传递**：Nginx `http_realip_module` 在接入 Cloudflare CDN 时必须使用 `real_ip_header CF-Connecting-IP;`，不可误写为 `X-Real-IP`，否则无法正确还原访客真实源 IP，连带影响日志与频控。
- **双栈入站隔离**：Xray 模板中的 `"listen"` 参数须依据 `IP_CHOICE` 动态分流（IPv4 绑定 `0.0.0.0`，IPv6 绑定 `::`），确保在纯 IPv4 或纯 IPv6 单栈 VPS 上平滑自适应。

## 3. 纯单栈（IPv4-only）环境下的 sniffing 与 destOverride 红线 (2026-10-18)
- **错误现象**：客户端通过 CDN 或直连访问双栈大站（如 Cloudflare、Google、Bing 等）时频繁断连、卡死，报错 `unexpected eof while reading`；Nginx 报 `upstream rejected request with error 5`。
- **根本原因**：双栈客户端本地解析出 IPv6 地址并将其作为代理目标发送至服务端。服务端入站 sniffing 设置了 `"routeOnly": true`，导致 Xray 仅将嗅探出的 SNI 域名用于路由匹配，而未将请求目标地址重写为域名（destOverride）。Freedom 出站直接尝试对客户端发来的 IPv6 字面地址发起 `connect()`，在纯 IPv4 单栈 VPS 上内核直接返回 `[Errno 101] Network is unreachable`，连接被瞬间切断。
- **治理与防范规则**：
  1. 服务端所有代理入站的 `sniffing.routeOnly` 必须设为 `false`（或保持缺省，启用 destOverride 目标重写）；
  2. 嗅探重写目标为域名后，freedom 出站依据 `sockopt.domainStrategy: "UseIPv4"` 由服务端本地解析出可达的 IPv4 地址出站直连，彻底消除 IPv6 路由黑洞。

## 4. Xray 服务端 DNS 高可用与 DoH 意外断流防护 (2026-10-18)
- **错误现象**：Xray 日志反复出现 `app/dns: failed to retrieve response ... unexpected EOF` 与 `failed to resolve ip > features/dns: empty response`，导致出站连接解析失败、stream 频繁被 RST。
- **根本原因**：配置单一远端 DoH 服务器（如 Quad9 9.9.9.10）时，HTTP/2 长连接在空闲时易被远端重置，Go http2 抛出 unexpected EOF。且未配快速标准 DNS 备援，导致 DNS 模块超时返回 empty response 并断流。
- **治理与防范规则**：
  1. 采用与 Anycast CDN 拓扑高度贴合的极速 Anycast DoH（如 `1.1.1.1`、`8.8.8.8`）；
  2. 必须包含标准公共 DNS 兜底（`"1.1.1.1"`, `"8.8.8.8"`），确保任何 DoH 重连/瞬断时均能在 2ms 内拿到 A 记录解析，保证 0 empty response。

## 5. 多入站架构下的 Client 凭据与模板闭环红线 (2026-10-19)
- **错误现象**：`VLESS-REALITY+PQ+Vision（自域名）`（TCP 8447）节点导入客户端后完全不通，连接握手无响应或被直接回落拦截。
- **根本原因**：独立直连入站（`reality-pq-vision-in`）在历史注入时，`settings.clients` 数组为空（`"clients": []`），缺少 UUID1 与 `flow: xtls-rprx-vision` 的授权条目。导致任何客户端连接因无匹配用户被判定未授权并强制走 fallback。且源码模板未设立统一的入站插槽变量，导致模板缺乏该入站的自动生成逻辑。
- **治理与防范规则**：
  1. 任何新增的独立入站（如独立非标端口 REALITY/XHTTP）必须将配置模板抽象为函数与变量（如 `xray_reality_pq_vision_inbound` 与 `XRAY_REALITY_PQ_VISION_INBOUND`），统一由 `node.env` 的 Feature 开关控制，坚决杜绝脱离模板的实机裸写；
  2. 严格核验客户端与服务端凭据对齐：客户端链接所用的 UUID 与 flow 必须 100% 存在于服务端对应的 `settings.clients` 列表中；
  3. 完成前验证：必须运行本地模拟测试，针对真实端口发起握手验证。

## 6. GitHub 远程同步审批红线 (2026-11-01)
- **核心铁律**：任何代码、脚本、配置或文档推送到远程仓库（`git push`、创建或推送 Release Tag 等），**必须由用户明确批准后方可执行**。
- **治理与防范规则**：
  1. 无论本地代码是否通过测试，修改验证完毕后仅在本地做 `git commit` 保存，严禁擅自执行 `git push`；
  2. 必须在回复中向用户展示修改摘要与测试结果，明确请求确认：“是否批准推送到 GitHub 远程仓库？”；
  3. 仅在收到用户明确肯定的指示后，方可执行远程同步。


## 7. 沙箱回归必须隔离所有带路径的变量，并校验线上文件未被改动 (2026-11-02)
- **事故**：`tools/xh-sandbox-test.sh` 只把写死的路径常量替换成临时目录，漏了 `node.env` 里的 `USER_HOME=/root`。xh 据此读写 `client-config*`，结果沙箱里的开关实际改写了线上订阅文件。直到把本机文件以只读方式挂进 Ubuntu 容器，才暴露出来。
- **治理与防范规则**：
  1. 沙箱要同时改写**路径常量**与**环境变量/配置里的路径**（`USER_HOME`、`STATE_DIR` 等），并在跑完后断言线上文件哈希与跑之前一致；
  2. 在容器里用只读挂载跑一遍，是发现泄漏最便宜的办法；
  3. 判断「默认值」「基线」前，先 `git pull` 并以当前 `origin/main` 为准，不要用落后的本地克隆（上一轮据此写错了 README 的开关列表）；
  4. REALITY+PQ+Vision 与 Vision-Direct 共用 443 上同一个 Vision 客户端项，任何关闭 Vision 的操作都要先检查 PQ-Vision 是否还在用。

## 8. 复用证书必须校验 SAN，不能只看有没有过期 (2026-11-26)
- **错误现象**：除 `VLESS-Reality-Up-CDN-Down` 外所有节点正常；该节点超时、无任何服务端错误日志。`curl https://<cdn域名>/` 返回 Cloudflare **526**。`xh diag` 15 项全过。
- **根本原因**：先前用 Acme-yg 向导只为 reality 域名签了单域名证书。安装脚本 `detect_install_cert` 复用 `/root/ygkkkca/`、`/etc/ssl/private/` 下的证书时只做 `-checkend`，不看 SAN，于是把它当成双域名证书部署。Reality / h3 / hy2 只用 reality 域名，全部可用；Cloudflare 以 Full(strict) 回源 cdn 域名时名称不匹配 → 526，Up-CDN-Down 的下行腿全断。diag 只检查「证书是否落地、指纹是否一致」，不检查证书内容。
- **治理与防范规则**：
  1. 任何「复用 / 导入 / 部署」证书的路径都要经过 `cert_usable`（未过期 **且** SAN 覆盖 `REALITY_DOMAIN` 与 `CDN_DOMAIN`，单级通配符算覆盖）；`deploy_cert_files` 遇到不覆盖的证书要明确告警；
  2. `xh diag` 必须有一项端到端的 CDN 回源探测（525/526/52x 判失败），配置自检全过不等于链路通；
  3. 节点是否可用以 `xh ping` 的实测结果为准；只涉及 CDN 一条腿的节点（Up-CDN-Down）尤其要单独看。

## 9. 去掉 REALITY 兼容拆分层，回到单一新内核 (2026-12-02)
- **背景**：原先为兼容不带 X25519MLKEM768 的客户端，把 REALITY 入站拆给 `xray-legacy 26.7.28`（`xray-reality.service`），并写 `minClientVer: 1.8.0`；legacy 核心启动还会警告「改 minClientVer 会提高 IP 被封概率」。
- **决定**：全部客户端（含 Shadowrocket / mihomo / v2rayN）实测均已能连上严格模式的新内核，遂移除兼容层：`FEATURE_REALITY_LEGACY` 默认 `false`，`REALITY_MIN_CLIENT_VER` 默认 `default`。已安装的旧主机不会被自动改动；需要兼容时显式设置二者。
- **防范规则**：改默认值前，先让用户在所有客户端上实测 443 REALITY；保留 sing-box REALITY（28003）作为应急节点。

## 10. 统一调优的“每进程”参数不能按全机额度给；关节点要连带清掉转发 (2026-12-03)
- **错误现象 1**：24 GB 的 OCI ARM 机上，xray 与 sbbox 的 drop-in 各写 `GOMEMLIMIT=17984MiB`（75% 内存），合计约 35 GB，超过物理内存，软上限形同虚设。
- **根本原因**：`GOMEMLIMIT` 是每个 Go 进程各自的上限，`unified_install_service_dropins` 却给每个代理单元都按全机 75% 写入；nginx 也被写了 Go 变量。
- **错误现象 2**：`xh hy2 off` / `xh hy2 obfs off` 之后，`UDP 443→14402`、`UDP 8446→46983` 的 NAT 重定向仍在，且开机执行的网卡脚本会按 node.env 里残留的端口号把它们重新加回，把流量导向没人监听的端口。
- **治理与防范规则**：
  1. 代理核心 `GOMEMLIMIT = min(30% 内存, 4096MiB)`（<2 GB 机 35%），辅助进程 `min(15%, 2048MiB)`，nginx 不写；
  2. 所有代理单元的 drop-in 都要 `Wants/After=network-online.target`；
  3. 端口号留在 node.env 里不代表节点开着：任何重定向、放行逻辑都以 `FEATURE_*` 开关为准；
  4. SSH 保持密码登录（用户决定），防爆破交给 `jail.d/99-unified-tuning.local`，`tuning off` 时一并移除。
  5. 网卡开机脚本有两个生成器（`lib/unified-tuning.sh` 的 `unified_write_nic_script` 与 `src/06-tuning-lib.sh` 的 `write_nic_tune_script`），改转发、放行逻辑要两处同改；改完必须执行 `xh tuning on`，再用 `iptables-save -t nat` 实测（第一次只改了一处，tuning on 后转发又回来了）。

## 11. 默认安装只保留一个 Xray Hysteria2 (2026-12-03)
- **决定**：默认命令安装保留 `Hysteria2-H3-Direct`（`FEATURE_HY2=true`、`FEATURE_HY2_H3=true`，UDP 443 转发到其端口）；`Hysteria2-Salamander-Direct` 改为默认关闭（`FEATURE_HY2_OBFS=false`），因为 sbbox 已自带 salamander 混淆的 Hysteria2（14504），两边都开只会重复暴露 UDP 端口。
- **规则**：Xray 侧的 Hysteria2 不能全关作为默认值；按需用 `xh hy2 obfs on` 或 `FEATURE_HY2_OBFS=true` 开启混淆节点。

## 12. 单节点客户端与服务端参数对齐红线 (2026-12-06)
- **Hysteria2 默认 BBR 严禁默认 1000 Mbps Brutal**：服务端已固定 `congestion: "bbr"`；若客户端默认注入 `upmbps=1000&downmbps=1000` / Brutal，在国内家宽（30–100Mbps 上行）或蜂窝网下会严重发包过载、触发 ISP UDP QoS 限速与丢包雪崩。客户端必须默认不写 `up`/`down`（走 BBR），并在 Mihomo 启用 `fast-open: true`；仅当用户显式设置 `HY2_UP_MBPS` / `HY2_DOWN_MBPS` 时才启用 Brutal。
- **XHTTP-Direct-H3 客户端参数对齐**：URI `fm.quicParams` 必须包含 `"congestion":"bbr"` 与 `"keepAlivePeriod":10`（防空闲 30s 断连）并附带 `packetEncoding=xudp`；Mihomo `reuse-settings` 必须对齐服务端 `scStreamUpServerSecs: "300-600"`（使用 `8-16 / 16-32 / 100-200 / 300-600`）并补齐 `packet-encoding: xudp`。

## 13. 不再向下兼容：只认最新内核，旧兼容层一律删除 (2026-12-25)
- **决定**：xray-tuned 1.1.15 起只面向最新 Xray 正式版（硬下限 `XRAY_MIN_VER=26.12.22`，服务端模板/客户端模板/探针全部只用该版本的 Schema）。低于下限的内核先自动升级，升不上去就中止安装，**不再把节点悄悄关掉**。
- **已删除的兼容层**：`xray-legacy` + `xray-reality.service` 拆分（`09a-reality-legacy.sh`、`xh-split-config.py`）；`minClientVer`、`xh minversion`、`REALITY_MIN_CLIENT_VER`（及 `MIN_CLIENT_VER`/`MINVERSION`/`MIN_VERSION` 别名）——REALITY 永远严格模式；`FEATURE_NOISE_LINKS`（服务端开 noise，客户端链接就带 noise）；按功能分档的版本闸门 `XRAY_MIN_VER_UDP`；旧独立 hysteria / nginx quic 段的自动迁移 `migrate_legacy_udp_components` 与 `KEEP_LEGACY_UDP`；`06-tuning-lib.sh` 里 370 行无人调用的 `_legacy_apply_system_tuning_unused`。
- **防范规则**：
  1. 不要再加“旧内核回退分支”或“兼容开关”；要支持更老的客户端，请显式 pin 旧版本 tag 的安装脚本，而不是在主线里留兼容代码；
  2. 提高下限时同时改 `src/03-xray-install.sh` 与 `src/manage/00-header.sh` 两处 `XRAY_MIN_VER`，并更新 `XRAY_DEFAULT_VERSION`、`.github/scripts/build-install.sh` 的 profile 与 README 徽章；
  3. 老用户升级：重跑安装命令即可（旧内核自动升级）；旧的 `minClientVer` 字段会随新配置生成而消失，REALITY 随之变成严格模式。

## 14. 优选 IP 探针必须随节点名与内核配置格式同步 (2026-12-28)
- **现象**：`probe.py` 按旧名 `XHTTP-CDN-H2` 找订阅链接，节点改名为 `VLESS-TLS+PQ+XHTTP+CDN` 后一直命中不到，`origin_ok` 静默返回“探测不可用，跳过”，优选 IP 只剩 TLS 握手检查，握手通过但数据不通的坏 IP 不会被剔除。
- **防范规则**：改节点名、改内核出站格式（如 26.12 起扁平 `settings`，无 `vnext`）时，必须同步 grep `04-cloudflare.sh` 里的 `probe.py` 生成块；探针“跳过”路径要当作告警而不是成功。
