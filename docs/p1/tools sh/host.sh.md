# host.sh

Script que comprueba y prepara el sistema (Ubuntu 22.04, en WSL o instalado directamente) para levantar p1 con Vagrant y libvirt. Tiene dos modos: `check` solo mira, y `setup` arregla lo que falte. Todo lo que hace se puede hacer a mano: la tabla de pasos dice qué orden usaría cada uno.

### Cómo se usa

`make check` o `tools/host.sh check`

Comprueba el sistema sin cambiar nada.


`make setup` o `tools/host.sh setup`

Arregla lo que falte y vuelve a comprobarlo. Se puede repetir sin miedo: lo que ya está bien no se toca.


`make up`

Lanza `setup` antes de arrancar las VMs. Si el host no está listo, no arranca nada.

Se lanza con tu usuario, sin `sudo`. El script pide la contraseña solo en los pasos que la necesitan. Si se lanzara entero con `sudo`, el plugin de Vagrant y el `.bashrc` acabarían en la cuenta de root y no en la tuya.

### Códigos de salida

| Código | Significado | Qué hace `make up` |
|--------|-------------|------------------|
| 0      | El host está listo. | Arranca las VMs. |
| 1      | Algo falla y no se ha podido arreglar. | Para.            |
| 2      | Está arreglado, pero falta cerrar sesión para que se aplique. | Para hasta que cierres sesión. |

### El script

```bash
#!/usr/bin/env bash
#
# Comprueba y prepara el host para levantar p1 con Vagrant y libvirt.
#
#   tools/host.sh check   solo comprueba, no cambia nada
#   tools/host.sh setup   arregla lo que falte; se puede repetir sin miedo
#
# Cada paso mira cómo está el sistema de verdad: comprobar, si falta arreglar,
# y volver a comprobar. Se lanza con el usuario, sin sudo: el script pide sudo
# solo en los pasos que lo necesitan.
#
# Salida: 0 todo bien, 1 algo falla, 2 falta cerrar sesión para aplicar cambios.

set -euo pipefail

# raíz de p1: la carpeta que contiene tools/
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"

# funciones comunes
# shellcheck source=tools/lib.sh
. tools/lib.sh

# versiones probadas
VAGRANT_MIN="2.4"
PLUGIN_VERSION="0.12.2"

# paquetes que hacen falta antes de añadir el repositorio de HashiCorp
PKGS_BASE=(curl gnupg ca-certificates)

# paquetes del proyecto y para qué sirve cada uno
PKGS=(
    qemu-system-x86       # el emulador que ejecuta las VMs
    qemu-utils            # qemu-img: libvirt crea con él los discos de las VMs
    libvirt-daemon-system # el servicio libvirtd
    libvirt-clients       # virsh
    libvirt-dev           # cabeceras para compilar el plugin vagrant-libvirt
    build-essential       # compilador para el plugin
    ebtables              # filtrado en las redes de libvirt
    dnsmasq-base          # DHCP y DNS de las redes de libvirt
    cpu-checker           # kvm-ok
    vagrant               # del repositorio de HashiCorp
    rubocop               # make lint y make fmt
    shellcheck            # make lint
)

# repositorio de HashiCorp: su clave y su lista
KEYRING=/usr/share/keyrings/hashicorp-archive-keyring.gpg
REPO_LIST=/etc/apt/sources.list.d/hashicorp.list

# virsh sin -c: que use las VMs del sistema, las mismas que Vagrant
BASHRC="$HOME/.bashrc"
ENV_LINES=(
    "export LIBVIRT_DEFAULT_URI=qemu:///system"
)

# datos del sistema: ID, VERSION_ID, UBUNTU_CODENAME...
# shellcheck disable=SC1091
. /etc/os-release
# none (máquina física), wsl, kvm, microsoft...
VIRT=$(systemd-detect-virt 2>/dev/null || true)

# estado
MODE=check
FAILS=0
PENDING=()
HINT=""

# salida

ok()
{
    log "OK         $1"
}
fixing()
{
    log "ARREGLO    $1"
}
pending()
{
    log "PENDIENTE  $1"
}
notice()
{
    log "AVISO      $1"
    show_hint
}
fail()
{
    log "FALLO      $1"
    show_hint
    FAILS=$((FAILS + 1))
}

# la pista que ha dejado la última comprobación, si hay
show_hint()
{
    [ -z "$HINT" ] || echo "$HINT"
}

section()
{
    echo
    log "== $1"
}

is_wsl()
{
    [ "$VIRT" = wsl ]
}

# qué tiene que hacer el usuario para que su sesión vea los cambios
relogin_hint()
{
    if is_wsl; then
        echo "Cierra la distro de WSL. Desde PowerShell:"
        echo "    wsl --terminate ${WSL_DISTRO_NAME:-<nombre-de-la-distro>}"
        echo "Después vuelve a abrir la terminal (y VS Code, si lo usas)."
    elif [ -n "${SSH_CONNECTION:-}" ]; then
        echo "Escribe exit y vuelve a conectar por SSH."
    else
        echo "Cierra la sesión del escritorio y vuelve a entrar, o reinicia."
        echo "Abrir otra terminal no basta."
    fi
}

# el motor: comprobar, arreglar, volver a comprobar

# step "descripción" función_que_comprueba [función_que_arregla]
step()
{
    local desc=$1
    local check=$2
    local fix=${3:-}
    local before
    HINT=""
    if "$check"; then
        ok "$desc"
        return 0
    fi
    if [ "$MODE" = setup ] && [ -n "$fix" ]; then
        fixing "$desc"
        before=${#PENDING[@]}
        "$fix"
        HINT=""
        if "$check"; then
            ok "$desc"
            return 0
        fi
        # el arreglo está hecho, pero solo se aplica tras cerrar sesión
        if [ "${#PENDING[@]}" -gt "$before" ]; then
            pending "$desc"
            return 0
        fi
    fi
    fail "$desc"
}

# advise "descripción" función_que_comprueba: avisa, pero no cuenta como fallo
advise()
{
    HINT=""
    if "$2"; then
        ok "$1"
    else
        notice "$1"
    fi
}

finish()
{
    echo
    if [ "$FAILS" -gt 0 ]; then
        log "FALLO: ${FAILS} comprobaciones sin resolver"
        [ "$MODE" = setup ] || log "prueba con: make setup"
    fi
    if [ "${#PENDING[@]}" -gt 0 ]; then
        log "FALTA UN PASO MANUAL para que se apliquen los cambios:"
        printf '    %s\n' "${PENDING[@]}"
        relogin_hint
        log "luego comprueba con: make check"
    fi
    [ "$FAILS" -eq 0 ] || exit 1
    [ "${#PENDING[@]}" -eq 0 ] || exit 2
    log "OK: el host está listo"
}

# sin lo imprescindible no tiene sentido seguir comprobando
stop_if_blocked()
{
    if [ "$FAILS" -gt 0 ] || [ "${#PENDING[@]}" -gt 0 ]; then
        finish
    fi
}

# utilidades

# imprime los paquetes de la lista que no están instalados
missing_pkgs()
{
    local pkg
    for pkg in "$@"; do
        # shellcheck disable=SC2016
        dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q 'install ok installed' || echo "$pkg"
    done
}

apt_install()
{
    sudo apt-get update -qq
    sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y -q "$@"
}

in_group_session()
{
    id -nG | tr ' ' '\n' | grep -qx libvirt
}

# imprescindible

check_not_root()
{
    if [ "$(id -u)" -ne 0 ]; then return 0; fi
    HINT="Lánzalo con tu usuario, sin sudo: el script pide sudo cuando lo necesita."
    return 1
}

check_ubuntu()
{
    if [ "${ID:-}" = ubuntu ]; then return 0; fi
    HINT="Este script es para Ubuntu. Aquí hay: ${PRETTY_NAME:-desconocido}."
    return 1
}

check_ubuntu_version()
{
    if [ "${VERSION_ID:-}" = "22.04" ]; then return 0; fi
    HINT="Probado en 22.04; aquí hay ${VERSION_ID:-desconocida}. Debería funcionar, pero no está comprobado."
    return 1
}

check_arch()
{
    if [ "$(uname -m)" = x86_64 ]; then return 0; fi
    HINT="Las boxes de este proyecto son x86_64. En ARM (Mac M1-M4, portátiles ARM)
no se pueden acelerar, solo emular: usa una máquina x86_64."
    return 1
}

check_cpu_virt()
{
    if grep -qE 'vmx|svm' /proc/cpuinfo; then return 0; fi
    case "$VIRT" in
        none)
            HINT="Activa la virtualización en la BIOS/UEFI (Intel VT-x o AMD SVM)."
            ;;
        wsl)
            HINT="Activa la virtualización anidada de WSL (solo Windows 11):
en %UserProfile%\\.wslconfig pon [wsl2] y nestedVirtualization=true,
y después, desde PowerShell: wsl --shutdown"
            ;;
        "")
            HINT="La CPU no ofrece virtualización (ni vmx de Intel ni svm de AMD)."
            ;;
        *)
            HINT="Estás dentro de una VM (${VIRT}): activa la virtualización anidada en su
hipervisor. Desde dentro de la VM no se puede."
            ;;
    esac
    return 1
}

check_systemd()
{
    if [ "$(ps -p 1 -o comm=)" = systemd ]; then return 0; fi
    if is_wsl; then
        HINT="WSL arranca sin systemd: hace falta systemd=true en /etc/wsl.conf."
    else
        HINT="libvirt necesita systemd como PID 1."
    fi
    return 1
}

fix_systemd()
{
    # fuera de WSL no hay arreglo automático
    if ! is_wsl; then return 0; fi
    if grep -qE '^[[:space:]]*systemd[[:space:]]*=' /etc/wsl.conf 2>/dev/null; then
        sudo sed -i -E 's/^[[:space:]]*systemd[[:space:]]*=.*/systemd=true/' /etc/wsl.conf
    elif grep -q '^\[boot\]' /etc/wsl.conf 2>/dev/null; then
        sudo sed -i '/^\[boot\]/a systemd=true' /etc/wsl.conf
    else
        printf '[boot]\nsystemd=true\n' | sudo tee -a /etc/wsl.conf >/dev/null
    fi
    PENDING+=("He activado systemd en /etc/wsl.conf; WSL solo lo lee al arrancar la distro.")
}

check_kvm_dev()
{
    if [ -c /dev/kvm ]; then return 0; fi
    HINT="No existe /dev/kvm: el módulo de KVM no está cargado."
    return 1
}

fix_kvm_dev()
{
    if grep -q vmx /proc/cpuinfo; then
        sudo modprobe kvm_intel
    else
        sudo modprobe kvm_amd
    fi
}

# paquetes

check_pkgs_base()
{
    local missing
    missing=$(missing_pkgs "${PKGS_BASE[@]}" | xargs)
    if [ -z "$missing" ]; then return 0; fi
    HINT="Faltan: ${missing}"
    return 1
}

fix_pkgs_base()
{
    local missing
    mapfile -t missing < <(missing_pkgs "${PKGS_BASE[@]}")
    apt_install "${missing[@]}"
}

check_hashicorp_repo()
{
    if [ -s "$KEYRING" ] && grep -qs 'apt.releases.hashicorp.com' "$REPO_LIST"; then return 0; fi
    HINT="Falta el repositorio oficial de HashiCorp (el Vagrant de Ubuntu es demasiado antiguo)."
    return 1
}

fix_hashicorp_repo()
{
    local arch
    local codename
    arch=$(dpkg --print-architecture)
    codename=${UBUNTU_CODENAME:-$VERSION_CODENAME}
    # --yes: sin él, gpg pregunta si sobrescribe y el script se quedaría esperando
    curl -fsSL https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor --yes -o "$KEYRING"
    echo "deb [arch=${arch} signed-by=${KEYRING}] https://apt.releases.hashicorp.com ${codename} main" | sudo tee "$REPO_LIST" >/dev/null
}

check_pkgs()
{
    local missing
    missing=$(missing_pkgs "${PKGS[@]}" | xargs)
    if [ -z "$missing" ]; then return 0; fi
    HINT="Faltan: ${missing}"
    return 1
}

fix_pkgs()
{
    local missing
    mapfile -t missing < <(missing_pkgs "${PKGS[@]}")
    apt_install "${missing[@]}"
}

# si ya había un Vagrant antiguo de Ubuntu, el paso anterior lo da por bueno
check_vagrant_version()
{
    local version
    # shellcheck disable=SC2016
    version=$(dpkg-query -W -f='${Version}' vagrant 2>/dev/null || true)
    if [ -n "$version" ] && dpkg --compare-versions "$version" ge "$VAGRANT_MIN"; then return 0; fi
    HINT="Vagrant ${version:-no instalado}: hace falta ${VAGRANT_MIN} o superior, del repositorio de HashiCorp."
    return 1
}

fix_vagrant_version()
{
    apt_install vagrant
}

# configuración

check_libvirtd()
{
    # en algunas versiones libvirtd se apaga si no se usa y lo despierta su socket
    if systemctl is-active --quiet libvirtd || systemctl is-active --quiet libvirtd.socket; then return 0; fi
    HINT="El servicio libvirtd no está en marcha."
    return 1
}

fix_libvirtd()
{
    sudo systemctl enable --now libvirtd
}

check_group_member()
{
    if id -nG "$(id -un)" | tr ' ' '\n' | grep -qx libvirt; then return 0; fi
    HINT="Tu usuario no está en el grupo libvirt: sin él no puede manejar las VMs del sistema."
    return 1
}

fix_group_member()
{
    sudo usermod -aG libvirt "$(id -un)"
}

check_group_session()
{
    if in_group_session; then return 0; fi
    HINT="Estás en el grupo libvirt, pero esta sesión todavía no lo ve."
    return 1
}

# no hay nada que arreglar desde aquí: solo queda cerrar sesión
fix_group_session()
{
    PENDING+=("Estás en el grupo libvirt, pero esta sesión todavía no lo ve.")
}

check_plugin()
{
    if vagrant plugin list 2>/dev/null | grep -q '^vagrant-libvirt '; then return 0; fi
    HINT="Falta el plugin vagrant-libvirt."
    return 1
}

fix_plugin()
{
    # se compila al instalarse: por eso libvirt-dev y build-essential van antes
    vagrant plugin install vagrant-libvirt --plugin-version "$PLUGIN_VERSION"
}

check_bashrc()
{
    local line
    for line in "${ENV_LINES[@]}"; do
        if ! grep -qxF "$line" "$BASHRC" 2>/dev/null; then
            HINT="Falta en ~/.bashrc: ${line}"
            return 1
        fi
    done
    return 0
}

fix_bashrc()
{
    {
        echo ""
        echo "# >>> inception-of-things: virsh con las VMs del sistema >>>"
        printf '%s\n' "${ENV_LINES[@]}"
        echo "# <<< inception-of-things <<<"
    } >>"$BASHRC"
    # basta con una terminal nueva: no frena el make up, que no lo necesita
    echo "para usar virsh en esta terminal: source ~/.bashrc"
}

# prueba final

check_kvm_ok()
{
    if kvm-ok >/dev/null 2>&1; then return 0; fi
    HINT=$(kvm-ok 2>&1 | tail -n 2)
    return 1
}

check_virsh()
{
    if virsh -c qemu:///system list >/dev/null 2>&1; then return 0; fi
    HINT="virsh no puede hablar con libvirt (qemu:///system)."
    return 1
}

check_memory()
{
    local avail
    avail=$(awk '/MemAvailable/ {print int($2 / 1024)}' /proc/meminfo)
    if [ "$avail" -ge 3072 ]; then return 0; fi
    HINT="Hay ${avail} MB disponibles; p1 usa 2560 MB (2048 el server y 512 el agente)."
    return 1
}

# secciones

check_essentials()
{
    section "imprescindible"
    step "sin sudo: lo ejecuta tu usuario" check_not_root
    step "Ubuntu" check_ubuntu
    advise "Ubuntu 22.04, la versión probada" check_ubuntu_version
    step "arquitectura x86_64" check_arch
    step "virtualización en la CPU (vmx o svm)" check_cpu_virt
    step "systemd como PID 1" check_systemd fix_systemd
    step "/dev/kvm" check_kvm_dev fix_kvm_dev
}

check_packages()
{
    section "paquetes"
    step "paquetes base (curl, gnupg)" check_pkgs_base fix_pkgs_base
    step "repositorio de HashiCorp" check_hashicorp_repo fix_hashicorp_repo
    step "paquetes del proyecto" check_pkgs fix_pkgs
    step "Vagrant ${VAGRANT_MIN} o superior" check_vagrant_version fix_vagrant_version
}

check_config()
{
    section "configuración"
    step "servicio libvirtd" check_libvirtd fix_libvirtd
    step "usuario en el grupo libvirt" check_group_member fix_group_member
    step "grupo libvirt activo en esta sesión" check_group_session fix_group_session
    step "plugin vagrant-libvirt" check_plugin fix_plugin
    step "LIBVIRT_DEFAULT_URI en ~/.bashrc" check_bashrc fix_bashrc
}

check_final()
{
    section "prueba final"
    step "kvm-ok: KVM se puede usar" check_kvm_ok
    # sin el grupo en la sesión, virsh fallaría seguro: ya está avisado arriba
    if in_group_session; then
        step "virsh habla con libvirt" check_virsh
    fi
    advise "memoria disponible para p1 (3 GB)" check_memory
}

main()
{
    MODE=${1:-check}
    case "$MODE" in
        check | setup) ;;
        *) die "uso: tools/host.sh check|setup" ;;
    esac
    log "modo: ${MODE}"
    check_essentials
    stop_if_blocked
    check_packages
    check_config
    check_final
    finish
}

main "$@"
```

### Los pasos y cómo hacerlos a mano

| Sección | Paso | Qué comprueba | Arreglo de `setup` (lo que harías a mano) | ¿Hay que cerrar sesión? |
|---------|------|---------------|-----------------------------------------|-------------------------|
| imprescindible | Sin sudo | Que no lo lanza root. | Ninguno: lánzalo con tu usuario.        |                         |
| imprescindible | Ubuntu | `ID` de `/etc/os-release`. | Ninguno.                                |                         |
| imprescindible | Ubuntu 22.04 | `VERSION_ID`. | Ninguno: solo avisa.                    |                         |
| imprescindible | x86_64 | `uname -m`.   | Ninguno.                                |                         |
| imprescindible | Virtualización en la CPU | `vmx` o `svm` en `/proc/cpuinfo`. | Ninguno: según dónde estés, BIOS, `.wslconfig` o hipervisor. |                         |
| imprescindible | systemd | El proceso 1 es systemd. | En WSL, `systemd=true` en `/etc/wsl.conf`. | Sí: `wsl --terminate`   |
| imprescindible | `/dev/kvm` | Que existe.   | `sudo modprobe kvm_intel` o `kvm_amd`.  |                         |
| paquetes | Paquetes base | `dpkg-query`. | `sudo apt-get install curl gnupg ca-certificates` |                         |
| paquetes | Repositorio de HashiCorp | La clave y la lista en su sitio. | `curl` de la clave, `gpg --dearmor` y `tee` de la lista. |                         |
| paquetes | Paquetes del proyecto | `dpkg-query`. | `sudo apt-get install` de los que falten. |                         |
| paquetes | Vagrant 2.4 o superior | `dpkg --compare-versions`. | `sudo apt-get install vagrant`          |                         |
| configuración | libvirtd | `systemctl is-active`. | `sudo systemctl enable --now libvirtd`  |                         |
| configuración | Usuario en el grupo libvirt | Los grupos de la cuenta. | `sudo usermod -aG libvirt $USER`        |                         |
| configuración | Grupo activo en la sesión | Los grupos de esta sesión. | Ninguno: cerrar sesión.                 | Sí                      |
| configuración | Plugin vagrant-libvirt | `vagrant plugin list`. | `vagrant plugin install vagrant-libvirt --plugin-version 0.12.2` |                         |
| configuración | `LIBVIRT_DEFAULT_URI` | La línea en `~/.bashrc`. | Añadir el bloque al `~/.bashrc`.        | No: basta otra terminal |
| prueba final | kvm-ok | `kvm-ok`.     | Ninguno.                                |                         |
| prueba final | virsh | `virsh -c qemu:///system list`. | Ninguno.                                |                         |
| prueba final | Memoria | `MemAvailable` de 3072 MB o más. | Ninguno: solo avisa.                    |                         |

### Cabecera y datos

`ROOT=...`, `cd "$ROOT"` y `. tools/lib.sh`

Son iguales que en el resto de scripts de `tools/`. `host.sh` usa `log` y `die` de `lib.sh`.

`VAGRANT_MIN="2.4"`

Versión mínima de Vagrant. La de los repositorios de Ubuntu 22.04 es la 2.2.19, demasiado antigua para el plugin.

`PLUGIN_VERSION="0.12.2"`

Versión fija del plugin, la que está probada. Si se instalara siempre la última, un cambio de versión podría romper el proyecto sin tocar nada.

`PKGS_BASE=(curl gnupg ca-certificates)`

Lo que hace falta antes del repositorio de HashiCorp: `curl` descarga la clave, `gnupg` la convierte y `ca-certificates` permite las descargas por HTTPS.

`PKGS=( ... )`

Los paquetes del proyecto, uno por línea y con un comentario que dice para qué sirve cada uno.

`KEYRING=...` y `REPO_LIST=...`

Dónde se guardan la clave de HashiCorp y la lista de su repositorio.

`ENV_LINES=( "export LIBVIRT_DEFAULT_URI=qemu:///system" )`

La línea que se añade al `~/.bashrc`. Sin ella, `virsh` usa las VMs del usuario (`qemu:///session`) y no ve las que crea Vagrant, que son las del sistema. `VAGRANT_DEFAULT_PROVIDER` ya no va aquí, porque lo fija el Vagrantfile.

`. /etc/os-release`

Carga variables del sistema como `ID=ubuntu`, `VERSION_ID=22.04` o `UBUNTU_CODENAME=jammy`. Es el mismo `.` que con `lib.sh`. Lleva `disable=SC1091` porque shellcheck no puede leer ese archivo.

`VIRT=$(systemd-detect-virt 2>/dev/null || true)`

Dice dónde corre el script: `none` en una máquina física, `wsl` en WSL o el nombre del hipervisor dentro de una VM. Las pistas lo usan para dar el consejo adecuado. El `|| true` está porque en una máquina física la orden devuelve código 1, y `set -e` pararía el script.

`MODE=check`, `FAILS=0`, `PENDING=()` y `HINT=""`

El estado del script:

* el modo;
* cuántos fallos hay;
* la lista de lo que solo se aplica tras cerrar sesión;
* la pista que ha dejado la última comprobación.

### Salida

`ok`, `fixing`, `pending`, `notice` y `fail`

Escriben una línea con su etiqueta (OK, ARREGLO, PENDIENTE, AVISO o FALLO) usando `log`. `notice` y `fail` enseñan además la pista, y `fail` suma 1 a `FAILS`.

`[ -z "$HINT" ] || echo "$HINT"`

En `show_hint`: si hay pista, la imprime.

`section`

Deja una línea en blanco y escribe el título de la sección.

`relogin_hint`

Dice cómo cerrar sesión según dónde estés:

* en WSL, `wsl --terminate` con el nombre de tu distro;
* por SSH, salir y volver a conectar;
* en un escritorio, cerrar la sesión, porque abrir otra terminal no basta.

### El motor

`step` hace lo mismo que harías tú a mano:

```text
¿está bien? ── sí ──> OK
     │ no
¿modo setup y hay arreglo? ── no ──> FALLO
     │ sí
ARREGLO → ¿está bien ahora? ── sí ──> OK
               │ no
     ¿quedó pendiente de cerrar sesión? ── sí ──> PENDIENTE
               │ no
             FALLO
```

`local desc=$1`, `local check=$2` y `local fix=${3:-}`

La descripción, el nombre de la función que comprueba y el de la que arregla. El arreglo es opcional: `${3:-}` lo deja vacío si no se pasa.

`HINT=""`

Borra la pista anterior, para que no se mezclen las de dos pasos.

`if "$check"; then`

Ejecuta la función cuyo nombre lleva la variable. Así se le pasa una función a otra: `step "Ubuntu" check_ubuntu`.

`if [ "$MODE" = setup ] && [ -n "$fix" ]; then`

Solo arregla en modo `setup` y si el paso tiene arreglo.

`before=${#PENDING[@]}`

Cuenta los pendientes antes de arreglar, para saber después si el arreglo ha añadido alguno.

`"$fix"` y luego otra vez `if "$check"; then`

Arregla y vuelve a comprobar. No da el arreglo por bueno: lo que cuenta es cómo queda el sistema.

`if [ "${#PENDING[@]}" -gt "$before" ]; then`

Si la comprobación sigue fallando pero el arreglo ha dejado un pendiente, no es un fallo: está hecho y solo falta cerrar sesión.

`fail "$desc"`

Si no se ha podido arreglar, cuenta el fallo.

`advise`

Es un `step` que solo avisa: no suma a `FAILS`. Se usa para la versión de Ubuntu y para la memoria.

`finish`

Escribe el resumen y decide el código de salida: 1 si hay fallos, 2 si hay pendientes y 0 si todo está bien. Con pendientes, dice qué falta y cómo cerrar sesión.

`stop_if_blocked`

Si falla algo imprescindible, termina con el resumen. Por ejemplo, sin virtualización en la CPU no tiene sentido instalar paquetes.

### Utilidades

`dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q 'install ok installed' || echo "$pkg"`

En `missing_pkgs`: pregunta al sistema de paquetes si cada paquete está instalado e imprime los que faltan. Es mucho más rápido que lanzar `apt` para comprobarlo. El `disable=SC2016` es porque `${Status}` va entre comillas simples a propósito: lo rellena `dpkg-query`, no bash.

`sudo apt-get update -qq`

En `apt_install`: actualiza la lista de paquetes sin enseñar la salida.

`sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y -q "$@"`

Instala sin preguntar nada, para que el script no se quede esperando una respuesta.

`id -nG | tr ' ' '\n' | grep -qx libvirt`

En `in_group_session`: mira si la sesión actual ve el grupo libvirt. `id -nG` da los grupos de la sesión, y `tr` los pone uno por línea para que `grep -x` busque el nombre exacto.

### Las comprobaciones

Todas siguen la misma forma. Si está bien, `return 0`. Si no, dejan la pista en `HINT` y hacen `return 1`. Los arreglos se llaman `fix_` más el mismo nombre que su comprobación.

`case "$VIRT" in`

En `check_cpu_virt`: si la CPU no ofrece virtualización, la pista depende de dónde estés. En una máquina física hay que mirar la BIOS, en WSL el `.wslconfig` y dentro de una VM su hipervisor.

`fix_systemd`

En WSL activa systemd en `/etc/wsl.conf`, en cualquiera de los tres casos: si la línea ya existe, la cambia; si existe la sección `[boot]`, la añade dentro; si no hay nada, añade las dos. Deja un pendiente, porque WSL solo lee ese archivo al arrancar la distro.

`sudo modprobe kvm_intel` o `kvm_amd`

En `fix_kvm_dev`: carga el módulo de KVM que corresponde a la CPU, y con él aparece `/dev/kvm`.

`mapfile -t missing < <(missing_pkgs ...)`

En `fix_pkgs_base` y `fix_pkgs`: guarda en un array los paquetes que faltan, para instalar solo esos.

`curl -fsSL https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor --yes -o "$KEYRING"`

En `fix_hashicorp_repo`: descarga la clave de HashiCorp y la convierte al formato de apt. Sin `--yes`, gpg preguntaría si sobrescribe la clave y el script se quedaría esperando.

`echo "deb [arch=${arch} signed-by=${KEYRING}] ... ${codename} main" | sudo tee "$REPO_LIST"`

Añade el repositorio. `signed-by` hace que esa clave solo valga para ese repositorio, y `codename` es el nombre de la versión de Ubuntu (`jammy` en la 22.04).

`dpkg --compare-versions "$version" ge "$VAGRANT_MIN"`

En `check_vagrant_version`: compara versiones como lo hace apt (2.4.9 es mayor o igual que 2.4). Este paso existe porque, si ya había un Vagrant antiguo de Ubuntu, el paso de paquetes lo daría por bueno.

`systemctl is-active --quiet libvirtd || systemctl is-active --quiet libvirtd.socket`

En `check_libvirtd`: en algunas versiones, libvirtd se apaga si no se usa y lo despierta su socket. Cualquiera de los dos vale.

`id -nG "$(id -un)"` frente a `id -nG`

`check_group_member` pregunta por la cuenta, que se lee de `/etc/group`. `check_group_session` pregunta por la sesión actual. Justo después de un `usermod -aG`, la cuenta ya está en el grupo y la sesión todavía no, porque los grupos se leen al entrar. De ahí sale el PENDIENTE.

`vagrant plugin install vagrant-libvirt --plugin-version "$PLUGIN_VERSION"`

En `fix_plugin`: el plugin se compila al instalarse. Por eso `libvirt-dev` y `build-essential` se instalan antes. Va sin `sudo`, porque el plugin es de tu usuario.

`grep -qxF "$line" "$BASHRC"`

En `check_bashrc`: busca la línea exacta (`-x`) y como texto literal, no como patrón (`-F`). Es lo que hace idempotente el arreglo: si la línea ya está, no se vuelve a añadir.

`fix_bashrc`

Añade la línea dentro de un bloque con marcas de inicio y fin, para que se vea quién la puso. No deja pendiente: para usar `virsh` en la terminal abierta basta con `source ~/.bashrc`, y `make up` no la necesita.

`HINT=$(kvm-ok 2>&1 | tail -n 2)`

En `check_kvm_ok`: si falla, la pista son las dos últimas líneas de `kvm-ok`, que dicen el motivo.

`virsh -c qemu:///system list`

En `check_virsh`: lleva `-c` explícito para no depender del `.bashrc`.

`awk '/MemAvailable/ {print int($2 / 1024)}' /proc/meminfo`

En `check_memory`: la memoria disponible en MB. p1 usa 2560 MB (2048 el server y 512 el agente), y se pide algo de margen: 3072 MB.

### Secciones y main

`check_essentials`, `check_packages`, `check_config` y `check_final`

Cada sección es una lista de `step` en orden. El orden importa: los paquetes van antes del plugin, porque el plugin se compila con ellos.

`if in_group_session; then step "virsh habla con libvirt" check_virsh; fi`

En `check_final`: si la sesión no ve el grupo, `virsh` fallaría seguro, y ese problema ya está avisado arriba.

`MODE=${1:-check}`

En `main`: el modo es el primer argumento. Sin argumento, `check`.

`case "$MODE" in check | setup) ;; *) die "uso: ..." ;; esac`

Solo acepta `check` o `setup`. Cualquier otra cosa para con el mensaje de uso.

`check_essentials` y luego `stop_if_blocked`

Lo imprescindible primero. Si falla, no se sigue.

`check_packages`, `check_config`, `check_final` y `finish`

El resto de secciones y el resumen final.

### Salida esperada

Host listo (`make check`):

```text
[host] modo: check

[host] == imprescindible
[host] OK         sin sudo: lo ejecuta tu usuario
[host] OK         Ubuntu
[host] OK         Ubuntu 22.04, la versión probada
[host] OK         arquitectura x86_64
[host] OK         virtualización en la CPU (vmx o svm)
[host] OK         systemd como PID 1
[host] OK         /dev/kvm

[host] == paquetes
[host] OK         paquetes base (curl, gnupg)
[host] OK         repositorio de HashiCorp
[host] OK         paquetes del proyecto
[host] OK         Vagrant 2.4 o superior

[host] == configuración
[host] OK         servicio libvirtd
[host] OK         usuario en el grupo libvirt
[host] OK         grupo libvirt activo en esta sesión
[host] OK         plugin vagrant-libvirt
[host] OK         LIBVIRT_DEFAULT_URI en ~/.bashrc

[host] == prueba final
[host] OK         kvm-ok: KVM se puede usar
[host] OK         virsh habla con libvirt
[host] OK         memoria disponible para p1 (3 GB)

[host] OK: el host está listo
```

Código 0.

Falta algo (`make check`). Recortado: solo las líneas que cambian:

```text
[host] == configuración
...
[host] FALLO      LIBVIRT_DEFAULT_URI en ~/.bashrc
Falta en ~/.bashrc: export LIBVIRT_DEFAULT_URI=qemu:///system
...
[host] FALLO: 1 comprobaciones sin resolver
[host] prueba con: make setup
```

Código 1.

`make setup` lo arregla. Recortado:

```text
[host] == configuración
...
[host] ARREGLO    LIBVIRT_DEFAULT_URI en ~/.bashrc
para usar virsh en esta terminal: source ~/.bashrc
[host] OK         LIBVIRT_DEFAULT_URI en ~/.bashrc
...
[host] OK: el host está listo
```

Código 0.

Falta cerrar sesión (`make setup`, con una sesión que todavía no ve el grupo libvirt). Recortado:

```text
[host] == configuración
[host] OK         servicio libvirtd
[host] OK         usuario en el grupo libvirt
[host] ARREGLO    grupo libvirt activo en esta sesión
[host] PENDIENTE  grupo libvirt activo en esta sesión
...
[host] FALTA UN PASO MANUAL para que se apliquen los cambios:
    Estás en el grupo libvirt, pero esta sesión todavía no lo ve.
Cierra la distro de WSL. Desde PowerShell:
    wsl --terminate Ubuntu-22.04
Después vuelve a abrir la terminal (y VS Code, si lo usas).
[host] luego comprueba con: make check
```

Código 2. Fíjate en que en este caso falta la línea de `virsh`: sin el grupo en la sesión, esa comprobación se salta.

### Comunicación

```mermaid
graph LR
    MK["make check<br/>make setup"]
    HOST["host.sh<br/>step, advise, finish"]
    LIB["lib.sh<br/>log, die"]
    APT["apt y dpkg<br/>paquetes y repositorio de HashiCorp"]
    SYS["systemd<br/>libvirtd y /etc/wsl.conf"]
    KER["kernel<br/>/dev/kvm"]
    ACC["tu cuenta<br/>grupo libvirt y .bashrc"]
    VAG["Vagrant<br/>plugin vagrant-libvirt"]
    USER["tú<br/>cerrar sesión si queda algo pendiente"]

    MK --> HOST
    HOST --> LIB
    HOST -->|"sudo apt-get, sudo gpg, sudo tee"| APT
    HOST -->|"sudo systemctl, sudo sed"| SYS
    HOST -->|"sudo modprobe"| KER
    HOST -->|"sudo usermod y añadir al .bashrc"| ACC
    HOST -->|"vagrant plugin install, sin sudo"| VAG
    HOST -.->|"código 2"| USER

    classDef make fill:#f1f3f4,stroke:#5f6368,color:#202124;
    classDef tool fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef sys fill:#f3e8fd,stroke:#9334e6,color:#4a1a7a;
    classDef acc fill:#e6f4ea,stroke:#1e8e3e,color:#1e4620;
    classDef user fill:#fef7e0,stroke:#f9ab00,color:#7a4f01;
    class MK make;
    class HOST,LIB tool;
    class APT,SYS,KER sys;
    class ACC,VAG acc;
    class USER user;
```

Cómo se lee:

* En morado está lo que es de todo el sistema, y por eso necesita `sudo`.
* En verde está lo que es de tu usuario. El grupo lo cambia `sudo usermod`, pero el plugin y el `.bashrc` van sin `sudo`: por eso el script no se lanza entero como root.
* La flecha de puntos es lo único que el script no puede hacer por ti: cerrar sesión.

### Proceso

```mermaid
graph TD
    A(["make check o make setup"])
    B{"¿Modo válido?"}
    C["imprescindible<br/>usuario, Ubuntu, x86_64, CPU, systemd, /dev/kvm"]
    D{"¿Algo bloquea?"}
    E["paquetes<br/>base, repositorio, proyecto, Vagrant 2.4"]
    F["configuración<br/>libvirtd, grupo, plugin, .bashrc"]
    G["prueba final<br/>kvm-ok, virsh, memoria"]
    H["finish"]
    I{"¿Hay fallos?"}
    J{"¿Hay pendientes?"}
    OK(["host listo<br/>código 0"])
    KO(["fallo<br/>código 1"])
    PEND(["cerrar sesión y make check<br/>código 2"])

    A --> B
    B -->|"No"| KO
    B -->|"Sí"| C
    C --> D
    D -->|"Sí"| H
    D -->|"No"| E
    E --> F
    F --> G
    G --> H
    H --> I
    I -->|"Sí"| KO
    I -->|"No"| J
    J -->|"Sí"| PEND
    J -->|"No"| OK

    classDef step fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef ok fill:#e6f4ea,stroke:#1e8e3e,color:#1e4620;
    classDef ko fill:#fce8e6,stroke:#d93025,color:#5f1a14;
    classDef pend fill:#fef7e0,stroke:#f9ab00,color:#7a4f01;
    class C,E,F,G,H step;
    class A,OK ok;
    class KO ko;
    class PEND pend;
```

Cómo se lee: cada caja azul es una serie de pasos, y cada paso sigue el esquema del motor (comprobar, arreglar en `setup` y volver a comprobar). Si falla lo imprescindible, se salta directamente al resumen. Al final, `finish` decide entre tres salidas, y la amarilla frena `make up` hasta que cierres sesión.