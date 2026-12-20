#!/usr/bin/env bash


set -euo pipefail

# raíz de p2: la carpeta que contiene tools/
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
    make                  # el Makefile de cada parte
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
    yamllint              # make lint: los YAML de confs/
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
    HINT="Hay ${avail} MB disponibles; p2 usa 2048 MB (el server) y conviene dejar margen al host."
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
    advise "memoria disponible para p2 (3 GB)" check_memory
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