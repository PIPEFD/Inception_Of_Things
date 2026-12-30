# ─── Cimentación: native ───────────────────────────────────────
# El host es ESTA máquina: no hay VM intermedia ni SSH. Es el caso de
#   - Ubuntu en WSL2 con libvirt (x86): provider libvirt, con sudo.
#   - Ordenador del campus de 42: Ubuntu 22.04 x86 con VirtualBox, SIN sudo.
# El flujo es el mismo que en cualquier cimentación (make venv, provision,
# check-host, p1...) y todo lo instala Ansible. Sin sudo, Ansible lo deja
# dentro del proyecto (.venv/, .data/) y no toca ni el sistema ni la
# configuración del usuario. ADR-019. Contrato: ver "Cimentaciones" en el
# Makefile.
#
# Sin probar todavía en ninguno de los dos: escrito en un Mac, donde no hay
# ni WSL ni VirtualBox x86. La primera ejecución en cada uno es la prueba.

FOUNDATION_DESC := esta máquina es el host (WSL con libvirt, o campus con VirtualBox)
FOUNDATION_TOOLS := vagrant
FOUNDATION_TOOLS_HINT := lo instala make provision (sin sudo: dentro de .venv)

# ── Provider ──
# libvirt si se puede hablar con qemu:///system (libvirtd en marcha y el
# usuario en el grupo libvirt); si no, VirtualBox si está instalado. Se mira
# la conexión y no solo si existe 'virsh': en el campus está el cliente de
# libvirt pero no el servicio. Se fuerza con NATIVE_PROVIDER=libvirt|virtualbox.
ifeq ($(origin NATIVE_PROVIDER),undefined)
  NATIVE_PROVIDER := $(shell \
    if virsh -c qemu:///system uri >/dev/null 2>&1; then echo libvirt; \
    elif command -v VBoxManage >/dev/null 2>&1; then echo virtualbox; fi)
endif
ifneq ($(filter-out libvirt virtualbox,$(NATIVE_PROVIDER)),)
  $(error native: NATIVE_PROVIDER='$(NATIVE_PROVIDER)' no existe. Usa libvirt o virtualbox)
endif
# Vagrant lo lee del entorno: el Vagrantfile no tiene que saber dónde corre.
export VAGRANT_DEFAULT_PROVIDER := $(NATIVE_PROVIDER)

# ── Datos del proyecto (solo VirtualBox) ──
# Boxes y discos de las VMs pesan varios GB. Con VirtualBox van a IOT_DATA,
# dentro del proyecto, y VBOX_USER_HOME aísla la configuración de VirtualBox
# del proyecto de la del usuario (sus VMs y ajustes no se tocan). En el
# campus, si el repo está en el home y no cabe, se apunta a sgoinfre:
#   make IOT_DATA=/sgoinfre/<ruta>/iot-data ...
# Con libvirt no se mueven: el plugin vagrant-libvirt lo instala Ansible en
# el VAGRANT_HOME por defecto (~/.vagrant.d).
IOT_DATA ?= $(CURDIR)/.data
ifeq ($(NATIVE_PROVIDER),virtualbox)
  export VAGRANT_HOME   := $(IOT_DATA)/vagrant.d
  export VBOX_USER_HOME := $(IOT_DATA)/virtualbox
endif

# ── Privilegios ──
# Se mira el grupo y no 'sudo -n', que falla también cuando sí hay sudo pero
# pide contraseña (lo normal en WSL). Solo se aprovisiona el sistema con
# libvirt: es lo que instalan los roles (KVM, libvirt, vagrant-libvirt).
NATIVE_CAN_SUDO    := $(shell id -nG 2>/dev/null | tr ' ' '\n' | grep -qxE 'sudo|admin|wheel' && echo 1)
NATIVE_PRIVILEGED  := $(and $(NATIVE_CAN_SUDO),$(filter libvirt,$(NATIVE_PROVIDER)))

# ── El "host" ──
# HOST_IP solo dice "hay host": vacío si no hay ningún provider usable, y
# entonces require-host corta con un mensaje.
HOST_IP   = $(if $(NATIVE_PROVIDER),localhost)
HOST_PORT = -
ADMIN_USER := $(USER)
SSH_KEY    :=
# Las recetas y los checks ejecutan "$(SSH) 'orden'": aquí es un script que
# la ejecuta en local, así ninguna receta cambia entre cimentaciones.
SSH       := $(CURDIR)/infra/native/run.sh
SSH_OPTS  :=
SSH_DEST  :=
REMOTE     = $(CURDIR)

# iot_venv: dónde deja el rol vagrant-user lo que instala (el .venv del proyecto).
INVENTORY_HOST   = localhost ansible_connection=local iot_venv=$(CURDIR)/$(VENV) iot_manage_firewall=false
INVENTORY_GROUPS = $(if $(NATIVE_PRIVILEGED),,iot_unprivileged)
VAULT_ARGS       = $(if $(NATIVE_PRIVILEGED),--ask-become-pass)

# ── Recetas ──
# 'infra' no crea nada: el host ya existe. Dice qué se ha detectado.
define foundation_up
	@printf "  provider:  %s\n" "$(or $(NATIVE_PROVIDER),ninguno (ni libvirt ni VirtualBox))"
	@printf "  sudo:      %s\n" "$(if $(NATIVE_CAN_SUDO),sí,no)"
	@printf "  provision: %s\n" "$(if $(NATIVE_PRIVILEGED),sistema (con sudo),solo el proyecto (.venv/ y $(IOT_DATA)))"
	@test -n "$(NATIVE_PROVIDER)" || { echo "native: no hay provider usable. Ver make check-host."; exit 1; }
endef

define foundation_start
	@echo "native: el host es esta máquina, no hay nada que arrancar."
endef

define foundation_stop
	@echo "native: el host es esta máquina, no hay nada que detener. Para apagar las VMs: vagrant halt en p1/."
endef

# NUNCA borra nada: el host es tu ordenador. Las VMs se borran con make p1-down.
define foundation_destroy
	@echo "native: el host es esta máquina y no se destruye. Para borrar las VMs: make p1-down."
endef

define foundation_after_provision
endef

define foundation_tunnel
	@echo "native: los puertos de las VMs ya están en esta máquina, no hace falta túnel."
endef

define foundation_check_host
	@NATIVE_PROVIDER="$(NATIVE_PROVIDER)" REPO="$(CURDIR)" infra/checks/native-host.sh
endef

# Con VirtualBox la box no se construye: la descarga Vagrant la primera vez,
# la que diga el bloque provider "virtualbox" del Vagrantfile.
NATIVE_SKIP_BOX := $(filter virtualbox,$(NATIVE_PROVIDER))
