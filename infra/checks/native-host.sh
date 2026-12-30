#!/usr/bin/env bash
# make check-host con ENV=native: ¿puede esta máquina ejecutar el subject?
# No modifica nada. Sale con 1 si falta algo imprescindible.
#
# Lo imprescindible depende del provider:
#   libvirt     /dev/kvm usable, libvirtd accesible, plugin vagrant-libvirt
#   virtualbox  VBoxManage y Vagrant (sin root, make provision lo deja en .venv/bin)
# Y en los dos: espacio para boxes y discos, y que el token de p1 no lo
# pueda leer otro usuario (en el campus, sgoinfre se comparte).
#
# Variables (las pone el Makefile): NATIVE_PROVIDER, REPO.

set -uo pipefail

: "${REPO:?falta REPO}"
PROVIDER=${NATIVE_PROVIDER:-}
MIN_FREE_GB=${MIN_FREE_GB:-10}

fails=0
pass() { printf '  \033[32m✔\033[0m %s\n' "$*"; }
fail() { printf '  \033[31m✘\033[0m %s\n' "$*"; fails=$((fails + 1)); }
warn() { printf '  \033[33m!\033[0m %s\n' "$*"; }

printf '\033[1mHost native (%s)\033[0m\n' "$(uname -m) · $(. /etc/os-release 2>/dev/null && echo "$PRETTY_NAME")"

[ "$(uname -m)" = x86_64 ] && pass "arquitectura x86_64" \
  || warn "arquitectura $(uname -m): las boxes de VirtualBox y Vagrant de HashiCorp son x86_64"

if v=$(vagrant --version 2>/dev/null); then pass "$v"
else fail "falta vagrant (make provision; sin sudo lo deja en .venv/bin)"; fi

case "$PROVIDER" in
  libvirt)
    pass "provider libvirt (qemu:///system responde)"
    [ -r /dev/kvm ] && [ -w /dev/kvm ] && pass "/dev/kvm usable" \
      || fail "/dev/kvm no existe o no es accesible (en WSL: nestedVirtualization=true en .wslconfig)"
    vagrant plugin list 2>/dev/null | grep -q vagrant-libvirt && pass "plugin vagrant-libvirt" \
      || fail "falta el plugin vagrant-libvirt (make provision)"
    ;;
  virtualbox)
    pass "provider virtualbox ($(VBoxManage --version 2>/dev/null))"
    # VirtualBox no puede usar VT-x mientras otro hipervisor lo tiene: si KVM
    # está cargado y en uso, las VMs no arrancan ("VT-x is being used").
    if lsmod 2>/dev/null | grep -qE '^kvm_(intel|amd) .* [1-9]'; then
      warn "KVM está en uso: VirtualBox puede no arrancar las VMs mientras lo esté"
    fi
    ;;
  *)
    fail "no hay provider: ni libvirt (qemu:///system) ni VirtualBox (VBoxManage)"
    ;;
esac

# Espacio: boxes en VAGRANT_HOME y, con VirtualBox, discos en su carpeta de VMs.
free_gb() { df -Pk "$1" 2>/dev/null | awk 'NR==2 {printf "%d", $4 / 1048576}'; }
vh=${VAGRANT_HOME:-$HOME/.vagrant.d}
dirs=("$vh")
if [ "$PROVIDER" = virtualbox ]; then
  mf=$(VBoxManage list systemproperties 2>/dev/null | sed -n 's/^Default machine folder: *//p')
  [ -n "$mf" ] && dirs+=("$mf")
fi
for d in "${dirs[@]}"; do
  probe=$d; while [ ! -d "$probe" ]; do probe=$(dirname "$probe"); done
  gb=$(free_gb "$probe")
  if [ "${gb:-0}" -ge "$MIN_FREE_GB" ]; then pass "$d: ${gb} GB libres"
  else fail "$d: ${gb:-?} GB libres (hacen falta ~${MIN_FREE_GB}; en el campus: make IOT_DATA=/sgoinfre/<ruta>/iot-data ...)"; fi
done

# El token de p1 vive en p1/.vagrant/ (fuera de git, modo 600). Si el repo
# está en una carpeta que otros pueden recorrer y el token no es 600, otro
# usuario podría leerlo.
tok="$REPO/p1/.vagrant/k3s-agent-token"
if [ -f "$tok" ]; then
  mode=$(stat -c %a "$tok" 2>/dev/null || stat -f %Lp "$tok")
  [ "$mode" = 600 ] && pass "token de p1 con modo 600" || fail "token de p1 con modo $mode: debe ser 600 (chmod 600 $tok)"
fi
rmode=$(stat -c %a "$REPO" 2>/dev/null || stat -f %Lp "$REPO")
case "$rmode" in
  *00) pass "repo solo accesible por ti (modo $rmode)" ;;
  *)   warn "repo con modo $rmode: otros usuarios pueden recorrerlo (en sgoinfre: chmod 700 $REPO)" ;;
esac

if [ "$fails" -gt 0 ]; then
  printf '\n\033[31m%d comprobación(es) fallida(s).\033[0m\n' "$fails"; exit 1
fi
printf '\n\033[32mEsta máquina puede ejecutar el subject.\033[0m\n'
