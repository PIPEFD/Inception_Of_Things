#!/usr/bin/env bash

set -euo pipefail

# Raiz de la carpeta 

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

cd "$ROOT"

# funciones lib.sh

#shellcheck source=tools/lib.sh

. tools/lib.sh

destroy_vms()
{
    log "Borrando las VMs"
    vagrant destroy -f || die "vagrant destroy ha fallado"
}

# Comprobar que no queda ni una VMs

check_no_vms_left()
{
    local remaining
    remaining=$(vms_not_in not_created)
    [ -z "$remaining" ] || die "siguen existiendo: $remaining"
}

main()
{
    require_cmd vagrant
    destroy_vms
    check_no_vms_left
    log "VMs borradas"
}

main "$@"
