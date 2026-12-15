# verify.sh

Script que comprueba que el clúster de p1 funciona: que todas las VMs están en marcha y que cada VM es un nodo Ready de Kubernetes. No cambia nada, solo mira. Lo llama `make verify`, también se puede lanzar sin make (`tools/verify.sh`) y es el último paso de `make re`.

### El script

```bash
#!/usr/bin/env bash
#
# Comprueba que el clúster de p1 funciona: las VMs están en marcha y cada VM es
# un nodo Ready de Kubernetes. No cambia nada, solo mira.

set -euo pipefail

# raíz de p1: la carpeta que contiene tools/
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"

# funciones comunes
# shellcheck source=tools/lib.sh
. tools/lib.sh

# cuánto esperar a que los nodos lleguen a Ready: el agente puede tardar un poco tras el up
TIMEOUT=120s

# sin VMs en marcha no hay a quién preguntar
check_vms_running()
{
    local stopped
    stopped=$(vms_not_in running)
    [ -z "$stopped" ] || die "no están en marcha: ${stopped}; prueba con: make up"
}

# un nodo por VM, en minúsculas porque Kubernetes no admite mayúsculas: node/cbustamas...
expected_nodes()
{
    vm_states | awk '{print "node/" tolower($1)}' | xargs
}

# kubectl se ejecuta dentro del server: allí está el kubeconfig del usuario vagrant
wait_nodes_ready()
{
    local server=$1
    local nodes
    local cmd
    nodes=$(expected_nodes)
    cmd="kubectl wait --for=condition=Ready ${nodes} --timeout=${TIMEOUT}"
    log "esperando hasta ${TIMEOUT} a que estén Ready: ${nodes}"
    vagrant ssh "$server" -c "$cmd" || die "algún nodo no está Ready; mira: journalctl -u k3s (server) o -u k3s-agent (agente)"
}

show_nodes()
{
    local server=$1
    vagrant ssh "$server" -c "kubectl get nodes -o wide"
}

main()
{
    local server
    require_cmd vagrant
    check_vms_running
    server=$(server_vm)
    wait_nodes_ready "$server"
    show_nodes "$server"
    log "clúster listo: todos los nodos Ready"
}

main "$@"
```

### Funciones

| Función | Qué hace | Si algo va mal | Usa de `lib.sh` |
|---------|----------|----------------|---------------|
| `check_vms_running` | Comprueba que todas las VMs están en marcha. | Para           | `vms_not_in`, `die` |
| `expected_nodes` | Saca la lista de nodos que deberían existir, uno por VM. |                | `vm_states`   |
| `wait_nodes_ready` | Espera, desde el server, a que esos nodos estén Ready. | Para           | `log`, `die`  |
| `show_nodes` | Enseña la tabla de nodos con sus IP. |                |               |
| `main`  | Llama a todo en orden. |                | `require_cmd`, `server_vm`, `log` |

A diferencia de `lint.sh`, aquí no hay contador: cada paso necesita el anterior (sin VMs no se puede preguntar a Kubernetes), así que el script para en el primer problema.

### Cabecera y preparación

Es igual que en `down.sh` y `lint.sh`.

`#!/usr/bin/env bash`

Ejecuta el script con el intérprete bash que encuentre en el `$PATH`.


`set -euo pipefail`

Activa el modo estricto: para si falla un comando (`-e`), si se usa una variable sin definir (`-u`) o si falla cualquier comando de una tubería (`-o pipefail`).


`ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)`

Calcula la ruta absoluta de la raíz de p1 a partir de dónde está este script.


`cd "$ROOT"`

Entra en la raíz de p1, para que Vagrant encuentre el Vagrantfile se lance el script desde donde se lance.


`. tools/lib.sh`

Carga las funciones comunes. `verify.sh` usa `log`, `die`, `require_cmd`, `vm_states`, `vms_not_in` y `server_vm`. La directiva `# shellcheck source=tools/lib.sh` le dice a shellcheck dónde está la biblioteca.


`TIMEOUT=120s`

Tiempo máximo que `kubectl wait` espera a que los nodos lleguen a Ready. Hace falta esperar porque `server.sh` espera a que su propio nodo esté Ready, pero `agent.sh` solo espera a que arranque el servicio: justo después del `up`, el nodo del agente puede estar aún NotReady.

### Las funciones

#### `check_vms_running()`

Comprueba que todas las VMs están en marcha antes de intentar entrar por SSH. Es la misma idea que `check_no_vms_left` de `down.sh`, pero al revés: allí no debía quedar ninguna VM y aquí deben estar todas.


`local stopped`

Declara la variable local `stopped`.


`stopped=$(vms_not_in running)`

Guarda las VMs cuyo estado no es `running`.


`[ -z "$stopped" ] || die "no están en marcha: ${stopped}; prueba con: make up"`

Si `stopped` no está vacía, para, dice qué VMs faltan por arrancar y con qué orden arrancarlas.


#### `expected_nodes()`

Construye la lista de nodos que deben existir en Kubernetes a partir de las VMs del Vagrantfile. Se compara con lo que debería haber, no con lo que hay: si el agente no se uniera nunca, Kubernetes solo enseñaría un nodo Ready, y "1 de 1" daría el clúster por bueno.


`vm_states | awk '{print "node/" tolower($1)}' | xargs`

Toma el nombre de cada VM (`$1`), lo pasa a minúsculas (`tolower`), le añade el prefijo `node/` y junta todos en una sola línea con `xargs`. Por ejemplo: `node/cbustamas node/cbustamasw`. Las minúsculas son necesarias porque Kubernetes no admite mayúsculas en los nombres de nodo: la VM `cbustamaS` es el nodo `cbustamas`.


#### `wait_nodes_ready()`

Espera a que los nodos esperados lleguen a Ready. La espera la hace Kubernetes, sin bucles nuestros.


`local server=$1`

Recibe como primer argumento el nombre de la VM del server, en vez de usar una variable global.


`local nodes` y `local cmd`

Declaran las variables locales.


`nodes=$(expected_nodes)`

Guarda la lista de nodos que deben existir.


`cmd="kubectl wait --for=condition=Ready ${nodes} --timeout=${TIMEOUT}"`

Monta la orden que se ejecutará dentro del server. Nombra los nodos uno a uno: si falta alguno, falla enseguida con `not found`. Con `--all` solo esperaría a los nodos que ya existen, y un agente que no se ha unido pasaría desapercibido.


`log "esperando hasta ${TIMEOUT} a que estén Ready: ${nodes}"`

Dice qué nodos se esperan y cuánto tiempo como máximo.


`vagrant ssh "$server" -c "$cmd" || die "algún nodo no está Ready; mira: journalctl -u k3s (server) o -u k3s-agent (agente)"`

Entra por SSH en el server y ejecuta la orden (`-c`). `vagrant ssh -c` devuelve el código de la orden remota, y por eso funciona el `|| die`. Si un nodo no existe o no llega a Ready a tiempo, para y dice dónde mirar los logs.


#### `show_nodes()`

Muestra el estado detallado de los nodos.


`local server=$1`

Recibe el nombre de la VM del server.


`vagrant ssh "$server" -c "kubectl get nodes -o wide"`

Ejecuta `kubectl get nodes -o wide` dentro del server. Imprime una tabla con el nombre, el estado, el rol, la versión y la IP interna de cada nodo, para comprobar a ojo que cada nodo tiene su IP (`.110` y `.111`).


#### `main()`

Ejecuta los pasos en orden.


`local server`

Declara la variable para el nombre del server.


`require_cmd vagrant`

Comprueba que vagrant está instalado.


`check_vms_running`

Comprueba que todas las VMs están en marcha.


`server=$(server_vm)`

Guarda el nombre de la primera VM del Vagrantfile, que por convención es el server. Va en una línea aparte de `local server` para que `set -e` detecte si falla.


`wait_nodes_ready "$server"`

Espera a que todos los nodos estén Ready.


`show_nodes "$server"`

Imprime la tabla de nodos.


`log "clúster listo: todos los nodos Ready"`

Confirma que la verificación ha terminado bien.


`main "$@"`

Ejecuta `main` con los argumentos del script. `verify.sh` no usa ninguno, pero así todos los scripts de `tools/` tienen la misma forma.


### Cómo se ve

Sin VMs en marcha:

```text
[verify] ERROR: no están en marcha: cbustamaS cbustamaSW; prueba con: make up
```

Con el clúster encendido (pega aquí la salida de `vagrant up && make verify`):

```text
```

### Comunicación

```mermaid
graph LR
    MK["make verify"]
    VERIFY["verify.sh<br/>check_vms_running, expected_nodes,<br/>wait_nodes_ready, show_nodes"]
    LIB["lib.sh<br/>log, die, require_cmd,<br/>vm_states, vms_not_in, server_vm"]
    VAG["Vagrant<br/>estado de las VMs"]
    SERVER["cbustamaS<br/>kubectl y API de K3s"]
    AGENT["cbustamaSW<br/>k3s-agent"]

    MK --> VERIFY
    VERIFY --> LIB
    LIB -->|"vagrant status"| VAG
    VERIFY -->|"vagrant ssh -c kubectl"| SERVER
    AGENT -.->|"informa de su estado"| SERVER

    classDef make fill:#f1f3f4,stroke:#5f6368,color:#202124;
    classDef tool fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef ext fill:#f3e8fd,stroke:#9334e6,color:#4a1a7a;
    classDef vm fill:#e6f4ea,stroke:#1e8e3e,color:#1e4620;
    class MK make;
    class VERIFY,LIB tool;
    class VAG ext;
    class SERVER,AGENT vm;
```

Cómo se lee: `verify.sh` pregunta a dos sitios. A Vagrant le pregunta, a través de `lib.sh`, si las VMs están en marcha. A Kubernetes, dentro del server, le pregunta si los nodos están Ready. Al agente no se le pregunta directamente: su estado lo conoce la API del server, porque el agente le informa (flecha de puntos).

### Proceso

```mermaid
graph TD
    A(["make verify"])
    B["require_cmd vagrant"]
    C{"¿Existe vagrant?"}
    D["check_vms_running<br/>vms_not_in running"]
    E{"¿Están todas en marcha?"}
    F["server_vm y expected_nodes<br/>node/cbustamas node/cbustamasw"]
    G["wait_nodes_ready<br/>kubectl wait, hasta 120 s"]
    H{"¿Todos Ready a tiempo?"}
    I["show_nodes<br/>kubectl get nodes -o wide"]
    OK(["clúster listo<br/>código 0"])
    KO(["die: mensaje con la pista<br/>código 1"])

    A --> B
    B --> C
    C -->|"Sí"| D
    C -->|"No: falta vagrant"| KO
    D --> E
    E -->|"Sí"| F
    E -->|"No: prueba con make up"| KO
    F --> G
    G --> H
    H -->|"Sí"| I
    H -->|"No: falta un nodo o no llega"| KO
    I --> OK

    classDef step fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef ok fill:#e6f4ea,stroke:#1e8e3e,color:#1e4620;
    classDef ko fill:#fce8e6,stroke:#d93025,color:#5f1a14;
    class B,D,F,G,I step;
    class A,OK ok;
    class KO ko;
```

Cómo se lee: cada paso necesita el anterior, por eso hay un solo nodo de fallo y el script para en el primer problema. La única espera es la de `kubectl wait`, y tiene un límite de 120 segundos.


```text
[verify] esperando hasta 120s a que estén Ready: node/cbustamas node/cbustamasw
node/cbustamas condition met
node/cbustamasw condition met
NAME         STATUS   ROLES           AGE     VERSION        INTERNAL-IP      EXTERNAL-IP   OS-IMAGE                        KERNEL-VERSION                          CONTAINER-RUNTIME
cbustamas    Ready    control-plane   5m47s   v1.37.3+k3s1   192.168.56.110   <none>        Rocky Linux 10.3 (Red Quartz)   6.12.0-264.16.1.el10_3.x86_64 (amd64)   containerd://2.3.7-k3s1
cbustamasw   Ready    <none>          5m39s   v1.37.3+k3s1   192.168.56.111   <none>        Rocky Linux 10.3 (Red Quartz)   6.12.0-264.16.1.el10_3.x86_64 (amd64)   containerd://2.3.7-k3s1
[verify] clúster listo: todos los nodos Ready
```

Las dos líneas `condition met` son de `kubectl wait`: cada nodo esperado ha llegado a Ready. Lo de debajo es la tabla de `kubectl get nodes -o wide`.

| Columna | cbustamas | cbustamasw | Qué mirar |
|---------|-----------|------------|-----------|
| `NAME`  | `cbustamas` | `cbustamasw` | El nombre de la VM en minúsculas. |
| `STATUS` | `Ready`   | `Ready`    | Los dos tienen que estar en `Ready`. `NotReady` significa que el nodo existe pero no funciona. |
| `ROLES` | `control-plane` | `<none>`   | El server lleva el plano de control. El agente no tiene rol: solo ejecuta pods. |
| `AGE`   | `5m47s`   | `5m39s`    | Cuánto tiempo hace que se unió. El agente es un poco más joven porque arranca después del server. |
| `VERSION` | `v1.37.3+k3s1` | `v1.37.3+k3s1` | La misma en los dos: es la `K3S_VERSION` del Vagrantfile. |
| `INTERNAL-IP` | `192.168.56.110` | `192.168.56.111` | La IP de la red privada, la que pide el subject. Si saliera una `192.168.121.x`, K3s estaría usando la red de gestión de Vagrant. |
| `EXTERNAL-IP` | `<none>`  | `<none>`   | Normal: no hay proveedor de nube que asigne IP pública. |
| `OS-IMAGE` | Rocky Linux 10.3 | Rocky Linux 10.3 | El sistema de la box `rocky10`. |
| `KERNEL-VERSION` | `6.12.0-264.16.1.el10_3` | `6.12.0-264.16.1.el10_3` | El kernel de las VMs. No es el de WSL, porque cada VM tiene el suyo. |
| `CONTAINER-RUNTIME` | `containerd://2.3.7-k3s1` | `containerd://2.3.7-k3s1` | El motor de contenedores que trae K3s. No hay Docker. |