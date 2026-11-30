# xray-tuned

> High-performance proxy and kernel-tuning deployment suite powered by **Xray-core (v26.10.31 stable)**.
> Features **XHTTP + Cloudflare CDN + Reality + Hysteria2** with native BBRv3, TCP Fast Open, 64MB buffer safety, and automated multi-platform subscription distribution.

**Languages:** [简体中文](./README.md) · **English** · [فارسی](./README.fa.md)

---

## ⚡ Quick Start

### 1. Xray-Tuned Automated Silent Deployment (Recommended)
```bash
bash <(curl -fsSL https://github.com/shjzzzz/xray-tuned/releases/latest/download/install.sh) \
  AUTO=1 \
  REALITY_DOMAIN="reality.yourdomain.com" \
  CDN_DOMAIN="cdn.yourdomain.com" \
  NODE_TAG="US-Node"
```

> **Reinstalling over an existing node is safe**: when `/etc/xhttp-cdn/node.env` exists the installer reuses its UUIDs, Reality key pair, short id, XHTTP path, per-protocol ports and passwords and `FEATURE_*` switches, so existing subscriptions keep working (`VPS_IP` is re-detected every time; a hostname stored as `VPS_IP_URI` is kept too). Precedence: explicit command-line / environment values > `node.env` > random generation. Pass `FRESH_INSTALL=1` to generate a completely new node.

### 2. sbbox-tuned Automated Deployment
```bash
bash <(curl -Ls https://raw.githubusercontent.com/shjzzzz/sbbox-tuned/main/sbbox.sh) hyp=1 anyp=1 nvp=1 tup=1 alns=1 sub=1 sbrel=pre ym=reality.yourdomain.com
```

### 3. Interactive Installation
```bash
bash <(curl -fsSL https://github.com/shjzzzz/xray-tuned/releases/latest/download/install.sh)
```
> **Prerequisites**: 2 subdomains pointing to your VPS IP (Direct domain: DNS-only grey cloud; CDN domain: Proxied orange cloud).

---

## 📡 Default Node Matrix (6 nodes)

The default install command (no `FEATURE_*` switches) generates exactly these 6 nodes:

| # | Node Name | Protocol & Transport | Port / Mode | Obfuscation / Cipher | Recommended Use Case |
| :---: | :--- | :--- | :--- | :--- | :--- |
| **1** | `VLESS-Reality-XHTTP-Direct` | VLESS + REALITY (RAW) | 443 fallback to 8001 | XHTTP + vlessenc local fallback | Reality camouflage on the standard port with protocol routing |
| **2** | `VLESS-TLS+PQ+XHTTP+CDN` | VLESS + XHTTP (H2) | 443 (Cloudflare CDN) | ML-KEM-768 + TLS 1.3 | Fully CDN-fronted, hides the origin IP; stable fallback when direct routes are blocked |
| **3** | `VLESS-XHTTP-CDN-H3` | VLESS + XHTTP (H3) | 443 / UDP (Cloudflare CDN) | QUIC (H3) / 64MB window | Packet-loss resistant CDN acceleration; first choice in the Mihomo H3-first group |
| **4** | `VLESS-XHTTP-Direct-H3` | VLESS + XHTTP (H3) | 8443 / UDP (Direct) | Native QUIC (H3) / 64MB window | Direct low-latency cross-ocean high throughput |
| **5** | `Hysteria2-H3-Direct` | Hysteria2 | UDP Dynamic Port | BBRv3 / Standard HTTP/3 | Gigabit line-rate throughput & fast recovery from packet loss |
| **6** | `Hysteria2-Salamander-Direct` | Hysteria2 | UDP Dynamic Port | Salamander Obfs + BBR + 64MB window | Extreme ISP UDP throttling & active-probing evasion |

> [!NOTE]
> - **Optional nodes** (off by default): `VLESS-REALITY+PQ+Vision` (`xh pq reality on`), `VLESS-Reality-Up-CDN-Down` (`xh split reality-up on`), `VLESS-CDN-Up-Reality-Down`, `VLESS-XHTTP-Direct-H2` (8445 TCP, `xh h2direct on`), `VLESS-Reality-Vision-Direct` (`xh reality vision on`), CDN H2 node (`xh cdnh2 on`). `VLESS-XHTTP-CDN-H3` is on by default (requires HTTP/3 enabled in Cloudflare).
> - **H3-first group**: the Mihomo subscription defaults to an `H3 优先` fallback group — HTTP/3 (QUIC) nodes first, falling back to HTTP/2 (TCP) nodes only when all H3 nodes fail.
> - **Hysteria2 nodes** use dynamic high UDP ports and declare 64MB stream / 128MB connection receive windows to eliminate BDP bottlenecks.
> - **Turn any node on or off later** with `xh pq|reality|split|hy2|h3direct|h2direct|cdnh2|cdnh3`.

---: | :--- | :--- | :--- | :--- | :--- |
| **1** | `VLESS-TLS+PQ+XHTTP+CDN` | VLESS + XHTTP (H2) | 443 (Cloudflare CDN) | ML-KEM-768 Post-Quantum + TLS 1.3 | **Daily Driver**: Universal CDN acceleration, quantum-resistant forward secrecy |
| **2** | `VLESS-TLS+PQ+Vision+XHTTP+CDN` | VLESS + XHTTP (H2) | 443 (Cloudflare CDN) | ML-KEM-768 + Vision dynamic flow | Eliminates TLS-in-TLS fingerprinting, QoS-evasive |
| **3** | `VLESS-REALITY+PQ+Vision（自域名）` | VLESS + REALITY (RAW) | 8447 / TCP (Direct) | ML-KEM-768 + Vision (0.05ms local gateway) | **High-Speed Direct**: Linux kernel `splice()` zero-copy, line-rate Gigabit throughput |
| **4** | `VLESS-XHTTP-CDN-H2` | VLESS + XHTTP (H2) | 443 (Cloudflare CDN) | TLS 1.3 / xpadding / 16 Concurrency | Standard CDN fallback, compatible with legacy Xray clients |
| **5** | `VLESS-XHTTP-CDN-H3` | VLESS + XHTTP (H3) | 443 (Cloudflare CDN) | QUIC (H3) 0-RTT / 64MB window | Packet-loss resistant CDN acceleration on unstable mobile networks |
| **6** | `VLESS-XHTTP-Direct-H3` | VLESS + XHTTP (H3) | 8443 / UDP (Direct) | Native QUIC (H3) / 64MB window | Direct low-latency cross-ocean high throughput |
| **7** | `Hysteria2-H3-Direct` | Hysteria2 | UDP Dynamic Port (e.g., 19142) | BBRv3 / Standard HTTP/3 | Gigabit line-rate throughput & instant recovery from packet loss |
| **8** | `Hysteria2-Salamander-Direct` | Hysteria2 | UDP Dynamic Port (e.g., 38969) | Salamander Obfs + BBR + 64MB window | Extreme ISP UDP throttling & active-probing evasion |
| **9** | `VLESS-Reality-Vision-Direct` | VLESS + REALITY (RAW) | 443 / TCP (Direct) | xtls-rprx-vision zero-copy | Standard port 443 direct connection enjoying highest carrier QoS |
| **10** | `VLESS-Reality-XHTTP-Direct` | VLESS + REALITY (RAW) | 443 fallback to 8001 | XHTTP + vlessenc local fallback | Dual-layer fallback combining Reality camouflage with protocol routing |

> [!NOTE]
> - **Top 3 PQ Core Nodes** (1-3) implement NIST-standard Post-Quantum key exchange (ML-KEM-768) for quantum-resistant forward secrecy.
> - **Hysteria2 Nodes** (7-8) operate over dynamic high UDP ports and declare 64MB stream / 128MB connection receive windows to eliminate BDP bottlenecks.
> - **Optional Direct Node**: `VLESS-XHTTP-Direct-H2` (8445 TCP Direct) can be toggled on-demand via `xh h2direct on`.

---

## 🛠️ Management CLI (`xh`)

Run `xh` without arguments for an interactive dashboard, or use CLI commands:

```bash
xh status             # View services, listening ports, and kernel flow parameters
xh info               # Display node parameters and raw client URIs
xh sub                # Output subscription URLs and terminal QR code
xh reality            # Inspect and toggle Reality Vision / XHTTP nodes
xh restart            # Gracefully restart Xray and Nginx services
xh log xray           # Follow live Xray connection logs
xh tuning on|off      # Enable / rollback system-level tuning (BBRv3 / Buffers / TFO)
xh update             # Update Xray-core (stable channel with automated rollback)
xh update pre         # Update to the Xray pre-release; `xh autoupdate stable|pre` sets the default channel
xh nginx channel stable  # Nginx channel: stable branch / mainline (default); `xh nginx update` follows it
xh selfupdate         # Update the xh manager script itself (replaces one file, SHA256-verified, old copy kept)
xh selfupdate pre     # Update to the rolling main preview build; `xh selfupdate channel stable|pre` sets the default
xh upgrade            # Upgrade centre: versions of Xray / Nginx / acme.sh / cloudflared / Node.js / cf; `xh upgrade node|cf|all` updates one or everything
xh cert show|dnscf    # View cert status or switch to Cloudflare DNS-01 auto-renewal
xh argo status|update # Cloudflare Argo Tunnel (cloudflared) status and 1-click kernel update
xh warp status|update # Cloudflare WARP outbound status and dynamic credential rotation
```

---

## 🔐 Subscription Service (HTTPS)

The subscriptions printed by `xh sub` are served by the Nginx deployed at install time over **HTTPS (443)** with the same ACME certificate as the nodes. No extra subscription daemon or port is needed:

```text
https://<cert-domain>/sub/<token>/v2rayn.txt         # v2rayN / generic Base64
https://<cert-domain>/sub/<token>/v2rayn-tun.txt     # v2rayN TUN profile
https://<cert-domain>/sub/<token>/shadowrocket.txt   # Shadowrocket
https://<cert-domain>/sub/<token>/mihomo-full.yaml   # Mihomo full rules
https://<cert-domain>/sub/<token>/mihomo-nodes.yaml  # Mihomo nodes only
```

* **Token path**: `<token>` is random; a wrong or missing token returns 404, and plain HTTP (80) is redirected to HTTPS with a 301.
* **Renewals**: after acme.sh renews, Nginx and Xray are restarted automatically, so the subscription certificate stays current.
* **Private key permissions**: `/etc/ssl/private/private.key` is readable only by `root:xray` (640) instead of by everyone.
* **QR codes**: the installer prints terminal QR codes for V2RayN, V2RayN TUN, Shadowrocket and Mihomo full/nodes subscriptions and saves them as `~/subscription-*.png`.

---

## 🔒 Cloudflare SSL/TLS Certificate Management

This project provides an automated, production-grade certificate management pipeline with two best-practice options:

### Method A: Cloudflare DNS-01 API Token Auto-Issuance (Recommended)
Requests Let's Encrypt certificates via Cloudflare DNS challenge, **completely bypassing port 80 ISP blocks and public firewalls**, with automatic renewal:
1. Log in to [Cloudflare Dashboard](https://dash.cloudflare.com/) -> **My Profile** -> **API Tokens** -> **Create Token**;
2. Choose **Edit zone DNS** template, include your zone under "Zone Resources", and create the token;
3. Execute the one-click command on your VPS:
   ```bash
   CF_Token="your_cloudflare_api_token" xh cert dnscf
   ```
4. The script automatically invokes `acme.sh` for DNS-01 validation, issues authoritative certs, configures Nginx, and sets up automated monthly renewal.

### Method B: Cloudflare Origin CA Certificate (15-Year Validity)
If your direct or CDN domains are proxied through Cloudflare, the official Origin CA certificate is recommended:
1. Cloudflare Dashboard -> Select domain -> **SSL/TLS** -> **Origin Server** -> **Create Certificate**;
2. Select 15-year validity, generate and copy the **Origin Certificate** and **Private Key**;
3. Save the certificate to `/etc/nginx/certs/fullchain.cer` and private key to `/etc/nginx/certs/cert.key`;
4. Run `xh restart` to reload Nginx; set Cloudflare SSL/TLS encryption mode to **Full (Strict)** for end-to-end encryption.

### Check Certificate Status
Inspect your current certificate status anytime:
```bash
xh cert show
```

---

## ☁️ Cloudflare WARP & Argo Tunnel Management

Native integration with official Cloudflare outbound and tunneling infrastructure:

* **Cloudflare Argo Tunnel (`cloudflared`)**:
  - `xh argo status`: Check installed `cloudflared` kernel version and systemd status;
  - `xh argo update`: One-click update to the latest official release (built-in latest **`2026.10.3`**, supporting AMD64 & ARM64);
  - `xh argo on <token>`: Configure Zero Trust Tunnel Token and enable auto-start systemd service;
  - `xh argo off`: Stop and disable Argo Tunnel.
* **Cloudflare WARP Outbound & Streaming Unlock**:
  - `xh warp status`: Check WireGuard credentials and assigned Cloudflare IPv6 outbound;
  - `xh warp update`: Fetch/rotate fresh official WireGuard credentials to unlock OpenAI/ChatGPT/Claude/Netflix streaming and AI services.

---

## 🛡️ Security Audit & Hardening Highlights

On 2026-10-22, a full-repository security audit was executed via `security-audit` skill (11 vulnerabilities across high and medium severity resolved and verified):

1. **Injection Immunization**:
   - `src/04-input.sh`: Strict hostname/port regex in `normalize_proxy_origin`, eliminating Nginx config CRLF and semicolon injection;
   - `src/11-client-config.sh`: `apply_node_names` converted from Perl `/e` evaluation to safe environment variable passing, preventing arbitrary code execution during client rendering;
   - `src/05-base-env.sh`: Strict regex on `ip.sb` external responses to prevent Python code injection under network tampering;
   - `src/13-manage-cli.sh`: Safe atomic temporary file and `%q` shell quoting replace unescaped `sed -i` in `update_node_env`.
2. **Credential Protection & Boundary Isolation**:
   - Installer prevents unauthorized downgrading of `USER_HOME` to normal users (UID 1000), protecting node private keys and Google Drive OAuth tokens;
   - Client configs enforced with `chmod 600` permissions.
3. **Protocol & Rate-Limiting Defenses**:
   - Nginx fallback layer validates `CF-Ray` edge headers and valid IP regex to block spoofed `CF-Connecting-IP` bypassing `/sub/` rate limits;
   - Dynamic Xray decryption parameter wired to strict post-quantum cipher suites.
4. **Supply Chain & Distribution Integrity**:
   - Initial Nginx source compilation runs in isolated `mktemp -d` sandbox with official PGP signature verification (`nginx_verify_pgp`);
   - Benchmark test suite binds SOCKS5 strictly to `127.0.0.1`, closing open public proxy risks;
   - TCP Brutal installer strips unverified pipe-to-bash and verifies Release SHA256 tarball checksum.

---

## 🚀 Performance Highlights

1. **Kernel Flow Control**: System-wide **BBRv3 + FQ**, TCP socket buffer locked at **64MB**, TSQ queue limited to **4MB** to eliminate Bufferbloat.
2. **TCP Fast Open (TFO)**: Enabled on all inbounds to eliminate 1 RTT during handshakes.
3. **XUDP Multi-Packet Packing**: Links include `&packetEncoding=xudp` for instantaneous DNS and UDP streaming without head-of-line blocking.
4. **XTLS Vision Zero-Copy**: Directly uses Linux kernel `splice()`. **Ensure client-side Mux is OFF** to preserve line-rate throughput.
5. **Subscription Out-of-the-Box**: Compatible with v2rayN, Mihomo, Shadowrocket, and Sing-box.
