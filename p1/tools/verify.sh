#!/usr/bin/env bash

set -euo pipefail

# raíz de p1: la carpeta que contiene tools/
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"

# funciones comunes
# shellcheck source=tools/lib.sh
. tools/lib.sh

# cuánto esperar a que los nodos lleguen a Ready: el agente puede tardar un poco tras el up
TIMEOUT=120s

# sin VMs en marcha no hay a quién preguntar
check_vms_running()
{
    local stopped
    stopped=$(vms_not_in running)
    [ -z "$stopped" ] || die "no están en marcha: ${stopped}; prueba con: make up"
}

# un nodo por VM, en minúsculas porque Kubernetes no admite mayúsculas: node/cbustamas...
expected_nodes()
{
    vm_states | awk '{print "node/" tolower($1)}' | xargs
}

# kubectl se ejecuta dentro del server: allí está el kubeconfig del usuario vagrant
wait_nodes_ready()
{
    local server=$1
    local nodes
    local cmd
    nodes=$(expected_nodes)
    cmd="kubectl wait --for=condition=Ready ${nodes} --timeout=${TIMEOUT}"
    log "esperando hasta ${TIMEOUT} a que estén Ready: ${nodes}"
    vagrant ssh "$server" -c "$cmd" || die "algún nodo no está Ready; mira: journalctl -u k3s (server) o -u k3s-agent (agente)"
}

show_nodes()
{
    local server=$1
    vagrant ssh "$server" -c "kubectl get nodes -o wide"
}

main()
{
    local server
    require_cmd vagrant
    check_vms_running
    server=$(server_vm)
    wait_nodes_ready "$server"
    show_nodes "$server"
    log "clúster listo: todos los nodos Ready"
}

main "$@"
