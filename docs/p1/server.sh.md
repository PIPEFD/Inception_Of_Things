# server.sh

Es el script que utilizamos en la maquina virtual cbustamaS para configurar el nodo servidor y dejarlo preparado para que se conecten los agentes. K3s trae componentes instalados por defecto (<https://docs.k3s.io/installation/packaged-components>) y he desactivado los que no necesitaba, para utilizar los recursos mínimos y también porque es menos que mantener. 

Qué hace cada componente y por qué p1 no lo necesita

| Componente | Qué hace | ¿p1? | ¿p2? |
|------------|----------|------|------|
| **traefik** | Controlador de Ingress: reparte el tráfico HTTP según el `Host`. | No: no hay aplicaciones | Sí: **imprescindible** |
| **servicelb** | Publica los Services de tipo LoadBalancer en los puertos del nodo. | No   | Sí: es lo que abre el puerto 80 para Traefik |
| **metrics-server** | Métricas de CPU y RAM (`kubectl top`, autoescalado). | No   | No: opcional |
| **local-storage** | Crea volúmenes persistentes en el disco del nodo. | No: no hay datos que guardar | No, salvo que las apps lo usen |
| **coredns** | El DNS del clúster: los pods encuentran los Services por nombre. | Sí: **imprescindible** | Sí: **imprescindible** |

```bash
#!/usr/bin/env bash

set -euo pipefail

KUBECTL=/usr/local/bin/kubectl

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
[ -n "${AGENT_TOKEN:-}" ] || die "falta AGENT_TOKEN"

# interfaz de la red privada
IFACE=$(ip -o -4 addr show | awk -v ip="$NODE_IP" '$4 ~ "^"ip"/" {print $2}')
[ -n "$IFACE" ] || die "ninguna interfaz tiene la IP ${NODE_IP}"
log "red privada en ${IFACE}"

# firewall: solo los puertos que necesita un server

if systemctl is-active --quiet firewalld; then
  log "abriendo puertos"
  firewall-cmd --quiet --permanent --add-port=6443/tcp
  firewall-cmd --quiet --permanent --add-port=8472/udp
  firewall-cmd --quiet --permanent --add-port=10250/tcp
  firewall-cmd --quiet --permanent --zone=trusted --add-source=10.42.0.0/16
  firewall-cmd --quiet --permanent --zone=trusted --add-source=10.43.0.0/16
  firewall-cmd --quiet --reload
else
  log "firewalld no está activo: no abro puertos"
fi

# token del agente

mkdir -p /etc/rancher/k3s
printf '%s' "$AGENT_TOKEN" | install -m 600 /dev/stdin /etc/rancher/k3s/agent-token

# configuración de K3s

cat > /etc/rancher/k3s/config.yaml <<EOF
node-ip: ${NODE_IP}
flannel-iface: ${IFACE}
tls-san:
  - ${NODE_IP}
agent-token-file: /etc/rancher/k3s/agent-token
write-kubeconfig-mode: "0640"
write-kubeconfig-group: vagrant
disable:
  - traefik
  - servicelb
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

log "listo"
```

```bash
#!/usr/bin/env bash
```

Indica que el archivo lo ejecuta bash.

```bash
set -euo pipefail
```

Activa el modo estricto: `-e` detiene el script si un comando falla, `-u` da error si se usan variables no definidas, y `-o pipefail` hace que una tubería (`|`) falle si falla cualquiera de sus comandos.

```bash
KUBECTL=/usr/local/bin/kubectl
```

Guarda la ruta absoluta del binario kubectl en una variable. El aprovisionamiento corre con sudo, y en Rocky el `secure_path` de sudo no incluye `/usr/local/bin/`, así que nos daría error. Para eso especificamos la ruta.

```bash
log()
{
    echo "[server] $*";
}
```

Función para mensajes informativos. `echo "[server] $*"` imprime `[server]` seguido de todos los argumentos pasados a la función (`$*`).

```bash
die()
{
    echo "[server] ERROR: $*" >&2; exit 1;
}
```

Función para mensajes de errores graves. `echo "[server] ERROR: $*" >&2` imprime el mensaje de error en la salida de error estándar (`>&2`), y `exit 1` termina el script con código 1 (error).

```bash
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
```

```mermaid
graph LR
    subgraph LLAMADA["Argumentos recibidos"]
        P1["$1: 180"]
        P2["$2: mensaje de error"]
        P3["$3 en adelante: orden a repetir"]
    end

    subgraph FUNCION["Dentro de waiting"]
        V1["limit"]
        V2["error"]
        V3["$@"]
    end

    P1 -->|"local limit=$1"| V1
    P2 -->|"local error=$2"| V2
    P3 -->|"shift 2"| V3

    classDef arg fill:#f1f3f4,stroke:#5f6368,color:#202124;
    classDef var fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    class P1,P2,P3 arg;
    class V1,V2,V3 var;
```

| Pieza | Qué hace |
|-------|----------|
| `local limit=$1 error=$2` | Las variables solo existen dentro de la función. Se crean dos variables, `limit` y `error`, que guardan el primer y el segundo argumento. |
| `shift 2` | Descarta los dos primeros argumentos. Lo que queda en `"$@"` es la orden. |
| `SECONDS - start < limit` | `SECONDS` es una variable de bash que cuenta los segundos desde que empezó el script. Restando `start` sabes cuánto llevas esperando. |
| `until orden; do … done` | Repite hasta que la orden funcione. |
| `(( … )) \|\| die` | Si ya se pasó del límite, muere con el mensaje. Se utiliza una espera con límite para que no espere para siempre: el servicio de K3s espera sin límite (`TimeoutStartSec=0`). |

```mermaid
graph TD
    A(["Inicio"]) --> B["start = SECONDS"]
    B --> C{"¿La orden tiene éxito?"}
    C -->|"Sí"| OK(["Fin: el script continúa"])
    C -->|"No"| D{"¿SECONDS - start menor que limit?"}
    D -->|"Sí"| E["sleep 5"]
    E --> C
    D -->|"No"| KO(["die: mensaje de error, exit 1, Vagrant se detiene"])

    classDef ok fill:#e6f4ea,stroke:#1e8e3e,color:#1e4620;
    classDef ko fill:#fce8e6,stroke:#d93025,color:#5f1a14;
    class OK ok;
    class KO ko;
```

```bash
[ -n "${NODE_IP:-}" ]     || die "falta NODE_IP"
```

Comprueba que `NODE_IP` no está vacía (`-n`). El `:-` evita que `set -u` aborte si la variable no existe, dejando que actúe `die`.

```bash
[ -n "${K3S_VERSION:-}" ] || die "falta K3S_VERSION"
```

Verifica que llega la versión de K3s.

```bash
[ -n "${AGENT_TOKEN:-}" ] || die "falta AGENT_TOKEN"
```

Verifica que `AGENT_TOKEN` tiene el token.

```bash
IFACE=$(ip -o -4 addr show | awk -v ip="$NODE_IP" '$4 ~ "^"ip"/" {print $2}')
```

Lista las interfaces IPv4, una por línea (`ip -o -4 addr show`), y con `awk` busca la que tenga en su columna 4 (`$4`) la IP seguida de `/`, para extraer su nombre de la columna 2 (`$2`) y guardarlo en `IFACE`. La `/` evita que, por ejemplo, la .11 coincida con la .110.

```bash
[ -n "$IFACE" ] || die "ninguna interfaz tiene la IP ${NODE_IP}"
```

Si `IFACE` quedó vacía, aborta el script.

```bash
log "red privada en ${IFACE}"
```

Muestra en consola qué interfaz de red se detectó.

```bash
if systemctl is-active --quiet firewalld; then
```

Comprueba, sin imprimir nada (`--quiet`), si el servicio firewalld está en ejecución.

```bash
  firewall-cmd --quiet --permanent --add-port=6443/tcp
  firewall-cmd --quiet --permanent --add-port=8472/udp
  firewall-cmd --quiet --permanent --add-port=10250/tcp
```

Abre los siguientes puertos:

* **6443/tcp:** API de Kubernetes.
* **8472/udp:** red VXLAN de flannel entre nodos. Por defecto, un pod en el servidor A tiene una IP privada interna y no sabe cómo llegar a otro pod que vive dentro del servidor B.
  * **Su función:** flannel crea una red virtual (llamada *overlay network*) que une todos los servidores del clúster como si estuvieran conectados al mismo cable de red.
* **10250/tcp:** kubelet. Es la API por la que el server (plano de control) se comunica con el nodo para pedirle métricas, leer los logs de los contenedores o ejecutar órdenes dentro de ellos (como cuando haces `kubectl exec` o `kubectl logs`).

```bash
  firewall-cmd --quiet --permanent --zone=trusted --add-source=10.42.0.0/16
```

Permite todo el tráfico desde la subred interna de pods de K3s.

```bash
  firewall-cmd --quiet --permanent --zone=trusted --add-source=10.43.0.0/16
```

Permite todo el tráfico desde la subred interna de Services de K3s.

```bash
firewall-cmd --quiet --reload
```

Aplica las reglas.

```bash
mkdir -p /etc/rancher/k3s
```

Crea la carpeta de configuración de K3s si no existe.

```bash
printf '%s' "$AGENT_TOKEN" | install -m 600 /dev/stdin /etc/rancher/k3s/agent-token
```

`printf` escribe el token, sin salto de línea al final, en una tubería. `install` lo lee por su entrada estándar (`/dev/stdin`) y crea `/etc/rancher/k3s/agent-token` ya con permisos 600 (solo lectura y escritura para root). Como `printf` es una orden interna de bash, el token no aparece en la lista de procesos (`ps`).

`cat > /etc/rancher/k3s/config.yaml <<EOF` — Crea (o sobrescribe) el archivo `config.yaml` con todo el texto que hay hasta la marca `EOF`. `EOF` va sin comillas para que se sustituyan las variables.

* `node-ip: ${NODE_IP}` — Fija la IP privada que anunciará este nodo.
* `flannel-iface: ${IFACE}` — Indica a flannel que use esa interfaz para la red del clúster.
* `tls-san:` y `- ${NODE_IP}` — Incluye `NODE_IP` en el certificado TLS de la API para poder conectarse por IP sin errores de certificado.
* `agent-token-file: /etc/rancher/k3s/agent-token` — Le dice a K3s dónde leer el token que usarán los workers para unirse.
* `write-kubeconfig-mode: "0640"` — Da permisos de lectura al grupo sobre el archivo `k3s.yaml` (kubeconfig), y ninguno al resto.
* `write-kubeconfig-group: vagrant` — Asigna el grupo `vagrant` al kubeconfig para poder usar kubectl sin sudo.
* `disable:` — Desactiva los siguientes componentes integrados de K3s:
  * `traefik` — No instala el Ingress Controller Traefik.
  * `servicelb` — No instala el balanceador de carga Klipper.
  * `metrics-server` — No instala el servidor de métricas.
  * `local-storage` — No instala el provisionador de almacenamiento local.
* `EOF` — Marca el final del bloque de texto para `cat`.

`log "instalando K3s ${K3S_VERSION}"` — Imprime la versión que se va a instalar.

`curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION="$K3S_VERSION" INSTALL_K3S_SKIP_START=true sh -` — Descarga el script oficial de instalación de K3s (`-s` silencioso, `-f` falla en errores HTTP, `-L` sigue redirecciones) y se lo pasa a `sh`, fijando la versión exacta y evitando que arranque el servicio automáticamente (`INSTALL_K3S_SKIP_START=true`). Gracias a `pipefail`, si falla la descarga, el script se detiene.

Notas de la versión fijada: <https://github.com/k3s-io/k3s/releases/tag/v1.37.3+k3s1>

* `systemctl start --no-block k3s` — Arranca el servicio `k3s` en segundo plano sin esperar a que systemd termine de levantarlo. Sin `--no-block` se quedaría esperando sin límite, porque el servicio tiene `TimeoutStartSec=0`.
* `NODE_NAME=$(hostname | tr '[:upper:]' '[:lower:]')` — Obtiene el nombre del host y convierte cualquier mayúscula a minúscula (formato que exige Kubernetes).
* `log "esperando a la API"` — Informa de que va a esperar a que la API esté lista.
* `waiting 180 "la API no responde; mira: journalctl -u k3s" "$KUBECTL" get --raw /readyz` — Llama a `waiting` para consultar el endpoint `/readyz` de la API cada 5 segundos durante un máximo de 180 segundos; si no responde a tiempo, aborta con el mensaje indicado.
* `log "esperando a que ${NODE_NAME} esté Ready"` — Informa de que ahora espera a que el nodo quede operativo.
* `waiting 120 "el nodo no llega a Ready; mira: journalctl -u k3s" \` — Llama a `waiting` con un límite de 120 segundos (la `\` continúa el comando en la siguiente línea).
* `"$KUBECTL" wait --for=condition=Ready "node/${NODE_NAME}" --timeout=5s` — Comprueba con `kubectl wait` si el nodo ya tiene la condición Ready, esperando como máximo 5 segundos por cada intento.
* `log "listo"` — Informa de que el servidor ha terminado.

 ![](uploads/f45e1036-e471-41c0-8a51-87879341aa45/4b031382-da95-4c2c-8da3-01a036da0573/how-it-works-k3s-revised.svg "left-50 =736x150")