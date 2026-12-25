run_xray_official_install() {
  local _ins
  _ins=$(curl -fsSL --retry 3 --max-time 60 https://github.com/XTLS/Xray-install/raw/main/install-release.sh) \
    || { warn "下载 Xray 官方安装脚本失败，请检查到 github.com 的网络"; return 1; }
  [[ -n "$_ins" ]] || return 1
  bash -c "$_ins" @ install "$@" || return 1
  [[ -x /usr/local/bin/xray ]] || { warn "Xray 安装后未找到 /usr/local/bin/xray"; return 1; }
}

# ==================================================
# Xray 安装与服务配置
# ==================================================
# 内核最低版本（不再向下兼容）
# --------------------------------------------------
# 服务端配置与全部客户端/探针模板只使用 26.12.22 起的 Schema：
#   freedom.settings.firewall（规则内 delay）、freedom + firewall.reply 取代 blackhole、
#   扁平 VLESS outbound settings（无 vnext）、udp+local:// DNS。
# 低于该版本的内核解析不了这些字段，所以安装时自动升到最新正式版，升不上去就中止，
# 不再为旧内核保留回退分支，也不再把节点悄悄关掉。
XRAY_MIN_VER="26.12.22"

# 目标 Xray 版本：显式 XRAY_VERSION 优先；否则默认跟随 pre-release 通道取 GitHub 最新 tag，
# 这样新装节点直接拿到最新特性。XRAY_CHANNEL=stable 取最新正式版；查询失败回退 XRAY_DEFAULT_VERSION。
resolve_xray_target_ver() {
  if [[ -n "${XRAY_VERSION:-}" ]]; then printf '%s' "$XRAY_VERSION"; return; fi
  local url="https://api.github.com/repos/XTLS/Xray-core/releases" tag
  [[ "${XRAY_CHANNEL:-stable}" != "prerelease" ]] && url="${url}/latest"
  tag=$(curl -fsSL --max-time 15 "$url" 2>/dev/null | grep -m1 '"tag_name"' | cut -d'"' -f4)
  printf '%s' "${tag#v}" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$' && printf '%s' "${tag#v}" || printf '%s' "${XRAY_DEFAULT_VERSION:-26.12.22}"
}

# ver_ge A B —— A >= B ? 用 sort -V 做版本比较，不做字符串比较
ver_ge() {
  [[ "$1" == "$2" ]] && return 0
  [[ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n1)" == "$2" ]]
}


require_xray_min_version() {
  local raw ver
  raw=$(/usr/local/bin/xray version 2>/dev/null | head -1)
  # 形如 "Xray 26.12.22 (Xray, Penetrates Everything.) ..."，取第一个 x.y.z
  ver=$(grep -oE '[0-9]+\.[0-9]+\.[0-9]+' <<< "$raw" | head -1)
  [[ -n "$ver" ]] || error "无法解析 Xray 版本（输出: ${raw:-空}）。请删除 /usr/local/bin/xray 后重跑本脚本。"
  ver_ge "$ver" "$XRAY_MIN_VER" \
    || error "Xray ${ver} < ${XRAY_MIN_VER}：本项目不再兼容旧内核。执行 ${MANAGE_CMD} update 升级到最新正式版后重跑。"
  info "Xray ${ver} >= ${XRAY_MIN_VER}"
}

# 直连 UDP 端口与既有扩展的互检。基础安装无任何 UDP 监听，但两个扩展会占用：
#   extensions/quic-h3        默认 UDP 443  （/etc/xhttp-cdn/quic-h3.env）
#   extensions/common-nodes   默认 UDP 8446 （/etc/hysteria/config.yaml）
# 纯 Xray 方案下这两个扩展已无必要，同时存在会抢同一个端口，由下面的检查把对应节点关掉。

# 确认直连端口确实空着：被其他进程占用时对应节点自动关闭（不中止安装）。
check_udp_port_conflict() {
  command -v ss >/dev/null 2>&1 || return 0
  local p

  for p in "${H3_PORT}:FEATURE_H3_DIRECT:h3-direct" "${HY2_PORT}:FEATURE_HY2_OBFS:Hysteria2-obfs" "${HY2_H3_PORT:-443}:FEATURE_HY2_H3:Hysteria2-H3"; do
    local port="${p%%:*}" rest="${p#*:}"
    local var="${rest%%:*}" name="${rest#*:}"
    [[ "${!var}" == true ]] || continue
    if ss -lnup 2>/dev/null | grep -qE ":${port}\b"; then
      local holder
      holder=$(ss -lnupH 2>/dev/null | grep -E ":${port}\b" | grep -oE 'users:\(\("[^"]+' | head -1 | sed 's/.*"//')
      # xray 自己占着是重跑安装的正常情况（旧进程还没被 restart 掉），不算冲突
      if [[ "$holder" == "xray" ]]; then continue; fi
      warn "UDP ${port} 已被 ${holder:-未知进程} 占用，${name} 节点已自动关闭"
      warn "  腾出该端口后重跑安装脚本即可启用；或用 ${var}=false 显式关闭本提示"
      printf -v "$var" '%s' false
    fi
  done

  # h2-direct 走 TCP，要查的是 ss -lnt 而不是 -lnu（v4.7.0）。
  # -p 不可省：没有它 ss 根本不输出 users:(("proc",...)) 那一列，h2_holder 恒为空，
  # 于是 "" != "xray" 成立——重跑安装时旧 xray 还占着 8445，节点就被无声关掉。
  # 上面的 UDP 分支用的是 -lnup / -lnupH，这里必须对齐（v4.7.7）。
  if [[ "$FEATURE_H2_DIRECT" == true ]] && ss -lntp 2>/dev/null | grep -qE ":${H2_PORT}\b"; then
    local h2_holder
    h2_holder=$(ss -lntpH 2>/dev/null | grep -E ":${H2_PORT}\b" | grep -oE 'users:\(\("[^"]+' | head -1 | sed 's/.*"//')
    if [[ "$h2_holder" != "xray" ]]; then
      warn "TCP ${H2_PORT} 已被 ${h2_holder:-未知进程} 占用，h2-direct 节点已自动关闭"
      warn "  换端口用 H2_PORT=<port> 重跑；或用 FEATURE_H2_DIRECT=false 显式关闭本提示"
      FEATURE_H2_DIRECT=false
    fi
  fi

  if [[ "${FEATURE_REALITY_PQ_VISION:-false}" == true ]] && ss -lntp 2>/dev/null | grep -qE ":8447\b"; then
    local pq_holder
    pq_holder=$(ss -lntpH 2>/dev/null | grep -E ":8447\b" | grep -oE 'users:\(\("[^"]+' | head -1 | sed 's/.*"//')
    if [[ "$pq_holder" != "xray" ]]; then
      warn "TCP 8447 已被 ${pq_holder:-未知进程} 占用，REALITY-PQ-Vision 节点已自动关闭"
      warn "  腾出端口后重跑安装脚本即可启用；或用 FEATURE_REALITY_PQ_VISION=false 显式关闭本提示"
      FEATURE_REALITY_PQ_VISION=false
    fi
  fi
}

install_xray() {
  info "Installing Xray-core..."

  if [ -f "/usr/local/bin/xray" ]; then
    local cur cur_arch sys_arch arch_mismatch=false
    cur=$(/usr/local/bin/xray version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
    cur_arch=$(file -b -L /usr/local/bin/xray 2>/dev/null || true)
    sys_arch=$(uname -m)
    case "$sys_arch" in
      x86_64|amd64)
        [[ "$cur_arch" != *x86-64* ]] && arch_mismatch=true ;;
      aarch64|arm64)
        [[ "$cur_arch" != *aarch64* && "$cur_arch" != *ARM* ]] && arch_mismatch=true ;;
    esac

    if [[ "$arch_mismatch" == true || -z "$cur" ]]; then
      warn "检测到已安装 Xray 二进制架构 ($cur_arch) 与系统 CPU ($sys_arch) 不匹配或已损坏，执行自动替换安装..."
      rm -f /usr/local/bin/xray
    else
      info "Xray already installed: ${cur:-unknown} ($sys_arch)"

      # 已装版本低于 XRAY_MIN_VER 时**自动升级**到目标版本；升不上去由 require_xray_min_version 中止安装。
      if ! ver_ge "$cur" "$XRAY_MIN_VER"; then
        warn "当前 Xray ${cur} 低于最低版本 ${XRAY_MIN_VER}，正在自动升级..."
        local target_ver="$(resolve_xray_target_ver)"
        ver_ge "$target_ver" "$XRAY_MIN_VER" || error "目标版本 ${target_ver} 低于最低版本 ${XRAY_MIN_VER}（XRAY_VERSION 设得太低）"
        if [[ "$OS_ID" != "alpine" ]]; then
          run_xray_official_install --version "v${target_ver#v}" \
            || warn "自动升级失败，稍后版本检查会中止安装"
          info "升级后版本: $(/usr/local/bin/xray version 2>/dev/null | head -1 || echo unknown)"
        else
          warn "Alpine 下不自动升级，请手动更新后重跑（${MANAGE_CMD} update）"
        fi
      fi
      return
    fi
  fi

  if [[ "$OS_ID" != "alpine" ]]; then
    # 官方 install-release.sh 在 `pidof xray` 非空时会去 systemctl stop xray.service，
    # 单元文件不存在就直接 exit 1（"Unit xray.service not loaded"）。
    # 这个中间态由「上一次卸载删了 unit 和二进制、却没杀掉进程」造成——旧版本的
    # 卸载脚本已经装在用户机器上，改不了，所以安装侧必须自己兜住。
    if [[ "$SERVICE_TYPE" == "systemd" ]] && pgrep -x xray >/dev/null 2>&1; then
      if ! systemctl cat xray.service >/dev/null 2>&1; then
        warn "检测到残留的 xray 进程，但 xray.service 单元已不存在"
        warn "该中间态会让官方安装脚本报 'Unit xray.service not loaded' 并中止，先清理"
        pkill -x xray >/dev/null 2>&1 || true
        sleep 1
        pgrep -x xray >/dev/null 2>&1 && { pkill -9 -x xray >/dev/null 2>&1 || true; sleep 1; }
        systemctl daemon-reload >/dev/null 2>&1 || true
        systemctl reset-failed >/dev/null 2>&1 || true
        pgrep -x xray >/dev/null 2>&1 && \
          error "无法结束残留的 xray 进程，请手动执行: pkill -9 -x xray 后重跑"
        info "残留进程已清理"
      fi
    fi
    # 按通道自适应取最新版（stable 取 GitHub 正式版 latest，失败回退 XRAY_DEFAULT_VERSION）
    local target_ver="$(resolve_xray_target_ver)"
    local install_flag=""
    [[ -n "$target_ver" && "$target_ver" != "latest" ]] && install_flag="--version v${target_ver#v}"
    run_xray_official_install $install_flag || error "Xray 安装失败"
    return
  fi

  local arch asset tmpdir
  arch=$(uname -m)
  case "$arch" in
    x86_64|amd64) asset="Xray-linux-64.zip" ;;
    aarch64|arm64) asset="Xray-linux-arm64-v8a.zip" ;;
    *) error "Alpine 暂不支持当前架构: $arch" ;;
  esac

  command -v unzip >/dev/null 2>&1 || pkg_install unzip
  tmpdir=$(mktemp -d)
  local target_ver="$(resolve_xray_target_ver)"
  local latest_tag asset_url
  if [[ -n "$target_ver" && "$target_ver" != "latest" ]]; then
    latest_tag="v${target_ver#v}"
    asset_url="https://github.com/XTLS/Xray-core/releases/download/${latest_tag}/${asset}"
  else
    latest_tag=$(curl -fsSL --max-time 15 \
      "https://api.github.com/repos/XTLS/Xray-core/releases/latest" 2>/dev/null \
      | grep -m1 '"tag_name"' | cut -d'"' -f4)
    if [[ -n "$latest_tag" ]]; then
      asset_url="https://github.com/XTLS/Xray-core/releases/download/${latest_tag}/${asset}"
    else
      warn "无法获取最新 Xray 正式版本，改用 releases/latest 下载"
      asset_url="https://github.com/XTLS/Xray-core/releases/latest/download/${asset}"
    fi
  fi
  curl -fL --retry 3 --max-time 300 "$asset_url" -o "${tmpdir}/xray.zip" || { rm -rf "$tmpdir"; error "下载 Xray 失败"; }
  unzip -q "${tmpdir}/xray.zip" -d "$tmpdir"

  mkdir -p /usr/local/bin /usr/local/etc/xray /usr/local/share/xray /var/log/xray
  install -m 755 "${tmpdir}/xray" /usr/local/bin/xray
  install -m 644 "${tmpdir}/geoip.dat" /usr/local/share/xray/geoip.dat
  install -m 644 "${tmpdir}/geosite.dat" /usr/local/share/xray/geosite.dat
  rm -rf "$tmpdir"

  cat > /etc/init.d/xray << 'XRAYSERVICEEOF'
#!/sbin/openrc-run

name="xray"
description="Xray Service"
command="/usr/local/bin/xray"
command_args="run -config /usr/local/etc/xray/config.json"
command_background="yes"
pidfile="/run/xray.pid"

export XRAY_LOCATION_ASSET="/usr/local/share/xray"

depend() {
    need net
}

start_pre() {
    checkpath --directory --mode 0755 /run
    checkpath --directory --mode 0755 /var/log/xray
}
XRAYSERVICEEOF
  chmod +x /etc/init.d/xray
  service_enable xray
}

