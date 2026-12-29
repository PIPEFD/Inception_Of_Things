# Contrato de p1 (y base de p2)

Hay dos p1 escritos por separado (`fix/p1-dbonilla` y `p1_cbustama`) y uno
solo se entrega (`feat/p1`). Este documento fija **qué** tiene que cumplir
cualquier versión para que las dos converjan, y deja libre **cómo** lo
resuelve cada sistema operativo o provider.

La prueba del contrato es automática: una versión lo cumple si pasa
`make p1-check` y `make p1-topology` **después de destruir y reconstruir**.
Los dos checks buscan la red privada por su IP y no por el nombre de la
interfaz, así que valen para Debian, Rocky, libvirt y VirtualBox.

Quién escribe qué: el código evaluado (Vagrantfile, `scripts/`) lo escribe
cada autor; este documento y los checks son andamiaje.

## 1. Lo común: idéntico en todas las versiones

| Pieza | Valor | Estado |
|---|---|---|
| Nombres | `<login>S` (server) y `<login>SW` (agent), el login en una constante `LOGIN` | acordado |
| IPs | `192.168.56.110` server, `192.168.56.111` agent | lo fija el subject |
| Recursos | 1 CPU y **≤ 1024 MB** por máquina | lo fija el subject |
| Versión de K3s | `v1.37.3+k3s1`, en una constante del Vagrantfile, pasada por `env:` | **por decidir** |
| Variables Vagrantfile → script | `NODE_IP`, `SERVER_IP`, `K3S_VERSION`, `AGENT_TOKEN` (p2 añade `CONFS_DIR`) | **por decidir** |
| Token | token de **agente**, aleatorio, creado una vez en `.vagrant/` (fuera de git), modo 600 | **por decidir** |
| Configuración de K3s | `/etc/rancher/k3s/config.yaml`, no opciones de línea de comandos | **por decidir** |
| Claves del server | `node-ip`, `flannel-iface`, `tls-san`, `agent-token-file`, `write-kubeconfig-mode: "0640"`, `write-kubeconfig-group: vagrant` | **por decidir** |
| Claves del agent | `server`, `token-file`, `node-ip`, `flannel-iface` | **por decidir** |
| `flannel-iface` | la interfaz que tiene `NODE_IP`, **detectada**, nunca escrita a mano | acordado |
| Carpeta compartida | desactivada (`synced_folder ".", "/vagrant", disabled: true`): el provisioner `shell` ya sube el script | **por decidir** |
| Scripts | `set -euo pipefail`, guardas de variables, `log`/`die`, esperas **con límite** hasta API y nodo `Ready` | acordado |
| kubectl | se llama como `/usr/local/bin/kubectl` dentro de los scripts | acordado |

Las filas **por decidir** las cerráis entre los dos antes de corregir nada.
Si no, las dos correcciones vuelven a separarse.

## 2. El adaptador: lo único que cambia

Una sola sección en cada script, que lee `ID` de `/etc/os-release`.

| Pieza | Debian 13 | Rocky 10 |
|---|---|---|
| IP fija | la pone Vagrant | comprobar: con Vagrant 2.3.8 no la pone (no hay `ifcfg`, solo NetworkManager); con una versión más nueva, por probar |
| Interfaz privada | `eth1` (libvirt, box propia) | `enp3s0` (libvirt); en VirtualBox, por probar |
| Cortafuegos | no hay | firewalld: 6443/tcp (server), 8472/udp, 10250/tcp; zona `trusted` para 10.42.0.0/16 y 10.43.0.0/16 |
| SELinux | no hay | Enforcing; el instalador añade `k3s-selinux` (sin denegaciones en la prueba) |
| Memoria con K3s | cabe en 1024 MB | 1024 MB sin traefik/servicelb/metrics-server **por probar** (con todo activado no cabe) |

| Pieza | libvirt (Lima, desarrollo) | VirtualBox (campus, entrega) |
|---|---|---|
| Bloque del Vagrantfile | `config.vm.provider :libvirt` | `config.vm.provider "virtualbox"` |
| Box | `iot/debian13` (arm64, propia) o `rocky10/arm64` | una box x86 **para virtualbox** (por elegir) |
| Red privada | red libvirt aislada `192.168.56.0/24` | red host-only; VirtualBox 7 permite `192.168.56.0/21` sin tocar `/etc/vbox/networks.conf` |

Los dos bloques `provider` pueden vivir en el mismo Vagrantfile, cada uno
con su `override.vm.box`. Vagrant usa el del provider que se ejecuta.

## 3. Ordenador del campus (medido el 2026-12-29)

| Dato | Valor | Consecuencia |
|---|---|---|
| Arquitectura | `x86_64`, Ubuntu 22.04 | box x86; sin virtualización anidada |
| VirtualBox | 7.0.18 | provider de la entrega |
| libvirt | solo el cliente (`virsh` 8.0.0) | no se usa |
| Vagrant | **no instalado** | instalarlo sin root (binario de HashiCorp en el espacio del usuario) |
| sudo | **no** | nada que necesite root en el host: ni paquetes, ni `/etc/hosts`, ni `/etc/vbox` |
| Disco | `goinfre` 15 GB, `sgoinfre` 50 GB | boxes y discos de VM en `sgoinfre` (`VAGRANT_HOME` y la carpeta de máquinas de VirtualBox) |

Pendiente de comprobar en el campus: permisos de `sgoinfre` (si otros
usuarios pueden leer `.vagrant/`, el token queda expuesto), velocidad de los
discos de VM ahí, y que VirtualBox pueda crear la interfaz host-only sin sudo.

## 4. Matriz de verificación

Cada casilla, después de `vagrant destroy -f` y `vagrant up`. Se apunta en
`docs/diario.md` con fecha.

| Versión | Lima + libvirt (arm64) | Campus + VirtualBox (x86) |
|---|---|---|
| `fix/p1-dbonilla` (Debian) | ✔ 2026-12-29, con el contrato (K3s v1.37.3, 55 s) | pendiente |
| `p1_cbustama` (Rocky) | pendiente (box x86 en el Vagrantfile) | pendiente |
| `feat/p1` (entrega) | pendiente | **obligatorio antes de la defensa** |
