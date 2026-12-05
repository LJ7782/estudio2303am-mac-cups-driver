#!/bin/bash
#
# TOSHIBA e-STUDIO2303AM 驱动安装后脚本
# 由 .pkg 以 root 身份执行：重启 CUPS 加载 filter、建立队列、设为默认。
#
# 可通过环境变量 ESTUDIO_PRINTER_IP 覆盖打印机地址（默认 192.0.2.10）。
#
set -eu

QUEUE="eSTUDIO2303AM"
IP="${ESTUDIO_PRINTER_IP:-192.0.2.10}"
PPD="/Library/Printers/PPDs/Contents/Resources/eSTUDIO2303AM.ppd"
FILTER="/usr/libexec/cups/filter/rastertoestudio"

log() { echo "[eSTUDIO2303AM] $*"; }
fail() { echo "[eSTUDIO2303AM] 错误: $*" >&2; exit 1; }

[ -x "$FILTER" ] || fail "缺少 filter：$FILTER"
[ -f "$PPD" ] || fail "缺少 PPD：$PPD"

# CUPS 可能在安装期间仍在运行，重启以加载新 filter。
launchctl kickstart -k system/org.cups.cupsd >/dev/null 2>&1 || true

# 等 CUPS 就绪（最多 10 秒）。
i=0
while ! lpstat -r >/dev/null 2>&1; do
    i=$((i + 1))
    [ "$i" -le 10 ] || fail "CUPS 未就绪"
    sleep 1
done

# 幂等：若同名队列已存在，先删除再建，避免残留配置冲突。
if lpstat -p "$QUEUE" >/dev/null 2>&1; then
    log "删除同名旧队列：$QUEUE"
    lpadmin -x "$QUEUE" || true
    rm -f "/etc/cups/ppd/$QUEUE.ppd"
fi

log "建立队列：$QUEUE -> socket://$IP:9100"
lpadmin -p "$QUEUE" -E -v "socket://$IP:9100" -P "$PPD" -o printer-is-shared=false
lpadmin -d "$QUEUE"

log "完成。可用 lp -d $QUEUE <文件> 打印。"
exit 0
