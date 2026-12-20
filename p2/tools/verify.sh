#!/usr/bin/env bash

set -euo pipefail

# raíz de p2: la carpeta que contiene tools/
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"

# funciones comunes
# shellcheck source=tools/lib.sh
. tools/lib.sh

# namespace de las apps: el mismo que en confs/00-namespace.yaml
APPS_NS=42

# tras un make re, Traefik tarda unos segundos en cargar el Ingress;
# tras un halt + up, las apps tardan ~25 s (medido): esperar con tope, en segundos
TIMEOUT=120
PAUSE=2

# sin VMs en marcha no hay a quién preguntar
check_vms_running()
{
    local stopped
    stopped=$(vms_not_in running)
    [ -z "$stopped" ] || die "no están en marcha: ${stopped}; prueba con: make up"
}

# la IP se lee del Vagrantfile para no escribirla dos veces
server_ip()
{
    local ip
    ip=$(awk -F'"' '/^SERVER_IP *=/ {print $2}' Vagrantfile)
    [ -n "$ip" ] || die "no encuentro SERVER_IP en el Vagrantfile"
    echo "$ip"
}

# check_host ip host app: pide la página con esa cabecera Host y busca "Hello from app."
check_host()
{
    local ip=$1 host=$2 app=$3
    local start=$SECONDS body
    until body=$(curl -s -m 5 -H "Host: ${host}" "http://${ip}/") &&
          [[ $body == *"Hello from ${app}."* ]]; do
        ((SECONDS - start < TIMEOUT)) ||
            die "Host: ${host} no llega a ${app} tras ${TIMEOUT} s; mira: kubectl describe ingress -n ${APPS_NS}"
        sleep "$PAUSE"
    done
    log "OK  Host: ${host} → ${app} ($((SECONDS - start)) s)"
}

# el subject pide 3 réplicas de app2; kubectl se ejecuta dentro del server
check_replicas()
{
    local server=$1
    local ready
    ready=$(vagrant ssh "$server" -c "kubectl get deploy app2 -n ${APPS_NS} -o jsonpath='{.status.readyReplicas}'" 2>/dev/null | tr -d '\r')
    [ "$ready" = "3" ] || die "app2 tiene ${ready:-0} réplicas listas; se esperaban 3"
    log "OK  app2 con 3 réplicas listas"
}

show_apps()
{
    local server=$1
    vagrant ssh "$server" -c "kubectl get deploy,pods,svc,ingress -n ${APPS_NS} -o wide"
}

main()
{
    local server ip
    require_cmd vagrant curl
    check_vms_running
    server=$(server_vm)
    ip=$(server_ip)
    check_host "$ip" app1.com app1
    check_host "$ip" app2.com app2
    # cualquier otro Host cae en la regla sin host
    check_host "$ip" hola.com app3
    check_replicas "$server"
    show_apps "$server"
    log "p2 listo: las tres apps responden por su Host"
}

main "$@"
