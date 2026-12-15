# Vagrantfile

## Vagrantfile

Para la virtualización utilizamos un Vagrantfile, que es un archivo con sintaxis en Ruby que nos permite configurar una box (donde se descarga una imagen, en nuestro caso Rocky Linux) y configurarla con los parámetros necesarios.

Crear nuestro primer Vagrantfile mínimo, sin comentarios: `vagrant init -m`

Configuración del Vagrantfile para el proyecto con 2 instancias: server y worker.

```ruby
# -*- mode: ruby -*-
# vi: set ft=ruby :
require "securerandom"
require "fileutils"
ENV["VAGRANT_NO_PARALLEL"] = "yes"
ENV["VAGRANT_DEFAULT_PROVIDER"] ||= "libvirt"


SERVER_IP = "192.168.56.110"
WORKER_IP = "192.168.56.111"
K3S_VERSION = "v1.37.3+k3s1"


TOKEN_FILE = File.join(__dir__, ".vagrant", "k3s-agent-token")

unless File.exist?(TOKEN_FILE)
  FileUtils.mkdir_p(File.dirname(TOKEN_FILE))
  File.open(TOKEN_FILE, File::WRONLY | File::CREAT | File::EXCL, 0600) do |f|
    f.write(SecureRandom.hex(32))
  end
end
AGENT_TOKEN = File.read(TOKEN_FILE).strip


Vagrant.configure("2") do |config|
  config.vm.box = "rocky10"
  config.vm.box_url = "https://dl.rockylinux.org/pub/rocky/10/images/x86_64/Rocky-10-Vagrant-Libvirt-10.3-20261112.0.x86_64.vagrant.libvirt.box"

  config.vm.define "cbustamaS" do |server|
    server.vm.hostname = "cbustamaS"
    server.vm.network "private_network", ip: SERVER_IP
    config.vm.provider :libvirt do |lv|
      lv.memory = 2048
      lv.cpus = 1
  end
    server.vm.provision "shell", path: "scripts/server.sh", run: "once",
      env: {"NODE_IP" => SERVER_IP,
            "K3S_VERSION" => K3S_VERSION,
            "AGENT_TOKEN" => AGENT_TOKEN }
 end


  config.vm.define "cbustamaSW" do |worker|
    worker.vm.hostname = "cbustamaSW"
    worker.vm.network "private_network", ip: WORKER_IP
    worker.vm.provision "shell", path: "scripts/agent.sh", run: "once",
      env: {"NODE_IP" => WORKER_IP,
            "SERVER_IP" => SERVER_IP,
            "K3S_VERSION" => K3S_VERSION,
            "AGENT_TOKEN" => AGENT_TOKEN }
    worker.vm.provider :libvirt do |lv|
      lv.memory = 512
      lv.cpus = 1
   end
 end
end
```

### Explicación del archivo

`require "securerandom"` y `require "fileutils"`

SecureRandom importa la librería de Ruby para generar el token de conexión para los nodos, y FileUtils nos permite trabajar con carpetas, parecido a un `mkdir -p`.


`ENV["VAGRANT_NO_PARALLEL"] = "yes"
`

lanza las maquinas virtuales secuencialmente  en el orden que estén puesta en el vagrantfile.

En este caso la primera en lanzarse seria cbustamaS y la segunda cbustamaSW


ENV["VAGRANT_DEFAULT_PROVIDER"] ||= "libvirt"

make no encuentra libvirt, pasa en wsl, puede que en otro equipo no pase, pero esta bien protegerlo


`SERVER_IP`, `WORKER_IP`, `K3S_VERSION`

Se definen las constantes al principio del archivo, donde asignaremos la versión de K3s que usaremos y la IP de los dos nodos, teniendo la posibilidad de cambiarlas de manera rápida en cualquier momento.

`TOKEN_FILE = File.join(__dir__, ".vagrant", "k3s-agent-token")`

Construye la ruta completa donde guardaremos el token de K3s para que lo compartan los nodos. `__dir__` hace referencia a la carpeta donde está el Vagrantfile, que será la carpeta padre de `.vagrant`.

`unless File.exist?(TOKEN_FILE)`

Comprueba si el token existe; así solo lo crea una única vez. De este modo, cuando se lance cualquier orden de vagrant (`vagrant up`, `vagrant reload`, `vagrant status`…), no lo vuelve a crear si ya existe.

`FileUtils.mkdir_p(File.dirname(TOKEN_FILE))`

Parecido a un `mkdir -p`: solo crea la carpeta si no existe.

`File.open(...) do |f| f.write(SecureRandom.hex(32)) end`

Crea el archivo con permisos 0600 (lectura y escritura para el usuario, en este caso cbustama, el dueño del archivo en el Ubuntu, y nadie más puede verlo) y escribe dentro una cadena aleatoria de 64 caracteres hexadecimales (`SecureRandom.hex(32)`).

`AGENT_TOKEN = File.read(TOKEN_FILE).strip`

Lee el contenido del archivo (recién creado o ya existente), quitando los espacios en blanco y los saltos de línea.

En el siguiente bloque configuramos y levantamos dos máquinas virtuales con libvirt usando Rocky Linux 10, y se ejecutan scripts automáticos para instalar un clúster K3s (servidor y nodo trabajador).

* **Vagrant:** lee el Vagrantfile y dirige todo: crea, arranca y borra máquinas.
* **Plugin vagrant-libvirt:** traduce las órdenes de Vagrant a lo que entiende libvirt.
* **libvirt (**`**libvirtd**`**):** gestiona las máquinas, sus discos y sus redes.

`Vagrant.configure("2") do |config|`

Se especifica la versión de la sintaxis de configuración, en este caso la 2, y todas las opciones irán dentro de la variable `config` (son las opciones generales que compartirán todas las máquinas de este archivo).

`config.vm.box = "rocky10"`

Se asigna un nombre local (`rocky10`) a la imagen base que usarán los nodos.

`config.vm.box_url = "https://..."`

Indica la URL de donde se descargará la imagen; tiene que ser un archivo `.box` preparado para libvirt.

El box es el paquete de partida: un disco con el sistema instalado, en formato qcow2 para libvirt, y una ficha que dice para qué proveedor sirve. Es como una imagen de Docker.

Se puede construir un box desde cero, pero para eso utilizaríamos la herramienta Packer.

### Packer

Packer es una herramienta popular para crear imágenes de máquina o plantillas de máquina virtual que se pueden utilizar para implementar entornos idénticos en varias plataformas. Permite a los desarrolladores automatizar el proceso de creación de imágenes para varias plataformas, como AWS, Google Cloud Platform, Azure y VMware.

### Primera máquina: nodo servidor (control-plane)

`config.vm.define "cbustamaS" do |server|`

Define el primer nodo, que se llama cbustamaS (nombre que se usa para llamar al nodo, por ejemplo: `vagrant ssh cbustamaS`). Su configuración interna se maneja con la variable `server`.

`server.vm.hostname = "cbustamaS"`

Cambia el hostname interno del nodo (por ejemplo, en la terminal aparecería `vagrant@cbustamaS`).

`server.vm.network "private_network", ip: SERVER_IP`

Crea una red privada entre mi ordenador y los nodos, asignando a este nodo la IP de la constante `SERVER_IP`.

`private_network` equivale a la red `bridge` por defecto de Docker, interna y con NAT. `forwarded_port` equivale a `-p 8080:80`. Con `public_network`, la máquina aparece en tu red real.

#### Recursos de la máquina (libvirt)

`server.vm.provider :libvirt do |lv|`

Configura las opciones de libvirt, que gestiona el hipervisor (KVM en Linux), solo para esta máquina.

* **KVM:** el módulo del kernel que usa VT-x del procesador para que vaya rápido.

`lv.memory = 2048` y `lv.cpus = 1`

Asigna 2 GB de RAM y 1 núcleo de CPU al nodo servidor.

`server.vm.provision "shell", path: "scripts/server.sh", run: "once",`

Ejecuta el script que está en la carpeta `scripts/`; la ruta es a partir de donde está guardado el Vagrantfile. Solo se ejecuta una única vez (cuando se construye por primera vez el nodo); si no, habría que forzarlo con `vagrant provision cbustamaS`.

`env: { "NODE_IP" => SERVER_IP, "K3S_VERSION" => K3S_VERSION, "AGENT_TOKEN" => AGENT_TOKEN }`

Pasa las constantes de Ruby al script, que son: la IP del servidor, la versión de K3s y el token del agente.

### Segunda máquina: nodo trabajador (worker)

`config.vm.define "cbustamaSW" do |worker|`

Segunda máquina, nodo worker, bajo el nombre cbustamaSW.

`worker.vm.hostname = "cbustamaSW"` y `worker.vm.network "private_network", ip: WORKER_IP`

Le asigna el hostname cbustamaSW (por ejemplo, en la terminal aparecería `vagrant@cbustamaSW`) y la IP privada `WORKER_IP` (192.168.56.111).

`worker.vm.provider :libvirt do |lv| lv.memory = 512 end`

Asigna 512 MB de RAM y 1 núcleo de CPU a este nodo.

### Comandos útiles de Vagrant

Todos se lanzan desde la carpeta del Vagrantfile, en la máquina anfitriona. Sin nombre de máquina, actúan sobre todas.

| Comando | Qué hace |
|---------|----------|
| `vagrant up [nombre]` | Crea y arranca las máquinas. La primera vez también ejecuta los scripts. |
| `vagrant halt [nombre]` | Apaga las máquinas de forma ordenada. Con `--force`, corta la corriente. |
| `vagrant reload [nombre]` | Apaga y vuelve a arrancar, aplicando los cambios del Vagrantfile. |
| `vagrant destroy -f [nombre]` | Borra las máquinas y sus discos. No borra el token de `.vagrant/`. |
| `vagrant status` | Estado de las máquinas de este proyecto. |
| `vagrant global-status --prune` | Máquinas de todos los proyectos, limpiando las que ya no existen. |
| `vagrant validate` | Revisa el Vagrantfile sin crear ninguna máquina. |
| `vagrant ssh nombre` | Abre una terminal dentro de la máquina. |
| `vagrant ssh nombre -c "orden"` | Ejecuta una orden dentro de la máquina y vuelve. |
| `vagrant provision [nombre]` | Vuelve a ejecutar los scripts sin recrear la máquina. |
| `vagrant up --no-provision` | Arranca sin ejecutar los scripts. |
| `vagrant rsync [nombre]` | Vuelve a copiar la carpeta del proyecto a `/vagrant` dentro de la máquina. Con libvirt la copia solo se hace al arrancar. |
| `vagrant ssh-config [nombre]` | Muestra la IP, el usuario y la clave SSH de la máquina. |
| `vagrant box list` | Lista los boxes descargados. |
| `vagrant plugin list` | Lista los plugins instalados (debe aparecer `vagrant-libvirt`). |