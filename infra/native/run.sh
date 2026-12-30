#!/usr/bin/env bash
# Hace de "ssh al host" cuando el host es esta máquina (ENV=native).
#
# Las recetas del Makefile y los checks ejecutan $(SSH) 'orden', y algunos
# pasan además un script por stdin. Con este fichero en lugar de ssh, todos
# funcionan igual en local, sin cambiar ninguna receta:
#   run.sh 'cd p1 && vagrant up'     ejecuta la orden con bash
#   run.sh 'bash -s' <<EOF ... EOF   stdin llega intacto
#   run.sh                           abre un shell (make ssh)
#
# Las opciones de ssh que pasa alguna receta (-o ConnectTimeout=5) se
# ignoran: aquí no hay conexión.
set -uo pipefail

while [ $# -ge 2 ] && [ "$1" = -o ]; do shift 2; done

if [ $# -eq 0 ]; then
  exec "${SHELL:-/bin/bash}" -l
fi
exec bash -c "$*"
