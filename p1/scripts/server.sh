#!/bin/bash
set -euo pipefail
# p1: instala K3s en modo server con la IP privada y espera a que funcione.
KUBECTL=/usr/local/bin/kubectl

log() { echo "[server] $*";}
die() { echo "[server] ERROR: $*" >&2; exit 1; }

waiting() {
    local limit=$1 msg=$2
    shift 2
    local start=$SECONDS
    until "$@" >/dev/null 2>&1; do
        ((SECONDS - start < limit)) || die "$msg (tras ${limit}s)"
        sleep 5
    done
}
: "${NODE_IP:?falta NODE_IP}"
: "${K3S_VERSION:?falta K3S_VERSION}"
: "${AGENT_TOKEN:?falta AGENT_TOKEN}"

IFACE=$(ip -o -4 addr show | awk -v ip="$NODE_IP" '$4 ~ "^"ip"/" {print $2}')
[ -n "$IFACE" ] || die "ninguna interfaz tiene la IP ${NODE_IP}"
log "red privada en $IFACE"

mkdir -p /etc/rancher/k3s
printf '%s' "$AGENT_TOKEN" | install -m 600 /dev/stdin /etc/rancher/k3s/agent-token

cat > /etc/rancher/k3s/config.yaml <<EOF
node-ip: ${NODE_IP}
flannel-iface: ${IFACE}
agent-token-file: /etc/rancher/k3s/agent-token
write-kubeconfig-mode: "0640"
write-kubeconfig-group: vagrant
disable:
  - traefik
  - servicelb
  - metrics-server
  - local-storage
EOF

if [ ! -x /usr/local/bin/k3s ]; then
    log "instalando K3s ${K3S_VERSION}"
    curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION="$K3S_VERSION" INSTALL_K3S_SKIP_START=true sh -
fi
systemctl start --no-block k3s

NODE_NAME=$(hostname | tr '[:upper:]' '[:lower:]')
log "esperando a la API"
waiting 180 "la API no responde; mira: journalctl -u k3s" "$KUBECTL" get --raw /readyz
log "esperando a que ${NODE_NAME} esté Ready"
waiting 120 "el nodo no llega a Ready; mira: journalctl -u k3s" \
    "$KUBECTL" wait --for=condition=Ready "node/${NODE_NAME}" --timeout=5s
log "listo"