#!/usr/bin/env bash

set -euo pipefail

KUBECTL=/usr/local/bin/kubectl
# namespace de las apps: el mismo que en confs/00-namespace.yaml
APPS_NS=42

# función para mensajes informativos del server
log()
{
    echo "[server] $*";
}
# función para cuando algo no termina bien: muestra el error y sale
die()
{
    echo "[server] ERROR: $*" >&2; exit 1;
}

# función para esperar, con límite, a que una orden funcione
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
[ -n "${K3S_VERSION:-}" ] || die "falta K3S_VERSION"
[ -n "${CONFS_DIR:-}" ]   || die "falta CONFS_DIR"

# interfaz de la red privada
IFACE=$(ip -o -4 addr show | awk -v ip="$NODE_IP" '$4 ~ "^"ip"/" {print $2}')
[ -n "$IFACE" ] || die "ninguna interfaz tiene la IP ${NODE_IP}"
log "red privada en ${IFACE}"

# firewall: solo los puertos que necesita un server

if systemctl is-active --quiet firewalld; then
  log "abriendo puertos"
  # 6443: kubectl desde el host para depurar
  firewall-cmd --quiet --permanent --add-port=6443/tcp
  firewall-cmd --quiet --permanent --add-port=80/tcp
  firewall-cmd --quiet --permanent --zone=trusted --add-source=10.42.0.0/16
  firewall-cmd --quiet --permanent --zone=trusted --add-source=10.43.0.0/16
  firewall-cmd --quiet --reload
else
  log "firewalld no está activo: no abro puertos"
fi

mkdir -p /etc/rancher/k3s

# configuración de K3s

cat > /etc/rancher/k3s/config.yaml <<EOF
node-ip: ${NODE_IP}
flannel-iface: ${IFACE}
tls-san:
  - ${NODE_IP}
write-kubeconfig-mode: "0640"
write-kubeconfig-group: vagrant
disable:
  - metrics-server
  - local-storage
EOF

# instalar la versión fijada en el Vagrantfile

log "instalando K3s ${K3S_VERSION}"
curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION="$K3S_VERSION" INSTALL_K3S_SKIP_START=true sh -

# arrancar sin bloquear y esperar con límite

systemctl start --no-block k3s
NODE_NAME=$(hostname | tr '[:upper:]' '[:lower:]')
log "esperando a la API"
waiting 180 "la API no responde; mira: journalctl -u k3s" "$KUBECTL" get --raw /readyz
log "esperando a que ${NODE_NAME} esté Ready"
waiting 120 "el nodo no llega a Ready; mira: journalctl -u k3s" \
  "$KUBECTL" wait --for=condition=Ready "node/${NODE_NAME}" --timeout=5s

# desplegar las apps: los YAML que subió el provisioner "file"
# apply -f recorre la carpeta en orden alfabético: 00-namespace.yaml va primero

[ -d "$CONFS_DIR" ] || die "no existe ${CONFS_DIR}: ¿ha fallado el provisioner file?"
log "aplicando ${CONFS_DIR}"
"$KUBECTL" apply -f "$CONFS_DIR"

# apply vuelve enseguida; esperar con límite a que cada Deployment tenga sus pods listos
for deploy in $("$KUBECTL" get deployments -n "$APPS_NS" -o name); do
  log "esperando a ${deploy}"
  "$KUBECTL" rollout status "$deploy" -n "$APPS_NS" --timeout=180s
done

log "listo"
