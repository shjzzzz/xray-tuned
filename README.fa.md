# xray-tuned

> بسته استقرار و بهینه‌سازی پروکسی با کارایی بالا مبتنی بر **Xray-core (v26.12.22 stable)**.
> پشتیبانی پیش‌فرض از **XHTTP + Cloudflare CDN + Reality + Hysteria2** همراه با BBRv3، شتاب TCP Fast Open، بافر ایمن ۶۴ مگابایتی و توزیع خودکار اشتراک.

**زبان‌ها:** [简体中文](./README.md) · [English](./README.en.md) · **فارسی**

---

## ⚡ استقرار سریع
 
### ۱. استقرار خودکار و بی‌صدا Xray-Tuned (پیشنهادی)
```bash
bash <(curl -fsSL https://github.com/shjzzzz/xray-tuned/releases/latest/download/install.sh) \
  AUTO=1 \
  REALITY_DOMAIN="reality.yourdomain.com" \
  CDN_DOMAIN="cdn.yourdomain.com" \
  NODE_TAG="US-Node"
```

### ۲. استقرار خودکار sbbox-tuned
```bash
bash <(curl -Ls https://raw.githubusercontent.com/shjzzzz/sbbox-tuned/main/sbbox.sh) alns=1 ym=reality.yourdomain.com
```

### ۳. استقرار تعاملی
```bash
bash <(curl -fsSL https://github.com/shjzzzz/xray-tuned/releases/latest/download/install.sh)
```

---

## 📡 ماتریس نودهای پیش‌فرض (۶ نود)

دستور نصب پیش‌فرض (بدون هیچ `FEATURE_*`) دقیقاً همین ۶ نود را می‌سازد:

| ردیف | نام نود | پروتکل و انتقال | پورت / حالت | مبهم‌سازی / ویژگی | کاربرد پیشنهادی |
| :---: | :--- | :--- | :--- | :--- | :--- |
| **۱** | `VLESS-REALITY+PQ+Vision` | VLESS + REALITY (TCP) | 443 مستقیم | Vision + TFO + ML-KEM-768 + `maxTimeDiff=60s` | کمترین نوسان تأخیر برای اتصالات طولانی و استریم |
| **۲** | `VLESS-Reality-XHTTP-Direct` | VLESS + REALITY (RAW) | 443 و بازگشت UDS | XHTTP + `stream-up` + TFO | استتار Reality روی پورت استاندارد همراه با مسیریابی پروتکل |
| **۳** | `VLESS-Reality-Up-CDN-Down` | XHTTP تفکیک رفت/برگشت | آپلینک 443 / دانلینک CDN | `stream-up` + ۱۶ اتصال دانلود CDN | شتاب دانلود در ساعات اوج مصرف |
| **۴** | `VLESS-TLS+PQ+XHTTP+CDN` | VLESS + XHTTP (H2) | 443 (Cloudflare CDN) | ML-KEM-768 + TLS 1.3 + `stream-up` + ۱۶ اتصال | کاملاً از طریق CDN، پنهان‌سازی IP سرور؛ جایگزین پایدار هنگام مسدود شدن اتصال مستقیم |
| **۵** | `VLESS-XHTTP-Direct-H3` | VLESS + XHTTP (H3) | 8443 / UDP (مستقیم) | QUIC (H3) بومی / BBR / پنجره ۶۴ مگابایت | توان عملیاتی بالا و تأخیر کم در مسیرهای فرااقیانوسی |
| **۶** | `Hysteria2-H3-Direct` | Hysteria2 | پورت تصادفی UDP | BBR خالص / HTTP/3 استاندارد | سرعت گیگابیتی و بازیابی سریع از افت بسته |

> [!NOTE]
> - نودهای اختیاری (به‌صورت پیش‌فرض خاموش): `Hysteria2-Salamander-Direct` (`xh hy2 obfs on`)، `VLESS-XHTTP-CDN-H3` (`xh cdnh3 on`)، `VLESS-CDN-Up-Reality-Down`، `VLESS-XHTTP-Direct-H2` (پورت 8445 TCP، دستور `xh h2direct on`)، `VLESS-Reality-Vision-Direct` (`xh reality vision on`) و `VLESS-XHTTP-CDN-H2` (`xh cdnh2 on`).
> - نودهای هستریا با بافر ۶۴ مگابایت جریان و ۱۲۸ مگابایت اتصال بهینه‌سازی شده‌اند.
> - هر نود را بعداً با `xh pq|reality|split|hy2|h3direct|h2direct|cdnh2|cdnh3` روشن یا خاموش کنید.

---

## 🛠️ دستور مدیریتی `xh`

```bash
xh status             # بررسی وضعیت سرویس‌ها، پورت‌ها و پارامترهای BBR
xh info               # مشاهدهٔ مشخصات نودها و لینک‌های اتصال
xh sub                # نمایش آدرس‌های سابسکریپشن و کد QR
xh reality            # مدیریت و روشن/خاموش کردن نودهای Reality
xh restart            # راه‌اندازی مجدد سرویس‌های Xray و Nginx
xh log xray           # بررسی لاگ زندهٔ اتصالات
xh tuning on|off      # فعال‌سازی یا لغو بهینه‌سازی سیستمی BBRv3
xh update             # به‌روزرسانی هستهٔ Xray (نسخهٔ رسمی و پایدار)
xh cert show|dnscf    # بررسی گواهی SSL یا تنظیم تمدید خودکار Cloudflare DNS-01
xh argo status|update # وضعیت تونل Cloudflare Argo و به‌روزرسانی هسته cloudflared
xh warp status|update # وضعیت خروجی Cloudflare WARP و دریافت مجدد کلید WireGuard
```

---

## 🔒 مدیریت گواهی SSL/TLS با Cloudflare

این پروژه امکان صدور خودکار و بهینهٔ گواهی SSL را با دو روش استاندارد فراهم می‌کند:

### روش ۱: صدور خودکار با Cloudflare DNS-01 API Token (پیشنهادی)
با استفاده از چالش DNS کلودفلر، **بدون نیاز به باز بودن پورت ۸۰ یا رفع فیلتر شبکه**، گواهی معتبر Let's Encrypt صادر و ماهانه به‌طور خودکار تمدید می‌شود:
```bash
CF_Token="کد_توکن_کلودفلر" xh cert dnscf
```

### روش ۲: گواهی Cloudflare Origin CA (اعتبار ۱۵ ساله)
در صورتی که دامنهٔ شما از پروکسی کلودفلر (ابر روشن) عبور می‌کند، می‌توانید از Origin CA استفاده کنید:
۱. از داشبورد کلودفلر به بخش **SSL/TLS -> Origin Server** رفته و یک گواهی ۱۵ ساله ایجاد کنید؛
۲. گواهی را در `/etc/nginx/certs/fullchain.cer` و کلید خصوصی را در `/etc/nginx/certs/cert.key` ذخیره کنید؛
۳. با دستور `xh restart` سرویس را ریلود کرده و حالت رمزنگاری را روی **Full (Strict)** قرار دهید.

---

## ☁️ مدیریت تونل Cloudflare Argo و WARP

- **تونل Cloudflare Argo (`cloudflared`)**:
  - `xh argo status`: بررسی نسخه هسته `cloudflared` و وضعیت اجرای سرویس؛
  - `xh argo update`: دانلود و به‌روزرسانی آخرین نسخه رسمی `cloudflared` (نسخه **`2026.10.3`**)؛
  - `xh argo on <token>`: تنظیم توکن تونل Zero Trust و راه‌اندازی خودکار سرویس؛
  - `xh argo off`: غیرفعال‌سازی و توقف سرویس تونل.
- **خروجی Cloudflare WARP**:
  - `xh warp status`: بررسی وضعیت IPv6 و گواهی WireGuard خروجی؛
  - `xh warp update`: تولید یا تمدید کلیدهای رسمی WireGuard جهت رفع تحریم و بازگشایی سرویس‌های OpenAI، ChatGPT، Claude و Netflix.
