# agent.sh

Es el script que utilizamos en cbustamaSW para unir el nodo agente al servidor. Es muy parecido a `server.sh`: si se entiende el server, se entiende el agente. Aquí solo explico lo que cambia; el resto está explicado en el documento de `server.sh`.

### Qué cambia respecto a [server.sh](http://server.sh)

| Bloque | [server.sh](http://server.sh) | [agent.sh](http://agent.sh) |
|--------|-----------|----------|
| Mensajes | `[server]` | `[agent]` |
| Datos  | `NODE_IP`, `K3S_VERSION`, `AGENT_TOKEN` | Lo mismo y además `SERVER_IP` |
| Firewall | 6443, 8472, 10250 | 8472, 10250 (sin 6443) |
| Token  | `agent-token-file`: el server **acepta** ese token | `token-file`: el agente **presenta** ese token |
| config.yaml | `tls-san`, kubeconfig, `disable` | `server: https://SERVER_IP:6443` |
| Instalación | modo server (el de por defecto) | `INSTALL_K3S_EXEC=agent` |
| Servicio | `k3s`     | `k3s-agent` |
| Espera | API `/readyz` y nodo Ready, con kubectl | `systemctl is-active`, sin kubectl |

### Puertos: quién llama a quién

```mermaid
graph LR
    SW["cbustamaSW<br/>192.168.56.111<br/>agente"]
    S["cbustamaS<br/>192.168.56.110<br/>server"]

    SW -->|"6443/tcp: k3s-agent llama a la API"| S
    S -->|"10250/tcp: la API llama al kubelet"| SW
    SW <-->|"8472/udp: flannel, en los dos sentidos"| S

    classDef agente fill:#f1f3f4,stroke:#5f6368,color:#202124;
    classDef server fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    class SW agente;
    class S server;
```

La flecha apunta a la máquina que recibe la conexión, y quien recibe es quien abre ese puerto en su firewall. SW recibe el 10250 y el 8472, pero no el 6443: el agente llama al server, no al revés. S también abre el 10250 porque el server lleva su propio kubelet.

### El script

```bash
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
```

### Las líneas nuevas

* `server: https://${SERVER_IP}:6443` — A qué server tiene que unirse.
* `token-file: /etc/rancher/k3s/agent-token` — Es el mismo archivo, con el mismo contenido, que en S. Lo he llamado igual en las dos máquinas para que se vea que es un solo token.
* `INSTALL_K3S_EXEC=agent` — Hace que el instalador cree el servicio `k3s-agent` en vez de `k3s`. Sin esta variable, SW se instalaría como un segundo server.
* **¿Por qué no usa** `**kubectl wait**`**?** El agente no tiene kubeconfig, y así debe ser: un worker no necesita credenciales de administrador. Por eso esperamos a systemd:
  * El servicio es `Type=notify`: systemd solo lo marca `active` cuando el agente avisa de que está listo.
  * El agente solo avisa cuando ya ha conseguido sus certificados del server usando el token.
  * Mientras tanto se queda en `activating`. Es lo que vi en el sandbox con `failed to get CA certs`.
* **¿Por qué 300 s?** Las dos VMs arrancan a la vez, así que SW puede estar listo antes que el server. El agente reintenta solo hasta que el server responde. 300 = 180 + 120, lo máximo que esperan los `waiting` del server.
* `**active**` **no significa Ready.** La comprobación final se hace desde S con `kubectl get nodes -o wide`, en la primera ejecución.