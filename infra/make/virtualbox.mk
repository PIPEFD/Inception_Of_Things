# ─── Cimentación: virtualbox (pendiente) ───────────────────────
# Plan: en un Ubuntu x86 (22.04 del campus o propio), VirtualBox crea una VM
# Ubuntu con virtualización anidada (--nested-hw-virt on) y el mismo
# site.yml la aprovisiona. VirtualBox SOLO sirve como cimentación en x86: en
# Apple Silicon no ofrece virtualización anidada (ADR-017).
#
# Pendiente de construir: no se puede probar en un Mac arm64. Hasta que
# exista y se haya verificado con destroy + infra + provision + check-host,
# cualquier objetivo que la necesite falla de forma explícita en vez de
# hacer algo a medias.
# Contrato: ver "Cimentaciones" en el Makefile.

FOUNDATION_DESC := VM de VirtualBox en Ubuntu x86 — PENDIENTE
FOUNDATION_TOOLS := VBoxManage vagrant
FOUNDATION_TOOLS_HINT := sudo apt install virtualbox (y Vagrant de HashiCorp)

define foundation_pending
	@printf "$(C_RED)La cimentación 'virtualbox' aún no está construida.$(C_RESET)\n"; \
	 printf "Necesita un Ubuntu x86 para probarla. Ver infra/make/virtualbox.mk.\n"; \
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
