# Makefile

El Makefile prepara los requisitos imprescindibles del host para desplegar Kubernetes y maneja el clúster. Está hecho de forma que make solo llama a scripts independientes: así los scripts se pueden modificar o añadir sin depender del Makefile, y también se pueden lanzar sin make. Es un sistema de scripts independiente.

### Reglas que sigue este Makefile

* Solo llama a órdenes de una línea o a scripts de `tools/`; no lleva código de shell dentro.
* Sin comodines: cada archivo se escribe a mano. Si nace un archivo nuevo, se añade.
* `.DEFAULT_GOAL` y `.PHONY` van al final.

### El archivo

```make
export VAGRANT_DEFAULT_PROVIDER := libvirt
export LIBVIRT_DEFAULT_URI := qemu:///system

# host

setup:
	@tools/host.sh setup
check:
	@tools/host.sh check

# código

lint:
	@tools/lint.sh
fmt:
	rubocop -x Vagrantfile

# clúster

up: setup
	vagrant up
stop:
	vagrant halt
status:
	vagrant status
verify:
	@tools/verify.sh
down:
	@tools/down.sh
re: down up verify

# ayuda

help:
	@cat tools/help.txt

.DEFAULT_GOAL := help

.PHONY: setup check lint fmt up stop status verify down re help
```

### Variables de entorno

`export VAGRANT_DEFAULT_PROVIDER := libvirt` 

Define la variable y la exporta. Las órdenes que lanza make se ejecutan en shells hijas, que heredan el entorno de make; con `export`, make añade esta variable a ese entorno, así que todos los subprocesos saben que deben usar libvirt. Funciona aunque la terminal del usuario todavía no haya leído `~/.bashrc`, por ejemplo justo después de `make setup`. El `:=` evalúa y asigna el valor de inmediato, una sola vez.


`export LIBVIRT_DEFAULT_URI := qemu:///system` 

Exporta la URI del sistema con la que se trabajará, para que las VMs y sus redes se gestionen a nivel de sistema y no en la sesión del usuario (`qemu:///session`). Sin ella, `virsh` con un usuario normal mira `qemu:///session` y no ve las VMs que crea Vagrant.

### Sección host

`setup:` 

Declara la regla `make setup`.


`@tools/host.sh setup`

Ejecuta el script `tools/host.sh` con el parámetro `setup` para preparar el host: comprueba cada requisito y arregla lo que falte. La `@` evita que make imprima la orden en pantalla antes de ejecutarla; lo que imprime el script se ve igual.


`check:` 

Declara la regla `make check`.


`@tools/host.sh check` — Ejecuta `tools/host.sh` con el parámetro `check` para validar que el host cumple los requisitos, sin cambiar nada.

### Sección código

`lint:` 

Declara la regla `make lint`.


`@tools/lint.sh`

Ejecuta el script de revisión (rubocop, `bash -n`, shellcheck y `vagrant validate`) sin modificar ningún archivo.


`fmt:`

Declara la regla `make fmt`.


`rubocop -x Vagrantfile`

Corrige solo el formato del Vagrantfile (sangrías, espacios, líneas en blanco). Es la única regla de esta sección que modifica archivos.

### Sección clúster

`up: setup`

Declara la regla `make up` indicando que depende de `setup` (requisito previo): make ejecuta primero `setup` y, solo si termina bien, ejecuta `up`. Si `setup` falla (1) o pide cerrar sesión (2), make se para y no lanza `vagrant up`.


`vagrant up` 

Crea, arranca y aprovisiona las máquinas virtuales definidas en el Vagrantfile.


`stop:`

Declara la regla `make stop`.


`vagrant halt`

Apaga las máquinas virtuales de forma ordenada, sin destruirlas.


`status:`

 Declara la regla `make status`.


`vagrant status`

Muestra el estado actual de cada máquina virtual (running, poweroff, not created…).


`verify:`

Declara la regla `make verify`.


`@tools/verify.sh`

Ejecuta el script de verificación: comprueba que todas las VMs están en marcha y que todos los nodos están en Ready, preguntando con kubectl desde el server.


`down:`

Declara la regla `make down`.


`@tools/down.sh`

Ejecuta el script que destruye el clúster: borra las VMs y, solo si eso sale bien, el token de unión. El siguiente `make up` genera un token nuevo.


`re: down up verify`

Declara la regla `make re`: encadena tres requisitos previos en orden (`down` → `up`, que dispara `setup` → `verify`) para reconstruir y validar todo desde cero. make los ejecuta en el orden escrito siempre que no se lance en paralelo, así que no se debe usar `make -j` con `re`.

### Sección ayuda y directivas de make

`help:`

Declara la regla `make help`.


`@cat tools/help.txt`

Muestra el contenido de `tools/help.txt` sin imprimir la orden `cat`.


`.DEFAULT_GOAL := help`

Establece `help` como la regla por defecto cuando se ejecuta `make` sin argumentos. Puede ir al final porque make lee el archivo entero antes de ejecutar nada. Sin ella, `make` a secas ejecutaría la primera regla del archivo, que es `setup`.


`.PHONY: setup check lint fmt up stop status verify down re help`

Indica a make que todas esas reglas son tareas y no archivos reales, para que se ejecuten siempre aunque exista un archivo o una carpeta con el mismo nombre.

### A quién llama cada objetivo del Makefile

```mermaid
graph LR
    subgraph MK["Makefile (solo llama)"]
        SETUP["make setup"]
        CHECK["make check"]
        LINT["make lint"]
        FMT["make fmt"]
        UP["make up"]
        STOP["make stop"]
        STATUS["make status"]
        VERIFY["make verify"]
        DOWN["make down"]
        REBUILD["make rebuild"]
        HELP["make help"]
    end

    subgraph TOOLS["tools/ (scripts del host)"]
        HOST["host.sh"]
        LINTSH["lint.sh"]
        VERIFYSH["verify.sh"]
        DOWNSH["down.sh"]
        HELPTXT["help.txt"]
    end

    subgraph CMD["Órdenes directas"]
        RUBO["rubocop -x Vagrantfile"]
        VUP["vagrant up"]
        VHALT["vagrant halt"]
        VSTATUS["vagrant status"]
    end

    SETUP -->|"setup"| HOST
    CHECK -->|"check"| HOST
    LINT --> LINTSH
    FMT --> RUBO
    UP -.->|"antes"| SETUP
    UP --> VUP
    STOP --> VHALT
    STATUS --> VSTATUS
    VERIFY --> VERIFYSH
    DOWN --> DOWNSH
    REBUILD -.->|"1"| DOWN
    REBUILD -.->|"2"| UP
    REBUILD -.->|"3"| VERIFY
    HELP -->|"cat"| HELPTXT

    classDef make fill:#f1f3f4,stroke:#5f6368,color:#202124;
    classDef tool fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef cmd fill:#ffffff,stroke:#5f6368,color:#202124,stroke-dasharray: 4 2;
    class SETUP,CHECK,LINT,FMT,UP,STOP,STATUS,VERIFY,DOWN,REBUILD,HELP make;
    class HOST,LINTSH,VERIFYSH,DOWNSH,HELPTXT tool;
    class RUBO,VUP,VHALT,VSTATUS cmd;
```

### De Vagrant a las VMs

```mermaid
graph LR
    subgraph HOSTSIDE["Host (carpeta p1)"]
        VUP["vagrant up"]
        VF["Vagrantfile"]
        TOKEN[".vagrant/k3s-agent-token"]
        VERIFYSH["tools/verify.sh"]
        DOWNSH["tools/down.sh"]
        VDESTROY["vagrant destroy -f<br/>borra las dos VMs"]
    end

    subgraph SRV["cbustamaS (server)"]
        SERVER["scripts/server.sh"]
        KUBECTL["kubectl get nodes"]
    end

    subgraph WRK["cbustamaSW (agente)"]
        AGENT["scripts/agent.sh"]
    end

    VUP -->|"lee"| VF
    VF -->|"lo crea si no existe"| TOKEN
    VF -->|"1: aprovisiona con el token"| SERVER
    VF -->|"2: aprovisiona con el token"| AGENT
    VERIFYSH -->|"vagrant ssh"| KUBECTL
    DOWNSH -->|"1"| VDESTROY
    DOWNSH -->|"2: si sale bien, lo borra"| TOKEN

    classDef host fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef secret fill:#fef7e0,stroke:#f9ab00,color:#7a4f01;
    classDef vm fill:#e6f4ea,stroke:#1e8e3e,color:#1e4620;
    class VUP,VF,VERIFYSH,DOWNSH,VDESTROY host;
    class TOKEN secret;
    class SERVER,KUBECTL,AGENT vm;
```

### Proceso de uso

```mermaid
graph TD
    START(["Clonar el repo y entrar en p1"])
    SETUP["make setup"]
    RC{"¿Cómo termina host.sh?"}
    FIX["Corregir lo que dice el mensaje<br/>BIOS, WSL o hipervisor"]
    RELOGIN["Cerrar sesión<br/>en WSL: wsl --terminate"]
    UP["make up<br/>pasa otra vez por setup: ahora solo comprueba"]
    S["Vagrant crea cbustamaS<br/>y ejecuta server.sh"]
    SOK{"¿server.sh termina en listo?"}
    SW["Vagrant crea cbustamaSW<br/>y ejecuta agent.sh"]
    VERIFY["make verify"]
    READY{"¿Todos los nodos Ready?"}
    LOGS["Mirar el log<br/>journalctl -u k3s o k3s-agent"]
    REBUILD["make rebuild"]
    DONE(["Clúster listo"])
    END["Al terminar: make stop para apagar<br/>o make down para borrar VMs y token"]

    START --> SETUP
    SETUP --> RC
    RC -->|"1: FALLO"| FIX
    FIX --> SETUP
    RC -->|"2: falta un paso manual"| RELOGIN
    RELOGIN -->|"y volver a empezar"| SETUP
    RC -->|"0: OK"| UP
    UP --> S
    S --> SOK
    SOK -->|"No: Vagrant se para y SW no se crea"| LOGS
    SOK -->|"Sí"| SW
    SW --> VERIFY
    VERIFY --> READY
    READY -->|"Sí"| DONE
    READY -->|"No"| LOGS
    LOGS -->|"corregido"| REBUILD
    REBUILD --> READY
    DONE --> END

    classDef step fill:#e8f0fe,stroke:#1a73e8,color:#174ea6;
    classDef ok fill:#e6f4ea,stroke:#1e8e3e,color:#1e4620;
    classDef ko fill:#fce8e6,stroke:#d93025,color:#5f1a14;
    classDef manual fill:#fef7e0,stroke:#f9ab00,color:#7a4f01;
    class SETUP,UP,S,SW,VERIFY,REBUILD,END step;
    class START,DONE ok;
    class FIX,LOGS ko;
    class RELOGIN manual;
```