#!/bin/sh
set -eu


RAW=$(printf '%s' "${CLIENT_ID:-}" | sed 's/[[:space:]-]//g' | tr 'A-F' 'a-f')
case "$RAW" in
  ????????????????????????????????) ;;
  *) echo "CLIENT_ID must be a UUID or 32 hexadecimal characters" >&2; exit 1 ;;
esac
case "$RAW" in
  *[!0-9a-f]*) echo "CLIENT_ID must be a UUID or 32 hexadecimal characters" >&2; exit 1 ;;
esac
ID=$(printf '%s' "$RAW" | sed -E 's/^(.{8})(.{4})(.{4})(.{4})(.{12})$/\1-\2-\3-\4-\5/')
# XHTTP transport (replaces WebSocket). The path is taken from WS_PATH,
# e.g. /xhttp, so no new variable is needed.
WS="/${WS_PATH#/}"
HOST="${PUBLIC_HOST:-localhost}"

cat > /tmp/config.json <<EOF
{
  "log": { "loglevel": "warning" },
  "inbounds": [
    {
      "listen": "::",
      "port": 8080,
      "protocol": "vless",
      "settings": { "clients": [{ "id": "$ID" }], "decryption": "none" },
      "streamSettings": { "network": "xhttp", "xhttpSettings": { "path": "$WS" } },
      "sniffing": { "enabled": true, "destOverride": ["http", "tls", "quic"], "routeOnly": true }
    }
  ],
  "outbounds": [
    { "protocol": "freedom", "tag": "direct" },
    { "protocol": "blackhole", "tag": "block" }
  ],
  "routing": {
    "rules": [
      { "type": "field", "protocol": ["bittorrent"], "outboundTag": "block" },
      { "type": "field", "ip": ["geoip:private"], "outboundTag": "block" }
    ]
  }
}
EOF

# Xray validates the config before starting, then the log echoes the link.
/opt/xray/xray -test -confdir /tmp/config.json
ENCODED_PATH=$(printf '%s' "$WS" | sed 's|/|%2F|g')
echo "VLESS client link: vless://$ID@$HOST:443?encryption=none&security=tls&sni=$HOST&type=xhttp&host=$HOST&path=$ENCODED_PATH#Cloady"
echo "Xray listening on :8080 (VLESS+XHTTP, path $WS)"

exec /opt/xray/xray run -c /tmp/config.json
