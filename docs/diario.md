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

**Verificación.** `make ENV=local provision` termina con `failed=0`.

---

## 2026-12-02 · "permission denied" en docker justo después de aprovisionar

**Síntoma.** Ansible termina bien, el usuario está en el grupo `docker`,
pero `docker ps` por SSH da `permission denied ... docker.sock`.

**Causa.** Lima usa una conexión SSH maestra persistente (`ControlMaster
auto`, `ControlPersist yes`) que se abre al arrancar la VM, antes de que
Ansible añada el usuario a `docker`, `kvm` y `libvirt`. Las sesiones nuevas
reutilizan esa conexión y heredan los grupos antiguos.

**Solución.** `make ENV=local provision` cierra la conexión maestra al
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

Destruir y reconstruir (`make ENV=local destroy infra provision check-host`)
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
