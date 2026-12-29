#!/bin/bash
# p1: instala K3s en modo agente y lo une al server por la red privada.
set -euo pipefail

log() { echo "[agent] $*"; }
die() { echo "[agent] ERROR: $*" >&2; exit 1; }

waiting() {
    local limit=$1 msg=$2
    shift 2
    local start=$SECONDS
    until "$@" >/dev/null 2>&1; do
        (( SECONDS - start < limit )) || die "$msg (tras ${limit}s)"
        sleep 5
    done
}

: "${NODE_IP:?falta NODE_IP}"
: "${SERVER_IP:?falta SERVER_IP}"        # ← solo el agente
: "${K3S_VERSION:?falta K3S_VERSION}"
: "${AGENT_TOKEN:?falta AGENT_TOKEN}"

IFACE=$(ip -o -4 addr show | awk -v ip="$NODE_IP" '$4 ~ "^"ip"/" {print $2}')
[ -n "$IFACE" ] || die "ninguna interfaz tiene la IP ${NODE_IP}"
log "red privada en $IFACE"

mkdir -p /etc/rancher/k3s
printf '%s' "$AGENT_TOKEN" | install -m 600 /dev/stdin /etc/rancher/k3s/agent-token

cat > /etc/rancher/k3s/config.yaml <<EOF
server: https://${SERVER_IP}:6443
token-file: /etc/rancher/k3s/agent-token
node-ip: ${NODE_IP}
flannel-iface: ${IFACE}
EOF

if [ ! -x /usr/local/bin/k3s ]; then
    log "instalando K3s ${K3S_VERSION} (agente)"
    curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION="$K3S_VERSION" INSTALL_K3S_EXEC=agent INSTALL_K3S_SKIP_START=true sh -
fi
systemctl start --no-block k3s-agent       # ← k3s-agent, no k3s

log "esperando a unirse a ${SERVER_IP}"
waiting 120 "el agente no arranca; mira: journalctl -u k3s-agent" systemctl is-active --quiet k3s-agent
log "listo"