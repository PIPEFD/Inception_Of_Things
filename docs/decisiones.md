# Decisiones de arquitectura

## ADR-001: Hipervisor remoto en Azure en vez de VirtualBox local

**Contexto.** El subject espera VMs gestionadas por Vagrant con VirtualBox
como ejemplo de provider. El equipo de desarrollo trabaja en ARM64 (Apple
Silicon), donde VirtualBox no tiene soporte.

**Opciones consideradas.**
- Emular x86_64 sobre ARM (QEMU sin aceleración): funcional pero
  extremadamente lento para levantar 2-3 VMs con K3s.
- UTM / VMware Fusion con soporte ARM nativo: no soporta virtualización
  anidada, que K3s con containerd puede necesitar según el runtime, y aleja
  el entorno del que verán los evaluadores en x86.
- Host remoto x86 con KVM, virtualización anidada, orquestado desde el
  portátil como cliente ligero: reproducible en cualquier arquitectura de
  cliente (macOS ARM/Intel, Linux, Windows+WSL2), porque el trabajo pesado
  ocurre en el host remoto.

**Decisión.** VM de Azure con virtualización anidada activada como host,
provisionada con Terraform y configurada con Ansible. El provider de Vagrant
pasa a ser `libvirt` en vez de `virtualbox`.

**Consecuencias.**
- El ejemplo de Vagrantfile del subject (con `modifyvm`, sintaxis de
  VirtualBox) no es aplicable directamente: hay que traducirlo a la sintaxis
  del provider `libvirt-vagrant`.
- Se añade una capa de infraestructura (Terraform) y una de configuración de
  host (Ansible) que el subject no pide pero que hacen falta para sostener
  esta elección — ver capas en `docs/arquitectura.md`.
- Coste y disponibilidad de Azure como dependencia externa del proyecto.

## ADR-002: Orden de roles de Ansible — kvm antes que vagrant

**Contexto.** El rol `vagrant` instala el plugin `vagrant-libvirt`, que se
compila en la propia máquina host.

**Decisión.** El rol `kvm` (que instala `libvirt-dev` y dependencias de
compilación) se ejecuta siempre antes que el rol `vagrant`.

**Consecuencias.** Si se invierte el orden, el playbook falla al compilar el
plugin, no siempre con un mensaje claro — hay que vigilar este orden en
cualquier refactor del Makefile o los playbooks.

## ADR-003: Tamaño de VM del host con virtualización anidada

**Contexto.** El host de Azure necesita exponer virtualización anidada (KVM
dentro de la VM) para correr las VMs de Vagrant encima.

**Decisión.** Usar series Dv3/Dv4/Dv5, Ev3/Ev4/Ev5 o Fsv2. Las series B están
descartadas explícitamente.

**Consecuencias — fallo silencioso conocido.** Con una serie B, la VM de
Azure se crea sin error, pero `kvm-ok` falla después al comprobar soporte de
virtualización anidada. Verificar el tamaño de la VM es el primer paso de
troubleshooting si `kvm-ok` falla.

## ADR-017: Versión local con Lima y Debian 13 arm64, sin Terraform

> Numeración compartida con `docs/arc42/09-decisiones.md` (ADR-004 a
> ADR-016, en la rama `docs/arc42`).

**Contexto.** El ADR-001 llevó el host a Azure porque en un Mac con Apple
Silicon no había forma de tener virtualización anidada. Eso cambió: desde
macOS 15, los chips M3 y posteriores la ofrecen a través de
Virtualization.framework. Además la suscripción de Azure dejó de responder
(403, ver diario 2026-12-06), y queremos una base que no dependa de una
cuenta en la nube.

**Opciones consideradas.**
- VirtualBox en el Mac: funciona en Apple Silicon desde la 7.1, pero no
  ofrece virtualización anidada en ARM. Sin `/dev/kvm` dentro, Vagrant no
  puede crear las VMs de p1.
- UTM / VMware Fusion / Parallels: posibles, pero no se controlan bien por
  línea de comandos ni se describen en un fichero versionable.
- Lima con `vmType: vz` y `nestedVirtualization: true`: CLI, la VM se
  describe en un YAML del repo, usa el hipervisor de Apple y expone
  `/dev/kvm` dentro.
- Ubuntu como sistema de la VM: descartado, no hay Vagrant para Linux arm64
  ni en HashiCorp ni en Ubuntu. Debian 13 empaqueta `vagrant` y
  `vagrant-libvirt` (diario 2026-12-02).
- Crear la VM de Lima con Terraform: no hay un provider mantenido, y Lima
  ya es declarativo y guarda su propio estado.

**Decisión.** `make ENV=lima` crea el host con Lima
(`infra/local/lima.yaml`, Debian 13 arm64) y lo configura con el mismo
`site.yml` que el resto de versiones. Terraform solo se usa donde hay una
API remota y un estado que compartir (Azure, Proxmox).

**Contrato de la capa 1.** Cualquier versión, la cree quien la cree, debe
entregar *una VM Linux con `/dev/kvm`, accesible por SSH con usuario y clave
conocidos*. Eso es lo que permite que la capa 2 (Ansible) y la capa 3
(Vagrant, K3s) sean idénticas en todas.

**Consecuencias.**
- Solo sirve en Macs M3 o posteriores con macOS 15+. En x86 la cimentación
  será VirtualBox (Ubuntu) o Proxmox.
- El host local es arm64 y la defensa es en x86. Lo que dependa de la
  arquitectura (box de Vagrant, arranque UEFI, imagen `wil42/playground`
  que solo existe en amd64) hay que validarlo también en x86 antes de dar
  un hito por cerrado.
- Los roles ya no pueden tener nada de arquitectura o distribución escrito a
  mano: sale de los facts (`deb_arch`, `distribution_release`).
- El vault pasa a `group_vars/azure/`: la versión local no pide ningún
  secreto.

## ADR-018: Box de Vagrant propia, construida desde la imagen cloud de Debian

**Contexto.** p1 y p2 necesitan una box de Vagrant para libvirt. En arm64
(host Lima) no existe ninguna box de Debian para libvirt en el registro
público, y ese registro cierra el 2026-12-31 (riesgo R1). La box oficial
`debian/trixie64` solo existe para amd64.

**Opciones consideradas.**
- Una box distinta por arquitectura, elegida en el Vagrantfile: el
  Vagrantfile de p1/p2 (código evaluado) tendría que saber en qué
  arquitectura corre, y en arm64 no hay ninguna que elegir.
- Box de terceros (generic/*, bento/*): sin libvirt + arm64 para Debian 13,
  y dependen igualmente del registro que cierra.
- Construirla con Packer: otra herramienta más y un instalador completo de
  Debian, cuando ya existe una imagen oficial lista para arrancar.
- Partir de la imagen cloud oficial (`debian-13-genericcloud-<arch>.qcow2`),
  verificarla con SHA512 y adaptarla con `virt-customize`.

**Decisión.** `infra/boxes/build-debian13.sh` construye la box
`iot/debian13` dentro del host, en la arquitectura del host, y la añade a
Vagrant. `make box` la ejecuta, y `make p1` / `make p2` dependen de ella
(si ya existe no hace nada). El Vagrantfile solo dice
`config.vm.box = "iot/debian13"`.

**Qué cambia respecto a la imagen original** (detalle y porqué en el
script):
- Sin cloud-init: no hay datasource; usuario y red se dejan hechos.
- Usuario `vagrant` con la clave insegura de Vagrant y sudo sin contraseña.
- Interfaces `eth0`/`eth1` (`net.ifnames=0`): el subject pide la IP en eth1.
- DHCP solo en `eth0`; `eth1` la configura Vagrant con la IP fija.
- `machine-id` a `uninitialized`: cada VM genera el suyo y sus claves SSH.
- Disco de 20 GB, rsync, sin actualizaciones automáticas.
- En arm64, el Vagrantfile de la box fija UEFI (AAVMF), sin vídeo ni ACPI.

**Consecuencias.**
- No dependemos del registro de Vagrant ni de terceros: solo de
  `cloud.debian.org`, verificado por suma.
- Primera construcción ~1 min; dos VMs de p1 arrancan en ~30 s.
- Probado en arm64 (Lima). El camino amd64 está escrito pero sin probar
  hasta tener la cimentación VirtualBox o Proxmox.
- Al reconstruir con `FORCE=1`, el volumen base antiguo queda en el pool
  de libvirt (`virsh vol-list default`). No se borra automáticamente porque
  los discos de las VMs existentes dependen de él.

## Notas de seguridad transversales

Al revisar cualquier cambio en este repo, el orden de prioridad es:

1. Secretos o IPs escritas a mano en el código versionado.
2. Fallos silenciosos (como el ADR-003 de arriba).
3. Superficie de red innecesaria.
4. Acoplamiento que impida a un tercero ejecutar el proyecto sin editar
   nada.

Restricción dura del subject: nada de secretos en el repositorio. El repo
público de p3 (y el de bonus si aplica) no debe contener nada de `infra/`.

## ADR-019: Cimentación `native`: la propia máquina es el host

**Contexto.** Cada miembro del equipo trabaja en una plataforma distinta: Mac
ARM64 (Lima), Ubuntu en WSL2 x86 con libvirt, y los ordenadores del campus
(Ubuntu 22.04 x86, VirtualBox 7.0.18, sin sudo, sin Vagrant, 50 GB en
`sgoinfre`). El p1 que se entrega se ejecuta en el campus. Todos deben usar el
mismo `Makefile` y el mismo Ansible, desde cero, sin pasos a mano.

**Opciones consideradas.**
- La cimentación `virtualbox` prevista: una VM de Ubuntu con virtualización
  anidada dentro de VirtualBox y libvirt dentro. En el campus no hay sudo para
  instalar nada en esa capa, y añadir otro nivel de virtualización no aporta
  nada.
- Pasos manuales en el campus (instalar Vagrant a mano). Rompe "todo desde
  cero con Ansible" y no se puede reproducir.
- Que el host sea la propia máquina, con el provider que tenga.

**Decisión.** `ENV=native` (por defecto en Linux y WSL):
- Las órdenes "en el host" se ejecutan en local (`infra/native/run.sh` hace
  de `ssh`), así recetas y checks no cambian.
- El provider se detecta: libvirt si `qemu:///system` responde, VirtualBox
  si no. Vagrant lo recibe por `VAGRANT_DEFAULT_PROVIDER`.
- Con sudo y libvirt (WSL), Ansible aprovisiona el sistema como en las demás
  cimentaciones, salvo el cortafuegos: ufw no se toca en el ordenador de
  nadie (`iot_manage_firewall=false`).
- Sin sudo (campus), Ansible corre sin `become` (grupo `iot_unprivileged`) y
  todo queda **dentro del proyecto**: Vagrant en `.venv/bin` (rol
  `vagrant-user`, AppImage de HashiCorp extraída), boxes en
  `.data/vagrant.d` (`VAGRANT_HOME`) y configuración y discos de VirtualBox
  en `.data/virtualbox` (`VBOX_USER_HOME`). No se toca ni `~/.bashrc` ni
  `~/.config/VirtualBox`.

**Consecuencias.**
- Los tres entornos ejecutan los mismos objetivos y checks; la matriz de
  `docs/contrato.md` se llena con resultados comparables.
- `infra/make/virtualbox.mk` queda como estaba (pendiente); el campus no la
  necesita.
- Sin probar todavía ni en WSL ni en el campus: escrito y simulado en el Mac.
- **El riesgo R1 se materializa:** HCP Vagrant (antes Vagrant Cloud) cierra el
  2026-12-31. La box de VirtualBox del campus (`bento/debian-13`) venía de
  ahí. Hay copia oficial descargada el 2026-12-30; falta decidir dónde se
  aloja para que `vagrant up` la encuentre desde cero.
