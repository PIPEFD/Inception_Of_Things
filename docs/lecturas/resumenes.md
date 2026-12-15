# Resúmenes de las lecturas

Este fichero acompaña a [README.md](README.md). Tiene los mismos enlaces y en el mismo orden. Para cada uno cuenta lo importante en pocas líneas y pone un ejemplo. Sirve para saber qué vas a encontrar antes de abrir un enlace, o para repasar después de leerlo. No sustituye a la lectura: en la defensa preguntan detalles que aquí no caben.

Los ejemplos son comparaciones con la vida diaria u órdenes para ver qué está pasando. A propósito, no hay ningún Vagrantfile, manifiesto ni script del proyecto: esos los escribimos nosotros.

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

#### [Qué es Kubernetes](https://kubernetes.io/docs/concepts/overview/)

Kubernetes es un programa que gestiona aplicaciones metidas en contenedores, repartidas entre varias máquinas. Le dices cómo quieres que estén las cosas y él se encarga de que sigan así: si una aplicación se cae, la vuelve a arrancar; si una máquina muere, mueve su trabajo a otra; si pides más copias, las crea.

> Ejemplo: es como el encargado de un restaurante. No cocina, pero sabe que en la cocina tiene que haber tres cocineros. Si uno se va, llama a otro sin que nadie se lo pida.

#### [Sus componentes](https://kubernetes.io/docs/concepts/overview/components/)

Un clúster tiene dos tipos de piezas. El plano de control es el cerebro: la API, que es la ventanilla por la que entra cualquier orden; etcd, la libreta donde se apunta todo; el planificador, que decide en qué máquina va cada aplicación; y los controladores, que vigilan que todo esté como se pidió. En cada máquina trabajan el kubelet, que arranca los contenedores; kube-proxy, que dirige el tráfico; y el motor de contenedores, que en K3s es containerd.

> Ejemplo: cuando escribes `kubectl get nodes`, la orden llega a la API, la API lo lee de su libreta y te contesta. El resto de piezas ni se entera.

#### [Objetos y estado deseado](https://kubernetes.io/docs/concepts/overview/working-with-objects/)

En Kubernetes todo es un objeto: una aplicación, una regla de red, un namespace. Cada objeto tiene dos partes: `spec`, lo que tú pides, y `status`, lo que hay de verdad en ese momento. Kubernetes trabaja para que `status` acabe igual que `spec`. Los objetos se describen en ficheros YAML, que se llaman manifiestos.

> Ejemplo: pides 3 copias de una aplicación (`spec`). Kubernetes te dice que hay 2 funcionando y 1 arrancando (`status`). Unos segundos después, `status` también dice 3.

#### [Controladores](https://kubernetes.io/docs/concepts/architecture/controller/)

Un controlador es un bucle que no para nunca: mira cómo está algo, lo compara con cómo debería estar y, si no coincide, hace lo necesario para acercarlo. A ese ciclo se le llama reconciliación. Kubernetes tiene muchos controladores, cada uno pendiente de un tipo de objeto.

> Ejemplo: la propia página usa el termostato. Pones 21 grados, el termostato mide 18 y enciende la calefacción; al llegar a 21, la apaga. Tú no le dices "enciende", le dices "quiero 21".

#### [Nodos](https://kubernetes.io/docs/concepts/architecture/nodes/)

Un nodo es una máquina del clúster, física o virtual. El kubelet de cada nodo avisa a la API cada pocos segundos de que sigue vivo. Si todo va bien, el nodo aparece como `Ready`. Si deja de avisar, pasa a `NotReady` y, al cabo de un rato, Kubernetes mueve sus aplicaciones a otro nodo.

> Ejemplo: `kubectl get nodes` saca una línea por máquina con su estado. En p1 tienen que salir dos, las dos en `Ready`.

#### [Namespaces](https://kubernetes.io/docs/concepts/overview/working-with-objects/namespaces/)

Un namespace es una carpeta dentro del clúster para separar objetos. Dos objetos pueden llamarse igual si están en namespaces distintos. Kubernetes trae algunos de serie, como `default` y `kube-system`, donde viven sus propias piezas.

> Ejemplo: en p3, Argo CD vive en el namespace `argocd` y la aplicación en `dev`. `kubectl get pods -n dev` solo enseña lo que hay en `dev`.

#### [Etiquetas y selectores](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/)

Una etiqueta es una pareja nombre-valor pegada a un objeto, como `app=web`. Un selector es una búsqueda por etiquetas. Así se conectan objetos sin enlazarlos a mano: uno dice "me interesan los que tengan `app=web`" y Kubernetes busca cuáles son, también los que aparezcan más tarde.

> Ejemplo: `kubectl get pods -l app=web` lista solo los pods con esa etiqueta. Si creas otro pod con la misma etiqueta, aparece en la lista sin tocar nada más.

#### [Chuleta de kubectl](https://kubernetes.io/docs/reference/kubectl/quick-reference/)

Las órdenes de kubectl más usadas, agrupadas por tarea: ver objetos, crearlos, cambiarlos, borrarlos, leer registros y entrar en un contenedor. Conviene tenerla abierta mientras practicas.

> Ejemplo: `kubectl get pods -o wide` añade la IP y el nodo de cada pod. `kubectl describe pod <nombre>` explica por qué no arranca. `kubectl logs <nombre>` muestra lo que ha escrito la aplicación.

#### [Tutorial básico de Kubernetes](https://kubernetes.io/docs/tutorials/kubernetes-basics/)

Seis módulos cortos: crear un clúster, desplegar una aplicación, verla, exponerla, escalarla y actualizarla. Hace falta un clúster propio para seguirlo, y vale uno de K3d. Recorre en pequeño casi todo lo que piden p2 y p3.

> Ejemplo: en el módulo de escalar pasas de 1 a 4 copias de una aplicación y ves cómo se reparten las peticiones entre ellas. Es lo mismo que hace app2 en p2 con sus 3 copias.

### Cuando algo falla

#### [Depurar pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/)

Qué hacer cuando un pod no funciona, según el estado en que se queda. `Pending`: no encuentra máquina donde ir, casi siempre por falta de memoria o CPU. `CrashLoopBackOff`: arranca y se cae una y otra vez. `ImagePullBackOff`: no puede descargar la imagen. La herramienta principal es `kubectl describe pod`, que al final muestra los eventos.

> Ejemplo: si escribes mal la versión de una imagen (`v3` en lugar de `v2`), el pod se queda en `ImagePullBackOff` y `describe` te dice que esa imagen no existe.

#### [Depurar el clúster](https://kubernetes.io/docs/tasks/debug/debug-cluster/)

Para cuando el problema no es una aplicación sino el propio clúster: nodos que no aparecen, nodos que no llegan a `Ready`, piezas del plano de control caídas. Explica dónde mirar en cada caso.

> Ejemplo: si en p1 el agent no sale en `kubectl get nodes`, el fallo está en cómo se une al server. Ninguna aplicación tiene la culpa, así que empezarías por los registros del agent.

---

## p1: dos máquinas con Vagrant y un clúster de K3s

### Instalar

#### [Introducción a la virtualización](https://documentation.ubuntu.com/server/explanation/intro-to/virtualisation/)

Una máquina virtual es un ordenador simulado dentro de otro. El programa que la crea se llama hipervisor. La página distingue las máquinas virtuales, que llevan su propio sistema operativo completo, de los contenedores, que comparten el del anfitrión y son mucho más ligeros.

> Ejemplo: en un portátil con Windows, WSL2 es una máquina virtual con Linux dentro. Las máquinas de p1 serán máquinas virtuales dentro de esa máquina virtual.

#### [QEMU](https://documentation.ubuntu.com/server/how-to/virtualisation/qemu/)

QEMU es el programa que fabrica el ordenador simulado: procesador, disco y tarjetas de red. Él solo es lento. Con KVM usa directamente el procesador real y va casi a la misma velocidad que la máquina de verdad. libvirt y Vagrant acaban llamando a QEMU por debajo.

> Ejemplo: sin KVM, una máquina puede tardar varios minutos en arrancar; con KVM, segundos. Por eso conviene comprobar que KVM funciona antes de nada.

#### [Virtualización anidada](https://documentation.ubuntu.com/server/how-to/virtualisation/enable-nested-virtualisation/)

Crear una máquina virtual dentro de otra máquina virtual. Hace falta que el procesador lo permita y que el hipervisor de fuera lo tenga activado. La página explica cómo comprobarlo y cómo activarlo en Linux.

> Ejemplo: en el campus, el ordenador Ubuntu ejecuta una máquina virtual (piso 2 del diagrama), y dentro de ella Vagrant crea `<login>S` (piso 4). Si el programa del campus no permite anidar, el piso 4 no arranca o va lentísimo.

Si la web de Ubuntu no carga, la misma documentación está en [su repositorio de GitHub](https://github.com/canonical/ubuntu-server-documentation/tree/main/docs).

#### [libvirt en Ubuntu](https://documentation.ubuntu.com/server/how-to/virtualisation/libvirt/)

libvirt es una capa que pone orden por encima de QEMU: guarda la lista de máquinas, sus discos y sus redes, y las arranca o las para. Se maneja con la orden `virsh`. La página explica qué paquetes instalar, cómo meter tu usuario en el grupo `libvirt` y cómo es la red que trae de serie, con direcciones del tipo `192.168.122.x`.

> Ejemplo: Vagrant no habla con QEMU directamente. Le pide a libvirt "crea una máquina con 1 GB de memoria" y libvirt se ocupa del resto.

#### [kvm-ok](https://manpages.ubuntu.com/manpages/jammy/man1/kvm-ok.1.html) y [virt-host-validate](https://libvirt.org/manpages/virt-host-validate.html)

Dos órdenes de comprobación. `kvm-ok`, del paquete `cpu-checker`, responde en una línea si se puede usar KVM. `virt-host-validate` repasa una lista de requisitos y marca cada uno como PASS, WARN o FAIL.

> Ejemplo: si `kvm-ok` contesta "KVM acceleration can be used", la máquina puede crear máquinas rápidas. Es la primera prueba que conviene hacer en un ordenador del campus.

#### [systemd en WSL](https://learn.microsoft.com/en-us/windows/wsl/systemd) y [configuración de WSL](https://learn.microsoft.com/en-us/windows/wsl/wsl-config)

systemd es el programa que arranca y vigila los servicios de Linux, libvirt entre ellos. En WSL2 hay que activarlo en `/etc/wsl.conf`. La segunda página explica la diferencia entre `.wslconfig`, que está en Windows y afecta a todas las distribuciones (memoria, procesadores), y `wsl.conf`, que está dentro de cada distribución.

> Ejemplo: sin systemd, `systemctl status libvirtd` da error aunque libvirt esté instalado, porque nadie lo arranca.

#### [Instalar Vagrant](https://developer.hashicorp.com/vagrant/install)

HashiCorp publica Vagrant en su propio repositorio de paquetes. La página explica cómo añadir ese repositorio a apt, con su clave de firma, e instalar desde ahí.

> Ejemplo: `vagrant --version` te dice qué versión ha quedado instalada. Apúntala, porque el proyecto fija versiones.

#### [Instalar vagrant-libvirt](https://vagrant-libvirt.github.io/vagrant-libvirt/installation.html)

Vagrant no sabe hablar con libvirt de serie: necesita este plugin. El plugin se compila en tu máquina al instalarlo, y por eso pide antes paquetes de desarrollo, como `libvirt-dev`, y herramientas de compilación. Si la instalación falla, casi siempre falta alguno.

> Ejemplo: `vagrant plugin list` enseña los plugins instalados. Si `vagrant-libvirt` no aparece, Vagrant intentará usar VirtualBox.

#### [Fuentes de apt](https://wiki.debian.org/SourcesList)

El fichero de fuentes le dice a apt de dónde bajar los paquetes. Las líneas `deb` son para programas ya compilados y las `deb-src`, para su código fuente. La orden `apt-get build-dep`, que usa la guía del plugin, necesita las `deb-src`.

> Ejemplo: en Ubuntu 22.04 las líneas `deb-src` están en `/etc/apt/sources.list`, pero empiezan por `#`, y eso las desactiva.

#### [Proveedor por defecto de Vagrant](https://developer.hashicorp.com/vagrant/docs/providers/default) y [variables de Vagrant](https://developer.hashicorp.com/vagrant/docs/other/environmental-variables)

Vagrant puede crear máquinas con varios programas: VirtualBox, libvirt, Docker. Si no le dices cuál, elige él siguiendo un orden. La variable `VAGRANT_DEFAULT_PROVIDER` fija cuál usar sin tener que repetirlo cada vez. La segunda página lista todas las variables que entiende Vagrant, como `VAGRANT_LOG`, que le hace contar más detalle.

> Ejemplo: con `export VAGRANT_DEFAULT_PROVIDER=libvirt` en tu `~/.bashrc`, basta con `vagrant up`, sin añadir `--provider=libvirt`. Sin el `export`, la variable se queda dentro de bash y Vagrant no la ve.

#### [Conexiones de libvirt](https://libvirt.org/uri.html)

libvirt tiene dos mundos separados. `qemu:///system` guarda las máquinas del sistema, gestionadas con permisos de administrador. `qemu:///session` guarda las máquinas privadas de tu usuario. La variable `LIBVIRT_DEFAULT_URI` dice a cuál se conectan por defecto órdenes como `virsh`.

> Ejemplo: es como tener dos agendas. Si apuntas una cita en una y la buscas en la otra, pensarás que no existe.

### Para el subject

#### [Tutorial de inicio de Vagrant](https://developer.hashicorp.com/vagrant/tutorials/get-started)

El recorrido básico: crear un proyecto, elegir un box, arrancar la máquina, entrar por SSH, compartir una carpeta, instalar cosas al arrancar y destruirla. Usa otro proveedor, así que hay que traducir los pasos a libvirt.

> Ejemplo: el ciclo completo son cuatro órdenes. `vagrant up` crea y arranca, `vagrant ssh` entra, `vagrant halt` apaga y `vagrant destroy` borra.

#### [Órdenes de Vagrant](https://developer.hashicorp.com/vagrant/docs/cli)

La lista de todas las órdenes, cada una con su página. Las que más vas a usar son `up`, `ssh`, `status`, `halt`, `destroy`, `provision`, `reload` y `box`.

> Ejemplo: `vagrant status` en la carpeta de p1 dice en qué estado está cada máquina. `vagrant global-status` enseña todas las de tu ordenador, estén en la carpeta que estén.

#### [El Vagrantfile](https://developer.hashicorp.com/vagrant/docs/vagrantfile) y [sus opciones](https://developer.hashicorp.com/vagrant/docs/vagrantfile/machine_settings)

El Vagrantfile es la receta de las máquinas. Está escrito en Ruby, pero se lee casi como una lista de ajustes. Todo cuelga de `config.vm`: el box, el nombre, la red, el proveedor. La segunda página explica esos ajustes uno a uno, entre ellos `box_url` y `hostname`, que pide el subject.

> Ejemplo: es como la ficha de un pedido de ordenadores: qué sistema llevan, cómo se llaman, cuánta memoria tienen y qué hay que instalarles al llegar.

#### [Varias máquinas en un Vagrantfile](https://developer.hashicorp.com/vagrant/docs/multi-machine)

Un mismo Vagrantfile puede describir varias máquinas, cada una con su nombre y sus ajustes. Las órdenes aceptan ese nombre para actuar solo sobre una.

> Ejemplo: en un proyecto con una máquina web y otra de base de datos, `vagrant up` arranca las dos y `vagrant ssh db` entra solo en la de base de datos.

#### [Red privada](https://developer.hashicorp.com/vagrant/docs/networking/private_network)

Crea una red entre tu máquina y las máquinas virtuales que nadie ve desde fuera. A cada máquina se le puede dar una dirección fija. Con libvirt, Vagrant crea para ello una red de libvirt aparte.

> Ejemplo: dos máquinas en `10.0.0.10` y `10.0.0.11` se ven entre ellas como dos ordenadores conectados al mismo router de casa, pero desde internet no se ven.

#### [Scripts de arranque](https://developer.hashicorp.com/vagrant/docs/provisioning/basic_usage) y [scripts de shell](https://developer.hashicorp.com/vagrant/docs/provisioning/shell)

Vagrant puede ejecutar cosas dentro de la máquina después de crearla. A eso lo llama aprovisionar. La primera página explica cuándo se ejecuta: solo la primera vez que la máquina arranca, salvo que pidas otra cosa. La segunda explica cómo pasarle un script, escrito dentro del Vagrantfile o en un fichero aparte.

> Ejemplo: si cambias el script y haces `vagrant up` sobre una máquina que ya existía, el script no vuelve a ejecutarse. Tienes que usar `vagrant provision`, o destruir la máquina y crearla de nuevo.

#### [Carpetas compartidas](https://developer.hashicorp.com/vagrant/docs/synced-folders)

Una carpeta de tu ordenador que aparece también dentro de la máquina virtual, normalmente en `/vagrant`. Con VirtualBox funciona sola. Con libvirt se monta de otras formas (NFS, rsync y otras), y algunas solo copian los ficheros al arrancar.

> Ejemplo: con rsync, si cambias un fichero en tu ordenador después de `vagrant up`, dentro de la máquina sigue la versión vieja hasta que vuelves a sincronizar.

#### [Configuración de vagrant-libvirt](https://vagrant-libvirt.github.io/vagrant-libvirt/configuration.html) y [ejemplos](https://vagrant-libvirt.github.io/vagrant-libvirt/examples.html)

Los ajustes propios de libvirt: memoria, procesadores, disco y redes. También explica la red de gestión, una red que el plugin añade a cada máquina para poder hablar con ella, con direcciones `192.168.121.x`. La página de ejemplos trae Vagrantfiles completos de los que sacar ideas.

> Ejemplo: cada máquina tendrá al menos dos tarjetas de red, la de gestión que pone el plugin y la que añadas tú. Lo verás con `ip a` dentro de la máquina.

#### [Qué es un box](https://developer.hashicorp.com/vagrant/docs/boxes) y [qué lleva dentro](https://developer.hashicorp.com/vagrant/docs/boxes/format)

Un box es la imagen de partida de una máquina: un disco con el sistema operativo ya instalado, más unos datos que dicen para qué proveedor sirve. Por dentro es un fichero comprimido con un `metadata.json` y el disco. Para libvirt, el disco es un fichero en formato qcow2.

> Ejemplo: es como la imagen de fábrica de un móvil. Todos los del mismo modelo salen iguales y luego cada uno se configura.

#### [Boxes en vagrant-libvirt](https://vagrant-libvirt.github.io/vagrant-libvirt/boxes.html)

Qué necesita un box para funcionar con libvirt y cómo convertir una imagen de disco normal en un box. Incluye lo que tiene que haber dentro del sistema: un usuario `vagrant`, su clave SSH y permiso para usar `sudo` sin contraseña.

> Ejemplo: si el box no tiene el usuario `vagrant`, la máquina arranca, pero `vagrant up` se queda esperando sin fin porque no consigue entrar.

#### [Boxes publicados por Rocky Linux](https://dl.rockylinux.org/pub/rocky/10/images/x86_64/)

La carpeta del servidor de Rocky Linux donde publican sus imágenes, entre ellas un box para libvirt. Es la opción de "imagen publicada por la propia distribución" que admite el subject.

> Ejemplo: el fichero que acaba en `Vagrant-Libvirt.latest.x86_64.vagrant.libvirt.box` es el box. Su dirección completa es la que iría en `box_url`.

#### [Packer](https://developer.hashicorp.com/packer/docs), [su constructor para QEMU](https://developer.hashicorp.com/packer/integrations/hashicorp/qemu) y [su paso final para Vagrant](https://developer.hashicorp.com/packer/integrations/hashicorp/vagrant/latest/components/post-processor/vagrant)

Packer fabrica imágenes de máquina a partir de una receta: arranca una máquina temporal, instala el sistema, la configura y guarda el resultado. El constructor para QEMU hace todo eso con QEMU. El paso final para Vagrant empaqueta el disco como box. Es la opción de "box construido por nosotros" del subject.

> Ejemplo: es como preparar tú la imagen de fábrica del móvil en lugar de usar la del fabricante. Cuesta más, pero sabes exactamente qué lleva.

#### [Arquitectura de K3s](https://docs.k3s.io/architecture)

K3s es Kubernetes empaquetado en un solo programa, pensado para máquinas pequeñas. Tiene dos papeles. El server lleva el plano de control y, además, puede ejecutar aplicaciones. El agent solo ejecuta aplicaciones. Con un solo server, K3s guarda sus datos en una base de datos SQLite en lugar de etcd.

> Ejemplo: en p1, `<login>S` es el server y `<login>SW` el agent. Si apagas el agent, el clúster sigue atendiendo órdenes. Si apagas el server, no las atiende nadie.

#### [Inicio rápido](https://docs.k3s.io/quick-start) e [instalación](https://docs.k3s.io/installation)

K3s se instala con un script que se descarga de su web. Para un server basta con ejecutarlo. Para un agent hay que darle dos datos: la dirección del server y un token, que el server guarda en un fichero al instalarse. La página de instalación explica cómo pasar opciones y cómo fijar la versión.

> Ejemplo: es como entrar en un grupo de mensajería: necesitas saber cuál es el grupo (la dirección) y tener una invitación (el token).

#### [Configuración](https://docs.k3s.io/installation/configuration), [opciones del server](https://docs.k3s.io/cli/server) y [opciones del agent](https://docs.k3s.io/cli/agent)

Todas las opciones de K3s. Se pueden pasar en la propia orden, en variables de entorno o en un fichero de configuración. Entre ellas hay opciones para decirle qué dirección IP y qué tarjeta de red debe usar la máquina.

> Ejemplo: si alguien tiene dos teléfonos, uno personal y otro del trabajo, tiene que decirles a sus compañeros a cuál llamar. Una máquina con dos tarjetas de red tiene el mismo problema.

#### [El token](https://docs.k3s.io/cli/token)

Los tipos de token de K3s y cómo gestionarlos. El token sirve para que una máquina demuestre que tiene permiso para unirse al clúster.

> Ejemplo: con un token equivocado, el agent arranca pero el server lo rechaza, y nunca aparece en `kubectl get nodes`.

#### [La red de K3s](https://docs.k3s.io/networking/basic-network-options)

Los pods de máquinas distintas tienen que poder hablar entre ellos. K3s usa Flannel, que monta una red interna por encima de la red real de las máquinas. La página explica sus opciones, entre ellas la de elegir por qué tarjeta de red debe ir.

> Ejemplo: es como un sistema de tubos entre dos edificios. Los mensajes van por dentro de los tubos, aunque los tubos pasen por la calle de siempre.

#### [Acceso al clúster](https://docs.k3s.io/cluster-access)

kubectl necesita un fichero de configuración, el kubeconfig, con la dirección del clúster y las credenciales. K3s lo escribe en `/etc/rancher/k3s/k3s.yaml`, y por defecto solo root puede leerlo.

> Ejemplo: si en el server `kubectl get nodes` da un error de permisos, el clúster no está mal: tu usuario no puede leer ese fichero.

#### [Requisitos de K3s](https://docs.k3s.io/installation/requirements)

Lo mínimo que necesita K3s: procesador, memoria y algunos puertos de red abiertos. Para un server recomienda 2 núcleos y 2 GB de memoria; para un agent, bastante menos.

> Ejemplo: el subject recomienda 1024 MB y K3s pide 2 GB para el server. De ahí sale nuestra decisión 8: probar con 1024 y medir qué pasa.

### Cuando algo falla

#### [Depurar Vagrant](https://developer.hashicorp.com/vagrant/docs/other/debugging)

Cómo hacer que Vagrant cuente todo lo que hace, con `--debug` o con la variable `VAGRANT_LOG`. La salida es muy larga, así que conviene guardarla en un fichero y buscar el primer error.

> Ejemplo: `vagrant up --debug > debug.log 2>&1` guarda todo en `debug.log`. Luego buscas `ERROR` dentro del fichero.

#### [Problemas frecuentes de vagrant-libvirt](https://vagrant-libvirt.github.io/vagrant-libvirt/troubleshooting.html)

Se centra en el fallo más típico: la máquina arranca pero no recibe dirección IP, y Vagrant se queda esperando. Explica cómo ver la pantalla de la máquina, por VNC, para saber si ha arrancado bien.

> Ejemplo: si `vagrant up` se queda parado en "Waiting for domain to get an IP address...", el problema está dentro de la máquina o en su red, no en Vagrant.

#### [virsh](https://libvirt.org/manpages/virsh.html)

El manual de la orden que maneja libvirt. Lo más útil al principio: `virsh list --all` (máquinas), `virsh net-list` (redes), `virsh domifaddr <máquina>` (sus direcciones) y `virsh net-dhcp-leases <red>` (qué dirección ha dado cada red).

> Ejemplo: si Vagrant dice que una máquina está encendida y `virsh list --all` no la enseña, estás mirando la otra conexión de libvirt.

#### [Redes de libvirt](https://wiki.libvirt.org/VirtualNetworking.html)

Los tipos de red. En una red NAT, las máquinas salen a internet a través del anfitrión, pero nadie de fuera puede entrar. Una red aislada solo comunica las máquinas entre ellas. Con una red de tipo puente, las máquinas aparecen en la red real como un ordenador más.

> Ejemplo: la red NAT funciona como el wifi de casa: todos tus dispositivos salen a internet con la misma dirección, y desde fuera no se ve cada uno por separado.

#### [Registros de libvirt](https://libvirt.org/kbase/debuglogs.html)

Dónde escribe libvirt lo que pasa y cómo pedirle más detalle. Cada máquina tiene su propio registro en `/var/log/libvirt/qemu/`.

> Ejemplo: si una máquina no arranca y Vagrant solo da un error genérico, `/var/log/libvirt/qemu/<nombre>.log` suele tener la causa.

#### [libvirt en la wiki de Arch](https://wiki.archlinux.org/title/Libvirt)

Una de las páginas más completas sobre libvirt. Las órdenes de instalación son de Arch Linux, pero la configuración y la sección de problemas valen para cualquier Linux.

> Ejemplo: su sección de problemas trata los errores de permisos al conectar con libvirt, que son muy típicos cuando tu usuario todavía no está en el grupo `libvirt`.

#### [Preguntas frecuentes de K3s](https://docs.k3s.io/faq)

Las dudas habituales de quien empieza con K3s: dónde guarda sus ficheros, cómo ver qué está pasando, por qué un nodo no se une.

> Ejemplo: K3s funciona como un servicio de systemd. Los registros del server se ven con `journalctl -u k3s` y los del agent con `journalctl -u k3s-agent`.

### Extra

#### [cloud-init](https://cloudinit.readthedocs.io/en/latest/)

Lo que usan las imágenes de nube (Azure, AWS, y también las de Ubuntu o Rocky) para configurarse solas en el primer arranque: crear usuarios, poner claves SSH, instalar paquetes. Hace un trabajo parecido al aprovisionamiento de Vagrant, pero desde dentro de la propia imagen.

> Ejemplo: cuando Azure creaba nuestra instancia con nuestro usuario y nuestra clave SSH ya puestos, por debajo lo hacía cloud-init.

#### [virt-manager](https://virt-manager.org/)

Una aplicación con ventanas para ver y manejar las máquinas de libvirt: crearlas, ver su pantalla, cambiarles la memoria o la red. No sustituye a Vagrant, pero ayuda a ver qué ha creado.

> Ejemplo: abres virt-manager y ves las dos máquinas de p1 en la lista. Con doble clic ves su pantalla mientras arrancan.

#### [Proxmox](https://www.proxmox.com/en/products/proxmox-virtual-environment/overview)

Un sistema gratuito para montar servidores de máquinas virtuales sobre KVM, con una página web desde la que se gestiona todo. Muchas empresas pequeñas lo usan en lugar de VMware.

> Ejemplo: una empresa con tres servidores puede tener en ellos veinte máquinas virtuales y moverlas de un servidor a otro desde el navegador.

#### [El fin de Vagrant](https://discuss.hashicorp.com/t/vagrant-is-moving-to-an-open-source-model/78189)

El anuncio de HashiCorp de noviembre de 2026: dejan de mantener Vagrant a finales de 2026 y pasa a ser un proyecto abierto sin empresa detrás. Lo aprendido sobre libvirt, imágenes y aprovisionamiento sigue sirviendo. La herramienta en sí, cada vez menos.

> Ejemplo: dentro de un año, una versión nueva de Ubuntu puede romper Vagrant y nadie en HashiCorp lo arreglará.

---

## p2: tres aplicaciones y un Ingress

### Instalar

Nada nuevo respecto a p1.

### Para el subject

#### [Pods](https://kubernetes.io/docs/concepts/workloads/pods/)

El pod es la unidad más pequeña de Kubernetes: uno o varios contenedores que van siempre juntos, comparten dirección IP y están en la misma máquina. Los pods son de usar y tirar: cuando uno muere no se repara, se crea otro nuevo, con otra IP.

> Ejemplo: un pod es como una habitación de hotel. Si hay un problema, no la arreglan contigo dentro: te dan otra habitación, con otro número.

#### [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)

Un Deployment describe una aplicación: qué imagen usar y cuántas copias quieres. Se encarga de crear los pods, de reponer los que mueren y de cambiar de versión poco a poco.

> Ejemplo: `kubectl scale deployment web --replicas=5` deja la aplicación en 5 copias. Si después borras un pod a mano, en unos segundos aparece otro.

#### [ReplicaSets](https://kubernetes.io/docs/concepts/workloads/controllers/replicaset/)

Es la pieza que hay debajo de cada Deployment y la que mantiene de verdad el número de copias. Casi nunca se crea a mano: la crea el Deployment.

> Ejemplo: `kubectl get rs` muestra cuántas copias se piden (DESIRED) y cuántas están listas (READY). Para app2 tienen que coincidir en 3.

#### [Services](https://kubernetes.io/docs/concepts/services-networking/service/)

Como los pods cambian de IP cada vez que se recrean, hace falta un punto fijo para llegar a ellos. El Service da un nombre y una dirección estables, y reparte las peticiones entre los pods que encuentra por sus etiquetas.

> Ejemplo: es como el número de centralita de una empresa. Llamas siempre al mismo número y te pasan con quien esté libre, aunque cambie la plantilla.

#### [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/)

Un Ingress es un conjunto de reglas para el tráfico web que llega de fuera. Según el nombre que se pide (el host) y la ruta, manda cada petición a un Service. Una regla sin host vale para cualquier nombre. El "default backend" es el destino de lo que no encaja en ninguna regla.

> Ejemplo: es como la recepción de un edificio de oficinas. Si preguntas por la empresa A, te mandan al tercer piso; si preguntas por la B, al quinto; si no saben a quién buscas, a información.

#### [Controladores de Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress-controllers/)

Un Ingress solo son reglas escritas: hace falta un programa que las lea y las cumpla, el controlador de Ingress. Hay muchos, como Traefik, NGINX o HAProxy. Sin controlador, el Ingress se crea sin error pero no hace nada.

> Ejemplo: las instrucciones de la recepción no sirven de nada si no hay nadie en el mostrador. El controlador es la persona del mostrador.

#### [Traefik en K3s](https://docs.k3s.io/networking/networking-services)

K3s instala Traefik de serie como controlador de Ingress, en el namespace `kube-system`. Lo publica en los puertos 80 y 443 de las máquinas del clúster gracias a ServiceLB, otro añadido de K3s. La página explica también cómo quitarlo si prefieres otro controlador.

> Ejemplo: `kubectl get pods -n kube-system` enseña, entre otros, los pods de Traefik. Si no están en `Running`, ningún Ingress funciona.

#### [Traefik como controlador de Ingress](https://doc.traefik.io/traefik/reference/install-configuration/providers/kubernetes/kubernetes-ingress/)

La documentación de Traefik sobre cómo lee los Ingress de Kubernetes y qué opciones de más acepta. Sirve para entender qué hace Traefik con tus reglas.

> Ejemplo: cuando creas un Ingress, Traefik lo detecta solo, sin reiniciar nada, y en unos segundos empieza a aplicar la regla.

#### [ConfigMap](https://kubernetes.io/docs/concepts/configuration/configmap/) (opcional)

Guarda configuración, como textos o ficheros, fuera de la imagen. Así el mismo contenedor se comporta de forma distinta según el ConfigMap que le des.

> Ejemplo: tres pods con la misma imagen de servidor web, cada uno con un ConfigMap que contiene su propia página de inicio, enseñan tres páginas distintas.

### Extra

#### [Sondas de salud](https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/)

Comprobaciones que Kubernetes hace cada cierto tiempo a cada contenedor. La de liveness pregunta "¿sigues vivo?" y, si no contesta, lo reinicia. La de readiness pregunta "¿puedes atender?" y, si no, deja de mandarle tráfico sin matarlo. La de startup da margen a las aplicaciones que tardan en arrancar.

> Ejemplo: una aplicación que se queda colgada sin cerrarse sigue pareciendo viva. Solo una sonda de liveness lo detecta y la reinicia.

#### [Requests y limits](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)

El request es lo que un pod reserva: el planificador solo lo coloca en una máquina que tenga eso libre. El limit es lo máximo que puede gastar. Si un contenedor pasa de su límite de memoria, Kubernetes lo mata.

> Ejemplo: si un pod pide 2 GB y ninguna máquina tiene 2 GB libres, se queda en `Pending` para siempre.

#### [Gateway API](https://gateway-api.sigs.k8s.io/) y [la retirada de ingress-nginx](https://kubernetes.io/blog/2025/11/11/ingress-nginx-retirement/)

Gateway API es la forma nueva de definir el tráfico que entra al clúster. Es más completa que Ingress y separa mejor los papeles: quien gestiona la infraestructura y quien publica la aplicación. La segunda página cuenta que ingress-nginx, el controlador de Ingress más usado, dejó de mantenerse en marzo de 2026.

> Ejemplo: muchas empresas están pasando de Ingress a Gateway API precisamente por esa retirada. Conocer los dos te sirve en una entrevista.

#### [Autoescalado horizontal](https://kubernetes.io/docs/concepts/workloads/autoscaling/horizontal-pod-autoscale/)

Cambia solo el número de copias de una aplicación según la carga, por ejemplo según el uso de CPU. Necesita un servicio de métricas, y K3s ya lo trae.

> Ejemplo: de noche una tienda online funciona con 2 copias. El día de rebajas sube sola a 10 y, cuando baja la gente, vuelve a 2.

---

## p3: K3d y Argo CD

### Instalar

#### [Docker Engine en Ubuntu](https://docs.docker.com/engine/install/ubuntu/)

Cómo instalar Docker desde el repositorio oficial de Docker, en lugar del de Ubuntu, para tener la versión actual. Incluye cómo comprobar que funciona.

> Ejemplo: `docker run hello-world` descarga una imagen mínima, la ejecuta y escribe un saludo. Si lo ves, Docker funciona.

#### [Pasos después de instalar Docker](https://docs.docker.com/engine/install/linux-postinstall/)

Cómo usar Docker sin `sudo`, metiendo tu usuario en el grupo `docker`, y cómo hacer que arranque solo. Avisa de que estar en ese grupo equivale a tener permisos de administrador.

> Ejemplo: después de meterte en el grupo, `docker ps` sigue diciendo "permission denied" hasta que cierras la sesión.

#### [kubectl en Linux](https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/)

Cómo instalar kubectl como programa suelto y comprobar que la descarga está bien. Recomienda que su versión no se aleje más de una versión menor de la del clúster.

> Ejemplo: `kubectl version --client` te dice qué versión tienes, sin necesidad de ningún clúster.

#### [K3d](https://k3d.io/stable/#installation)

La página principal de K3d, con cómo instalarlo mediante un script o un gestor de paquetes.

> Ejemplo: `k3d version` enseña la versión de K3d y la de K3s que usará por defecto.

#### [La orden argocd](https://argo-cd.readthedocs.io/en/stable/cli_installation/) (opcional)

Argo CD se maneja desde la web o desde la terminal con la orden `argocd`. No es obligatoria, pero permite ver el estado sin abrir el navegador.

> Ejemplo: `argocd app list` enseña las aplicaciones con su estado de sincronización.

#### [Docker y el cortafuegos](https://docs.docker.com/engine/network/packet-filtering-firewalls/)

Docker cambia las reglas del cortafuegos de Linux para dar red a sus contenedores. Entre otras cosas, pone la regla de reenvío de tráfico en "denegar". Eso puede dejar sin internet a otras cosas de la misma máquina que necesitan ese reenvío, como las máquinas de libvirt.

> Ejemplo: p1 funcionaba. Instalas Docker para p3, recreas p1 y sus máquinas ya no consiguen descargar K3s. El problema no está en p1, está en la regla que cambió Docker.

### Para el subject

#### [K3d](https://k3d.io/)

K3d ejecuta K3s dentro de contenedores Docker: cada nodo del clúster es un contenedor en lugar de una máquina virtual. Además crea un contenedor que hace de balanceador y reparte el tráfico que entra.

> Ejemplo: `k3d cluster create prueba` crea un clúster en unos segundos, y `docker ps` te enseña los contenedores que hacen de nodos.

#### [Cómo abrir puertos en K3d](https://k3d.io/stable/usage/exposing_services/)

Como los nodos son contenedores, para llegar a una aplicación desde fuera hay que publicar puertos al crear el clúster, normalmente a través del balanceador de K3d. La página explica las dos formas: con un Ingress o con un Service de tipo NodePort.

> Ejemplo: es como el portero automático de un edificio. Para que una visita llegue a un piso, en el portal tiene que haber un timbre conectado a ese piso.

#### [Cómo funciona Docker](https://docs.docker.com/get-started/docker-overview/)

Las piezas de Docker: la imagen, que es la plantilla; el contenedor, que es una imagen en marcha; el registro, donde se guardan las imágenes, como Docker Hub; y el demonio, el programa que hace el trabajo.

> Ejemplo: una imagen es como una receta impresa y un contenedor, el plato ya cocinado. De una misma receta salen muchos platos.

#### [Vocabulario de Argo CD](https://argo-cd.readthedocs.io/en/stable/core_concepts/)

Las palabras de Argo CD. Una Application une un repositorio de Git con un destino dentro del clúster. El estado objetivo es lo que dice Git y el estado real, lo que hay en el clúster. Sincronizar (sync) es aplicar Git al clúster. Cada aplicación tiene dos estados: Synced u OutOfSync, y Healthy o Degraded.

> Ejemplo: si alguien cambia algo a mano en el clúster, la aplicación pasa a OutOfSync, porque el clúster ya no coincide con Git.

#### [Arquitectura de Argo CD](https://argo-cd.readthedocs.io/en/stable/operator-manual/architecture/)

Tres piezas principales. El servidor de la API, que también sirve la web. El servidor de repositorios, que descarga lo que hay en Git y lo prepara. El controlador de aplicaciones, que compara y aplica los cambios.

> Ejemplo: `kubectl get pods -n argocd` enseña un pod por pieza: `argocd-server`, `argocd-repo-server`, `argocd-application-controller` y algunos más.

#### [Primeros pasos con Argo CD](https://argo-cd.readthedocs.io/en/stable/getting_started/)

Cómo instalar Argo CD en el clúster aplicando su manifiesto oficial, abrir la web, sacar la contraseña inicial del usuario `admin` y crear la primera aplicación.

> Ejemplo: la contraseña inicial está guardada en un Secret llamado `argocd-initial-admin-secret`. La página explica cómo leerla.

#### [Configuración declarativa de Argo CD](https://argo-cd.readthedocs.io/en/stable/operator-manual/declarative-setup/)

Cómo describir las aplicaciones de Argo CD en ficheros YAML en lugar de crearlas a mano en la web. Así la configuración de Argo CD también se guarda en Git y se puede reconstruir.

> Ejemplo: si borras el clúster y lo creas de nuevo, una aplicación creada a mano en la web se pierde. Una descrita en un fichero vuelve con una sola orden.

#### [Sincronización automática](https://argo-cd.readthedocs.io/en/stable/user-guide/auto_sync/)

Por defecto, Argo CD ve los cambios pero espera a que alguien pulse "Sync". Con la sincronización automática los aplica solo. Hay dos opciones más: prune borra del clúster lo que ya no está en Git, y selfHeal deshace los cambios hechos a mano. Argo CD mira el repositorio aproximadamente cada 3 minutos.

> Ejemplo: con selfHeal, si alguien sube la aplicación a mano a 5 copias, Argo CD la devuelve a lo que diga Git.

#### [Actualizaciones graduales de un Deployment](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-update-deployment)

Cuando cambias la imagen de un Deployment, Kubernetes no lo para todo para arrancar lo nuevo. Crea pods nuevos poco a poco y quita los viejos a medida que los nuevos están listos. Así la aplicación no deja de responder.

> Ejemplo: durante unos segundos, al pasar de `v1` a `v2`, un `curl` repetido puede devolver unas veces `v1` y otras `v2`.

#### [Los principios de GitOps](https://opengitops.dev/)

Cuatro principios. Lo que quieres se describe como estado deseado, no como pasos. Se guarda con versiones en un sitio como Git. Un agente lo descarga solo. Y ese agente lo vigila sin parar para corregir diferencias.

> Ejemplo: para desplegar no ejecutas nada contra el clúster, haces un commit. Para volver atrás, deshaces el commit.

#### [port-forward](https://kubernetes.io/docs/tasks/access-application-cluster/port-forward-access-application-cluster/)

Abre un túnel temporal desde un puerto de tu máquina hasta un pod o un Service del clúster. Solo dura mientras la orden está en marcha.

> Ejemplo: `kubectl port-forward svc/mi-web 8080:80` hace que `http://localhost:8080` en tu navegador llegue al puerto 80 de ese Service.

#### [Las etiquetas de wil42/playground](https://hub.docker.com/r/wil42/playground/tags)

La página de Docker Hub con las versiones de la aplicación de Wil, `v1` y `v2`. Escucha en el puerto 8888 y responde con un mensaje corto que dice qué versión es.

> Ejemplo: `curl http://localhost:8888/` devuelve algo como `{"status":"ok", "message": "v1"}`. Después del cambio, dice `"v2"`.

### Extra

#### [Secrets](https://kubernetes.io/docs/concepts/configuration/secret/)

Como un ConfigMap, pero para datos delicados. Ojo: por defecto solo están codificados en base64, no cifrados. Cualquiera con permiso para leerlos los ve.

> Ejemplo: la contraseña inicial de Argo CD es un Secret. Con `kubectl get secret` la ves en base64, y `base64 -d` la convierte en texto normal en un segundo.

#### [Kustomize](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/) y [Kustomize en Argo CD](https://argo-cd.readthedocs.io/en/stable/user-guide/kustomize/)

Permite tener una base común de ficheros y pequeñas variaciones por entorno sin copiarlo todo. Viene incluido en kubectl, y Argo CD lo entiende directamente.

> Ejemplo: la misma aplicación con 1 copia en desarrollo y 5 en producción, a partir de un solo juego de ficheros y dos pequeños cambios.

#### [RBAC](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)

Define quién puede hacer qué dentro del clúster: roles con permisos, como leer pods o borrar Deployments, y la asignación de esos roles a personas o programas.

> Ejemplo: un desarrollador puede ver los pods de `dev`, pero no puede borrar nada en `argocd`.

#### [Prometheus](https://prometheus.io/docs/introduction/overview/)

Un sistema que recoge métricas, es decir, números a lo largo del tiempo, de las aplicaciones y del clúster. Permite consultarlas y crear alertas.

> Ejemplo: una alerta que te avisa si un pod se reinicia más de 3 veces en 10 minutos.

#### [kind](https://kind.sigs.k8s.io/)

Otra herramienta para crear clústeres de Kubernetes usando contenedores Docker como nodos, igual que K3d, pero con el Kubernetes estándar en lugar de K3s.

> Ejemplo: mucha gente usa kind para probar en su portátil y en sistemas de integración continua. Si entiendes K3d, kind te resultará casi igual.

---

## bonus: GitLab dentro del clúster

### Instalar

#### [Helm](https://helm.sh/docs/intro/install/)

Cómo instalar Helm, el gestor de paquetes de Kubernetes, con un script o con un gestor de paquetes.

> Ejemplo: `helm version` comprueba que está instalado.

### Para el subject

#### [Chart de GitLab](https://docs.gitlab.com/charts/) y [GitLab en un clúster pequeño](https://docs.gitlab.com/charts/development/minikube/)

El chart oficial instala GitLab en Kubernetes repartido en muchas piezas. Desde la versión 10 del chart (GitLab 19, mayo de 2026) ya no incluye la base de datos, Redis ni el almacenamiento de objetos: hay que ponerlos aparte. La guía de clúster pequeño explica cómo reducirlo para que quepa en un portátil, y habla de 6 GB de memoria como mínimo y 10 GB como recomendado.

> Ejemplo: aun reducido, GitLab necesita más memoria que todo el resto del proyecto junto. Por eso lo probamos en el ordenador de 16 GB.

#### [GitLab en Docker](https://docs.gitlab.com/install/docker/)

La otra forma de instalarlo: una sola imagen que lo lleva todo dentro, incluida la base de datos. Se configura con una variable de entorno. Es lo que la decisión 11 llama "imagen única".

> Ejemplo: es como alquilar un piso amueblado en lugar de uno vacío. Entras y funciona, pero cambiar un mueble suelto es más difícil.

#### Helm: [inicio rápido](https://helm.sh/docs/intro/quickstart/), [cómo se usa](https://helm.sh/docs/intro/using_helm/) y [qué es un chart](https://helm.sh/docs/topics/charts/)

Helm es el gestor de paquetes de Kubernetes. Un chart es un paquete: plantillas de manifiestos más unos valores por defecto. Una release es un chart ya instalado. Con un fichero de valores cambias la configuración sin tocar las plantillas.

> Ejemplo: funciona como apt en Ubuntu. `helm install` instala, `helm upgrade` actualiza, `helm uninstall` borra y `helm list` te dice qué tienes.

#### [DNS de Services y pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/)

Cada Service recibe un nombre dentro del clúster con la forma `<servicio>.<namespace>.svc.cluster.local`, y cualquier pod puede usarlo para encontrarlo.

> Ejemplo: a un Service `web` del namespace `tienda` se llega desde cualquier pod como `web.tienda.svc.cluster.local`, o solo como `web` si estás en el mismo namespace.

#### [Repositorios privados en Argo CD](https://argo-cd.readthedocs.io/en/stable/user-guide/private-repositories/)

Cómo dar a Argo CD credenciales para leer un repositorio que no es público: usuario y token por HTTPS, o una clave por SSH. Las credenciales se guardan en un Secret con una etiqueta especial que Argo CD reconoce.

> Ejemplo: si el repositorio de GitLab es privado y no configuras credenciales, la aplicación muestra un error de autenticación y nunca se sincroniza.

### Extra

#### [Volúmenes persistentes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/)

Lo que un pod guarda dentro de sí se pierde cuando el pod muere. Un volumen persistente guarda los datos fuera del pod. El pod pide espacio con un PersistentVolumeClaim y el clúster se lo da. K3s trae de serie un proveedor que usa el disco de la propia máquina.

> Ejemplo: sin volumen persistente, si se reinicia el pod de GitLab, pierdes todos los repositorios.

#### [StatefulSets](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/)

Como un Deployment, pero para aplicaciones que necesitan una identidad fija. Cada copia tiene un nombre que no cambia (`db-0`, `db-1`) y su propio disco, y arrancan en orden.

> Ejemplo: una base de datos con una copia principal y dos réplicas. No da igual cuál es cuál, así que un Deployment no sirve.

#### [Network policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)

Reglas de cortafuegos entre pods. Por defecto, en Kubernetes todos los pods pueden hablar con todos. Con estas reglas decides quién habla con quién. K3s las aplica de serie.

> Ejemplo: solo los pods de la aplicación pueden conectarse a la base de datos. Cualquier otro pod del clúster es rechazado.

#### [Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/)

Tres niveles de seguridad para los pods: privileged, sin restricciones; baseline, que evita lo más peligroso; y restricted, el más estricto. Se aplican por namespace.

> Ejemplo: en un namespace con el nivel restricted, un pod que intenta ejecutarse como root no llega a crearse.

---

## Después del proyecto

#### [Temario de las certificaciones CKA y CKAD](https://github.com/cncf/curriculum)

Los temarios oficiales de las certificaciones de Kubernetes de la CNCF. La CKA es para administrar clústeres y la CKAD, para desplegar aplicaciones. Los exámenes son prácticos, en una terminal de verdad.

> Ejemplo: para demostrar en un trabajo que sabes Kubernetes, la CKAD es la más parecida a lo que hacemos en p2 y p3.
