# Diario de problemas

Cada entrada es un problema real que nos encontramos: qué vimos, por qué
pasaba, cómo lo resolvimos y cómo comprobar que sigue resuelto. Es la fuente
principal de la memoria del RNCP7.

---

## 2026-12-02 · No existe Vagrant para Linux arm64

**Síntoma.** Para la versión local en un Mac con Apple Silicon necesitábamos
Vagrant dentro de una VM Linux arm64. El rol `vagrant` falla: el repositorio
apt de HashiCorp no tiene paquete para esa arquitectura.

**Causa.** HashiCorp solo publica Vagrant para Linux amd64 e i686
(comprobado en `releases.hashicorp.com/vagrant/index.json`, versión 2.4.9).
Ubuntu 24.04 tampoco lo empaqueta desde el cambio de licencia (`apt-cache
policy vagrant` → `Candidate: (none)`).

**Solución.** La VM local es Debian 13 (trixie), que sí empaqueta `vagrant`
2.3.x y `vagrant-libvirt` 0.12.2. Además el plugin llega ya instalado y no
hay que compilarlo. El rol `vagrant` elige el camino según la arquitectura:
HashiCorp en amd64, Debian en arm64 (ADR-017).

**Verificación.** `vagrant plugin list` dentro de la VM muestra
`vagrant-libvirt (0.12.2, system)`.

---

## 2026-12-02 · El rol kvm fallaba en arm64 aunque KVM funcionara

**Síntoma.** La primera tarea del rol `kvm` buscaba `vmx|svm` en
`/proc/cpuinfo` y paraba si no los encontraba.

**Causa.** `vmx` (Intel) y `svm` (AMD) son flags de x86. En arm64 no existen
nunca, aunque la virtualización funcione perfectamente.

**Solución.** Comprobar `/dev/kvm`, que es lo que de verdad necesita QEMU en
cualquier arquitectura, y después `kvm-ok`. Además el paquete de QEMU se
elige por arquitectura (`qemu-system-x86` o `qemu-system-arm` + firmware
UEFI). Aprovechamos para quitar `amd64` y `jammy` escritos a mano en los
roles `docker`, `vagrant` y `k3s-tools`: ahora salen de los facts.

**Verificación.** `make ENV=lima provision` termina con `failed=0`.

---

## 2026-12-02 · "permission denied" en docker justo después de aprovisionar

**Síntoma.** Ansible termina bien, el usuario está en el grupo `docker`,
pero `docker ps` por SSH da `permission denied ... docker.sock`.

**Causa.** Lima usa una conexión SSH maestra persistente (`ControlMaster
auto`, `ControlPersist yes`) que se abre al arrancar la VM, antes de que
Ansible añada el usuario a `docker`, `kvm` y `libvirt`. Las sesiones nuevas
reutilizan esa conexión y heredan los grupos antiguos.

**Solución.** `make ENV=lima provision` cierra la conexión maestra al
terminar (`ssh -O exit`). La siguiente abre sesión con los grupos nuevos.

**Verificación.** Tras `provision`, `id -nG` dentro de la VM incluye
`libvirt docker kvm` y `docker ps` funciona sin sudo.

---

## 2026-12-02 · `kvm-ok: command not found` por SSH

**Síntoma.** `make check-host` fallaba con código 127, pero la tarea de
Ansible que ejecuta `kvm-ok` pasaba.

**Causa.** En Debian `kvm-ok` está en `/usr/sbin`, que no forma parte del
PATH de una sesión SSH no interactiva de un usuario normal. Ansible lo
ejecuta como root, por eso allí sí lo encontraba.

**Solución.** `check-host` llama a `/usr/sbin/kvm-ok` con ruta completa
(misma ruta en Ubuntu).

---

## 2026-12-02 · "Host disponible en" salía vacío al crear el host

**Síntoma.** Tras `make infra`, el mensaje final no mostraba la IP.

**Causa.** GNU Make expande toda la receta antes de ejecutar la primera
línea. `$(HOST_IP)` se calculaba cuando el host aún no existía. Pasaba
también en Azure tras el primer `terraform apply`.

**Solución.** La última línea llama a un make recursivo (`$(MAKE) host-ip`),
que vuelve a evaluar `HOST_IP` con el host ya creado.

---

## 2026-12-06 · Prueba de la cimentación local en tres niveles

No es un problema, sino la evidencia de que la capa 1 local cumple su
contrato ("una VM Linux con /dev/kvm, accesible por SSH").

| Nivel | Prueba | Resultado |
|---|---|---|
| VM | Debian 13 arm64, 4 CPU, 8 GB, repo montado con escritura | OK |
| VM | Puerto 8099 de la VM visible en el Mac (Lima reenvía localhost) | HTTP 200 |
| Herramientas | `kvm-ok`, Vagrant + vagrant-libvirt, `docker run hello-world` | OK |
| Herramientas | libvirt crea la red `192.168.56.1/24` del subject | OK |
| Anidación | VM Debian 13 dentro de la VM de Lima con `qemu -accel kvm` | login en 18 s |

Destruir y reconstruir (`make ENV=lima destroy infra provision check-host`)
tarda 3 min 21 s (2026-12-02).

---

## 2026-12-06 · La suscripción de Azure devuelve 403

**Síntoma.** Al intentar apagar la VM de Azure, `az` no encuentra el grupo
`rg-iot-42` y la segunda suscripción "Azure for Students" responde
`403 Forbidden`, tanto con la sesión de `az` como con el Service Principal
de `.env`.

**Causa probable.** Suscripción deshabilitada (crédito agotado o caducada) o
permisos del Service Principal perdidos tras rotar la credencial. Sin
confirmar: hay que mirarlo en el portal.

**Consecuencia.** Refuerza la decisión de no depender de Azure como host
(ADR-017). El estado de Terraform ha quedado desfasado y se limpiará al
retirar Azure.

---

## 2026-12-07 · `ACPI requires UEFI on this architecture` al crear VMs arm64

**Síntoma.** `vagrant up` con la box arm64 falla al definir el dominio:
`virDomainDefineXML failed: unsupported configuration: ACPI requires UEFI`.

**Causa.** vagrant-libvirt activa por defecto las features `acpi`, `apic` y
`pae` (pensadas para x86). Con `loader` y sin `nvram`, declara el firmware
como ROM (`type='rom'`) y libvirt no lo considera UEFI. En aarch64 libvirt
exige UEFI para ACPI. Poner `nvram` no sirve en una box: sería una ruta fija
compartida por todas las VMs.

**Solución.** El Vagrantfile interno de la box arm64 pone `features = []`.
El kernel arm64 arranca con el device tree que genera QEMU.

**Verificación.** Las VMs llegan al login (visto por consola serie).

---

## 2026-12-07 · Vagrant espera hasta el timeout: no hay claves SSH de host

**Síntoma.** La VM arranca, pero `vagrant up` acaba en "Timed out while
waiting for the machine to boot". En la consola serie: `FAILED to start
ssh.service`.

**Causa.** La imagen cloud de Debian no trae claves de host de SSH: las crea
cloud-init, que hemos desactivado. Debian tiene `sshd-keygen.service`, pero
con `ConditionFirstBoot=yes`, y systemd solo considera primer arranque si
`/etc/machine-id` no existe o contiene `uninitialized`. Lo habíamos vaciado,
y un fichero vacío no cuenta.

**Solución.** El script escribe `uninitialized` en `/etc/machine-id`. Arregla
a la vez las claves SSH y que cada VM tenga su propio machine-id (si no, el
DHCP de libvirt daría la misma IP a las dos).

**Verificación.** `cat /etc/machine-id` es distinto en cada VM y `eth0`
recibe IPs distintas.

---

## 2026-12-07 · `sudo: /etc/sudoers.d/vagrant is owned by uid 501`

**Síntoma.** Vagrant entra por SSH, pero no cambia el hostname ni levanta
`eth1`: `sudo` pide contraseña.

**Causa.** `virt-customize --upload` conserva el uid del fichero de origen
(501, el usuario que ejecuta el script). sudo ignora un fichero de sudoers
que no sea de root.

**Solución.** `chown root:root` de los ficheros subidos dentro del propio
`virt-customize`.

**Verificación.** `vagrant ssh <vm> -c 'sudo -n id -u'` → `0`; hostname e IP
de eth1 correctos y ping entre `192.168.56.110` y `.111`.

---

## 2026-12-07 · `mount.nfs: Connection timed out` en /vagrant

**Síntoma.** Con la box ya correcta, `vagrant up` tarda ~6 min y falla
montando `/vagrant`.

**Causa.** Con libvirt, la carpeta compartida por defecto (`.` → `/vagrant`)
es de tipo NFS, que necesita un servidor NFS en el host.

**Solución.** Pendiente de decidir en el Vagrantfile de p1 (código
evaluado): desactivarla o elegir otro tipo (rsync viene en la box).

---

## 2026-12-07 · Primer `vagrant up` en paralelo falla subiendo la box

**Síntoma.** La primera vez que se usa la box, una de las dos VMs falla en
`handle_storage_pool.rb`; la otra arranca. El segundo `vagrant up` funciona.

**Causa.** Las dos VMs intentan copiar a la vez la box al pool de libvirt.
Solo ocurre mientras el volumen base no existe.

**Solución.** Pendiente: `vagrant up --no-parallel` la primera vez, o
asumirlo. Se observó una sola vez.

---

## 2026-12-07 · El host veía el repo entero, incluido `.env`

**Síntoma.** No era un fallo, sino exposición: la VM de Lima montaba todo
el repo con escritura. Desde dentro se podían leer las credenciales del
Service Principal (`.env`) y reescribir `.git`.

**Causa.** Montar `$(CURDIR)` era lo más simple, pero el host solo ejecuta
Vagrant (p1, p2, bonus), K3d (p3) y el script de la box. Ansible y Terraform
corren en el cliente.

**Solución.** El Makefile define una sola vez qué carpetas necesita el host
(`HOST_RW_DIRS := p1 p2 p3 bonus`, `HOST_RO_DIRS := infra/boxes`). Lima
monta solo esas, en la misma ruta que en el Mac. Las cimentaciones remotas
usarán la misma lista para copiar.

**Verificación.** Tras `make destroy infra provision check-host` (4 min
30 s): dentro de la VM, `ls` de la raíz del repo muestra solo `bonus infra
p1 p2 p3`; `.env` no existe; `p1/` admite escritura; `infra/boxes/` es de
solo lectura.

---

## 2026-12-12 · Ansible aceptaba cualquier clave de host

**Síntoma.** No había error visible. `ansible.cfg` tenía
`host_key_checking = False`, y `~/.ssh/known_hosts` había acumulado una
entrada `[127.0.0.1]:<puerto>` por cada VM de Lima reconstruida.

**Causa.** Con la comprobación desactivada, Ansible se conecta aunque la
clave del host no coincida: un intermediario pasaría desapercibido. Además,
Lima elige un puerto distinto en cada arranque, así que las entradas viejas
nunca se limpian y un puerto reutilizado apuntaría a una clave caducada.

**Solución.** `ssh_args` con `StrictHostKeyChecking=accept-new` para todas las
cimentaciones. En lima, el inventario usa además el `known_hosts` que Lima
regenera para su VM, con el alias `lima-iot-local` en vez de
`127.0.0.1:<puerto>`.

**Verificación.** `make provision` termina con `failed=0` y no añade líneas a
`~/.ssh/known_hosts`. Con un `known_hosts` falso, Ansible para con
"Host key verification failed".

---

## 2026-12-12 · K3d no lo instala Ansible, a propósito

**Contexto.** Al dibujar los roles vimos que ninguno instala K3d, y p3 lo
necesita.

**Decisión.** Dejarlo así. El subject exige, en la parte 3, "a script to
install all the necessary packages and tools during your defense". Ese script
es `p3/scripts`. Si Ansible dejara K3d instalado, la instalación del script
nunca se ejecutaría en nuestro host y no sabríamos si funciona hasta la
defensa. Queda documentado en el rol `k3s-tools`.

**Pendiente.** Docker y kubectl sí los instala Ansible, y el script de p3
también debe instalarlos. Mismo problema: hay que decidir si se quitan de
Ansible antes de empezar p3.

---

## 2026-12-15 · `vagrant up` reutilizaba las VMs viejas de p1

**Síntoma.** El primer `make p1` con el Vagrantfile nuevo paró con
`Call to virDomainSetMemory failed: Requested operation is not valid: domain
is not running`. En el siguiente intento las VMs arrancaron, pero Vagrant dijo
`Machine already provisioned` y no ejecutó ningún script.

**Causa.** En libvirt seguían `p1_dbonillaS` y `p1_dbonillaSW`, creadas días
antes con otra configuración (512 MB) y apagadas. `vagrant up` no crea una VM
si ya existe: la arranca. Al hacerlo, vagrant-libvirt intenta ajustar la
memoria a la del Vagrantfile, y libvirt no deja cambiarla en caliente en una
VM apagada. Además, `.vagrant/machines/` conservaba la marca de "ya
provisionada" del primer `up`, así que los scripts nuevos nunca se ejecutaban.

**Solución.** `make p1-down` (`vagrant destroy -f`) y `make p1`. Las VMs de p1
son desechables: todo lo que importa sale del Vagrantfile y de `scripts/`.

**Verificación.** Tras cambiar la configuración de las máquinas, `make p1-down
&& make p1` crea VMs nuevas y el log muestra `Running provisioner: shell`.

---

## 2026-12-15 · El bloque del proveedor se ignoraba sin avisar

**Síntoma.** Ninguno visible: lo encontramos revisando el Vagrantfile. Los
valores de `lv.cpus` y `lv.memory` no llegaban a las VMs, que se habrían
creado con los valores por defecto de vagrant-libvirt.

**Causa.** `config.vm.provider ":libvirt" do |lv|`. Con comillas es la cadena
`":libvirt"`, no el símbolo `:libvirt`: Vagrant lo toma como la configuración
de un proveedor que no existe y no la aplica a ninguna máquina.

**Solución.** `config.vm.provider :libvirt do |lv|`, sin comillas.

**Verificación.** El paso 2 de `make p1-check` comprueba 1 CPU y memoria
≤ 1024 MB dentro de cada VM, no en el Vagrantfile. Con el error, el valor
correcto se habría dado solo por coincidencia.

---

## 2026-12-15 · Guardas de variables que no guardaban nada

**Síntoma.** `server.sh` paraba con `NODE_IP: falta NODE_IP` y después con
`SERVER_IP: falta SERVER_IP`. `worker.sh`, en cambio, no se quejaba de nada
aunque le faltaran las mismas variables.

**Causa.** Tres fallos distintos:

- El Vagrantfile no pasaba `NODE_IP` en `env:`. En un intento la añadimos
  sustituyendo `SERVER_IP` en vez de sumarla: `env:` es un hash, y cada
  variable es un par más.
- En `worker.sh` las guardas estaban escritas `: "K3S_TOKEN:?falta…}"`, sin
  `${`. Eso es una cadena literal: `:` la ignora y el script sigue. Era una
  guarda que no comprobaba nada.
- `INSTALL_K3S_EXEC= "server …"`: con un espacio después del `=`, bash asigna
  una cadena vacía y ejecuta `"server …"` como si fuera un comando.

**Solución.** Cada script exige solo lo que usa: el servidor `K3S_TOKEN` y
`NODE_IP`; el agente además `SERVER_IP`, para construir `K3S_URL`. Las guardas
van con `"${VAR:?mensaje}"` y las asignaciones sin espacios.

**Verificación.** `bash -n p1/scripts/*.sh` en el Mac antes de cada intento.
Si quitas una variable del `env:`, el aprovisionamiento para con `falta <VAR>`
en vez de continuar.

---

## 2026-12-15 · El aprovisionamiento terminaba en verde sin instalar K3s

**Síntoma.** `vagrant provision dbonillaSW` terminaba sin errores, pero
`make p1-check` daba `k3s-agent no está activo` y `dbonillaSW no aparece en
kubectl get nodes`. En la VM no existía `/usr/local/bin/k3s` y el journal de
`k3s-agent` estaba vacío.

**Causa.** La tubería acababa en `curl -sfL https://get.k3s.io | … bash -n`
(después `sh -n`). `-n` le dice al intérprete que lea el script y compruebe la
sintaxis *sin ejecutarlo*. El instalador es sintácticamente válido, así que
salía con código 0: para `set -e` y para Vagrant todo había ido bien. Se coló
al copiar el comando que usábamos para revisar los scripts en el Mac.

**Solución.** `… | sh -`. El guion solo significa "lee el script de la entrada
estándar".

**Verificación.** Durante el aprovisionamiento aparecen las líneas
`[INFO] Downloading binary` y `systemd: Starting k3s-agent`, y el paso 3 de
`make p1-check` pasa entero.

**Lección.** Un código de salida 0 dice que nada falló, no que algo se hizo.
Por eso `p1-check` comprueba el resultado (servicio activo, nodo `Ready`) y no
se fía de lo que devuelve `vagrant`.

---

## 2026-12-15 · p1 cerrado tras destruir y reconstruir

**Criterio.** `make p1-down && make p1 && make p1-check` desde cero, sin tocar
nada a mano.

**Resultado.** Los tres pasos de `p1-check` en verde. Las VMs tenían 2 minutos
de vida y los nodos unos 95 s, así que la comprobación es de máquinas nuevas.
Desde `dbonillaS`, el usuario `vagrant` ve los dos nodos con `kubectl`, sin
`sudo`:

```
dbonillas    Ready   control-plane,master   192.168.56.110   v1.27.4+k3s1
dbonillasw   Ready   <none>                 192.168.56.111   v1.27.4+k3s1
```

**Notas.** El token vive en `p1/.vagrant/k3s_token` (permisos `600`, ignorado
por `.gitignore`) y sobrevive a `vagrant destroy`: es uno por entorno, no uno
por VM. Para rotarlo, borra el archivo antes del `up`.

---

## 2026-12-15 · Nodos Ready y ningún pod en marcha: el DNS no resolvía IPv6

**Síntoma.** `make p1-check` en verde, los dos nodos `Ready`. Pero al
documentar la red, `kubectl get pods -A` mostró todos los pods de
`kube-system` (coredns, traefik, metrics-server, local-path) en
`ContainerCreating` desde hacía 66 minutos. Los eventos decían
`FailedCreatePodSandBox ... failed to pull image "rancher/mirrored-pause:3.6"
... dial tcp: lookup registry-1.docker.io: Try again`.

**Causa.** La resolución DNS pasa por tres saltos: VM → dnsmasq de libvirt
(192.168.121.1) → resolver de Lima (192.168.5.2) → Mac. Medido con `dig` en
cada salto:

| Servidor | A | AAAA |
|---|---|---|
| Lima (192.168.5.2) | NOERROR | **SERVFAIL** (para cualquier nombre) |
| libvirt (192.168.121.1) | NOERROR | **sin respuesta** (timeout) |

Con su valor por defecto (`hostResolver.ipv6: false`), Lima contesta SERVFAIL
a las consultas AAAA en vez de "no hay registros". dnsmasq no reenvía ese
SERVFAIL y la VM espera hasta el timeout. glibc lo disimula: tras 5 s sigue
con la respuesta A (por eso `curl` funcionaba, en 6 s). containerd usa el
resolver de Go, que pide A y AAAA a la vez y da error si una falla: K3s no
podía descargar ni la imagen `pause`, base de todos los pods.

**Solución.** `hostResolver: { ipv6: true }` en `infra/local/lima.yaml`. Para
la VM ya creada: `vagrant halt`, `limactl stop`, `limactl edit --set
'.hostResolver.ipv6 = true'` y `limactl start`. Un minuto después de `make
p1`, los 8 pods de `kube-system` estaban `Running` o `Completed`.

**Verificación.** Desde `iot-local`, `dig @192.168.5.2` y `dig
@192.168.121.1` de `registry-1.docker.io` en A y AAAA dan `NOERROR` (con
alguna VM de p1 encendida, si no la red de libvirt no existe). `make p1-check`
tiene un paso nuevo: los pods de `kube-system` deben estar `Completed` o
`Running` con todos sus contenedores listos (`n/n`), con hasta 180 s de
espera tras un `up`. `dig` lo instala ahora el rol `common`.

**Lección.** Igual que con `sh -n`: un estado verde de un nivel (nodo
`Ready`) no demuestra que funcione el nivel de arriba (pods). El check tiene
que mirar lo que de verdad se usa. Detalle de la red en `docs/red.md`.

---

## 2026-12-15 · `make rebuild` no reconstruía p1, y `verify` podía mentir

**Síntoma.** Tras `make rebuild`, `p1-check` paró con `box 'iot/debian13' no
está instalada en el host`.

**Causa.** Dos fallos del Makefile:

- `rebuild` era `destroy infra provision verify`. Al borrar la VM de Lima se
  pierden la box y las VMs de p1, que viven dentro, y nada las volvía a crear
  antes de comprobar.
- `p2-check` y `p3-check` solo hacían `echo "TODO"`, que sale con 0. Con p1 en
  verde, `make verify` habría dicho "Todo verificado" sin mirar p2 ni p3.

Al repetir la prueba apareció un tercero, en el paso de pods que añadimos
hoy a `p1-check`: justo después de un `up` pasaba con 5 pods. Los de
traefik no existen hasta que termina el Job `helm-install-traefik`, así que
el check daba por bueno un cluster a medio arrancar.

**Solución.** `rebuild: destroy infra provision check-host box p1 p1-check`,
con un comentario sobre dónde entra p2 (detrás de `p1-down`, por la IP
compartida). Los checks sin escribir fallan con "sin implementar". El paso de
pods espera primero a que todos los Jobs de `kube-system` terminen.

**Verificación.** Lima recreada por `rebuild` trae `hostResolver.ipv6: true` y
`dig` (rol `common`). Luego `make p1-down && make p1 && make p1-check`: `up`
en 62 s, check en verde con los 8 pods, 100 s en total. Falta cronometrar un
`make rebuild` completo de una vez (issue #13).

**Añadido (mismo día).** El siguiente `make rebuild` paró en `box` con
`curl: (56) OpenSSL ... unexpected eof while reading`: el servidor de Debian
cortó la descarga de la imagen (~337 MB) a mitad. El script no reintentaba y,
al repetir, empezaba de cero. Ahora `curl` usa `--retry-all-errors` (con solo
`--retry` no se reintentan los cortes) y descarga a un `.part` que se reanuda
con `-C -`. Si la suma SHA512 final no coincide, la imagen se borra para no
reanudar sobre algo corrupto. Probado con la imagen cortada que había quedado
en caché: reanudó de 325,6 a 337,1 MB, pasó la suma, box en 71 s, y después
`make p1 && make p1-check` en verde (8 pods) en 106 s.

---

## 2026-12-29 · Rocky 10 arm64 en Lima: arranca, pero con cuatro trampas

**Contexto.** Para tener p2 en dos distribuciones (Debian 13 y Rocky 10, la
de Cristian) sobre la misma Lima, probamos la box oficial de Rocky para arm64
(`Rocky-10-Vagrant-Libvirt-10.3-20261112.0.aarch64`, 387 MB, SHA256
verificado). Prueba hecha fuera del repo, con la IP 192.168.56.150 para no
chocar con p1.

**Hallazgos.**

1. **Tal cual no arranca:** `ACPI requires UEFI on this architecture`. Su
   Vagrantfile interno solo dice `driver = "kvm"`, y vagrant-libvirt usa
   opciones de PC x86 (`pae`, vídeo `cirrus`, ratón `ps2`). Arranca en 59 s
   con los mismos ajustes que nuestra box Debian (ADR-018): `machine_arch
   aarch64`, `machine_type virt`, `loader AAVMF`, sin vídeo, `inputs []`,
   `features []`.
2. **La IP fija no se aplica, sin ningún error.** El Vagrant de Debian
   (2.3.8) configura la red de las distribuciones Red Hat escribiendo
   `/etc/sysconfig/network-scripts/ifcfg-*`, y Rocky 10 ya no tiene esa
   carpeta, solo NetworkManager. Resultado: `enp3s0` con 192.168.56.30 por
   DHCP y una segunda ruta por defecto. En p2 rompería el requisito de la
   .110. Se arregla en el script con `nmcli con mod <conexión>
   ipv4.method manual ipv4.addresses <ip>/24 ipv4.never-default yes`.
3. **Las interfaces se llaman `enp2s0` y `enp3s0`, no `eth0`/`eth1`.** La
   detección por IP del script de Cristian lo resuelve; `eth1` escrito a
   mano no.
4. **`sudo` no ve `/usr/local/bin`** (`secure_path` de Rocky): `sudo k3s`
   da "command not found". Hay que usar la ruta completa, como hace
   Cristian (`/usr/local/bin/kubectl`).

**Memoria.** Con 1024 MB, K3s instala pero la API no llega a responder
(`TLS handshake timeout`, 701/947 MB usados). Con 2048 MB: nodo `Ready` en
118 s desde cero, 1114 MB usados. Debian con p1 funciona con 1024: Rocky
pesa más.

**SELinux.** Sigue en Enforcing. El instalador de K3s añade solo
`container-selinux` (Rocky) y `k3s-selinux` (de Rancher, paquete **el9**
sobre Rocky 10). Los procesos corren como `container_runtime_t` y no hubo
ningún AVC denied.

**Sin probar todavía.** Los manifiestos de p2 sobre Rocky, y el Ingress
desde fuera de la VM con firewalld activo (puerto 80).

**Estado.** VM de prueba borrada. La box `rocky10/arm64` queda instalada en
el host para cuando se adapte p2.

---

## 2026-12-29 · Los checks dependían de Debian, y un check nuevo dio un falso negativo

**Contexto.** Hay dos p1 (el mío sobre Debian, el de Cristian sobre Rocky) y
el que se entrega se ejecutará en un ordenador del campus: x86_64, Ubuntu
22.04, VirtualBox 7.0.18, sin Vagrant, sin sudo, 15 GB en `goinfre` y 50 GB
en `sgoinfre`. Para que las dos versiones se puedan comparar con la misma
prueba escribimos `docs/contrato.md`, y al revisar los checks vimos que el
acoplamiento estaba también en ellos.

**Problema.** `make p1-check` exigía la IP en `eth1`, y `make p1-topology`
decidía qué interfaz era "gestión" y cuál "subject" por el nombre. En Rocky
(`enp3s0`) o en VirtualBox (`enp0s8`) habrían fallado con el cluster bien.
Además, los dos usaban `sudo kubectl`, que en Rocky da "command not found"
porque el `secure_path` de sudo no incluye `/usr/local/bin`. El check de la
box exigía libvirt.

**Solución.**
- La red del subject se busca por la IP (192.168.56.0/24, valor del
  enunciado), y la de gestión por la ruta por defecto.
- `kubectl` va con la ruta completa.
- La box vale para cualquier provider; el check dice cuál es.
- Check nuevo en `p1-check`: el túnel VXLAN de flannel sale por la interfaz
  privada. Hasta ahora solo lo miraba `p1-topology`, y es justo lo que
  arregla `flannel-iface`.

**Falso negativo.** El check del túnel, ejecutado nada más arrancar las VMs,
falló: en el agente aún no existía `flannel.1` y el server seguía
`NotReady`. A los 45 s todo estaba bien. Era la misma carrera que tuvimos
con los pods: un check que mira una sola vez justo después del arranque
miente. Ahora espera con límite (`NODE_WAIT`, 90 s por defecto) a que los
dos nodos estén `Ready`, y mira el túnel después. Probado con
`vagrant reload` y el check justo detrás: verde a la primera, 8 s.

**Estado.** `p1-check` y `p1-topology` en verde con mi p1 (Debian, Lima). Sin
probar con Rocky ni con VirtualBox.

---

## 2026-12-29 · Mi p1 adaptado al contrato: tres fallos que no daban error

**Contexto.** Adapté mi p1 (Debian 13, Lima) a `docs/contrato.md`, en la rama
`fix/p1-dbonilla`. Cambios:
- K3s `v1.27.4` → `v1.37.3+k3s1`, fijada en el Vagrantfile y pasada por `env:`.
- Token de agente (`AGENT_TOKEN`) en lugar de `K3S_TOKEN`.
- Configuración en `/etc/rancher/k3s/config.yaml`, no en opciones del instalador.
- Interfaz privada detectada por la IP.
- Esperas con límite hasta API y nodo `Ready`.
- traefik, servicelb, metrics-server y local-storage desactivados en p1.
- Carpeta compartida desactivada.
- Las dos máquinas generadas con un bucle sobre una tabla `NODES`.

**Fallos encontrados por el camino, todos silenciosos:**

1. **`File.write` con las opciones de `File.open`.** Se quería crear el token
   con `WRONLY | CREAT | EXCL` y modo 600, pero con `File.write` Ruby toma
   el número de las opciones como *texto* y el `0o600` como *posición*, e
   ignora el bloque. Probado: 384 bytes nulos y luego `2561` (en Linux
   sería `193`), con permisos 644. El token habría sido fijo, adivinable y
   legible por todos, y `vagrant up` no habría dado ningún error. Corregido
   con `File.open`. Comprobado: 64 caracteres hexadecimales, modo 600.
2. **`[-n "$IFACE" ]` sin espacio.** `[` es un comando: bash buscaba
   `[-n`, no existía (código 127), y el `|| die` mataba el script aunque
   la interfaz sí se hubiera encontrado. `bash -n` no lo detecta.
3. **Lista YAML sin espacio tras el guion** (`-traefik`). YAML lo lee como un
   único texto, no como una lista: K3s no habría desactivado nada y traefik
   habría consumido la memoria de la VM de 1024 MB.

Y uno de orden: las guardas `: "${NODE_IP:?…}"` estaban puestas después
del primer uso de `NODE_IP`. Con `set -u` el script habría muerto antes de
llegar a ellas, con un mensaje que no dice de dónde debía venir la variable.

**Comprobado.**
- `tls-san` no hace falta: K3s ya incluye la `node-ip` en el certificado de
  la API (`openssl x509 … -ext subjectAltName`), tanto en 1.27 como en 1.37.
- `kubectl` funciona sin `sudo` gracias a `write-kubeconfig-mode: 0640` y
  `write-kubeconfig-group: vagrant`. Ya no hace falta copiar el kubeconfig
  a `~/.kube`.
- Volver a aprovisionar no reinstala nada: 3 s.

**Para la defensa.** Vagrant levanta las dos VMs en paralelo, y el agente
dijo `listo` *antes* que el servidor: `k3s-agent` estaba activo pero aún no
podía unirse, porque la API todavía no respondía. Reintentó solo y entró.
"Servicio activo" no significa "unido al cluster"; eso lo prueba
`kubectl get nodes` desde el servidor, que es lo que mira `make p1-check`.

**Estado.** Tras `make p1-down && make p1`:
- `make p1` en 55 s;
- `make p1-check` todo en verde: 969 MB por VM y 2 pods en kube-system
  (coredns y el Job `helm-install-gateway-api-crd`, que es nuevo en 1.37);
- `make p1-topology` con los 10 checks en verde.

---

## 2026-12-30 · Cimentación `native`, dos falsos negativos más y el cierre de HCP Vagrant

**Contexto.** Cristian trabaja en WSL (x86, libvirt) y eandres en los
ordenadores del campus (VirtualBox, sin sudo). Escribimos `ENV=native`
(ADR-019) para que los tres usemos el mismo `Makefile` y el mismo Ansible.

**Problemas encontrados por el camino.**

1. **El montaje de Lima se quedó vacío.** Al crear `feat/p1` desde `main`,
   git borró `infra/boxes/` (en `main` no existe) y la volvió a crear con los
   merges. Lima seguía apuntando a la carpeta borrada: `make box` daba
   "No such file". Con `p1/` no pasó porque `p1/.vagrant/` no está en git y la
   carpeta nunca se borró. **Solución:** `make stop start`. **Regla:** tras
   cambiar a una rama donde no existe una carpeta montada, reiniciar Lima.
2. **ufw en la máquina de otro.** El rol `common` activa ufw con todo
   cerrado hacia dentro. En una VM dedicada está bien; con `native` sería el
   WSL de Cristian. Ahora va detrás de `iot_manage_firewall`, que `native`
   pone a `false`. En Lima se sigue aplicando (`make provision` en verde).
3. **Falsos negativos de `p1-check` tras reiniciar las VMs.** `k3s-agent`
   estaba en `activating` esperando a la API del server, que arrancaba a la
   vez, y el check lo miraba antes. Además, justo tras un reinicio,
   Kubernetes puede mostrar el nodo `Ready` con el estado anterior (~40 s).
   Ahora los servicios se miran después de esperar a los nodos, y el agente
   se espera por su cuenta, con límite. Probado con `vagrant reload` y el
   check justo detrás: verde a la primera.

**El cierre de HCP Vagrant.** El ADR-018 decía "el registro cierra el
2026-12-31" sin fuente. Comprobado: HashiCorp cierra HCP Vagrant (antes
Vagrant Cloud) ese día; desde el 1 de octubre no admite boxes nuevas. El CLI
sigue. A nosotros no nos afecta en libvirt (`iot/debian13` se construye desde
`cloud.debian.org`, y la de Rocky viene de `dl.rockylinux.org`), pero sí a la
box de VirtualBox del campus, `bento/debian-13`, que solo estaba ahí y para
la que el registro no publica suma. Se descargó la copia oficial el
2026-12-30 y se calculó su SHA256. Pendiente: dónde alojarla.

**Estado.** `native` escrito; el playbook pasa `--syntax-check` y reparte
bien los plays (con y sin sudo); en Lima, `provision`, `check-host` y
`p1-check` en verde. Sin probar en WSL ni en el campus.
