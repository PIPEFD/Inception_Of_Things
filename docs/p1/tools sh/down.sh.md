# down.sh

Script que se encarga de borrar las VMs utilizando Vagrant y, solo si ya no queda ninguna, el token de unión. El siguiente `vagrant up` genera un token nuevo, así que cada clúster tiene el suyo. Lo llama `make down`, y también se puede lanzar sin make: `tools/down.sh`.

### El script

```bash
#!/usr/bin/env bash
#
# Borra las VMs de p1 y, solo si ya no queda ninguna, el token de unión.
# El siguiente "vagrant up" genera un token nuevo.

set -euo pipefail

# raíz de p1: la carpeta que contiene tools/ (como __dir__ en el Vagrantfile, una más arriba)
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"

# funciones comunes
# shellcheck source=tools/lib.sh
. tools/lib.sh

# debe coincidir con TOKEN_FILE del Vagrantfile
TOKEN_FILE=.vagrant/k3s-agent-token

destroy_vms()
{
    log "borrando las VMs"
    vagrant destroy -f || die "vagrant destroy ha fallado: no borro el token"
}

# no fiarse solo del código de salida: comprobar que no queda ninguna VM
check_no_vms_left()
{
    local remaining
    remaining=$(vms_not_in not_created)
    [ -z "$remaining" ] || die "siguen existiendo: ${remaining}; no borro el token"
}

remove_token()
{
    rm -f "$TOKEN_FILE"
    log "VMs y token borrados; el próximo up generará un token nuevo"
}

main()
{
    require_cmd vagrant
    destroy_vms
    check_no_vms_left
    remove_token
}

main "$@"
```

### Funciones

| Función | Qué hace | Usa de `lib.sh` |
|---------|----------|---------------|
| `destroy_vms` | Borra todas las VMs con `vagrant destroy -f`. Si falla, para sin tocar el token. | `log`, `die`  |
| `check_no_vms_left` | Segunda comprobación: pregunta a Vagrant si queda alguna VM, sin fiarse solo de que el destroy haya terminado bien. | `vms_not_in`, `die` |
| `remove_token` | Borra el token y confirma que todo ha terminado. | `log`         |
| `main`  | Llama a las anteriores en orden, después de comprobar que existe `vagrant`. | `require_cmd` |

### Cabecera y preparación

`#!/usr/bin/env bash` 

Ejecuta el script con el intérprete bash que encuentre en el `$PATH`.


`set -euo pipefail` 

Activa el modo estricto: `-e` detiene el script si un comando falla, `-u` da error si se usan variables no definidas, y `-o pipefail` hace que una tubería (`|`) falle si falla cualquiera de sus comandos.


`ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)` 

Obtiene la ruta absoluta de la raíz de p1 a partir de la ubicación de este script (`${BASH_SOURCE[0]}`): extrae su carpeta (`dirname`), sube un nivel (`..`) e imprime la ruta resuelta (`pwd`).


`cd "$ROOT"`

Entra en la raíz de p1. Desde aquí, `.vagrant/`, el `Vagrantfile` y `tools/lib.sh` se encuentran se lance el script desde donde se lance.


`# shellcheck source=tools/lib.sh` 

Directiva para shellcheck que indica dónde está el archivo cargado, para que también revise las funciones de fuera. Funciona lanzando `shellcheck -x` desde la raíz de p1.


`. tools/lib.sh`

Carga en el script las funciones comunes de `tools/lib.sh`. `down.sh` usa `log`, `die`, `require_cmd` y `vms_not_in`.


`TOKEN_FILE=.vagrant/k3s-agent-token` 

La ruta del token, en un solo sitio. Debe coincidir con `TOKEN_FILE` del Vagrantfile: si se cambia allí, hay que cambiarla aquí.

### Funciones, línea a línea

`destroy_vms()` — Define la función que elimina las máquinas virtuales.

* `log "borrando las VMs"` 

  Imprime el mensaje informativo con el prefijo del script (`[down]`).
* `vagrant destroy -f || die "vagrant destroy ha fallado: no borro el token"` 

   Destruye todas las VMs sin pedir confirmación (`-f`). Si falla, aborta con `die` y no llega a borrar el token.

  

`check_no_vms_left()` 

Define la comprobación posterior, que asegura que no ha quedado ninguna VM creada.

* `local remaining` 

  Declara la variable local `remaining`, en una línea aparte para que `set -e` detecte si la orden de la línea siguiente falla.
* `remaining=$(vms_not_in not_created)` 

  Obtiene las VMs cuyo estado no es `not_created`, es decir, las que todavía existen.
* `[ -z "$remaining" ] || die "siguen existiendo: ${remaining}; no borro el token"`

  Comprueba que `remaining` está vacía (`-z`). Si queda alguna VM, aborta sin tocar el token y dice cuáles quedan.


`remove_token()` 

Define la función que elimina el token local.

* `rm -f "$TOKEN_FILE"` 

  Borra el archivo del token sin fallar si ya no existía (`-f`). Por eso se puede lanzar `make down` dos veces seguidas.
* `log "VMs y token borrados; el próximo up generará un token nuevo"`

  Confirma que la limpieza ha terminado correctamente.

  

`main()`

Define la función principal, que ejecuta los pasos en orden:

* `require_cmd vagrant` 

  Comprueba que vagrant está instalado.
* `destroy_vms`

  Destruye las VMs.
* `check_no_vms_left`

  Comprueba que no queda ninguna VM creada.
* `remove_token`

  Elimina el archivo del token.

`main "$@"` — Ejecuta `main` pasándole todos los argumentos que haya recibido el script (`"$@"`). `down.sh` no usa ninguno, pero se mantiene para que todos los scripts de `tools/` tengan la misma estructura.

### Comunicación

```mermaid
graph LR
    MK["make down"]
    DOWN["down.sh"]
    LIB["lib.sh<br/>log, die, require_cmd, vms_not_in"]
    VMS["VMs<br/>cbustamaS y cbustamaSW"]
    TOKEN[".vagrant/k3s-agent-token"]
    VF["Vagrantfile"]

    MK --> DOWN
    DOWN --> LIB
    DOWN -->|"vagrant destroy -f"| VMS
    LIB -->|"vagrant status: ¿queda alguna?"| VMS
    DOWN -->|"rm -f, solo al final"| TOKEN
    VF -.->|"lo crea en el próximo up"| TOKEN

    classDef make fill:#f1f3f4,stroke:#5f6368,color:#202124;
    classDef tool fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef vm fill:#e6f4ea,stroke:#1e8e3e,color:#1e4620;
    classDef secret fill:#fef7e0,stroke:#f9ab00,color:#7a4f01;
    class MK make;
    class DOWN,LIB,VF tool;
    class VMS vm;
    class TOKEN secret;
```

Cómo se lee: `down.sh` habla dos veces con las VMs, una para borrarlas y otra, a través de `lib.sh`, para comprobar que ya no existen. Solo después toca el token (en ámbar). La flecha de puntos es lo que pasa fuera de este script: el Vagrantfile crea un token nuevo en el siguiente `up`.

### Proceso

```mermaid
graph TD
    A(["make down"])
    B["require_cmd vagrant"]
    C{"¿Existe vagrant?"}
    D["destroy_vms<br/>vagrant destroy -f"]
    E{"¿Ha salido bien?"}
    F["check_no_vms_left<br/>vms_not_in not_created"]
    G{"¿Queda alguna VM?"}
    H["remove_token<br/>rm -f del token"]
    OK(["VMs y token borrados<br/>código 0"])
    KO(["die: mensaje y código 1<br/>el token no se toca"])

    A --> B
    B --> C
    C -->|"Sí"| D
    C -->|"No: falta vagrant"| KO
    D --> E
    E -->|"Sí"| F
    E -->|"No: ha fallado"| KO
    F --> G
    G -->|"No"| H
    G -->|"Sí: siguen existiendo"| KO
    H --> OK

    classDef step fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef ok fill:#e6f4ea,stroke:#1e8e3e,color:#1e4620;
    classDef ko fill:#fce8e6,stroke:#d93025,color:#5f1a14;
    class B,D,F,H step;
    class A,OK ok;
    class KO ko;
```

Cómo se lee: hay tres puntos en los que el script puede parar, y en los tres el token se queda donde está. Solo se borra cuando las VMs ya no existen.