SHELL := /bin/bash
.DEFAULT_GOAL := help

# Inception-of-Things — punto de entrada único.
#
# El proyecto se construye como un edificio, por capas (docs/decisiones.md):
#   capa 0  cliente        este ordenador: make, ssh, venv con Ansible
#   capa 1  cimentación    la VM host con /dev/kvm   ← cambia según ENV
#   capa 2  estructura     Ansible (site.yml), igual para todas
#   capa 3  plantas        p1, p2, p3, bonus, igual para todas
#
# Uso: make [ENV=<cimentación>] <objetivo>     (make foundations las lista)

ANSIBLE_DIR ?= infra/ansible

# Entorno virtual de Python para Ansible (ver 'make venv'). La versión se fija
# aquí y no se toma del sistema: Ubuntu 22.04 trae 3.10, macOS con Homebrew
# 3.14, y ansible-core 2.20 necesita >= 3.12. uv descarga esta versión exacta
# en cualquier sistema, así el cliente es idéntico en macOS, Ubuntu y WSL.
VENV       ?= .venv
PY_VERSION ?= 3.12
# Con el venv delante en el PATH, todos los ansible-* de las recetas usan
# el del proyecto, no uno global que pueda tener otra versión.
export PATH := $(CURDIR)/$(VENV)/bin:$(PATH)

# ─── Sistema cliente ────────────────────────────────────────────
# Distingue macOS / WSL-Ubuntu / Ubuntu nativo. WSL se detecta aparte de
# Linux porque comparte kernel con Windows (uname -s da "Linux" en ambos)
# pero no tiene entorno gráfico propio: abrir un navegador, por ejemplo,
# necesita delegar en Windows en vez de xdg-open.
UNAME_S := $(shell uname -s)
IS_WSL  := $(shell grep -qi microsoft /proc/version 2>/dev/null && echo 1)

ifeq ($(UNAME_S),Darwin)
  CLIENT_OS := macos
  OPEN_CMD  := open
else ifeq ($(IS_WSL),1)
  CLIENT_OS := wsl
  OPEN_CMD  := cmd.exe /c start
else
  CLIENT_OS := linux
  OPEN_CMD  := xdg-open
endif

# ─── Colores ─────────────────────────────────────────────────────
# Activos por defecto. Se desactivan con NO_COLOR=1 (convención de
# no-color.org), para CI o `make ... > log`.
#
# Nota: NO se puede detectar terminal con `$(shell test -t 1)` aquí — la
# función $(shell ...) de Make siempre captura la salida del comando por
# una tubería para leerla, así que ese test vería siempre una tubería y
# jamás una terminal, sin importar cómo se invoque `make` realmente.
ifdef NO_COLOR
  C_RESET  :=
  C_BOLD   :=
  C_RED    :=
  C_GREEN  :=
  C_YELLOW :=
  C_BLUE   :=
  C_CYAN   :=
else
  C_RESET  := \033[0m
  C_BOLD   := \033[1m
  C_RED    := \033[31m
  C_GREEN  := \033[32m
  C_YELLOW := \033[33m
  C_BLUE   := \033[34m
  C_CYAN   := \033[36m
endif

# Cabecera de sección: $(call log_section,texto). Es su propia línea de
# receta (lleva @ incluido), no se encadena con ; \ como los log_* de abajo.
define log_section
	@printf "\n$(C_BOLD)$(C_BLUE)▶ %s$(C_RESET)\n" "$(1)"
endef

# Indicadores de paso: $(1)=etiqueta $(2)=detalle. Sin @: se usan dentro de
# cadenas "; \" ya prefijadas por un @ en la primera línea de la receta
# (igual que check_version más abajo).
define log_ok
	printf "  $(C_GREEN)[OK]$(C_RESET)     %-18s %s\n" "$(1)" "$(2)"
endef
define log_fail
	printf "  $(C_RED)[FALTA]$(C_RESET)  %-18s %s\n" "$(1)" "$(2)"
endef
define log_warn
	printf "  $(C_YELLOW)[AVISO]$(C_RESET)  %-18s %s\n" "$(1)" "$(2)"
endef

# Spinner para comandos silenciosos y lentos (az vm start/deallocate: 30s-2min
# sin salida). NO usar con terraform/ansible/vagrant: ahí el output en vivo
# es justo lo que hay que ver, taparlo sería el "fallo silencioso" que este
# proyecto evita a propósito (ver CLAUDE.md).
# $(1)=etiqueta mostrada  $(2)=comando a ejecutar. Es su propia línea de
# receta (lleva @ incluido).
define with_spinner
	@log=$$(mktemp); \
	( $(2) ) >"$$log" 2>&1 & \
	pid=$$!; \
	spin='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'; i=0; \
	while kill -0 $$pid 2>/dev/null; do \
	  i=$$(( (i + 1) % $${#spin} )); \
	  printf "\r$(C_CYAN)%s$(C_RESET) %s" "$${spin:$$i:1}" "$(1)"; \
	  sleep 0.1; \
	done; \
	wait $$pid; status=$$?; \
	if [ $$status -eq 0 ]; then \
	  printf "\r$(C_GREEN)✔$(C_RESET) %s\n" "$(1)"; \
	else \
	  printf "\r$(C_RED)✘$(C_RESET) %s (falló, código %s)\n" "$(1)" "$$status"; \
	  cat "$$log"; \
	fi; \
	rm -f "$$log"; \
	exit $$status
endef

# ─── Cimentaciones (capa 1) ────────────────────────────────────
# Cada cimentación es un fichero infra/make/<nombre>.mk. Todas cumplen el
# mismo contrato: entregar "una VM Linux con /dev/kvm, accesible por SSH con
# usuario y clave conocidos" (ADR-017). Lo que hay de la capa 2 hacia arriba
# no sabe ni le importa cuál se está usando.
#
# Variables que define cada .mk:
#   FOUNDATION_DESC        descripción de una línea (make foundations)
#   FOUNDATION_TOOLS       herramientas del cliente que necesita (doctor)
#   FOUNDATION_TOOLS_HINT  cómo instalarlas
#   ADMIN_USER, SSH_KEY    usuario y clave del host (los lee Ansible)
#   HOST_IP                vacío si el host no existe o está apagado
#   HOST_PORT              puerto SSH del host
#   SSH_OPTS, SSH_DEST     ssh $(SSH_OPTS) $(SSH_DEST) abre sesión en el host
#   REMOTE                 ruta del repo dentro del host (solo llegan a ella
#                          HOST_RW_DIRS y HOST_RO_DIRS, ver más abajo)
#   INVENTORY_HOST         línea del host en inventory.ini
#   INVENTORY_GROUPS       grupos extra del host (azure carga el vault)
#   VAULT_ARGS             argumentos de vault para ansible-playbook
# Recetas (define): foundation_up, foundation_start, foundation_stop,
#   foundation_destroy, foundation_after_provision, foundation_tunnel
# Opcionales (tienen valor por defecto, más abajo):
#   SSH                    cómo se ejecuta una orden en el host (native: en local)
#   foundation_provision   cómo se aprovisiona (por defecto: Ansible por SSH)
#   foundation_check_host  cómo se comprueba el host (por defecto: kvm-ok)
#   NATIVE_SKIP_BOX        no vacío: 'make box' no construye nada
#   BOOTSTRAP_EXTRA        objetivos extra de 'make bootstrap'
#
# Por defecto se elige la que corresponde al cliente, para que nadie tenga
# que editar nada: Mac → lima (Apple Silicon no tiene VirtualBox útil);
# Linux y WSL → native (la propia máquina es el host, ADR-019).
FOUNDATIONS := $(sort $(basename $(notdir $(wildcard infra/make/*.mk))))

# Lo ÚNICO del repo que tiene que estar dentro del host, bajo $(REMOTE). Todo
# lo demás (infra/ansible, infra/terraform, docs, .git, .env) se usa desde el
# cliente. Cada cimentación lo lleva al host a su manera (Lima lo monta; una
# remota lo copiaría) y no debe llevar nada más: así .env y .git nunca
# llegan al host.
#   HOST_RW_DIRS  con escritura: vagrant crea .vagrant/ dentro
#   HOST_RO_DIRS  solo lectura
HOST_RW_DIRS := p1 p2 p3 bonus
HOST_RO_DIRS := infra/boxes

ifeq ($(CLIENT_OS),macos)
  DEFAULT_ENV := lima
else
  DEFAULT_ENV := native
endif
ENV ?= $(DEFAULT_ENV)

# 'local' era el nombre de lima antes de que hubiera varias cimentaciones
# locales; se acepta para no romper lo que ya está escrito en docs/.
ifeq ($(ENV),local)
  override ENV := lima
endif

ifeq ($(ENV),)
  $(error Este cliente ($(CLIENT_OS)) no tiene cimentación por defecto. Usa make ENV=<una de: $(FOUNDATIONS)>)
endif
ifeq ($(filter $(ENV),$(FOUNDATIONS)),)
  $(error ENV='$(ENV)' no existe. Cimentaciones: $(FOUNDATIONS))
endif

include infra/make/$(ENV).mk

SSH ?= ssh $(SSH_OPTS) $(SSH_DEST)

# Valores por defecto de los enganches opcionales: lo que hacen las
# cimentaciones con un host remoto. native los sustituye.
ifndef foundation_provision
define foundation_provision
	cd $(ANSIBLE_DIR) && ansible-playbook -i inventory.ini site.yml $(VAULT_ARGS)
endef
endif
ifndef foundation_check_host
# Ruta completa: kvm-ok está en /usr/sbin, que no entra en el PATH de una
# sesión SSH no interactiva de un usuario normal (al menos en Debian).
define foundation_check_host
	$(SSH) '/usr/sbin/kvm-ok'
endef
endif

# Los lee Ansible vía lookup('env', ...) en group_vars/iot_host.yml: una
# sola fuente de verdad, la cimentación activa.
export ADMIN_USER SSH_KEY

.PHONY: help foundations status infra host-ip inventory provision check-host box \
        p1 p1-check p1-topology p1-down p2 p2-check p3 p3-check verify \
        ssh tunnel start stop destroy rebuild require-host

# ─── Ayuda ────────────────────────────────────────────────────
help: ## Muestra esta ayuda
	@printf "$(C_BOLD)Inception-of-Things — comandos disponibles$(C_RESET)\n"
	@printf "Cimentación activa: $(C_BOLD)%s$(C_RESET) — %s\n" "$(ENV)" "$(FOUNDATION_DESC)"
	@awk ' \
	  BEGIN { FS = ":.*?## " } \
	  /^# ─── .* ───/ { \
	    line = $$0; gsub(/^# ─── /, "", line); gsub(/ *─*$$/, "", line); \
	    pending = line; next \
	  } \
	  /^[a-zA-Z0-9_-]+:.*?## / { \
	    if (pending != "") { \
	      printf "\n$(C_BOLD)$(C_BLUE)%s$(C_RESET)\n", pending; pending = "" \
	    } \
	    printf "  $(C_CYAN)%-14s$(C_RESET) %s\n", $$1, $$2 \
	  } \
	' $(MAKEFILE_LIST)

foundations: ## Lista las cimentaciones disponibles y su estado
	@for f in $(FOUNDATIONS); do \
	  desc=$$($(MAKE) --no-print-directory -s ENV=$$f foundation-desc 2>/dev/null); \
	  mark=" "; [ "$$f" = "$(ENV)" ] && mark="*"; \
	  printf " %s $(C_CYAN)%-11s$(C_RESET) %s\n" "$$mark" "$$f" "$$desc"; \
	done

foundation-desc:
	@echo "$(FOUNDATION_DESC)"

# ─── Guardas ───────────────────────────────────────────────────
require-host:
	@test -n "$(HOST_IP)" || { echo "No hay host ($(ENV)). Ejecuta 'make ENV=$(ENV) infra' o 'make ENV=$(ENV) start'."; exit 1; }

# ─── Capa 1: cimentación ───────────────────────────────────────
infra: ## Crea (o arranca) el host de la cimentación activa
	$(call log_section,Cimentación $(ENV): $(FOUNDATION_DESC))
	$(foundation_up)
	@# Make expande toda la receta ANTES de ejecutarla: aquí $(HOST_IP) aún
	@# estaría vacío. Un make recursivo la vuelve a calcular con el host ya creado.
	@$(MAKE) --no-print-directory host-ip

host-ip:
	@echo "Host disponible en $(HOST_IP)"

start: ## Arranca el host (antes de una sesión de trabajo o la defensa)
	$(foundation_start)

stop: ## Detiene el host (libera memoria o deja de cobrar)
	$(foundation_stop)

destroy: ## Destruye el host y todo su contenido (pide confirmación)
	@read -p "Esto borra el host ($(ENV)) y todo su contenido. ¿Seguro? [escribe 'si'] " ok; \
	  [ "$$ok" = "si" ] || { echo "Cancelado."; exit 1; }
	$(call log_section,Destruyendo la cimentación $(ENV))
	$(foundation_destroy)

status: ## Estado del host: encendido, SSH y KVM
	@printf "$(C_BOLD)Cimentación:$(C_RESET) %s — %s\n" "$(ENV)" "$(FOUNDATION_DESC)"
	@if [ -z "$(HOST_IP)" ]; then \
	  $(call log_fail,host,apagado o sin crear: make ENV=$(ENV) infra); exit 1; \
	fi; \
	$(call log_ok,host,$(HOST_IP):$(HOST_PORT)); \
	if $(SSH) -o ConnectTimeout=5 true 2>/dev/null; then \
	  $(call log_ok,ssh,$(ADMIN_USER)); \
	else \
	  $(call log_fail,ssh,no responde); exit 1; \
	fi; \
	if $(SSH) '/usr/sbin/kvm-ok' >/dev/null 2>&1; then \
	  $(call log_ok,kvm,/dev/kvm usable); \
	else \
	  $(call log_warn,kvm,sin KVM o sin aprovisionar: make ENV=$(ENV) provision); \
	fi

# ─── Capa 2: estructura (Ansible) ──────────────────────────────
inventory: require-host ## Genera el inventario de Ansible desde la cimentación activa
	@# Solo lo realmente dinámico (IP, puerto). Usuario/clave/intérprete viven
	@# en group_vars/iot_host.yml, expandidos desde ADMIN_USER/SSH_KEY.
	@{ printf '[iot_host]\n%s\n' "$(INVENTORY_HOST)"; \
	   for g in $(INVENTORY_GROUPS); do printf '\n[%s:children]\niot_host\n' "$$g"; done; \
	 } > $(ANSIBLE_DIR)/inventory.ini
	@printf "$(C_GREEN)Inventario escrito:$(C_RESET) %s (%s, ENV=%s)\n" "$(ANSIBLE_DIR)/inventory.ini" "$(HOST_IP)" "$(ENV)"

provision: require-host inventory ## Instala KVM, Vagrant, Docker y kubectl en el host
	$(call log_section,Aprovisionando el host ($(ENV)))
	$(foundation_provision)
	$(foundation_after_provision)

check-host: require-host ## Verifica que el host puede virtualizar
	$(foundation_check_host)

# ─── Capa 3: el proyecto ───────────────────────────────────────
# Construye la box iot/debian13 dentro del host (ADR-018). Si ya existe no
# hace nada, por eso p1 y p2 pueden depender de ella sin coste.
box: require-host ## Construye la box de Vagrant iot/debian13 en el host
	$(call log_section,Box iot/debian13)
ifneq ($(NATIVE_SKIP_BOX),)
	@echo "Con VirtualBox no se construye: Vagrant descarga la box del bloque provider \"virtualbox\" del Vagrantfile."
else
	$(SSH) 'cd $(REMOTE) && FORCE=$(FORCE) infra/boxes/build-debian13.sh'
endif

p1: require-host box ## Levanta el clúster de dos nodos (K3s server + agent)
	$(call log_section,p1: K3s server + agent)
	$(SSH) 'cd $(REMOTE)/p1 && vagrant up'

# La comprobación corre en el cliente y entra al host por SSH: no hace falta
# montar infra/checks en el host.
p1-check: require-host ## Verifica p1 contra el subject, paso a paso (config, VMs, K3s)
	$(call log_section,p1: verificación)
	@HOST_SSH="$(SSH)" REMOTE="$(REMOTE)" infra/checks/p1.sh

# Mapa de la red de p1 sacado del estado real (host, VMs, Kubernetes), con
# comprobaciones de lo que dibuja. El .md va a docs/ (GitHub dibuja el
# Mermaid); el .html, a infra/out/ (ignorado por git) y se abre solo.
P1_TOPOLOGY_MD   ?= docs/p1-topologia.md
P1_TOPOLOGY_HTML ?= infra/out/p1-topologia.html
p1-topology: require-host ## Dibuja la red real de p1 (interfaces, VXLAN, pods, Services) y la comprueba
	$(call log_section,p1: topología)
	@HOST_SSH="$(SSH)" REMOTE="$(REMOTE)" OUT_MD="$(P1_TOPOLOGY_MD)" \
	  OUT_HTML="$(P1_TOPOLOGY_HTML)" infra/tools/p1-topology.sh; rc=$$?; \
	 $(OPEN_CMD) $(P1_TOPOLOGY_HTML) >/dev/null 2>&1 || true; exit $$rc

# p1 y p2 usan la misma IP (192.168.56.110): no pueden estar arriba a la vez.
p1-down: require-host ## Destruye las VMs de p1
	$(SSH) 'cd $(REMOTE)/p1 && vagrant destroy -f'

p2: require-host box ## Levanta el nodo único con las tres apps y el Ingress
	$(call log_section,p2: tres apps tras el Ingress)
	$(SSH) 'cd $(REMOTE)/p2 && vagrant up'

# Mientras no esté escrita, la verificación FALLA: un check que imprime TODO
# y sale con 0 haría que 'make verify' dijera "Todo verificado" sin mirar p2.
p2-check: require-host ## Verifica el enrutado por cabecera Host (app1, app2, default)
	@# Pendiente: curl -H "Host: app1.com" 192.168.56.110 y comprobar la respuesta
	@printf "$(C_RED)p2-check sin implementar$(C_RESET)\n"; exit 1

p3: require-host ## Crea el clúster k3d con Argo CD y la aplicación en dev
	$(call log_section,p3: K3d + Argo CD)
	$(SSH) 'cd $(REMOTE)/p3 && ./scripts/install.sh && ./scripts/deploy.sh'

p3-check: require-host ## Comprueba los namespaces y la versión desplegada
	@# Pendiente: kubectl get ns, kubectl get pods -n dev, curl a la app
	@printf "$(C_RED)p3-check sin implementar$(C_RESET)\n"; exit 1

verify: check-host p1-check p2-check p3-check ## Ejecuta todas las verificaciones
	$(call log_section,Verificación completa)
	@printf "$(C_GREEN)$(C_BOLD)Todo verificado.$(C_RESET)\n"

# ─── Operación ─────────────────────────────────────────────────
ssh: require-host ## Abre una sesión en el host
	$(SSH)

tunnel: require-host ## Acceso a la interfaz de Argo CD (localhost:8080)
	@( sleep 1 && $(OPEN_CMD) http://localhost:8080 >/dev/null 2>&1 & )
	$(foundation_tunnel)

# Desde cero: borra el host, lo recrea y levanta y comprueba cada parte que
# ya tiene criterio de cierre. 'box' y 'p1' van explícitos porque al borrar
# el host se pierden la box y las VMs (viven dentro de él). Cuando p2 exista
# se añade aquí, detrás de p1-down: p1 y p2 comparten 192.168.56.110.
rebuild: destroy infra provision check-host box p1 p1-check ## Prueba de reproducibilidad completa desde cero
	$(call log_section,Reconstrucción completa)
	@printf "$(C_GREEN)$(C_BOLD)Reconstrucción terminada.$(C_RESET)\n"

# ─── Capa 0: puesta a punto del cliente ────────────────────────
# Herramientas sin versión mínima exigida: basta con que existan.
PLAIN_TOOLS := git ssh make

# Versión mínima de Ansible: fallos por una versión vieja son un fallo
# silencioso típico (funciona en tu máquina, falla en la del compañero).
ANS_MIN := 2.15.0

.PHONY: doctor doctor-client doctor-foundation bootstrap venv

# --allow-existing: rehacer el venv sin borrarlo (idempotente). Las
# colecciones van a infra/ansible/collections por el collections_path de
# ansible.cfg, por eso se instalan desde dentro de ANSIBLE_DIR.
venv: ## Crea .venv con Python y Ansible fijados (igual en macOS, Ubuntu y WSL)
	$(call log_section,Entorno virtual de Python $(PY_VERSION))
	@command -v uv >/dev/null 2>&1 || { \
	  printf "$(C_RED)Falta uv.$(C_RESET) macOS: brew install uv | Ubuntu/WSL: curl -LsSf https://astral.sh/uv/install.sh | sh\n"; \
	  exit 1; }
	uv venv --python $(PY_VERSION) --allow-existing $(VENV)
	uv pip install --python $(VENV)/bin/python -r infra/requirements.txt
	cd $(ANSIBLE_DIR) && ansible-galaxy collection install -r requirements.yml -p ./collections

# $(1)=nombre mostrado  $(2)=versión mínima  $(3)=comando que imprime la versión instalada
define check_version
	ver=$$($(3) 2>/dev/null || echo "0.0.0"); \
	if [ -z "$$ver" ]; then ver="0.0.0"; fi; \
	if printf '%s\n%s\n' "$(2)" "$$ver" | sort -V | head -1 | grep -qx "$(2)"; then \
	  $(call log_ok,$(1),$$ver); \
	else \
	  printf "  $(C_RED)[FALLA]$(C_RESET)  %-18s %s (mínimo $(2))\n" "$(1)" "$$ver"; fail=1; \
	fi
endef

# Dos mitades independientes: lo que necesita cualquier cliente y lo que
# necesita la cimentación activa. Se ejecutan las dos aunque falle la
# primera, para ver todo lo que falta de una vez.
doctor: ## Verifica el cliente y las herramientas de la cimentación activa
	@fail=0; \
	$(MAKE) --no-print-directory doctor-client || fail=1; \
	$(MAKE) --no-print-directory doctor-foundation || fail=1; \
	if [ $$fail -eq 0 ]; then printf "$(C_GREEN)$(C_BOLD)Cliente listo.$(C_RESET)\n"; \
	else printf "$(C_RED)$(C_BOLD)Faltan requisitos (ver arriba).$(C_RESET)\n"; exit 1; fi

doctor-client:
	@fail=0; \
	printf "$(C_BOLD)Sistema cliente:$(C_RESET) %s\n" "$(CLIENT_OS)"; \
	printf "$(C_BOLD)Herramientas:$(C_RESET)\n"; \
	for t in $(PLAIN_TOOLS); do \
	  if command -v $$t >/dev/null 2>&1; then \
	    if [ "$$t" = "ssh" ]; then vflag="-V"; else vflag="--version"; fi; \
	    $(call log_ok,$$t,$$($$t $$vflag 2>&1 | head -1 | cut -c1-40)); \
	  else \
	    $(call log_fail,$$t,); fail=1; \
	  fi; \
	done; \
	if [ -x "$(VENV)/bin/ansible-playbook" ]; then \
	  $(call check_version,ansible-playbook,$(ANS_MIN),$(VENV)/bin/ansible-playbook --version < /dev/null 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1); \
	else \
	  $(call log_fail,ansible-playbook,no está en $(VENV): ejecuta 'make venv'); fail=1; \
	fi; \
	exit $$fail

doctor-foundation:
	@fail=0; \
	printf "$(C_BOLD)Cimentación %s:$(C_RESET) %s\n" "$(ENV)" "$(FOUNDATION_DESC)"; \
	for t in $(FOUNDATION_TOOLS); do \
	  if command -v $$t >/dev/null 2>&1; then \
	    $(call log_ok,$$t,$$($$t --version 2>&1 | head -1 | cut -c1-40)); \
	  else \
	    $(call log_fail,$$t,$(FOUNDATION_TOOLS_HINT)); fail=1; \
	  fi; \
	done; \
	exit $$fail

bootstrap: venv $(BOOTSTRAP_EXTRA) doctor ## Deja el cliente listo desde cero
	$(call log_section,Cliente listo)
