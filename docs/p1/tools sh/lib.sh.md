# lib.sh

Es una biblioteca para no repetir funciones. La usan los scripts de `tools/`: cada uno la carga con `source` y usa sus funciones como si fueran suyas.

### Quién la usa y quién no

* **Los scripts de** `**tools/**` **sí:** se ejecutan en el host, en la misma carpeta, así que `lib.sh` siempre está al lado.
* **Los de** `**scripts/**` **(**`**server.sh**` **y** `**agent.sh**`**) no:** Vagrant sube a la VM solo el archivo indicado en `path:` (se ve en el log: `Running: /tmp/vagrant-shell...sh`). `lib.sh` no viaja con él, así que cada uno lleva sus propias funciones `log`, `die` y `waiting`.
* **Solo entra lo que usan dos scripts o más.** Lo que usa uno solo se queda en ese script.

### El archivo

```bash
# shellcheck shell=bash
#
# Funciones comunes de los scripts de tools/. No se ejecuta: se carga con "source"
# desde la raíz de p1 (cada script hace cd a ella antes de cargarla).
# El prefijo de los mensajes es el nombre del script que la carga: [down], [lint]...

LOG_TAG=$(basename "$0" .sh)

# mensajes

log()
{
    echo "[${LOG_TAG}] $*";
}
die()
{
    echo "[${LOG_TAG}] ERROR: $*" >&2; exit 1;
}

# requisitos

# require_cmd orden...: para el script si falta alguna de esas órdenes
require_cmd()
{
    local cmd
    for cmd in "$@"; do
        command -v "$cmd" >/dev/null 2>&1 || die "falta ${cmd}; prueba con: make setup"
    done
}

# Vagrant

# vm_states: una línea por VM, "nombre estado" (running, poweroff, not_created...)
vm_states()
{
    local out
    out=$(vagrant status --machine-readable 2>/dev/null) || die "vagrant status ha fallado"
    echo "$out" | awk -F, '$3 == "state" {print $2, $4}'
}

# vms_not_in estado: las VMs que NO están en ese estado, en una sola línea
vms_not_in()
{
    vm_states | awk -v state="$1" '$2 != state {print $1}' | xargs
}

# server_vm: la primera VM del Vagrantfile, que por convención es el server
server_vm()
{
    vm_states | awk 'NR == 1 {print $1}'
}
```

### Funciones

| Función | Qué hace |
|---------|----------|
| `log` y `die` | Mensajes informativos y de error con el nombre del script delante. `die` además termina con código 1. |
| `require_cmd` | Comprueba que existen las órdenes que necesita el script (`command -v` dice dónde está cada una). Si falta alguna, para con un mensaje que dice cómo arreglarlo, en vez de fallar más tarde con un "command not found". |
| `vm_states` | Lee el estado de las VMs con `vagrant status --machine-readable`. Está en un solo sitio para que `down.sh` y `verify.sh` no lo repitan. Si `vagrant status` falla, lo dice; no devuelve una lista vacía que parezca "no hay VMs". |
| `vms_not_in` | Recibe un estado y devuelve las VMs que **no** están en él. `vms_not_in not_created` da las que todavía existen (para `down.sh`); `vms_not_in running`, las que no están en marcha (para `verify.sh`). |
| `server_vm` | Devuelve la primera VM del Vagrantfile. En el Vagrantfile el server se define primero, y `verify.sh` entrará en ella para preguntar con kubectl. |

### Cabecera y etiqueta de log


`# shellcheck shell=bash` 

Directiva para `shellcheck` (el linter de Bash). Como este archivo no lleva shebang (`#!/usr/bin/env bash`), porque no se ejecuta directamente sino que se carga con `source`, esta línea le indica a `shellcheck` que lo analice con las reglas de Bash. Por el mismo motivo, no necesita permiso de ejecución.


`LOG_TAG=$(basename "$0" .sh)`

En un archivo cargado con `source`, `$0` sigue siendo el script que lo carga. `basename` le quita la ruta y la extensión `.sh` (por ejemplo, `tools/verify.sh` → `verify`) y lo guarda en `LOG_TAG`. Así cada script tiene su prefijo sin escribirlo a mano.

### Funciones de salida (`log` y `die`)

* `log()`

  Define la función para imprimir mensajes informativos.
  * `echo "[${LOG_TAG}] $*";`

    Imprime el nombre del script entre corchetes seguido de todos los argumentos pasados a `log` (`$*`).


* `die()`

  Define la función para abortar en caso de error.
  * `echo "[${LOG_TAG}] ERROR: $*" >&2; exit 1;`

     Imprime el error por la salida de error estándar (`>&2`) y termina el script con código `1`.

### Validación de dependencias (`require_cmd`)

* `require_cmd()` 

  Define una función que comprueba si uno o varios comandos están instalados en el sistema.
  * `local cmd`

    Declara `cmd` como variable local para no pisar variables de fuera de la función.
  * `for cmd in "$@"; do`

    Recorre cada nombre de comando que se le haya pasado como argumento (`"$@"`).
  * `command -v "$cmd" >/dev/null 2>&1 || die "falta ${cmd}; prueba con: make setup"`

    Busca si `$cmd` existe en el `$PATH`, silenciando su salida (`>/dev/null 2>&1`). Si no existe, llama a `die` y aborta.

### Consultas sobre Vagrant (`vm_states`, `vms_not_in`, `server_vm`)

* `vm_states()`

  Define una función que devuelve el nombre y el estado actual de cada VM.
  * `local out`

    Declara `out` como variable local. Va en una línea aparte de la asignación: con `local out=$(...)` en una sola, `set -e` no detectaría que la orden de dentro ha fallado, porque `local` siempre termina bien.

    
  * `out=$(vagrant status --machine-readable 2>/dev/null) || die "vagrant status ha fallado"`

    Ejecuta `vagrant status` en formato legible por máquina (`timestamp,target,type,data`). `2>/dev/null` oculta lo que sale por la salida de errores, como el aviso de fog. Si falla, aborta con `die`.

    
  * `echo "$out" | awk -F, '$3 == "state" {print $2, $4}'`

    Pasa la salida a `awk` usando la coma como separador (`-F,`), filtra solo las filas cuya columna 3 (`$3`) es `state` e imprime la columna 2 (nombre de la VM) y la columna 4 (estado, por ejemplo `running`, `poweroff` o `not_created`).

    
* `vms_not_in()` 

  Define una función que recibe un estado (`$1`, por ejemplo `running`) y devuelve qué VMs no están en ese estado.
  * `vm_states | awk -v state="$1" '$2 != state {print $1}' | xargs` 

    Toma la salida de `vm_states`. `awk -v state="$1"` le pasa a awk la variable de bash; awk filtra las líneas cuyo estado (`$2`) es distinto (`!=`) del pedido y saca solo el nombre de la VM (`$1`). Por último, `xargs` junta todos los nombres, que venían en varias líneas, en una sola, separados por espacios.

    
* `server_vm()`

  Define una función para obtener el nombre de la VM del server.
  * `vm_states | awk 'NR == 1 {print $1}'`

    Toma la salida de `vm_states` y, solo en la primera línea (`NR == 1`), imprime la primera columna (`$1`): el nombre de la primera VM definida en el `Vagrantfile`.

### Comunicación: quién usa qué

```mermaid
graph TD
    DOWN["down.sh<br/>usa: log, die, require_cmd,<br/>vms_not_in"]
    LINT["lint.sh<br/>usa: log, die, require_cmd"]
    VERIFY["verify.sh<br/>usa: log, die, require_cmd,<br/>vm_states, vms_not_in, server_vm"]
    HOST["host.sh<br/>usa: log, die"]

    LIB["tools/lib.sh<br/>se carga con source<br/>log, die, require_cmd"]

    NOTIN["vms_not_in"]
    SERVER["server_vm"]
    STATES["vm_states"]
    VAG["vagrant status --machine-readable"]

    DOWN --> LIB
    LINT --> LIB
    VERIFY --> LIB
    HOST --> LIB
    LIB --> NOTIN
    LIB --> SERVER
    NOTIN --> STATES
    SERVER --> STATES
    STATES --> VAG

    classDef script fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef lib fill:#f1f3f4,stroke:#5f6368,color:#202124;
    classDef ext fill:#fef7e0,stroke:#f9ab00,color:#7a4f01;
    class DOWN,LINT,VERIFY,HOST script;
    class LIB,NOTIN,SERVER,STATES lib;
    class VAG ext;
```

Cómo se lee: cada flecha es "usa esta función". `vms_not_in` y `server_vm` no hablan con Vagrant: se apoyan en `vm_states`, que es la única que llama a `vagrant status`. 

### Proceso: qué pasa cuando un script usa la biblioteca

Ejemplo con `down.sh`, cuando comprueba si queda alguna VM:

```mermaid
graph TD
    A(["down.sh empieza"])
    B["set -euo pipefail"]
    C["ROOT y cd a p1"]
    D[". tools/lib.sh<br/>LOG_TAG=down y se definen las funciones"]
    E["check_no_vms_left llama a<br/>vms_not_in not_created"]
    F["vm_states ejecuta vagrant status"]
    G{"¿vagrant status funciona?"}
    H(["die: el mensaje sale por stderr<br/>y set -e para down.sh"])
    I["awk: solo las líneas state<br/>nombre y estado"]
    J["awk: las que no están en not_created"]
    K["xargs: los nombres en una línea"]
    L{"¿La lista está vacía?"}
    M(["No queda ninguna VM: se borra el token"])
    N(["die: siguen existiendo...<br/>el token se queda"])

    A --> B
    B --> C
    C --> D
    D --> E
    E --> F
    F --> G
    G -->|"No"| H
    G -->|"Sí"| I
    I --> J
    J --> K
    K --> L
    L -->|"Sí"| M
    L -->|"No"| N

    classDef step fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef lib fill:#f1f3f4,stroke:#5f6368,color:#202124;
    classDef ok fill:#e6f4ea,stroke:#1e8e3e,color:#1e4620;
    classDef ko fill:#fce8e6,stroke:#d93025,color:#5f1a14;
    class B,C,E step;
    class D,F,I,J,K lib;
    class A,M ok;
    class H,N ko;
```

Cómo se lee: en azul, lo que hace `down.sh`; en gris, lo que pasa dentro de la biblioteca. El rombo de arriba es la protección de `vm_states`: si `vagrant status` falla, no devuelve una lista vacía que parezca "no hay VMs", sino que para todo con un mensaje.