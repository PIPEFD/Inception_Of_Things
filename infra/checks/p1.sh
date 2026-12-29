#!/usr/bin/env bash
# Verificación de p1 contra lo que pide el subject. Se ejecuta en el CLIENTE
# (make p1-check) y entra al host por SSH: no modifica nada.
#
# Está dividida en los mismos pasos en que se construye p1, para poder
# usarla mientras el Vagrantfile crece:
#   1. Configuración   el Vagrantfile es válido y declara lo que pide el subject
#   2. Máquinas        las dos VMs existen, con su nombre, IP, CPU y memoria
#   3. K3s             server en S, agent en SW, nodos Ready y pods del sistema en marcha
#
# Un paso solo se ejecuta si el anterior está bien: si las máquinas no
# existen, no tiene sentido mirar K3s. Sale con código 1 si algo falla.
#
# Variables (las pone el Makefile):
#   HOST_SSH   comando para abrir sesión en el host (ssh -F ... lima-iot-local)
#   REMOTE     ruta del repo dentro del host

set -uo pipefail

: "${HOST_SSH:?falta HOST_SSH}"
: "${REMOTE:?falta REMOTE}"

# Valores del subject (p1): no son configuración, son el enunciado.
SERVER_IP=192.168.56.110
WORKER_IP=192.168.56.111
MAX_MEM_KB=1048576          # 1024 MB

DIR="$REMOTE/p1"
fails=0
pass() { printf '  \033[32m✔\033[0m %s\n' "$*"; }
fail() { printf '  \033[31m✘\033[0m %s\n' "$*"; fails=$((fails + 1)); }
info() { printf '    %s\n' "$*"; }
step() { printf '\n\033[1m%s\033[0m\n' "$*"; }
host() { $HOST_SSH "cd '$DIR' && $1" 2>&1; }
stop_if_failed() {
  if [ "$fails" -gt 0 ]; then
    printf '\n\033[31m%d comprobación(es) fallida(s).\033[0m Los pasos siguientes no se ejecutan.\n' "$fails"
    exit 1
  fi
}

# ── 1. Configuración ────────────────────────────────────────────────
step "1. Configuración (sin arrancar nada)"

if out=$(host 'vagrant validate'); then
  pass "vagrant validate"
else
  fail "vagrant validate"; info "$out"; stop_if_failed
fi

# Nombres y estado, en el formato estable de Vagrant para scripts:
#   timestamp,nombre,state,estado
status=$(host 'vagrant status --machine-readable' | awk -F, '$3=="state"{print $2, $4}')
names=$(awk '{print $1}' <<<"$status")
server=$(grep -E 'S$'  <<<"$names" | grep -vE 'SW$' | head -n1)
worker=$(grep -E 'SW$' <<<"$names" | head -n1)

if [ "$(wc -l <<<"$names")" -eq 2 ] && [ -n "$server" ] && [ -n "$worker" ] \
   && [ "${server%S}" = "${worker%SW}" ]; then
  pass "dos máquinas: $server y $worker"
else
  fail "se esperan dos máquinas <login>S y <login>SW; hay: $(tr '\n' ' ' <<<"$names")"
fi

box=$(host "awk -F'\"' '/^ *BOX *=|config.vm.box *=/{print \$2; exit}' Vagrantfile")
if host 'vagrant box list' | grep -q "^${box} .*libvirt"; then
  pass "box '$box' instalada para libvirt"
else
  fail "box '$box' no está instalada en el host (¿make box? ¿nombre correcto?)"
fi

if host "grep -qE 'synced_folder' Vagrantfile"; then
  pass "carpeta /vagrant declarada explícitamente"
else
  fail "sin synced_folder: libvirt usará NFS por defecto y 'vagrant up' se cuelga ~6 min (diario 2026-12-07)"
fi
stop_if_failed

# ── 2. Máquinas ─────────────────────────────────────────────────────
step "2. Máquinas (después de 'make p1')"

for m in "$server" "$worker"; do
  state=$(awk -v m="$m" '$1==m{print $2}' <<<"$status")
  if [ "$state" = running ]; then pass "$m está running"; else fail "$m está '$state' (¿make p1?)"; fi
done
stop_if_failed

# Una sola sesión por máquina: vagrant ssh tarda ~2 s cada vez. Entrar con
# vagrant ssh ya demuestra que hay SSH sin contraseña (lo pide el subject).
probe() {
  host "vagrant ssh $1 -c '
    echo hostname=\$(hostname)
    echo eth1=\$(ip -4 -o addr show eth1 2>/dev/null | awk \"{print \\\$4}\" | cut -d/ -f1)
    echo cpus=\$(nproc)
    echo mem_kb=\$(awk \"/MemTotal/{print \\\$2}\" /proc/meminfo)
    echo ping=\$(ping -c1 -W2 $2 >/dev/null 2>&1 && echo ok || echo ko)
  '"
}

check_machine() {  # nombre  ip_esperada  ip_del_otro
  local m=$1 ip=$2 other=$3 out
  if ! out=$(probe "$m" "$other"); then
    fail "$m: no se puede entrar con vagrant ssh"; info "$out"; return
  fi
  local hn eth1 cpus mem ping
  hn=$(sed -n 's/^hostname=//p' <<<"$out")
  eth1=$(sed -n 's/^eth1=//p' <<<"$out")
  cpus=$(sed -n 's/^cpus=//p' <<<"$out")
  mem=$(sed -n 's/^mem_kb=//p' <<<"$out")
  ping=$(sed -n 's/^ping=//p' <<<"$out")

  pass "$m: SSH sin contraseña"
  [ "$hn" = "$m" ]   && pass "$m: hostname $hn"        || fail "$m: hostname '$hn', se esperaba '$m'"
  [ "$eth1" = "$ip" ] && pass "$m: eth1 = $eth1"        || fail "$m: eth1 = '${eth1:-sin IP}', se esperaba $ip"
  [ "$cpus" = 1 ]    && pass "$m: 1 CPU"                || fail "$m: $cpus CPU, el subject pide 1"
  [ "${mem:-0}" -le "$MAX_MEM_KB" ] && pass "$m: memoria $((mem / 1024)) MB (≤ 1024)" \
                                    || fail "$m: memoria $((mem / 1024)) MB, el subject pide 512 o 1024"
  [ "$ping" = ok ]   && pass "$m: llega a $other por eth1" || fail "$m: no llega a $other"
}

check_machine "$server" "$SERVER_IP" "$WORKER_IP"
check_machine "$worker" "$WORKER_IP" "$SERVER_IP"
stop_if_failed

# ── 3. K3s ──────────────────────────────────────────────────────────
step "3. K3s (cuando existan scripts/)"

out=$(host "vagrant ssh $server -c 'sudo systemctl is-active k3s; command -v kubectl'")
grep -qx active <<<"$out" && pass "$server: k3s (server) activo" || fail "$server: el servicio k3s no está activo"
grep -q kubectl <<<"$out"   && pass "$server: kubectl instalado"  || fail "$server: falta kubectl (lo pide el subject)"

out=$(host "vagrant ssh $worker -c 'sudo systemctl is-active k3s-agent'")
grep -qx active <<<"$out" && pass "$worker: k3s-agent activo" || fail "$worker: el servicio k3s-agent no está activo"

nodes=$(host "vagrant ssh $server -c 'sudo kubectl get nodes -o wide --no-headers'")
for pair in "$server:$SERVER_IP" "$worker:$WORKER_IP"; do
  n=${pair%%:*} ip=${pair#*:}
  line=$(awk -v n="$n" 'tolower($1)==tolower(n)' <<<"$nodes")
  if [ -z "$line" ]; then
    fail "nodo $n no aparece en kubectl get nodes"
  else
    st=$(awk '{print $2}' <<<"$line"); nip=$(awk '{print $6}' <<<"$line")
    [ "$st" = Ready ]  && pass "nodo $n Ready"        || fail "nodo $n está $st"
    [ "$nip" = "$ip" ] && pass "nodo $n anuncia $nip" || fail "nodo $n anuncia $nip, se esperaba $ip (¿--node-ip / --flannel-iface=eth1?)"
  fi
done

# Nodos Ready no basta: el 2026-12-15 los dos nodos estaban Ready y ningún
# pod había arrancado en una hora porque el DNS no resolvía docker.io. Los
# pods de kube-system (coredns, traefik...) necesitan descargar imágenes y
# hablar entre nodos por flannel: si están Running, el cluster funciona de
# verdad. Tras un 'make p1' recién hecho tardan en descargar, así que se
# espera hasta POD_WAIT segundos. El script va por stdin para no pelear con
# tres niveles de comillas (cliente → host → VM).
#
# Además hay que esperar a los Jobs (helm-install-traefik...): los pods de
# traefik no existen hasta que el Job termina, y mirar antes daría por bueno
# un cluster a medio arrancar. Sin Jobs (traefik desactivado) no se espera.
POD_WAIT=${POD_WAIT:-180}
pods=$($HOST_SSH "cd '$DIR' && vagrant ssh $server -c 'sudo bash -s'" 2>&1 <<EOF
for i in \$(seq 1 $((POD_WAIT / 5))); do
  jobs=\$(kubectl get jobs -n kube-system -o jsonpath='{range .items[*]}{.metadata.name}={.status.succeeded}{"\\n"}{end}' 2>/dev/null | grep -v '=1\$')
  out=\$(kubectl get pods -n kube-system --no-headers 2>/dev/null)
  bad=\$(awk '{split(\$2,r,"/")} !(\$3=="Completed" || (\$3=="Running" && r[1]==r[2]))' <<<"\$out")
  [ -z "\$jobs" ] && [ -n "\$out" ] && [ -z "\$bad" ] && break
  sleep 5
done
echo "\$out"
echo "--- eventos"
kubectl get events -n kube-system --field-selector type=Warning \
  -o custom-columns=R:.reason,M:.message --no-headers 2>/dev/null | tail -n 2 | cut -c1-200
EOF
)
pod_list=$(sed '/^--- eventos/,$d' <<<"$pods" | grep -E '^[a-z0-9-]+ +[0-9]+/[0-9]+ ')
# Vale un pod Completed (los helm-install) o Running con todos sus
# contenedores listos: "traefik 0/1 Running" aún no sirve tráfico.
stuck=$(awk '{split($2,r,"/")} !($3=="Completed" || ($3=="Running" && r[1]==r[2]))' <<<"$pod_list")
if [ -z "$pod_list" ]; then
  fail "no se pueden listar los pods de kube-system"; info "$pods"
elif [ -n "$stuck" ]; then
  fail "pods de kube-system sin arrancar tras ${POD_WAIT}s (¿DNS? ¿red entre nodos?):"
  while read -r l; do info "$l"; done <<<"$(awk '{print $1, $2, $3}' <<<"$stuck")"
  info "último aviso:"; info "$(sed -n '/^--- eventos/,$p' <<<"$pods" | sed 1d | tail -n 1)"
else
  pass "pods de kube-system en marcha ($(wc -l <<<"$pod_list" | tr -d ' '))"
fi

if [ "$fails" -gt 0 ]; then
  printf '\n\033[31m%d comprobación(es) fallida(s).\033[0m\n' "$fails"; exit 1
fi
printf '\n\033[32mp1 cumple todo lo comprobado.\033[0m\n'
