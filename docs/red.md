# Red: del portátil a los pods

Cómo está conectado todo en la cimentación **lima**, desde el Mac hasta los
pods de p1. Los valores salen de un despliegue real (2026-12-15). Las IPs
marcadas como *dinámicas* cambian en cada arranque; las demás son fijas.

## Tres pisos, uno dentro de otro

```
Mac (cliente, capa 0)
 │  limactl shell iot-local          ← SSH por un puerto local que elige Lima
 ▼
iot-local (VM de Lima, capa 1-2)     eth0 192.168.5.15 (dinámica)
 │  libvirt + Vagrant                virbr1 192.168.121.1   red "vagrant-libvirt"
 │                                   virbr2 192.168.56.1    red "p10"
 │  vagrant ssh <login>S
 ▼
<login>S / <login>SW (VMs de p1, capa 3)
    K3s: el cluster vive aquí, no en iot-local
```

Cada piso tiene su propio `kubectl`, y solo uno habla con el cluster:

| Dónde ejecutas `kubectl` | Qué pasa | Por qué |
|---|---|---|
| Mac | no aplica | no hay cluster ni kubeconfig |
| `iot-local` | `connection refused` a `localhost:8080` | Ansible instala `kubectl` pero no hay kubeconfig, y sin él `kubectl` prueba su valor por defecto |
| `<login>S` | funciona, sin `sudo` | `server.sh` copia `k3s.yaml` a `~/.kube/config` y exporta `KUBECONFIG` en `.bashrc` |

Para llegar al cluster:

```bash
cd p1                               # en el Mac: Lima entra en la misma ruta
limactl shell iot-local             # Mac → Lima
vagrant ssh dbonillaS               # Lima → servidor K3s
kubectl get nodes -o wide
```

Dentro de Lima `~` es `/home/<usuario>.guest`: el repo **no** está en
`~/Dev/...`, sino en la misma ruta absoluta que en el Mac.

**Trampa de `vagrant ssh -c`.** `kubectl` sin `sudo` funciona en una sesión
interactiva, pero no en `vagrant ssh dbonillaS -c 'kubectl get nodes'`: esa
sesión no es interactiva, el `.bashrc` de Debian sale antes de llegar al
`export KUBECONFIG`, y `kubectl` intenta leer `/etc/rancher/k3s/k3s.yaml`
(permiso denegado). En comandos de una línea hay que usar `sudo kubectl` o
exportar `KUBECONFIG` dentro del propio comando.

## Las interfaces de una VM de p1

`ip a` en `dbonillaS`:

| Interfaz | IP | Qué es | Quién la crea |
|---|---|---|---|
| `lo` | 127.0.0.1 | loopback | Linux |
| `eth0` | 192.168.121.x (dinámica) | **gestión de Vagrant**: `vagrant ssh`, rsync y salida a internet (descarga de K3s e imágenes) | red `vagrant-libvirt` de libvirt: NAT + DHCP |
| `eth1` | **192.168.56.110** (S) / **.111** (SW) | **la IP del subject**, red privada entre las dos VMs | `private_network` del Vagrantfile → red `p10` de libvirt |
| `flannel.1` | 10.42.0.0 (S) / 10.42.1.0 (SW) | túnel VXLAN de Flannel: red de los pods | K3s |
| `cni0` | 10.42.0.1/24 (S) / 10.42.1.1/24 (SW) | puente donde se enchufan los pods de ese nodo; aparece cuando el nodo tiene su primer pod | K3s (plugin CNI) |

Los nombres `eth0` y `eth1` (y no `enp1s0`...) los fija la box propia con
`net.ifnames=0` (ADR-018). La box solo configura DHCP en `eth0`; `eth1` la
configura Vagrant con la IP fija.

## Rutas

En `dbonillaS`:

```
default via 192.168.121.1 dev eth0            ← internet, por la NAT de libvirt
192.168.56.0/24  dev eth1                     ← la otra VM, directa
10.42.1.0/24 via 10.42.1.0 dev flannel.1      ← pods del worker, por el túnel
```

En `dbonillaSW` la última es `10.42.0.0/24`: cada nodo tiene una ruta hacia
los pods del otro.

## Flannel: la red de los pods

| Rango | Para qué | Ejemplo |
|---|---|---|
| `10.42.0.0/16` | pods (un `/24` por nodo) | S → `10.42.0.0/24`, SW → `10.42.1.0/24` |
| `10.43.0.0/16` | Services (IPs virtuales, no existen en ninguna interfaz) | `kubernetes` 10.43.0.1, `kube-dns` 10.43.0.10 |

Un pod de S que habla con uno de SW: el paquete sale por `flannel.1`, se mete
dentro de un datagrama UDP (VXLAN id 1, puerto **8472**) y viaja por `eth1`
de 192.168.56.110 a .111. En SW se desenvuelve y entra al pod.

- **Por qué `--flannel-iface=eth1`**: sin ella, Flannel elige la interfaz de
  la ruta por defecto, `eth0`, cuya IP es de la red de gestión de Vagrant. El
  túnel debe ir por la red que pide el subject. Se comprueba con
  `ip -d link show flannel.1` → `local 192.168.56.110 dev eth1`.
- **Por qué `--node-ip`**: es la IP con la que el nodo se anuncia
  (`INTERNAL-IP` en `kubectl get nodes -o wide`). Sin ella, K3s toma la de
  `eth0`.
- **Por qué MTU 1450**: VXLAN añade 50 bytes de cabeceras. Con 1500, un
  paquete grande no cabría en `eth1` (MTU 1500) una vez encapsulado.

## DNS: tres saltos

```
VM de p1 ──▶ systemd-resolved (127.0.0.53)
         ──▶ dnsmasq de libvirt (192.168.121.1)
         ──▶ resolver de Lima (192.168.5.2)
         ──▶ Mac
```

Los pods usan además CoreDNS (`kube-dns`, 10.43.0.10), que reenvía hacia esta
misma cadena.

El 2026-12-15 esta cadena tumbó el cluster sin que los nodos dejaran de estar
`Ready`: el resolver de Lima contestaba SERVFAIL a toda consulta AAAA, dnsmasq
no la reenviaba y containerd no podía descargar imágenes. Se arregló con
`hostResolver.ipv6: true` en `infra/local/lima.yaml` (diario, 2026-12-15).

Para comprobar cada salto (`dig` lo instala el rol `common`), desde
`iot-local`:

```bash
for s in 192.168.5.2 192.168.121.1; do
  for t in A AAAA; do
    echo "$s $t: $(dig +tries=1 +time=4 @$s registry-1.docker.io $t | grep -o 'status: [A-Z]*')"
  done
done
```

Las cuatro líneas deben decir `NOERROR`. La red `vagrant-libvirt` solo existe
mientras alguna VM de p1 está encendida: con todo apagado, `192.168.121.1` no
responde y eso es normal.

## Comprobaciones rápidas

| Pregunta | Comando (en `dbonillaS`) | Esperado |
|---|---|---|
| ¿IP del subject? | `ip -4 -br addr show eth1` | `192.168.56.110/24` |
| ¿Se ven las VMs? | `ping -c1 192.168.56.111` | respuesta |
| ¿Túnel por eth1? | `ip -d link show flannel.1` | `local 192.168.56.110 dev eth1` |
| ¿Nodos con la IP buena? | `kubectl get nodes -o wide` | `INTERNAL-IP` .110 y .111 |
| ¿El cluster funciona de verdad? | `kubectl get pods -A -o wide` | todo `Running` o `Completed`, pods repartidos en los dos nodos |

`make p1-check` hace todas estas comprobaciones desde el Mac.

`make p1-topology` dibuja este mapa con los datos del momento (interfaces,
redes de libvirt, túnel VXLAN, qué pod está en qué nodo, Services), comprueba
que cuadra con lo que se explica aquí y lo deja en `docs/p1-topologia.md`
(GitHub dibuja el diagrama) y en una página que se abre en el navegador.
