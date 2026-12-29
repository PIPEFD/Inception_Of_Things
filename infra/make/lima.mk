# ─── Cimentación: lima ─────────────────────────────────────────
# VM Debian 13 arm64 creada con Lima en un Mac con Apple Silicon (M3 o
# posterior, macOS 15+). Definida en infra/local/lima.yaml. ADR-017.
# Contrato: ver "Cimentaciones" en el Makefile.

FOUNDATION_DESC := VM de Lima en este Mac (Debian 13 arm64)
FOUNDATION_TOOLS := limactl
FOUNDATION_TOOLS_HINT := brew install lima

LIMA_NAME   ?= iot-local
LIMA_MEMORY ?= 8
LIMA_DIR    := $(HOME)/.lima/$(LIMA_NAME)

# Lima crea en la VM un usuario con tu mismo nombre y su propia clave SSH.
ADMIN_USER := $(USER)
SSH_KEY    := $(HOME)/.lima/_config/user

# Lima reenvía el SSH de la VM a un puerto de localhost que elige al
# arrancar: se lee de limactl, nunca se escribe a mano. Vacío si la VM no
# está encendida, y entonces require-host corta con un mensaje claro.
HOST_IP   = $(shell limactl list --format '{{if eq .Status "Running"}}127.0.0.1{{end}}' $(LIMA_NAME) 2>/dev/null)
HOST_PORT = $(shell limactl list --format '{{.SSHLocalPort}}' $(LIMA_NAME) 2>/dev/null)
SSH_OPTS  = -F $(LIMA_DIR)/ssh.config
SSH_DEST  = lima-$(LIMA_NAME)

# El repo está montado en la VM en la misma ruta que aquí (ver foundation_up).
REMOTE = $(CURDIR)

# La clave de host la comprueba Ansible contra el known_hosts que Lima
# regenera para esta VM (con el alias lima-<nombre>, no 127.0.0.1:<puerto>).
# Así no se acumulan entradas de [127.0.0.1]:<puerto> en ~/.ssh/known_hosts y
# un puerto reutilizado por otra VM no se confunde con este host.
INVENTORY_HOST   = $(HOST_IP) ansible_port=$(HOST_PORT) ansible_ssh_common_args='-o HostKeyAlias=lima-$(LIMA_NAME) -o UserKnownHostsFile=$(LIMA_DIR)/ssh.known_hosts'
INVENTORY_GROUPS =
VAULT_ARGS       =

# Se monta cada carpeta de HOST_RW_DIRS/HOST_RO_DIRS en la misma ruta que en
# el Mac (Lima usa location como mountPoint si no se indica otro). Así lo que
# editas aquí se ve al instante dentro, REMOTE sigue siendo $(CURDIR), y la
# VM no ve ni .env ni .git ni el resto del repo.
#   [{"location":".../p1","writable":true},...,{"location":".../infra/boxes","writable":false}]
ifneq ($(words $(CURDIR)),1)
  $(error lima: la ruta del repo tiene espacios ($(CURDIR)); los montajes se construyen separando por espacios. Muévelo a una ruta sin espacios)
endif
comma := ,
empty :=
space := $(empty) $(empty)
LIMA_MOUNTS = [$(subst $(space),$(comma),$(strip \
  $(foreach d,$(HOST_RW_DIRS),{"location":"$(CURDIR)/$(d)","writable":true}) \
  $(foreach d,$(HOST_RO_DIRS),{"location":"$(CURDIR)/$(d)","writable":false})))]

# Si la VM ya existe solo se arranca: los montajes y la memoria se fijan al
# crearla. Para cambiarlos: make destroy infra.
define foundation_up
	@if limactl list -q 2>/dev/null | grep -qx '$(LIMA_NAME)'; then \
	  limactl start --tty=false $(LIMA_NAME); \
	else \
	  limactl start --name=$(LIMA_NAME) --tty=false --memory=$(LIMA_MEMORY) \
	    --set '.mounts=$(LIMA_MOUNTS)' \
	    infra/local/lima.yaml; \
	fi
endef

define foundation_start
	limactl start --tty=false $(LIMA_NAME)
endef

define foundation_stop
	limactl stop $(LIMA_NAME)
endef

define foundation_destroy
	limactl delete --force $(LIMA_NAME)
endef

# Lima reutiliza una conexión SSH maestra (ControlPersist) abierta al
# arrancar, ANTES de que Ansible añadiera el usuario a docker/kvm/libvirt.
# Cerrarla obliga a la siguiente a abrir sesión con los grupos nuevos; si
# no, 'docker ps' da "permission denied" aunque el rol esté bien.
define foundation_after_provision
	@ssh $(SSH_OPTS) -O exit $(SSH_DEST) 2>/dev/null || true
endef

# Lima ya reenvía a localhost del Mac los puertos que abre la VM.
define foundation_tunnel
	@echo "lima: la VM ya reenvía localhost:8080 al Mac, no hace falta túnel."
endef
