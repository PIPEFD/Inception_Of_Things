# Lecturas para Inception-of-Things

Enlaces para aprender lo que hace falta en cada parte del proyecto. Cada parte tiene los mismos bloques:

- **Instalar**: lo que hay que tener en la máquina base. Los enlaces están pensados para Ubuntu 22.04, que es con la que estamos probando.
- **Para el subject**: lo que hay que entender para construir la parte y defenderla.
- **Cuando algo falla**: dónde mirar.
- **Extra**: lo que el subject no pide pero se usa en el trabajo. Se puede dejar para después de la entrega.

Si un enlace cuesta, [resumenes.md](resumenes.md) cuenta lo importante de cada uno en lenguaje llano y con un ejemplo. Las preguntas para comprobar si lo hemos entendido están en la [sección 5 del arc42](../arc42/05-vista-de-bloques.md). Todos los enlaces funcionaban el 6 de diciembre de 2026.

## Índice

1. [Lo común: Kubernetes en general](#lo-común-kubernetes-en-general)
2. [p1: dos máquinas con Vagrant y un clúster de K3s](#p1-dos-máquinas-con-vagrant-y-un-clúster-de-k3s)
3. [p2: tres aplicaciones y un Ingress](#p2-tres-aplicaciones-y-un-ingress)
4. [p3: K3d y Argo CD](#p3-k3d-y-argo-cd)
5. [bonus: GitLab dentro del clúster](#bonus-gitlab-dentro-del-clúster)
6. [Después del proyecto](#después-del-proyecto)

---

## Lo común: Kubernetes en general

### Para el subject

- [Qué es Kubernetes](https://kubernetes.io/docs/concepts/overview/)
- [Sus componentes](https://kubernetes.io/docs/concepts/overview/components/): qué va en el plano de control y qué en cada máquina
- [Objetos y estado deseado](https://kubernetes.io/docs/concepts/overview/working-with-objects/): qué es un manifiesto, qué son `spec` y `status`
- [Controladores](https://kubernetes.io/docs/concepts/architecture/controller/): la reconciliación, que sale en la defensa
- [Nodos](https://kubernetes.io/docs/concepts/architecture/nodes/): qué significa que una máquina esté `Ready`
- [Namespaces](https://kubernetes.io/docs/concepts/overview/working-with-objects/namespaces/)
- [Etiquetas y selectores](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/)
- [Chuleta de kubectl](https://kubernetes.io/docs/reference/kubectl/quick-reference/)
- [Tutorial básico de Kubernetes](https://kubernetes.io/docs/tutorials/kubernetes-basics/), para practicar. Hace falta un clúster propio; sirve uno de K3d

### Cuando algo falla

- [Depurar pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/)
- [Depurar el clúster](https://kubernetes.io/docs/tasks/debug/debug-cluster/)

---

## p1: dos máquinas con Vagrant y un clúster de K3s

### Instalar

Entender qué hay debajo:

- [Introducción a la virtualización](https://documentation.ubuntu.com/server/explanation/intro-to/virtualisation/)
- [QEMU](https://documentation.ubuntu.com/server/how-to/virtualisation/qemu/)
- [Virtualización anidada](https://documentation.ubuntu.com/server/how-to/virtualisation/enable-nested-virtualisation/): máquinas dentro de una máquina virtual

Si la web de Ubuntu no carga, la misma documentación está en [su repositorio de GitHub](https://github.com/canonical/ubuntu-server-documentation/tree/main/docs).

KVM y libvirt:

- [libvirt en Ubuntu](https://documentation.ubuntu.com/server/how-to/virtualisation/libvirt/)
- [kvm-ok](https://manpages.ubuntu.com/manpages/jammy/man1/kvm-ok.1.html) y [virt-host-validate](https://libvirt.org/manpages/virt-host-validate.html): las dos órdenes que dicen si la máquina puede crear máquinas virtuales
- Solo en WSL2: [systemd en WSL](https://learn.microsoft.com/en-us/windows/wsl/systemd) y [configuración de WSL](https://learn.microsoft.com/en-us/windows/wsl/wsl-config)

Vagrant y su plugin de libvirt:

- [Instalar Vagrant](https://developer.hashicorp.com/vagrant/install)
- [Instalar vagrant-libvirt](https://vagrant-libvirt.github.io/vagrant-libvirt/installation.html)
- [Fuentes de apt](https://wiki.debian.org/SourcesList), para entender `deb-src`

Variables de entorno:

- [Proveedor por defecto de Vagrant](https://developer.hashicorp.com/vagrant/docs/providers/default)
- [Variables de Vagrant](https://developer.hashicorp.com/vagrant/docs/other/environmental-variables)
- [Conexiones de libvirt](https://libvirt.org/uri.html)

Avisos para Ubuntu 22.04:

- `qemu-kvm` es un nombre alternativo del paquete `qemu-system-x86`. apt lo instala sin problema, pero `apt-cache policy qemu-kvm` responde "(none)". Para ver a qué paquete apunta, usa `apt-cache showpkg`.
- Vagrant no está en los repositorios de Ubuntu. Se instala desde el repositorio de HashiCorp.
- La guía del plugin usa `apt-get build-dep`, que necesita las fuentes `deb-src`. En Ubuntu vienen desactivadas.
- El cambio de grupos (`kvm`, `libvirt`) no se aplica hasta cerrar la sesión. En WSL2, hasta reiniciar WSL entero.

### Para el subject

Vagrant:

- [Tutorial de inicio](https://developer.hashicorp.com/vagrant/tutorials/get-started). Usa otro proveedor, así que adaptarlo a libvirt ya es un ejercicio
- [Órdenes de Vagrant](https://developer.hashicorp.com/vagrant/docs/cli)
- [El Vagrantfile](https://developer.hashicorp.com/vagrant/docs/vagrantfile) y [sus opciones](https://developer.hashicorp.com/vagrant/docs/vagrantfile/machine_settings)
- [Varias máquinas en un Vagrantfile](https://developer.hashicorp.com/vagrant/docs/multi-machine)
- [Red privada](https://developer.hashicorp.com/vagrant/docs/networking/private_network)
- [Scripts de arranque](https://developer.hashicorp.com/vagrant/docs/provisioning/basic_usage) y [scripts de shell](https://developer.hashicorp.com/vagrant/docs/provisioning/shell)
- [Carpetas compartidas](https://developer.hashicorp.com/vagrant/docs/synced-folders). Con libvirt funcionan distinto que con VirtualBox
- [Configuración de vagrant-libvirt](https://vagrant-libvirt.github.io/vagrant-libvirt/configuration.html) y [ejemplos](https://vagrant-libvirt.github.io/vagrant-libvirt/examples.html)

El box ([decisión 7](../arc42/09-decisiones.md#adr-007-de-dónde-sale-el-box)):

- [Qué es un box](https://developer.hashicorp.com/vagrant/docs/boxes) y [qué lleva dentro](https://developer.hashicorp.com/vagrant/docs/boxes/format)
- [Boxes en vagrant-libvirt](https://vagrant-libvirt.github.io/vagrant-libvirt/boxes.html)
- [Boxes publicados por Rocky Linux](https://dl.rockylinux.org/pub/rocky/10/images/x86_64/), la opción de un box de la propia distribución
- [Packer](https://developer.hashicorp.com/packer/docs), [su constructor para QEMU](https://developer.hashicorp.com/packer/integrations/hashicorp/qemu) y [su paso final para Vagrant](https://developer.hashicorp.com/packer/integrations/hashicorp/vagrant/latest/components/post-processor/vagrant): la opción de construir el box nosotros, que el subject menciona

K3s:

- [Arquitectura de K3s](https://docs.k3s.io/architecture): server, agent y qué lleva cada uno
- [Inicio rápido](https://docs.k3s.io/quick-start) e [instalación](https://docs.k3s.io/installation)
- [Configuración](https://docs.k3s.io/installation/configuration), [opciones del server](https://docs.k3s.io/cli/server) y [opciones del agent](https://docs.k3s.io/cli/agent)
- [El token](https://docs.k3s.io/cli/token)
- [La red de K3s](https://docs.k3s.io/networking/basic-network-options), donde aparece Flannel
- [Acceso al clúster](https://docs.k3s.io/cluster-access)
- [Requisitos](https://docs.k3s.io/installation/requirements), para la [decisión de memoria](../arc42/09-decisiones.md#adr-008-memoria-de-las-máquinas-de-p1)

### Cuando algo falla

- [Depurar Vagrant](https://developer.hashicorp.com/vagrant/docs/other/debugging)
- [Problemas frecuentes de vagrant-libvirt](https://vagrant-libvirt.github.io/vagrant-libvirt/troubleshooting.html), sobre todo la máquina que arranca y no recibe dirección
- [virsh](https://libvirt.org/manpages/virsh.html), la orden para ver y manejar las máquinas de libvirt
- [Redes de libvirt](https://wiki.libvirt.org/VirtualNetworking.html)
- [Registros de libvirt](https://libvirt.org/kbase/debuglogs.html)
- [libvirt en la wiki de Arch](https://wiki.archlinux.org/title/Libvirt). Los comandos de instalación son de Arch, pero la sección de problemas vale para cualquier Linux
- [Preguntas frecuentes de K3s](https://docs.k3s.io/faq)

### Extra

- [cloud-init](https://cloudinit.readthedocs.io/en/latest/): cómo se configuran solas las imágenes de nube al arrancar
- [virt-manager](https://virt-manager.org/): una ventana para ver las máquinas de libvirt sin usar la terminal
- [Proxmox](https://www.proxmox.com/en/products/proxmox-virtual-environment/overview): servidores de máquinas virtuales sobre KVM, muy usado en empresas pequeñas
- [El fin de Vagrant](https://discuss.hashicorp.com/t/vagrant-is-moving-to-an-open-source-model/78189): por qué no conviene apostar por Vagrant fuera de este proyecto

---

## p2: tres aplicaciones y un Ingress

### Instalar

Nada nuevo respecto a p1.

### Para el subject

- [Pods](https://kubernetes.io/docs/concepts/workloads/pods/)
- [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- [ReplicaSets](https://kubernetes.io/docs/concepts/workloads/controllers/replicaset/): las 3 réplicas de app2
- [Services](https://kubernetes.io/docs/concepts/services-networking/service/)
- [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/). Lee con calma la parte de las reglas y la del "default backend"
- [Controladores de Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress-controllers/)
- [Traefik en K3s](https://docs.k3s.io/networking/networking-services)
- [Traefik como controlador de Ingress](https://doc.traefik.io/traefik/reference/install-configuration/providers/kubernetes/kubernetes-ingress/)
- Opcional: [ConfigMap](https://kubernetes.io/docs/concepts/configuration/configmap/), si queremos que cada aplicación muestre algo distinto

### Extra

- [Sondas de salud](https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/): cómo sabe Kubernetes si una aplicación está lista o colgada
- [Requests y limits](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/): cuánta CPU y memoria puede usar cada pod
- [Gateway API](https://gateway-api.sigs.k8s.io/): el sucesor de Ingress. Interesa porque [ingress-nginx se retiró en marzo de 2026](https://kubernetes.io/blog/2025/11/11/ingress-nginx-retirement/)
- [Autoescalado horizontal](https://kubernetes.io/docs/concepts/workloads/autoscaling/horizontal-pod-autoscale/): más copias cuando sube la carga

---

## p3: K3d y Argo CD

### Instalar

- [Docker Engine en Ubuntu](https://docs.docker.com/engine/install/ubuntu/)
- [Pasos después de instalar Docker](https://docs.docker.com/engine/install/linux-postinstall/), para usarlo sin `sudo`
- [kubectl en Linux](https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/)
- [K3d](https://k3d.io/stable/#installation)
- Opcional: [la orden `argocd`](https://argo-cd.readthedocs.io/en/stable/cli_installation/)

Aviso: al instalarse, Docker cambia una regla del cortafuegos de la máquina. Si p1 o p2 se quedan sin internet después de instalar Docker, empieza por [Docker y el cortafuegos](https://docs.docker.com/engine/network/packet-filtering-firewalls/).

### Para el subject

- [K3d](https://k3d.io/) y [cómo abrir puertos](https://k3d.io/stable/usage/exposing_services/)
- [Cómo funciona Docker](https://docs.docker.com/get-started/docker-overview/)
- Argo CD: [vocabulario](https://argo-cd.readthedocs.io/en/stable/core_concepts/), [arquitectura](https://argo-cd.readthedocs.io/en/stable/operator-manual/architecture/), [primeros pasos](https://argo-cd.readthedocs.io/en/stable/getting_started/), [configuración declarativa](https://argo-cd.readthedocs.io/en/stable/operator-manual/declarative-setup/) y [sincronización automática](https://argo-cd.readthedocs.io/en/stable/user-guide/auto_sync/)
- [Actualizaciones graduales de un Deployment](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-update-deployment): qué pasa al cambiar de `v1` a `v2`
- [Los principios de GitOps](https://opengitops.dev/)
- [port-forward](https://kubernetes.io/docs/tasks/access-application-cluster/port-forward-access-application-cluster/), para abrir Argo CD en el navegador
- [Las etiquetas de wil42/playground](https://hub.docker.com/r/wil42/playground/tags)

### Extra

- [Secrets](https://kubernetes.io/docs/concepts/configuration/secret/): contraseñas y claves sin meterlas en la imagen
- [Kustomize](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/) y [Kustomize en Argo CD](https://argo-cd.readthedocs.io/en/stable/user-guide/kustomize/): variantes por entorno sin duplicar ficheros
- [RBAC](https://kubernetes.io/docs/reference/access-authn-authz/rbac/): quién puede hacer qué en el clúster
- [Prometheus](https://prometheus.io/docs/introduction/overview/): medir lo que pasa en el clúster
- [kind](https://kind.sigs.k8s.io/): otra forma de tener Kubernetes en local. Compararlo con K3d ayuda a entender los dos

---

## bonus: GitLab dentro del clúster

### Instalar

- [Helm](https://helm.sh/docs/intro/install/)

### Para el subject

- [Chart de GitLab](https://docs.gitlab.com/charts/) y [GitLab en un clúster pequeño](https://docs.gitlab.com/charts/development/minikube/)
- [GitLab en Docker](https://docs.gitlab.com/install/docker/): la opción de imagen única de la [decisión 11](../arc42/09-decisiones.md#adr-011-bonus-con-gitlab-propio)
- Helm: [inicio rápido](https://helm.sh/docs/intro/quickstart/), [cómo se usa](https://helm.sh/docs/intro/using_helm/) y [qué es un chart](https://helm.sh/docs/topics/charts/)
- [DNS de Services y pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/): cómo encuentra Argo CD a GitLab dentro del clúster
- [Repositorios privados en Argo CD](https://argo-cd.readthedocs.io/en/stable/user-guide/private-repositories/)

### Extra

- [Volúmenes persistentes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/): datos que sobreviven al pod. GitLab los necesita
- [StatefulSets](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/): aplicaciones con estado, como las bases de datos
- [Network policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/): qué pod puede hablar con cuál
- [Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/): qué puede hacer un pod dentro de la máquina

---

## Después del proyecto

El [temario oficial de las certificaciones CKA y CKAD](https://github.com/cncf/curriculum) recoge casi todo lo de arriba en un orden de estudio.
