# deploy

Cómo levantar el clúster de p1 desde cero y comprobar que funciona.

## Qué se levanta

| Máquina | IP  | Papel | Memoria |
|---------|-----|-------|---------|
| cbustamaS | 192.168.56.110 | K3s server (plano de control) | 2048 MB |
| cbustamaSW | 192.168.56.111 | K3s agente (worker) | 512 MB  |

* Las VMs arrancan en serie: cbustamaSW empieza cuando cbustamaS ya está Ready.
* El token de unión lo genera el Vagrantfile la primera vez, en `.vagrant/k3s-agent-token`. No hay que configurar nada, y ese archivo no se sube nunca al repositorio.

## Requisitos

* Vagrant con el plugin vagrant-libvirt, y libvirt con KVM en el host. Probado con Vagrant 2.4.9 y vagrant-libvirt 0.12.2.
* Estas dos variables en `~/.bashrc`:

```bash
export VAGRANT_DEFAULT_PROVIDER=libvirt
export LIBVIRT_DEFAULT_URI=qemu:///system
```

* Unos 2,5 GB de RAM libres.
* Conexión a internet: la box de Rocky Linux se descarga la primera vez, y K3s se instala desde `get.k3s.io`.

## 1. Lanzar

```bash
# host, en la carpeta p1
time vagrant up 2>&1 | tee ../up-p1.log
```

* `time` mide cuánto tarda en total.
* `tee` guarda la salida en `../up-p1.log`, fuera de la carpeta del proyecto, para revisarla después.

**Qué se debería ver:** primero las líneas `[server]` y después las `[agent]`. Las dos tienen que acabar en `listo` y volver al prompt sin texto en rojo.

## 2. Comprobar

```bash
# host, en la carpeta p1
vagrant ssh cbustamaS
```

```bash
# [vagrant@cbustamaS ~]
kubectl get nodes -o wide
ip -4 addr show
free -m
exit
```

```bash
# host, en la carpeta p1
vagrant ssh cbustamaSW
```

```bash
# [vagrant@cbustamaSW ~]
systemctl is-active k3s-agent
ip -4 addr show
free -m
exit
```

**Funciona si se cumplen estas cuatro cosas:**

* `kubectl get nodes` funciona **sin sudo**.
* Salen dos nodos, `cbustamas` y `cbustamasw`, los dos en `Ready`.
* En INTERNAL-IP salen 192.168.56.110 y 192.168.56.111.
* `vagrant ssh` entra sin pedir contraseña.

El subject muestra la IP con `ip a show eth1`. Con libvirt, la interfaz de la red privada se llama `ens6` en lugar de `eth1`.

## 3. Pruebas de reproducibilidad

```bash
# host, en la carpeta p1
vagrant provision
```

Comprueba que los scripts se pueden volver a ejecutar sin romper nada: los dos tienen que volver a terminar en `listo`.

```bash
# host, en la carpeta p1
vagrant destroy -f && vagrant up
```

Comprueba que funciona desde cero. Después, repetir el paso 2.

## Si algo falla

Antes de destruir nada, mira el error y guárdalo:

```bash
# host, en la carpeta p1
vagrant ssh cbustamaS -c 'sudo journalctl -u k3s --no-pager | tail -50'
vagrant ssh cbustamaSW -c 'sudo journalctl -u k3s-agent --no-pager | tail -50'
```

Si una máquina se queda colgada o muy lenta, mira la memoria con `free -m` dentro de ella. Con 1 GB, el server se quedaba sin memoria cuando se unía el agente; por eso tiene 2048 MB.

## Avisos conocidos

* `[fog][WARNING] Unrecognized arguments: libvirt_ip_command`: sale en las dos máquinas. Causa: vagrant-libvirt 0.12.2 pasa una opción que fog-libvirt 0.16.0 ya no reconoce. No afecta: las IPs y el SSH funcionan igual.

## Parar y borrar

```bash
# host, en la carpeta p1
vagrant halt         # apaga las dos VMs, se conservan
vagrant destroy -f   # las borra del todo
```


## Errores normales al lanzar vagrant provision

* `Error: No matching Packages to list` (en rojo, solo con `vagrant provision`): el instalador de K3s pregunta a dnf si hay una actualización de `k3s-selinux`; como ya está la última, dnf responde con ese texto. No es un fallo: el script sigue y termina en `listo`.
* Vagrant pinta en rojo todo lo que va a la salida de error (stderr), aunque no sea un error. Lo que cuenta es que cada máquina termine en `listo`.

| Línea | De dónde sale | Por qué |
|-------|---------------|---------|
| `Error: No matching Packages to list` | El instalador de K3s | Pregunta a dnf si hay una **actualización** de `k3s-selinux`. Como ya está la última, dnf responde con ese texto. |
| `Last metadata expiration check…` | dnf           | dnf escribe esa línea informativa en stderr. |
| `Created symlink…` | `systemctl enable` | systemctl también escribe esa línea en stderr. |