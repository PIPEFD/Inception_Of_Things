# ─── Cimentación: proxmox (pendiente) ──────────────────────────
# Plan (ADR-016, propuesta): un servidor x86 vacío con Proxmox VE instalado
# por Ansible sobre Debian; Terraform (provider bpg/proxmox) crea dentro una
# VM Ubuntu con cpu=host, detrás de NAT, y el mismo site.yml la aprovisiona.
# Se llega a ella saltando por el nodo (ProxyJump). La consola web 8006 no
# se abre a internet.
#
# Pendiente de construir: falta el servidor y decidir proveedor y red.
# Hasta entonces falla de forma explícita.
# Contrato: ver "Cimentaciones" en el Makefile.

FOUNDATION_DESC := VM en un nodo Proxmox (Ubuntu x86, Terraform) — PENDIENTE
FOUNDATION_TOOLS := terraform
FOUNDATION_TOOLS_HINT := instala terraform

define foundation_pending
	@printf "$(C_RED)La cimentación 'proxmox' aún no está construida.$(C_RESET)\n"; \
	 printf "Falta el servidor y decidir proveedor y red (ADR-016).\n"; \
	 exit 1
endef

HOST_IP =
foundation_up      = $(foundation_pending)
foundation_start   = $(foundation_pending)
foundation_stop    = $(foundation_pending)
foundation_destroy = $(foundation_pending)
foundation_tunnel  = $(foundation_pending)
define foundation_after_provision
endef
