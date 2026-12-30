# Comandos para gestionar el entorno

Todo lo que hace falta para levantar, comprobar, inspeccionar y apagar el
proyecto. Se lanza desde la **raíz del repo en tu portátil**: el Makefile
entra en el host por SSH, no hace falta abrir sesión a mano.

`make help` muestra siempre la lista actualizada. Este documento añade el
orden en que se usan, los comandos para mirar dentro y qué hacer cuando algo
falla.

> Cimentación por defecto en macOS: **lima** (una VM Debian 13 arm64 en el
> Mac). Para otra: `make ENV=<lima|virtualbox|proxmox> <objetivo>`.
> `make foundations` dice cuáles están construidas.

---

## 1. Flujos habituales

### Primera vez en un portátil

```bash
make bootstrap        # cliente: comprueba herramientas y crea .venv con Ansible
make infra            # crea el host (VM de Lima)
make provision        # instala KVM, libvirt, Vagrant, Docker en el host
make check-host       # el host puede virtualizar (kvm-ok)
make p1               # construye la box si falta y levanta p1
make p1-check         # p1 cumple el subject
```

### Al empezar a trabajar / antes de la defensa

```bash
make start            # arranca el host si estaba parado
make status           # encendido, SSH, KVM
make p1 && make p1-check
```

### Al terminar

```bash
make p1-down          # borra las VMs de p1 (libera memoria; se recrean en 1-2 min)
make stop             # apaga el host
```

### Prueba de reproducibilidad (criterio para cerrar un hito)

```bash
time make rebuild     # destroy + infra + provision + check-host + box + p1 + p1-check
```

Unos 10 minutos. Pide escribir `si` al principio (es un `destroy`). Un hito
solo se cierra si esto pasa en verde.

---

### En WSL o en el ordenador del campus (`ENV=native`)

El host es la propia máquina (ADR-019). Es la cimentación por defecto en
Linux y WSL, y el flujo es el mismo:

```sh
make venv          # Python y Ansible fijados, en .venv
make infra         # dice qué ha detectado: provider, sudo, qué se aprovisiona
make provision     # con sudo (WSL): sistema · sin sudo (campus): Vagrant en .venv/bin
make check-host    # provider, Vagrant, disco y permisos del token
make p1 && make p1-check
```

- En el campus, uv sin tocar el shell:
  `curl -LsSf https://astral.sh/uv/install.sh | env UV_NO_MODIFY_PATH=1 sh`
  y `export PATH="$HOME/.local/bin:$PATH"` solo en esa terminal.
- Con VirtualBox, boxes y discos van a `.data/` del proyecto. Si no cabe:
  `make IOT_DATA=/sgoinfre/<ruta>/iot-data ...`.
- Fuera de `make`, `source .venv/bin/activate` deja `vagrant` en el PATH.
- `make destroy` no borra nada con `native`: el host es tu ordenador.

## 2. Objetivos del Makefile

| Objetivo | Qué hace | Estado |
|---|---|---|
| **Cliente** | | |
| `make bootstrap` | Deja el portátil listo desde cero | ✅ |
| `make doctor` | Comprueba herramientas del cliente y de la cimentación | ✅ |
| `make venv` | Crea `.venv` con Python y Ansible fijados | ✅ |
| **Host** | | |
| `make infra` | Crea (o arranca) el host | ✅ lima |
| `make start` / `make stop` | Arranca / apaga el host | ✅ lima |
| `make status` | Estado del host | ✅ lima |
| `make destroy` | Borra el host **y todo lo que tiene dentro** (box, VMs). Pide confirmación | ✅ lima |
| `make provision` | Ansible: instala lo necesario en el host. Se puede repetir | ✅ |
| `make check-host` | Verifica que el host puede virtualizar | ✅ |
| `make ssh` | Abre una sesión en el host | ✅ |
| **Proyecto** | | |
| `make box` | Construye la box `iot/debian13`. Si ya existe no hace nada; `FORCE=1` la rehace | ✅ |
| `make p1` | Levanta p1 (`vagrant up`) | ✅ |
| `make p1-check` | Verifica p1 en 3 pasos: configuración, máquinas, K3s (incluye pods) | ✅ |
| `make p1-topology` | Dibuja la red real de p1 y comprueba que cuadra | ✅ |
| `make p1-down` | Destruye las VMs de p1 | ✅ |
| `make p2` / `make p2-check` | p2 y su verificación | ⏳ falla con "sin implementar" |
| `make p3` / `make p3-check` | p3 y su verificación | ⏳ |
| `make verify` | Todas las verificaciones | ⏳ falla hasta que existan p2 y p3 |
| `make rebuild` | Reproducibilidad completa | ✅ (solo p1 por ahora) |
| `make tunnel` | Abre Argo CD en `localhost:8080` | ⏳ p3 |

**p1 y p2 no pueden estar arriba a la vez**: los dos usan 192.168.56.110.
`make p1-down` antes de `make p2`.

### Variables que se pueden cambiar

| Variable | Para qué | Ejemplo |
|---|---|---|
| `ENV` | Cimentación | `make ENV=lima status` |
| `LIMA_MEMORY` | Memoria del host en GB al crearlo (defecto 8) | `make infra LIMA_MEMORY=12` |
| `FORCE` | Reconstruir la box aunque exista | `make box FORCE=1` |
| `POD_WAIT` | Segundos que `p1-check` espera a los pods (defecto 180) | `make p1-check POD_WAIT=300` |

---

## 3. Entrar en cada piso

```
Mac ──limactl shell──▶ iot-local (host) ──vagrant ssh──▶ dbonillaS / dbonillaSW
```

```bash
make ssh                                  # Mac → host (o: limactl shell iot-local)
cd p1 && limactl shell iot-local          # igual, pero entrando ya en la carpeta p1
vagrant ssh dbonillaS                     # host → VM servidor (desde la carpeta p1)
```

- Dentro del host el repo está en **la misma ruta absoluta que en el Mac**,
  no en `~`. `~` es `/home/<usuario>.guest`.
- El host solo ve `p1 p2 p3 bonus` (escritura) e `infra/boxes` (lectura).
  `.env` y `.git` no existen ahí, a propósito.
- **`kubectl` solo funciona dentro de `dbonillaS`.** En el host da
  `connection refused` a `localhost:8080`: no hay cluster ahí.

---

## 4. Vagrant (dentro del host, en la carpeta de la parte)

| Comando | Para qué |
|---|---|
| `vagrant status` | Estado de las VMs |
| `vagrant up` | Crear / arrancar (lo que hace `make p1`) |
| `vagrant provision [vm]` | Volver a ejecutar los scripts sin recrear la VM |
| `vagrant reload [vm]` | Reiniciar la VM aplicando cambios del Vagrantfile |
| `vagrant halt` | Apagar sin borrar |
| `vagrant destroy -f` | Borrar (lo que hace `make p1-down`) |
| `vagrant ssh <vm> -c '<cmd>'` | Un comando suelto dentro de la VM |
| `vagrant validate` | Comprobar el Vagrantfile sin arrancar nada |
| `vagrant box list` | Boxes instaladas en el host |
| `virsh -c qemu:///system list --all` | Las VMs vistas por libvirt (sin sudo) |

**Trampa:** `vagrant up` sobre una VM ya provisionada **no** vuelve a ejecutar
los scripts ("Machine already provisioned"). Tras cambiar un script:
`vagrant provision` o `make p1-down && make p1`.

**Trampa:** `vagrant ssh <vm> -c 'kubectl ...'` no lee `.bashrc`. En comandos
sueltos usa `sudo kubectl`.

---

## 5. Kubernetes (dentro de `dbonillaS`)

### Estado general

```bash
kubectl get nodes -o wide                 # nodos, IP, versión
kubectl get pods -A -o wide               # todos los pods: estado, IP, en qué nodo
kubectl get svc -A                        # Services e IPs virtuales
kubectl get ingress -A                    # reglas de Ingress (p2)
kubectl get events -A --sort-by=.lastTimestamp | tail -20   # lo último que pasó
kubectl top nodes                         # consumo (necesita metrics-server)
```

### Un pod concreto

```bash
kubectl -n <ns> describe pod <pod>        # ficha y Events: el primer sitio donde mirar
kubectl -n <ns> logs <pod> [-f] [--previous]
kubectl -n <ns> exec -it <pod> -- sh      # entrar (falla en imágenes sin shell)
kubectl -n <ns> debug -it <pod> --image=busybox --target=<contenedor>   # imágenes sin shell (coredns)
kubectl get pods -A -o custom-columns=POD:.metadata.name,IMAGEN:.spec.containers[*].image
```

### Por debajo de Kubernetes (cada nodo ve solo lo suyo)

```bash
sudo k3s crictl ps                        # contenedores reales en este nodo
sudo k3s crictl images                    # imágenes descargadas
sudo systemctl status k3s                 # servicio (k3s-agent en el worker)
sudo journalctl -u k3s -n 50 --no-pager   # logs de K3s (-u k3s-agent en el worker)
```

---

## 6. Red

```bash
# En una VM de p1
ip -4 -br addr                            # eth0 gestión, eth1 subject, flannel.1, cni0
ip route                                  # salida por eth0, pods del otro nodo por flannel.1
ip -d link show flannel.1                 # túnel VXLAN: debe decir "dev eth1"
ping -c1 192.168.56.111                   # la otra VM por eth1

# En el host: la cadena DNS (las cuatro líneas deben dar NOERROR)
for s in 192.168.5.2 192.168.121.1; do for t in A AAAA; do
  echo "$s $t: $(dig +tries=1 +time=4 @$s registry-1.docker.io $t | grep -o 'status: [A-Z]*')"
done; done
```

`make p1-topology` hace todo esto de golpe y lo dibuja. Explicación completa
de la red en [red.md](red.md).

---

## 7. Cuando algo falla

| Síntoma | Causa probable | Qué hacer |
|---|---|---|
| `box 'iot/debian13' no está instalada` | El host se recreó y la box vivía dentro | `make box` (o `make p1`, que la construye) |
| `curl: (56) ... unexpected eof` en `make box` | Corte de red al bajar la imagen de Debian | Repetir `make box`: reanuda donde se quedó |
| `Machine already provisioned` y los cambios no se aplican | Vagrant no repite los scripts | `vagrant provision` o `make p1-down && make p1` |
| `virDomainSetMemory failed: domain is not running` | VMs viejas con otra configuración | `make p1-down && make p1` |
| `vagrant up` se cuelga ~6 min montando carpetas | Sin `synced_folder` libvirt usa NFS | Declarar `synced_folder ... type: "rsync"` |
| Pods en `ContainerCreating` mucho rato, nodos `Ready` | No se descargan imágenes (DNS) | `kubectl describe pod`; comprobar DNS (sección 6) |
| `connection refused` a `localhost:8080` | `kubectl` ejecutado en el host, no en la VM | `vagrant ssh dbonillaS` |
| `permission denied` en `/etc/rancher/k3s/k3s.yaml` | `kubectl` sin kubeconfig propio (sesión no interactiva) | `sudo kubectl` o `export KUBECONFIG=~/.kube/config` |
| `No rule to make target` | Estás dentro de `p1/`, no en la raíz | `cd ..` |
| El aprovisionamiento termina en verde pero no hay K3s | Algo en el script no se ejecutó (`sh -n`, guarda vacía) | `make p1-check` dice qué falta; `bash -n` revisa sintaxis |

Cada uno de estos tiene su entrada en [diario.md](diario.md) con la causa y
la verificación.

---

## 8. Lo que no hay que hacer

- **`git add .`** — la raíz tiene archivos sueltos que no deben subirse.
  Añade rutas concretas.
- **Subir `.vagrant/`** — contiene el token del cluster. Está en `.gitignore`.
- **p1 y p2 a la vez** — misma IP.
- **Editar a mano el host** (instalar paquetes, tocar libvirt). Lo que no
  esté en Ansible desaparece con el próximo `make rebuild`.
