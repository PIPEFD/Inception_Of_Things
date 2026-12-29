# tools sh

Aquí se detalla el contenido de la carpeta `tools/`: los scripts que llama el Makefile. Se ejecutan en el host (los de `scripts/` se ejecutan dentro de las VMs) y cada uno se puede lanzar también sin make, por ejemplo `tools/down.sh`.

### Archivos

| Archivo | Lo llama | Funciones propias | Lo que usa de `lib.sh` |
|---------|----------|-------------------|----------------------|
| `lib.sh` | Los demás scripts, con `source` | `log`, `die`, `require_cmd`, `vm_states`, `vms_not_in`, `server_vm` | —                    |
| `down.sh` | `make down` | `destroy_vms`, `check_no_vms_left`, `remove_token` | `log`, `die`, `require_cmd`, `vms_not_in` |
| `lint.sh` | `make lint` | `lint_ruby`, `lint_syntax`, `lint_shellcheck`, `lint_vagrantfile`, `check_exec_bits`, `warn_unlisted`, `show_reviewed` | `log`, `die`, `require_cmd` |
| `verify.sh` | `make verify` | `check_vms_running`, `show_nodes`, `count_ready`, `check_all_ready` | `log`, `die`, `require_cmd`, `vms_not_in`, `vm_states`, `server_vm` |
| `host.sh` | `make setup` y `make check` | El motor (`step`, `advise`, `finish`), su salida en columnas (`ok`, `fail`…) y cada pareja `check_*` / `fix_*` | `log`, `die`         |
| `help.txt` | `make help` | Es texto, sin funciones | —                    |

### Reglas comunes

Todos los scripts siguen la misma estructura:

```
#!/usr/bin/env bash          cabecera: qué hace
set -euo pipefail
ROOT=...; cd "$ROOT"         la raíz de p1 (no puede ir en lib.sh: hace falta para encontrarla)
. tools/lib.sh
CONSTANTES
funciones
main()  { ...llamadas... }   el índice del script
main "$@"                    la única orden que se ejecuta
```

* **Funciones,** en minúsculas y con `_`: `destroy_vms`, `remove_token`. Las `check_*` solo miran y devuelven 0 o 1; las `fix_*` cambian cosas.
* **Variables de función con** `**local**`**.** `local x` y `x=$(...)` van en dos líneas para que `set -e` detecte si la orden falla.
* **En** `**lib.sh**` **solo entra lo que usan dos scripts o más.**
* **Permiso de ejecución:** todos lo necesitan menos `lib.sh`, que se carga y no se ejecuta. Git guarda ese permiso, así que se clona con él. `lint.sh` avisa si falta.
* **shellcheck se lanza con** `**-x**` **desde la raíz de p1,** para que siga el `source` de `lib.sh`.

### Comunicación: del Makefile a lo que toca cada script

```mermaid
graph TD
    MK["Makefile"]

    HOST["host.sh<br/>make setup y make check"]
    LINT["lint.sh<br/>make lint"]
    VERIFY["verify.sh<br/>make verify"]
    DOWN["down.sh<br/>make down"]
    HELP["help.txt<br/>make help"]

    SYS["Sistema del host<br/>apt, grupo libvirt, libvirtd, ~/.bashrc"]
    CODE["Código de p1<br/>rubocop, bash -n, shellcheck, vagrant validate"]
    VAG["Vagrant y las VMs"]

    MK --> HOST
    MK --> LINT
    MK --> VERIFY
    MK --> DOWN
    MK --> HELP
    HOST --> SYS
    LINT --> CODE
    VERIFY --> VAG
    DOWN --> VAG

    classDef make fill:#f1f3f4,stroke:#5f6368,color:#202124;
    classDef tool fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef ext fill:#fef7e0,stroke:#f9ab00,color:#7a4f01;
    class MK make;
    class HOST,LINT,VERIFY,DOWN,HELP tool;
    class SYS,CODE,VAG ext;
```

Cómo se lee: de arriba abajo, el Makefile llama a cada archivo de `tools/` (en azul) y cada script actúa sobre una sola cosa (en ámbar): el sistema, el código o las VMs. Todos menos `help.txt` cargan `lib.sh`; ese detalle está en el documento de `lib.sh`.

### Proceso: cómo se ejecuta cualquier script de tools/

```mermaid
graph TD
    A(["make lanza el script"])
    B["set -euo pipefail"]
    C["ROOT y cd a p1"]
    D[". tools/lib.sh"]
    E["main"]
    F["require_cmd"]
    G{"¿Faltan órdenes?"}
    H(["die: falta X; prueba con: make setup<br/>código 1, make se para"])
    I["Funciones propias, en orden"]
    J{"¿Alguna falla?"}
    K(["die con el motivo<br/>código 1, make se para"])
    L(["log final<br/>código 0, make sigue"])

    A --> B
    B --> C
    C --> D
    D --> E
    E --> F
    F --> G
    G -->|"Sí"| H
    G -->|"No"| I
    I --> J
    J -->|"Sí"| K
    J -->|"No"| L

    classDef step fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef ok fill:#e6f4ea,stroke:#1e8e3e,color:#1e4620;
    classDef ko fill:#fce8e6,stroke:#d93025,color:#5f1a14;
    class B,C,D,E,F,I step;
    class A,L ok;
    class H,K ko;
```

Cómo se lee: todos los scripts pasan por los mismos pasos hasta `main`. Si algo falla, el script para con un mensaje que dice el motivo y sale con código 1; make ve ese código y no sigue (por eso `make re` se detiene si falla `down`). `host.sh` tiene además una tercera salida, el código 2, cuando falta un paso manual como cerrar sesión.