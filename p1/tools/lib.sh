# shellcheck shell=bash

# Funciones comunes de los scripts de tools/. No se ejecuta: se carga con "source"

LOG_TAG=$(basename "$0" .sh)

log()
{
    echo "[${LOG_TAG}] $*";
}
die()
{
    echo "[${LOG_TAG}] ERROR: $*" >&2; exit 1;
} 

# Requisitos 

require_cmd()
{
    local cmd
    for cmd in "$@"; do
        command -v "$cmd" >/dev/null 2>&1 || die "falta ${cmd}; prueba con: make setup"
    done
}

# vagrant 

vm_states()
{
    local out 
    out=$(vagrant status --machine-readable 2>/dev/null) || die "vagrant status ha fallado"
    echo "$out" | awk -F, '$3 == "state" {print $2, $4}'
}

# vms_not_in estado: las VMs que NO están en ese estado, en una sola línea

vms_not_in()
{
    vm_states | awk  -v state="$1" '$2 != state {print $1}' | xargs
}

# server_vm: la primera VM del Vagrantfile, que por convención es el server

server_vm()
{
    vm_states | awk 'NR == 1  {print $1}'
}