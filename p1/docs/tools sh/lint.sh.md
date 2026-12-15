# lint.sh

Script que revisa el código de p1 sin arrancar ninguna VM: el Vagrantfile, los scripts de `scripts/` y `tools/`, y los permisos de ejecución. No para en el primer error: lo revisa todo, avisa de los archivos que nadie revisa y al final da el resumen. Lo llama `make lint`, y también se puede lanzar sin make: `tools/lint.sh`.

### El script

```bash
#!/usr/bin/env bash
#
# Revisa el código de p1 sin arrancar ninguna VM: el Vagrantfile, los scripts
# y los permisos de ejecución. Sigue hasta el final aunque algo falle y, al
# terminar, da el resumen. Los archivos se listan a mano: si nace uno, se añade aquí.

set -euo pipefail

# raíz de p1: la carpeta que contiene tools/
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"

# funciones comunes
# shellcheck source=tools/lib.sh
. tools/lib.sh

# archivos que se revisan, por tipo

# Ruby: el Vagrantfile
RUBY_FILES=(Vagrantfile)
# se ejecutan dentro de las VMs: Vagrant los sube, no necesitan permiso de ejecución
VM_SCRIPTS=(scripts/server.sh scripts/agent.sh)
# se ejecutan en el host: necesitan permiso de ejecución
HOST_SCRIPTS=(tools/down.sh tools/lint.sh)
# se cargan con source, no se ejecutan
LIBS=(tools/lib.sh)

SHELL_FILES=("${VM_SCRIPTS[@]}" "${HOST_SCRIPTS[@]}" "${LIBS[@]}")
ALL_FILES=("${RUBY_FILES[@]}" "${SHELL_FILES[@]}")

# cuántas comprobaciones han fallado
FAILED=0

# resultado de cada comprobación

pass()
{
    log "OK     $*"
}
fail()
{
    log "FALLO  $*"
    FAILED=$((FAILED + 1))
}

# check descripción orden...: ejecuta la orden; si falla, enseña lo que ha dicho y sigue
check()
{
    local desc=$1
    local out
    shift
    if out=$("$@" 2>&1); then
        pass "$desc"
    else
        fail "$desc"
        echo "$out"
    fi
}

# si la lista nombra un archivo que no existe, la lista está mal: se para antes de revisar
check_listed_exist()
{
    local file
    for file in "${ALL_FILES[@]}"; do
        [ -f "$file" ] || die "${file} está en la lista pero no existe: créalo o quítalo de lint.sh"
    done
}

lint_ruby()
{
    local file
    for file in "${RUBY_FILES[@]}"; do
        check "rubocop      ${file}" rubocop --only Layout,Lint "$file"
    done
    # carga el Vagrantfile como lo haría "vagrant up"; ojo: si no hay token, lo crea
    check "validate     Vagrantfile" vagrant validate
}

lint_shell()
{
    local file
    for file in "${SHELL_FILES[@]}"; do
        check "bash -n      ${file}" bash -n "$file"
        check "shellcheck   ${file}" shellcheck -x "$file"
    done
}

check_exec_bits()
{
    local file
    for file in "${HOST_SCRIPTS[@]}"; do
        if [ -x "$file" ]; then
            pass "ejecutable   ${file}"
        else
            fail "ejecutable   ${file}: prueba con chmod +x ${file}"
        fi
    done
}

# todos los archivos de código de p1, menos .vagrant/ (es de Vagrant, no nuestro)
code_files()
{
    find . -path ./.vagrant -prune -o \( -name '*.sh' -o -name '*.rb' -o -name Vagrantfile \) -printf '%P\n' | sort
}

is_listed()
{
    local file
    for file in "${ALL_FILES[@]}"; do
        [ "$file" = "$1" ] && return 0
    done
    return 1
}

# avisa de los archivos que existen pero nadie revisa; no cuenta como fallo
warn_unlisted()
{
    local file
    code_files | while read -r file; do
        is_listed "$file" || log "AVISO  ${file} no está en ninguna lista: añádelo a lint.sh"
    done
}

show_summary()
{
    local dirs
    dirs=$(printf '%s\n' "${ALL_FILES[@]}" | xargs -n1 dirname | sort -u | xargs)
    log "revisados ${#ALL_FILES[@]} archivos en: ${dirs}"
    [ "$FAILED" -eq 0 ] || die "${FAILED} comprobaciones han fallado"
    log "todo correcto"
}

main()
{
    require_cmd rubocop shellcheck vagrant
    check_listed_exist
    lint_ruby
    lint_shell
    check_exec_bits
    warn_unlisted
    show_summary
}

main "$@"
```

### Funciones

| Función | Qué hace | Si algo va mal | Usa de `lib.sh` |
|---------|----------|----------------|---------------|
| `pass`  | Escribe una línea OK. |                | `log`         |
| `fail`  | Escribe una línea FALLO y suma 1 a `FAILED`. |                | `log`         |
| `check` | Ejecuta una orden y llama a `pass` o a `fail` según el resultado. | Cuenta y sigue |               |
| `check_listed_exist` | Comprueba que existen todos los archivos de las listas. | Para           | `die`         |
| `lint_ruby` | Pasa rubocop y `vagrant validate`. | Cuenta y sigue |               |
| `lint_shell` | Pasa `bash -n` y `shellcheck -x` a cada script. | Cuenta y sigue |               |
| `check_exec_bits` | Comprueba el permiso de ejecución de los scripts del host. | Cuenta y sigue |               |
| `code_files` | Lista todos los archivos de código de p1, menos `.vagrant/`. |                |               |
| `is_listed` | Dice si un archivo está en alguna lista. |                |               |
| `warn_unlisted` | Avisa de los archivos que existen pero no están en ninguna lista. | Avisa, no cuenta | `log`         |
| `show_summary` | Dice cuántos archivos se han revisado y en qué carpetas, y decide el código de salida. | Para si `FAILED` no es 0 | `log`, `die`  |
| `main`  | Llama a todo en orden, después de comprobar las herramientas. |                | `require_cmd` |

### Cabecera y preparación

Es igual que en `down.sh`. Aquí va solo el resumen.

`#!/usr/bin/env bash`

Ejecuta el script con el intérprete bash que encuentre en el `$PATH`.


`set -euo pipefail`

Activa el modo estricto: para si un comando falla, si se usa una variable sin definir o si falla cualquier parte de una tubería.


`ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)` y `cd "$ROOT"`

Entran en la raíz de p1. Así las rutas de las listas funcionan se lance el script desde donde se lance.


`. tools/lib.sh`

Carga las funciones comunes. `lint.sh` usa `log`, `die` y `require_cmd`.

### Las listas

`RUBY_FILES=(Vagrantfile)`

Array con los archivos Ruby que se revisan: el Vagrantfile.


`VM_SCRIPTS=(scripts/server.sh scripts/agent.sh)`

Scripts que se ejecutan dentro de las VMs. Vagrant los sube a la VM y los lanza con bash, así que no necesitan permiso de ejecución.


`HOST_SCRIPTS=(tools/down.sh tools/lint.sh)`

Scripts que se ejecutan en el host. Make los llama directamente, así que sí necesitan permiso de ejecución.


`LIBS=(tools/lib.sh)`

Bibliotecas que se cargan con `source`. No se ejecutan, así que no llevan permiso de ejecución.


`SHELL_FILES=("${VM_SCRIPTS[@]}" "${HOST_SCRIPTS[@]}" "${LIBS[@]}")`

Une las tres listas de scripts en una sola, para pasarles a todos `bash -n` y shellcheck. `"${X[@]}"` expande el array con un elemento por palabra.


`ALL_FILES=("${RUBY_FILES[@]}" "${SHELL_FILES[@]}")`

Lista maestra con todos los archivos. Sirve para comprobar que existen, para los avisos y para el resumen.

Hay una lista por regla: los scripts del host necesitan permiso de ejecución y los demás no. Cuando nace un archivo, se añade a una sola de las cuatro primeras listas, y las dos últimas se actualizan solas.

### El motor: contar y seguir

`FAILED=0`

Contador de fallos. Empieza en cero y `fail` le suma uno cada vez.


#### `pass()`

`log "OK     $*"`

Imprime OK seguido de la descripción. `$*` junta todos los argumentos en un solo texto.


#### `fail()`

`log "FALLO  $*"`

Imprime FALLO seguido de la descripción.


`FAILED=$((FAILED + 1))`

Suma 1 al contador. No se usa `((FAILED++))` porque, cuando `FAILED` vale 0, esa forma devuelve código 1 y `set -e` pararía el script.


#### `check()`

Ejecuta una orden sin detener el script si falla. Hace lo contrario que `die`: cuenta el fallo y sigue, para ver todos los errores de una vez.


`local desc=$1`

Guarda el primer argumento, que es la descripción que se imprime.


`local out`

Declara la variable local donde se guarda lo que diga la orden.


`shift`

Quita el primer argumento. Lo que queda en `$@` es la orden que hay que ejecutar.


`if out=$("$@" 2>&1); then`

Ejecuta la orden y guarda en `out` su salida normal y sus errores (`2>&1`). Como está dentro de un `if`, un fallo no dispara `set -e`.


`pass "$desc"`

Si la orden devolvió 0, marca OK. Lo que dijo la orden no se enseña, así que cada OK ocupa una sola línea.


`fail "$desc"` y `echo "$out"`

Si la orden falló, marca FALLO, suma 1 a `FAILED` e imprime todo lo que dijo, para ver el motivo.

### Las revisiones

#### `check_listed_exist()`

Comprueba que existen todos los archivos de las listas, antes de revisar nada.


`for file in "${ALL_FILES[@]}"; do`

Recorre la lista maestra. El `local file` de antes declara la variable del bucle.


`[ -f "$file" ] || die "${file} está en la lista pero no existe: créalo o quítalo de lint.sh"`

Si el archivo no existe (`-f` comprueba que es un archivo normal), para con código 1. Usa `die` y no `fail` porque, si la lista está mal, no tiene sentido revisar: primero hay que arreglar la lista.


#### `lint_ruby()`

`check "rubocop      ${file}" rubocop --only Layout,Lint "$file"`

Pasa RuboCop a cada archivo Ruby. Solo revisa el formato (Layout) y los posibles errores (Lint), sin opinar sobre el estilo.


`check "validate     Vagrantfile" vagrant validate`

Carga el Vagrantfile como lo haría `vagrant up` y comprueba que la configuración es válida, sin crear ninguna VM. Lo único que puede crear es el token, si falta, porque el Vagrantfile lo genera cada vez que Vagrant lo lee.


#### `lint_shell()`

`check "bash -n      ${file}" bash -n "$file"`

Comprueba que bash entiende la sintaxis, sin ejecutar nada (`-n`).


`check "shellcheck   ${file}" shellcheck -x "$file"`

Busca errores típicos. `-x` sigue el `source` de `lib.sh`, para revisar también las funciones que vienen de fuera.

Las dos revisiones se complementan. `bash -n` solo ve errores de sintaxis. Shellcheck también ve cosas que bash acepta pero están mal: en las pruebas, una línea pegada al final de `agent.sh` pasó `bash -n` y la detectó shellcheck.


#### `check_exec_bits()`

`if [ -x "$file" ]; then`

Comprueba si el script del host tiene permiso de ejecución (`-x`).


`pass "ejecutable   ${file}"`

Si lo tiene, marca OK.


`fail "ejecutable   ${file}: prueba con chmod +x ${file}"`

Si no lo tiene, cuenta el fallo y dice la orden que lo arregla.


### El aviso de archivos sin listar

#### `code_files()`

`find . -path ./.vagrant -prune -o \( -name '*.sh' -o -name '*.rb' -o -name Vagrantfile \) -printf '%P\n' | sort`

Busca todos los archivos de código de p1:

* `-prune` hace que no entre en `.vagrant/`, que es de Vagrant y no nuestro;
* `\( … -o … \)` significa "cualquiera de estos nombres";
* `%P` imprime la ruta sin el `./` del principio, igual que en las listas;
* `sort` los ordena.

Es el único sitio donde se busca sin lista, y solo sirve para avisar.


#### `is_listed()`

`[ "$file" = "$1" ] && return 0`

Si el archivo recibido (`$1`) coincide con uno de la lista, devuelve 0, que significa que sí está.

`return 1`

Si ha recorrido toda la lista sin encontrarlo, devuelve 1, que significa que no está. Como devuelve 0 o 1, se puede usar con `||`.


#### `warn_unlisted()`

`code_files | while read -r file; do`

Lee línea a línea la salida de `code_files`. `-r` deja las barras `\` como están.

`is_listed "$file" || log "AVISO  ${file} no está en ninguna lista: añádelo a lint.sh"`

Si el archivo no está en ninguna lista, avisa. Es un AVISO, no un FALLO: no suma a `FAILED`.


### El resumen

#### `show_summary()`

`dirs=$(printf '%s\n' "${ALL_FILES[@]}" | xargs -n1 dirname | sort -u | xargs)`

Saca la carpeta de cada archivo (`dirname`), quita las repetidas (`sort -u`) y las junta en una sola línea (`xargs`). El Vagrantfile sale como `.`, que es la raíz de p1.


`log "revisados ${#ALL_FILES[@]} archivos en: ${dirs}"`

Imprime cuántos archivos se han revisado (`${#ALL_FILES[@]}` es el número de elementos) y en qué carpetas. Si un día creas una carpeta nueva y no aparece aquí, es que falta añadirla.


`[ "$FAILED" -eq 0 ] || die "${FAILED} comprobaciones han fallado"`

Si ha habido algún fallo, para con código 1, y `make lint` termina con error.


`log "todo correcto"`

Si `FAILED` vale 0, confirma que todo ha pasado. El script termina con código 0.


### main

`require_cmd rubocop shellcheck vagrant`

Comprueba que están las tres herramientas. Si falta alguna, para y sugiere `make setup`.


`check_listed_exist`

Comprueba que las listas están bien.


`lint_ruby`, `lint_shell` y `check_exec_bits`

Hacen las revisiones. Cuentan los fallos y siguen.


`warn_unlisted`

Avisa de los archivos que nadie revisa.


`show_summary`

Da el resumen y decide el código de salida.


`main "$@"`

Ejecuta `main` con los argumentos del script. `lint.sh` no usa ninguno, pero así todos los scripts de `tools/` tienen la misma forma.

### Cómo se ve

```text
[lint] OK     rubocop      Vagrantfile
[lint] OK     validate     Vagrantfile
[lint] OK     bash -n      scripts/server.sh
[lint] OK     shellcheck   scripts/server.sh
[lint] OK     bash -n      scripts/agent.sh
[lint] OK     shellcheck   scripts/agent.sh
[lint] OK     bash -n      tools/down.sh
[lint] OK     shellcheck   tools/down.sh
[lint] OK     bash -n      tools/lint.sh
[lint] OK     shellcheck   tools/lint.sh
[lint] OK     bash -n      tools/lib.sh
[lint] OK     shellcheck   tools/lib.sh
[lint] OK     ejecutable   tools/down.sh
[lint] OK     ejecutable   tools/lint.sh
[lint] revisados 6 archivos en: . scripts tools
[lint] todo correcto
```

### Comunicación

```mermaid
graph LR
    MK["make lint"]
    LINT["lint.sh<br/>check_listed_exist, lint_ruby, lint_shell,<br/>check_exec_bits, warn_unlisted, show_summary"]
    LIB["lib.sh<br/>log, die, require_cmd"]
    RUBO["rubocop<br/>y vagrant validate"]
    SHC["bash -n<br/>y shellcheck -x"]
    FIND["find<br/>solo para avisar"]
    VF["Vagrantfile"]
    SH["scripts de scripts/ y tools/"]
    TREE["todas las carpetas de p1<br/>menos .vagrant/"]

    MK --> LINT
    LINT --> LIB
    LINT -->|"lint_ruby"| RUBO
    RUBO --> VF
    LINT -->|"lint_shell"| SHC
    SHC --> SH
    LINT -->|"check_exec_bits: permiso de ejecución"| SH
    LINT -->|"warn_unlisted"| FIND
    FIND --> TREE

    classDef make fill:#f1f3f4,stroke:#5f6368,color:#202124;
    classDef tool fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef ext fill:#f3e8fd,stroke:#9334e6,color:#4a1a7a;
    classDef file fill:#e6f4ea,stroke:#1e8e3e,color:#1e4620;
    class MK make;
    class LINT,LIB tool;
    class RUBO,SHC,FIND ext;
    class VF,SH,TREE file;
```

Cómo se lee: `lint.sh` no revisa nada por sí mismo. Pide cada revisión a una herramienta externa (en morado), y cada herramienta mira sus archivos (en verde). `find` es la única que mira toda la carpeta sin lista, y solo sirve para avisar.

### Proceso

```mermaid
graph TD
    A(["make lint"])
    B["require_cmd<br/>rubocop, shellcheck, vagrant"]
    C{"¿Están las tres?"}
    D["check_listed_exist"]
    E{"¿Existen todos los<br/>archivos de las listas?"}
    F["lint_ruby<br/>rubocop y vagrant validate"]
    G["lint_shell<br/>bash -n y shellcheck -x"]
    H["check_exec_bits<br/>permiso de ejecución"]
    I["warn_unlisted<br/>AVISO, no cuenta"]
    J["show_summary<br/>archivos y carpetas revisados"]
    K{"¿FAILED vale 0?"}
    OK(["todo correcto<br/>código 0"])
    KO1(["die: código 1<br/>para antes de revisar"])
    KO2(["die: código 1<br/>tras revisarlo todo"])

    A --> B
    B --> C
    C -->|"Sí"| D
    C -->|"No: falta una"| KO1
    D --> E
    E -->|"Sí"| F
    E -->|"No: la lista está mal"| KO1
    F --> G
    G --> H
    H --> I
    I --> J
    J --> K
    K -->|"Sí"| OK
    K -->|"No: hay fallos"| KO2

    classDef step fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef ok fill:#e6f4ea,stroke:#1e8e3e,color:#1e4620;
    classDef ko fill:#fce8e6,stroke:#d93025,color:#5f1a14;
    class B,D,F,G,H,I,J step;
    class A,OK ok;
    class KO1,KO2 ko;
```

Cómo se lee: las revisiones (`lint_ruby`, `lint_shell` y `check_exec_bits`) nunca paran el script. Cada fallo suma 1 a `FAILED` y se sigue. Hay dos momentos en los que sí para: antes de revisar, si falta una herramienta o la lista está mal, y al final, si `FAILED` no vale 0.