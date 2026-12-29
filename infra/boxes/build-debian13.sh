#!/usr/bin/env bash
# Construye la box de Vagrant "iot/debian13" (provider libvirt) a partir de la
# imagen cloud oficial de Debian 13 y la añade a Vagrant.
#
# Se ejecuta DENTRO del host (capa 2), donde están Vagrant y libvirt:
#   make box            desde el portátil
#   infra/boxes/build-debian13.sh   dentro del host
#
# Por qué construirla y no descargarla (ADR-018):
#   - En arm64 no hay box de Debian para libvirt en el registro de Vagrant.
#   - El registro público de Vagrant cierra el 2026-12-31 (riesgo R1).
#   - Así la misma box, con el mismo nombre, sirve en arm64 y en amd64, y el
#     Vagrantfile de p1/p2 no tiene que saber en qué arquitectura corre.
#
# Variables opcionales:
#   FORCE=1          reconstruye aunque la box ya exista
#   DISK_GB=20       tamaño virtual del disco (qcow2 crece bajo demanda)
#   DEBIAN_DIR=...   carpeta de cloud.debian.org (por defecto, la última)

set -euo pipefail

BOX_NAME="iot/debian13"
DISK_GB="${DISK_GB:-20}"
DEBIAN_DIR="${DEBIAN_DIR:-https://cloud.debian.org/images/cloud/trixie/latest}"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/iot-boxes"

log()  { printf '\033[34m==>\033[0m %s\n' "$*"; }
die()  { printf '\033[31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

# ── Arquitectura ────────────────────────────────────────────────────
case "$(uname -m)" in
  aarch64) ARCH=arm64 ;;
  x86_64)  ARCH=amd64 ;;
  *)       die "arquitectura no soportada: $(uname -m)" ;;
esac
IMAGE="debian-13-genericcloud-${ARCH}.qcow2"

# ── Comprobaciones previas ──────────────────────────────────────────
for cmd in curl sha512sum qemu-img virt-customize vagrant tar; do
  command -v "$cmd" >/dev/null || die "falta '$cmd' (lo instala 'make provision')"
done

# libguestfs arranca un kernel del propio host para editar la imagen. Ubuntu
# deja /boot/vmlinuz-* legible solo por root y virt-customize falla con un
# error poco claro: mejor avisarlo antes.
kernel="/boot/vmlinuz-$(uname -r)"
[ -r "$kernel" ] || die "$kernel no es legible. Ejecuta: sudo chmod 0644 /boot/vmlinuz-*"

if vagrant box list | grep -q "^${BOX_NAME} " && [ "${FORCE:-0}" != 1 ]; then
  log "La box ${BOX_NAME} ya existe. Para reconstruirla: FORCE=1 $0"
  exit 0
fi

# Clave pública "insegura" de Vagrant: la que Vagrant usa en el primer
# arranque y sustituye enseguida por una clave nueva para cada VM. Se toma de
# la propia instalación de Vagrant, no de internet.
# '|| true': find devuelve error si algún directorio no es legible y, con
# pipefail, el script moriría aquí sin mensaje. El 'die' de abajo es quien
# decide si falta.
VAGRANT_PUB="$(find /usr /opt -path '*vagrant*/keys/vagrant.pub' 2>/dev/null | head -n1 || true)"
[ -n "$VAGRANT_PUB" ] || die "no encuentro keys/vagrant.pub en la instalación de Vagrant"

mkdir -p "$CACHE"
WORK="$(mktemp -d "$CACHE/build.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

# ── 1. Descargar y verificar la imagen ──────────────────────────────
# La imagen se guarda en caché; la suma SHA512 se descarga siempre y se
# comprueba siempre. Una imagen corrupta o cambiada a medias da errores
# extraños mucho más tarde (fallo silencioso), así que se corta aquí.
#
# El servidor de Debian a veces corta la conexión a mitad de la imagen
# (curl: error 56, "unexpected eof while reading"; diario 2026-12-15). Por
# eso se reintenta (--retry-all-errors incluye los cortes, --retry solo no)
# y se descarga a un .part que se reanuda (-C -) en vez de empezar de cero.
# Solo pasa a llamarse $IMAGE cuando la descarga termina.
RETRY=(--retry 5 --retry-delay 3 --retry-all-errors)
log "Descargando sumas SHA512 de $DEBIAN_DIR"
curl -fsSL "${RETRY[@]}" "$DEBIAN_DIR/SHA512SUMS" -o "$WORK/SHA512SUMS"
grep " ${IMAGE}\$" "$WORK/SHA512SUMS" > "$WORK/image.sha512" \
  || die "$IMAGE no aparece en SHA512SUMS"

if ! (cd "$CACHE" && sha512sum --status -c "$WORK/image.sha512" 2>/dev/null); then
  # Una imagen incompleta de una versión anterior del script: se reanuda.
  [ -f "$CACHE/$IMAGE" ] && mv "$CACHE/$IMAGE" "$CACHE/$IMAGE.part"
  log "Descargando $IMAGE"
  curl -fL --progress-bar "${RETRY[@]}" -C - "$DEBIAN_DIR/$IMAGE" -o "$CACHE/$IMAGE.part" \
    || die "no se pudo descargar $IMAGE (vuelve a ejecutar: se reanuda donde se quedó)"
  mv "$CACHE/$IMAGE.part" "$CACHE/$IMAGE"
  # Si la suma no coincide, la imagen está mal entera: se borra para que la
  # próxima vez no se intente reanudar sobre ella.
  (cd "$CACHE" && sha512sum --status -c "$WORK/image.sha512") \
    || { rm -f "$CACHE/$IMAGE"; die "la suma SHA512 de $IMAGE no coincide (borrada, vuelve a ejecutar)"; }
fi
log "Imagen verificada: $IMAGE"

# ── 2. Ficheros que se meten en la imagen ───────────────────────────
mkdir -p "$WORK/files"

# Nombres de interfaz clásicos (eth0, eth1). El subject pide la IP en eth1;
# con los nombres "predecibles" de systemd serían enp1s0, enp2s0...
cat > "$WORK/files/grub-iot.cfg" <<'EOF'
GRUB_CMDLINE_LINUX="$GRUB_CMDLINE_LINUX net.ifnames=0"
EOF

# Red de gestión: DHCP solo en eth0. Es la red por la que Vagrant entra por
# SSH. eth1 la configura Vagrant con la IP fija del Vagrantfile; si este
# fichero dijera "eth*", ganaría a la configuración de Vagrant y eth1 pediría
# DHCP en vez de usar su IP.
cat > "$WORK/files/10-eth0.network" <<'EOF'
[Match]
Name=eth0

[Network]
DHCP=yes
EOF

cat > "$WORK/files/sudoers-vagrant" <<'EOF'
vagrant ALL=(ALL) NOPASSWD:ALL
EOF

# ── 3. Personalizar la imagen ───────────────────────────────────────
# Se trabaja sobre una copia: la imagen de la caché queda intacta.
log "Preparando disco de ${DISK_GB} GB"
cp "$CACHE/$IMAGE" "$WORK/box.img"
qemu-img resize -q "$WORK/box.img" "${DISK_GB}G"

log "Personalizando la imagen (virt-customize, 1-2 min)"
export LIBGUESTFS_BACKEND=direct
customize=(
  # La partición raíz es la última del disco: crece hasta ocupar todo.
  --run-command 'growpart /dev/sda 1 && resize2fs /dev/sda1'

  # Sin cloud-init: no hay datasource (ni Azure ni NoCloud) y cada arranque
  # esperaría a buscar uno. Lo que hacía él (usuario, red) se hace aquí.
  --touch /etc/cloud/cloud-init.disabled

  --upload "$WORK/files/grub-iot.cfg:/etc/default/grub.d/50-iot.cfg"
  --run-command 'update-grub'
  --upload "$WORK/files/10-eth0.network:/etc/systemd/network/10-eth0.network"

  # Usuario vagrant: lo que Vagrant espera encontrar en cualquier box.
  --run-command 'useradd -m -s /bin/bash vagrant'
  --mkdir /home/vagrant/.ssh
  --upload "$VAGRANT_PUB:/home/vagrant/.ssh/authorized_keys"
  --run-command 'chown -R vagrant:vagrant /home/vagrant/.ssh'
  --chmod 0700:/home/vagrant/.ssh
  --chmod 0600:/home/vagrant/.ssh/authorized_keys
  --upload "$WORK/files/sudoers-vagrant:/etc/sudoers.d/vagrant"
  --chmod 0440:/etc/sudoers.d/vagrant

  # --upload conserva el uid del fichero de origen (el de quien ejecuta el
  # script, p. ej. 501). sudo ignora un sudoers que no sea de root ("is
  # owned by uid 501, should be 0") y Vagrant no puede poner hostname ni IP.
  --run-command 'chown root:root /etc/sudoers.d/vagrant /etc/default/grub.d/50-iot.cfg /etc/systemd/network/10-eth0.network'

  # rsync: para las carpetas sincronizadas de tipo rsync de Vagrant.
  --install rsync

  # Las actualizaciones automáticas bloquean apt justo cuando los scripts
  # de aprovisionamiento lo necesitan.
  --run-command 'systemctl disable unattended-upgrades.service apt-daily.timer apt-daily-upgrade.timer'

  # machine-id "uninitialized": marca el próximo arranque como el primero.
  #  - Cada VM genera su propio machine-id. Si dos VMs lo compartieran, el
  #    DHCP de libvirt les daría la MISMA IP en eth0 y K3s las vería como el
  #    mismo nodo.
  #  - systemd ejecuta las unidades con ConditionFirstBoot=yes, entre ellas
  #    sshd-keygen.service, que crea las claves de host de SSH (la imagen no
  #    trae ninguna: las creaba cloud-init). Un fichero vacío NO cuenta como
  #    primer arranque: sin claves, ssh.service falla y Vagrant espera hasta
  #    el timeout sin explicar por qué (diario 2026-12-07).
  --write /etc/machine-id:uninitialized
)
virt-customize -q -a "$WORK/box.img" "${customize[@]}"

# ── 4. Empaquetar en el formato de vagrant-libvirt ──────────────────
# Una box de libvirt es un tar con: box.img (qcow2), metadata.json y un
# Vagrantfile con los valores por defecto del provider para esta box.
cat > "$WORK/metadata.json" <<EOF
{"provider": "libvirt", "format": "qcow2", "virtual_size": ${DISK_GB}}
EOF

if [ "$ARCH" = arm64 ]; then
  # En arm64 no hay BIOS: la máquina "virt" de QEMU arranca con UEFI
  # (firmware AAVMF). Tampoco hay tarjeta gráfica VGA ni teclado/ratón PS/2,
  # que vagrant-libvirt añade por defecto pensando en x86.
  #
  # features = []: vagrant-libvirt pone por defecto acpi, apic y pae (x86).
  # Con 'loader' y sin 'nvram', declara el firmware como ROM y no como UEFI
  # con variables, y libvirt rechaza ACPI ("ACPI requires UEFI on this
  # architecture"). No se usa 'nvram' porque sería una ruta fija compartida
  # por todas las VMs de la box. Sin ACPI, el kernel arm64 arranca con el
  # device tree que genera QEMU.
  cat > "$WORK/Vagrantfile" <<'EOF'
Vagrant.configure("2") do |config|
  config.vm.provider :libvirt do |lv|
    lv.machine_arch  = "aarch64"
    lv.machine_type  = "virt"
    lv.cpu_mode      = "host-passthrough"
    lv.loader        = "/usr/share/AAVMF/AAVMF_CODE.fd"
    lv.graphics_type = "none"
    lv.video_type    = "none"
    lv.inputs        = []
    lv.features      = []
  end
end
EOF
else
  cat > "$WORK/Vagrantfile" <<'EOF'
Vagrant.configure("2") do |config|
end
EOF
fi

log "Empaquetando la box"
tar -C "$WORK" -czf "$WORK/iot-debian13.box" box.img metadata.json Vagrantfile

log "Añadiendo ${BOX_NAME} a Vagrant"
vagrant box add --force --name "$BOX_NAME" "$WORK/iot-debian13.box"

log "Listo: ${BOX_NAME} (${ARCH})"
