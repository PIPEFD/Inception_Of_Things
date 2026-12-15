#!/usr/bin/env bash

set -euo pipefail

log()
{
    echo "[agent] $*";
}
die()
{
    echo "[agent] ERROR: $*" >&2; exit 1;
}

waiting()
{
    local limit=$1 error=$2
    shift 2
    local start=$SECONDS
    until "$@" >/dev/null 2>&1; do
        ((SECONDS - start < limit)) || die "${error} (tras ${limit} s)"
        sleep 5
    done
}

# datos del Vagrantfile

[ -n "${NODE_IP:-}" ]     || die "falta NODE_IP"
[ -n "${SERVER_IP:-}" ]   || die "falta SERVER_IP"
[ -n "${K3S_VERSION:-}" ] || die "falta K3S_VERSION"
[ -n "${AGENT_TOKEN:-}" ] || die "falta AGENT_TOKEN"

# interfaz de la red privada
IFACE=$(ip -o -4 addr show | awk -v ip="$NODE_IP" '$4 ~ "^"ip"/" {print $2}')
[ -n "$IFACE" ] || die "ninguna interfaz tiene la IP ${NODE_IP}"
log "red privada en ${IFACE}"

# firewall: solo los puertos que necesita un agente (sin 6443)

if systemctl is-active --quiet firewalld; then
  log "abriendo puertos"
  firewall-cmd --quiet --permanent --add-port=8472/udp
  firewall-cmd --quiet --permanent --add-port=10250/tcp
  firewall-cmd --quiet --permanent --zone=trusted --add-source=10.42.0.0/16
  firewall-cmd --quiet --permanent --zone=trusted --add-source=10.43.0.0/16
  firewall-cmd --quiet --reload
else
  log "firewalld no está activo: no abro puertos"
fi

# token para unirse al server

mkdir -p /etc/rancher/k3s
printf '%s' "$AGENT_TOKEN" | install -m 600 /dev/stdin /etc/rancher/k3s/agent-token

# configuración de K3s

cat > /etc/rancher/k3s/config.yaml <<EOF
server: https://${SERVER_IP}:6443
token-file: /etc/rancher/k3s/agent-token
node-ip: ${NODE_IP}
flannel-iface: ${IFACE}
EOF

# instalar la versión fijada en el Vagrantfile, en modo agente

log "instalando K3s ${K3S_VERSION} (agente)"
curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION="$K3S_VERSION" INSTALL_K3S_EXEC=agent INSTALL_K3S_SKIP_START=true sh -

# arrancar sin bloquear y esperar con límite

systemctl start --no-block k3s-agent
log "esperando a unirse a ${SERVER_IP}"
waiting 300 "el agente no se une; mira: journalctl -u k3s-agent" systemctl is-active --quiet k3s-agent

log "listo"