#!/usr/bin/env bash
# Mapa de la red de p1, generado del estado REAL (make p1-topology).
#
# Pregunta a cada piso por lo que tiene de verdad, no por lo que creemos:
#   iot-local   interfaces, ruta por defecto, redes de libvirt (bridge, NAT, DHCP)
#   cada VM     interfaces, túnel VXLAN de flannel, rutas de pods, ruta por defecto
#   Kubernetes  nodos (IP, rango de pods), pods (nodo, IP), Services
#
# Y escribe:
#   $OUT_MD     Markdown con un diagrama Mermaid (GitHub lo dibuja) y tablas
#   $OUT_HTML   la misma figura en una página para abrir en el navegador
#
# Además comprueba lo que dibuja (túnel por la red privada, IP del nodo =
# IP privada, rutas hacia los pods del otro nodo) y sale con 1 si algo no cuadra: un mapa que
# no avisa de lo que está mal sería solo un dibujo.
#
# Se ejecuta en el CLIENTE; entra al host por SSH y no modifica nada.
# Variables (las pone el Makefile): HOST_SSH, REMOTE, OUT_MD, OUT_HTML.
# Compatible con bash 3.2 y el awk de macOS.
#
# Los papeles de las interfaces se deciden por lo que tienen, no por cómo
# se llaman (eth1 en Debian, enp3s0 en Rocky, enp0s8 en VirtualBox):
#   red del subject   la que tiene una IP de SUBJECT_NET (valor del enunciado)
#   gestión           la de la ruta por defecto

SUBJECT_NET=192.168.56

set -uo pipefail

: "${HOST_SSH:?falta HOST_SSH}"
: "${REMOTE:?falta REMOTE}"
: "${OUT_MD:?falta OUT_MD}"
: "${OUT_HTML:?falta OUT_HTML}"

DIR="$REMOTE/p1"

# ── 1. Recoger ──────────────────────────────────────────────────────
# Una sola sesión SSH al host; desde ahí, una por VM. El script va por stdin
# con el delimitador entre comillas: nada se expande en el cliente.
# Cada línea es "tipo campo campo...", con clave= donde un campo puede venir
# vacío, para que no se desplacen las columnas.
raw=$($HOST_SSH "cd '$DIR' && bash -s" 2>/dev/null <<'REMOTE'
set -u
echo "host $(hostname)"
ip -4 -o addr show | awk '$2!="lo" && $2!~/^(docker|veth|br-)/{print "haddr", $2, $4}'
ip route | awk '$1=="default"{print "hdefault", $3, $5}'
for n in $(virsh -c qemu:///system net-list --name </dev/null); do
  x=$(virsh -c qemu:///system net-dumpxml "$n" </dev/null)
  br=$(sed -n "s/.*<bridge name='\([^']*\)'.*/\1/p" <<<"$x" | head -1)
  ip=$(sed -n "s/.*<ip address='\([^']*\)' netmask='\([^']*\)'.*/\1 \2/p" <<<"$x" | head -1)
  fwd=$(sed -n "s/.*<forward mode='\([^']*\)'.*/\1/p" <<<"$x" | head -1)
  dhcp=$(grep -q '<dhcp' <<<"$x" && echo dhcp || echo sin-dhcp)
  echo "net $n ${br:-?} ${ip:-? ?} ${fwd:-aislada} $dhcp"
done
vms=$(vagrant status --machine-readable </dev/null | awk -F, '$3=="state" && $4=="running"{print $2}')
for vm in $vms; do
  echo "vm $vm"
  vagrant ssh "$vm" -c 'bash -s' 2>/dev/null <<'VM' | sed "s/^/$vm /"
ip -4 -o addr show | awk '$2!="lo"{print "addr", $2, $4}'
ip -d link show flannel.1 2>/dev/null | tr ' ' '\n' | awk 'p=="id"{id=$0} p=="local"{l=$0} p=="dev"{d=$0} p=="dstport"{port=$0} p=="mtu"&&!m{m=$0} {p=$0} END{if(id!="")print "vxlan", id, l, d, port, m}'
ip route | awk '$1 ~ /^10\.42\./ {print "route", $1, $3, $5}'
ip route | awk '$1=="default"{print "default", $3, $5}'
VM
done
set -- $vms
[ $# -gt 0 ] || exit 0
vagrant ssh "$1" -c 'sudo bash -s' 2>/dev/null <<'K'
export PATH=/usr/local/bin:$PATH
kubectl get nodes -o jsonpath='{range .items[*]}node {.metadata.name} {.status.addresses[?(@.type=="InternalIP")].address} {.spec.podCIDR} cp={.metadata.labels.node-role\.kubernetes\.io/control-plane}{"\n"}{end}'
kubectl get pods -A -o jsonpath='{range .items[*]}pod {.metadata.namespace} {.metadata.name} {.spec.nodeName} ip={.status.podIP} {.status.phase} hn={.spec.hostNetwork}{"\n"}{end}'
kubectl get svc -A -o jsonpath='{range .items[*]}svc {.metadata.namespace} {.metadata.name} {.spec.type} {.spec.clusterIP} ports={range .spec.ports[*]}{.port}/{.protocol},{end} lb={range .status.loadBalancer.ingress[*]}{.ip},{end}{"\n"}{end}'
K
REMOTE
)

if ! grep -q '^vm ' <<<"$raw"; then
  echo "No hay VMs de p1 en marcha (¿make p1?). Nada que dibujar." >&2
  exit 1
fi

# ── 2. Generar ──────────────────────────────────────────────────────
# awk lee los datos y escribe tres bloques separados por marcas:
# el diagrama Mermaid, las tablas y las comprobaciones.
gen=$(awk -v subj="$SUBJECT_NET" -v fecha="$(date '+%Y-%m-%d %H:%M')" '
function short(n,   k, parts, out, i) {   # coredns-77ccd57875-hddf8 -> coredns
  k = split(n, parts, "-")
  if (k > 1 && length(parts[k]) == 5) k--
  if (k > 1 && length(parts[k]) >= 8 && parts[k] ~ /[0-9]/) k--
  out = parts[1]; for (i = 2; i <= k; i++) out = out "-" parts[i]
  return out
}
function ip_of(cidr) { sub(/\/.*/, "", cidr); return cidr }
function net24(ip,   p) { split(ip, p, "."); return p[1] "." p[2] "." p[3] }
function ok(cond, msg) { checks = checks (cond ? "ok " : "ko ") msg "\n"; if (!cond) fails++ }

$1=="host"     { host = $2 }
$1=="haddr"    { haddr[$2] = $3; hifs[++nhif] = $2 }
$1=="hdefault" { hgw = $2; hgwdev = $3 }
$1=="net"      { nn++; nname[nn]=$2; nbr[nn]=$3; nip[nn]=$4; nmask[nn]=$5; nfwd[nn]=$6; ndhcp[nn]=$7 }
$1=="vm"       { nv++; vm[nv] = $2; vidx[$2] = nv }
$1 in vidx && $2=="addr"    { v=vidx[$1]; a[v,$3]=$4; nif[v]++; ifs[v,nif[v]]=$3 }
$1 in vidx && $2=="vxlan"   { v=vidx[$1]; vx_id[v]=$3; vx_local[v]=$4; vx_dev[v]=$5; vx_port[v]=$6; vx_mtu[v]=$7 }
$1 in vidx && $2=="route"   { v=vidx[$1]; nr[v]++; rdst[v,nr[v]]=$3; rvia[v,nr[v]]=$4; rdev[v,nr[v]]=$5 }
$1 in vidx && $2=="default" { v=vidx[$1]; dgw[v]=$3; ddev[v]=$4 }
$1=="node"     { nd++; node[nd]=$2; nodeip[$2]=$3; nodecidr[$2]=$4; nodecp[$2]=($5=="cp=true") }
$1=="pod"      { np++; pns[np]=$2; pname[np]=$3; pnode[np]=$4; pip[np]=substr($5,4); pphase[np]=$6; phn[np]=($7=="hn=true") }
$1=="svc"      { ns_++; sns[ns_]=$2; sname[ns_]=$3; stype[ns_]=$4; sip[ns_]=$5
                 p=substr($6,7); sub(/,$/,"",p); gsub(/,/,", ",p); sports[ns_]=p
                 l=substr($7,4); sub(/,$/,"",l); slb[ns_]=l }

END {
  # papel de cada interfaz, por su IP y por la ruta por defecto
  for (v = 1; v <= nv; v++) for (i = 1; i <= nif[v]; i++)
    if (net24(ip_of(a[v,ifs[v,i]])) == subj && priv[v] == "") priv[v] = ifs[v,i]
  for (v = 1; v <= nv; v++) mgmt[v] = ddev[v]
  # ---------- diagrama ----------
  print "flowchart TB"
  print "  mac[\"Mac · cliente<br/>make · limactl\"]"
  print "  inet((\"internet\"))"
  printf "  subgraph H[\"%s · VM de Lima\"]\n", host
  print "    direction TB"
  for (i = 1; i <= nhif; i++) if (hifs[i] !~ /^virbr/)
    printf "    H_%s[\"%s %s\"]\n", hifs[i], hifs[i], haddr[hifs[i]]
  for (n = 1; n <= nn; n++)
    printf "    N%d[\"%s · red <b>%s</b><br/>%s/24 · %s · %s\"]\n", n, nbr[n], nname[n], nip[n], nfwd[n], ndhcp[n]
  for (v = 1; v <= nv; v++) {
    nodename = tolower(vm[v])
    role = nodecp[nodename] ? "control-plane" : "worker"
    printf "    subgraph V%d[\"%s · %s\"]\n", v, vm[v], role
    print  "      direction TB"
    for (i = 1; i <= nif[v]; i++) {
      f = ifs[v,i]; extra = ""
      if (f == mgmt[v])     extra = "<br/>gestión de Vagrant"
      if (f == priv[v])     extra = "<br/>IP del subject"
      if (f == "cni0")      extra = "<br/>puente de los pods"
      if (f == "flannel.1") extra = sprintf("<br/>VXLAN %s · MTU %s", vx_id[v], vx_mtu[v])
      printf "      V%d_%s[\"%s %s%s\"]\n", v, (f == "flannel.1" ? "fl" : f), f, a[v,f], extra
    }
    printf "      subgraph V%dP[\"pods · %s\"]\n", v, nodecidr[nodename]
    for (p = 1; p <= np; p++) if (pnode[p] == nodename && pphase[p] == "Running")
      printf "        P%d[\"%s<br/>%s\"]\n", p, short(pname[p]), pip[p]
    print  "      end"
    print  "    end"
  }
  print "  end"
  print "  subgraph SVC[\"Services · IPs virtuales, no existen en ninguna interfaz\"]"
  for (s = 1; s <= ns_; s++)
    printf "    S%d[\"%s %s<br/>%s\"]\n", s, sname[s], sip[s], sports[s]
  print "  end"

  printf "  mac -->|\"limactl shell · SSH\"| H_%s\n", hgwdev
  printf "  H_" hgwdev " -->|\"salida por la NAT de Lima · gw %s\"| inet\n", hgw
  for (v = 1; v <= nv; v++) {
    for (i = 1; i <= nif[v]; i++) {
      f = ifs[v,i]; if (f != priv[v] && f != mgmt[v]) continue
      for (n = 1; n <= nn; n++)
        if (nmask[n] == "255.255.255.0" && net24(ip_of(a[v,f])) == net24(nip[n]))
          printf "  V%d_%s --- N%d\n", v, f, n
    }
    printf "  V%d_cni0 --- V%dP\n", v, v
  }
  for (v = 1; v < nv; v++) for (w = v + 1; w <= nv; w++)
    printf "  V%d_fl <-.->|\"VXLAN %s · UDP %s · por %s\"| V%d_fl\n", v, vx_id[v], vx_port[v], vx_dev[v], w
  for (s = 1; s <= ns_; s++) if (slb[s] != "")
    for (v = 1; v <= nv; v++) if (index("," slb[s] ",", "," ip_of(a[v,priv[v]]) ","))
      printf "  S%d -.->|\"servicelb\"| V%d_%s\n", s, v, priv[v]
  print "  classDef subj fill:#e8f4ea,stroke:#2e7d32"
  print "  classDef pod fill:#eef3fb,stroke:#3b6fb6"
  print "  classDef svc fill:#fff6e0,stroke:#b7791f,stroke-dasharray:4 3"
  line = ""; for (v = 1; v <= nv; v++) if (priv[v] != "") line = line (line ? "," : "") "V" v "_" priv[v]
  if (line) print "  class " line " subj"
  line = ""; for (p = 1; p <= np; p++) if (pphase[p] == "Running") line = line (line ? "," : "") "P" p
  if (line) print "  class " line " pod"
  line = ""; for (s = 1; s <= ns_; s++) line = line (line ? "," : "") "S" s
  if (line) print "  class " line " svc"

  # ---------- tablas ----------
  print "@@TABLAS@@"
  print "### Interfaces de cada VM\n"
  print "| VM | Interfaz | IP | Papel |"
  print "|---|---|---|---|"
  for (v = 1; v <= nv; v++) for (i = 1; i <= nif[v]; i++) {
    f = ifs[v,i]; papel = "-"
    if (f == mgmt[v]) papel = "gestión de Vagrant (NAT, DHCP); ruta por defecto"
    if (f == priv[v]) papel = "**red del subject**"
    if (f == "cni0") papel = "puente donde se enchufan los pods del nodo"
    if (f == "flannel.1") papel = sprintf("túnel VXLAN %s (UDP %s) por %s, MTU %s", vx_id[v], vx_port[v], vx_dev[v], vx_mtu[v])
    printf "| %s | `%s` | %s | %s |\n", vm[v], f, a[v,f], papel
  }
  print "\n### Redes de libvirt en el host\n"
  print "| Red | Bridge | IP del host | Modo | DHCP |"
  print "|---|---|---|---|---|"
  for (n = 1; n <= nn; n++) printf "| %s | `%s` | %s | %s | %s |\n", nname[n], nbr[n], nip[n], nfwd[n], ndhcp[n]
  print "\n### Pods\n"
  print "| Namespace | Pod | Nodo | IP | Estado |"
  print "|---|---|---|---|---|"
  for (p = 1; p <= np; p++) printf "| %s | `%s` | %s | %s | %s |\n", pns[p], pname[p], pnode[p], pip[p] (phn[p] ? " (red del host)" : ""), (pphase[p] == "Succeeded" ? "Completed" : pphase[p])
  print "\n### Services\n"
  print "| Namespace | Service | Tipo | ClusterIP | Puertos | Entrada externa |"
  print "|---|---|---|---|---|---|"
  for (s = 1; s <= ns_; s++) printf "| %s | %s | %s | %s | %s | %s |\n", sns[s], sname[s], stype[s], sip[s], sports[s], (slb[s] ? slb[s] : "-")

  # ---------- comprobaciones ----------
  print "@@CHECKS@@"
  for (v = 1; v <= nv; v++) {
    nodename = tolower(vm[v]); pf = priv[v]; e1 = ip_of(a[v,pf])
    ok(e1 != "", vm[v] ": tiene IP en " subj ".0/24 (" pf " " e1 ")")
    ok(nodeip[nodename] == e1, vm[v] ": el nodo anuncia la IP privada (" nodeip[nodename] ")")
    ok(pf != "" && vx_dev[v] == pf && vx_local[v] == e1, vm[v] ": el túnel VXLAN sale por la red privada (" vx_dev[v] " " vx_local[v] ")")
    ok(ddev[v] != "" && ddev[v] != pf, vm[v] ": la salida a internet va por la red de gestión, no por la privada (" ddev[v] " gw " dgw[v] ")")
    for (w = 1; w <= nv; w++) if (w != v) {
      other = nodecidr[tolower(vm[w])]; found = 0
      for (r = 1; r <= nr[v]; r++) if (rdst[v,r] == other && rdev[v,r] == "flannel.1") found = 1
      ok(found, vm[v] ": ruta a los pods de " vm[w] " (" other ") por flannel.1")
    }
  }
  printf "%s", checks
}' <<<"$raw") || { echo "Error al generar el mapa (awk). Datos recogidos:" >&2; echo "$raw" >&2; exit 1; }

diagram=$(sed '/^@@TABLAS@@$/,$d' <<<"$gen")
tables=$(sed -n '/^@@TABLAS@@$/,/^@@CHECKS@@$/p' <<<"$gen" | sed '1d;$d')
checks=$(sed '1,/^@@CHECKS@@$/d' <<<"$gen")
md_checks=$(sed 's/^ok /- ✔ /; s/^ko /- ✘ /' <<<"$checks")
when=$(date '+%Y-%m-%d %H:%M')

# ── 3. Escribir ─────────────────────────────────────────────────────
mkdir -p "$(dirname "$OUT_MD")" "$(dirname "$OUT_HTML")"

cat > "$OUT_MD" <<EOF
# Topología de p1 (estado real)

> Generado por \`make p1-topology\` el $when, preguntando al host, a cada
> VM y a Kubernetes. Las IPs de la red de gestión y de los pods cambian en cada
> despliegue: regenéralo en vez de editarlo. Explicación en \`docs/red.md\`.

\`\`\`mermaid
$diagram
\`\`\`

## Comprobaciones

$md_checks

$tables
EOF

cat > "$OUT_HTML" <<EOF
<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Topología de p1</title>
<style>
  body { font-family: system-ui, sans-serif; margin: 24px; background: #fff; color: #1d1d1f; }
  p { color: #555; max-width: 70ch; }
  ul { list-style: none; padding: 0; }
  .ko { color: #b3261e; font-weight: 600; }
  .mermaid { margin: 16px 0; }
</style>
</head>
<body>
<h1>Topología de p1</h1>
<p>Estado real a las $when, generado por <code>make p1-topology</code>.
Verde: la red del subject (192.168.56.0/24). Azul: pods. Ámbar discontinuo: Services (IPs virtuales).</p>
<pre class="mermaid">
$diagram
</pre>
<h2>Comprobaciones</h2>
<ul>
$(sed 's/^ok \(.*\)/<li>✔ \1<\/li>/; s/^ko \(.*\)/<li class="ko">✘ \1<\/li>/' <<<"$checks")
</ul>
<script src="https://cdn.jsdelivr.net/npm/mermaid@10.9.1/dist/mermaid.min.js"></script>
<script>mermaid.initialize({ startOnLoad: true, securityLevel: "strict", flowchart: { htmlLabels: true } });</script>
</body>
</html>
EOF

# ── 4. Resumen en la terminal ───────────────────────────────────────
printf '\n\033[1mComprobaciones de la red\033[0m\n'
while read -r st msg; do
  if [ "$st" = ok ]; then printf '  \033[32m✔\033[0m %s\n' "$msg"
  else printf '  \033[31m✘\033[0m %s\n' "$msg"; fi
done <<<"$checks"
printf '\nMapa:  %s\n       %s\n' "$OUT_MD" "$OUT_HTML"

grep -q '^ko ' <<<"$checks" && exit 1
exit 0
