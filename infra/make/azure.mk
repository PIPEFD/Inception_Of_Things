# ─── Cimentación: azure (retirada) ─────────────────────────────
# Instancia Ubuntu x86 en Azure creada con Terraform (ADR-001, ADR-003).
# Retirada como cimentación por defecto el 2026-12-06: la suscripción
# responde 403 (ver docs/diario.md). Se conserva solo con ENV=azure
# explícito, hasta decidir si se borra infra/terraform.
# Contrato: ver "Cimentaciones" en el Makefile.

FOUNDATION_DESC := Instancia de Azure (Ubuntu x86, Terraform) — RETIRADA
FOUNDATION_TOOLS := terraform az
FOUNDATION_TOOLS_HINT := instala terraform y azure-cli

RG       ?= rg-iot-42
LOCATION ?= swedencentral
VM_NAME  ?= vm-iot-host
TF_DIR   ?= infra/terraform

# Debe coincidir con admin_username en infra/terraform/variables.tf.
ADMIN_USER ?= azureuser
SSH_KEY    ?= $(HOME)/.ssh/iot42_rsa

# .env (gitignored): credenciales del Service Principal, así terraform no
# depende de 'az login' interactivo. Opcional.
-include .env
export ARM_CLIENT_ID ARM_CLIENT_SECRET ARM_TENANT_ID ARM_SUBSCRIPTION_ID

# IP del host: de la salida de Terraform, nunca escrita a mano.
HOST_IP   = $(shell cd $(TF_DIR) && terraform output -raw public_ip 2>/dev/null)
HOST_PORT = 22
SSH_OPTS  = -i $(SSH_KEY) -o StrictHostKeyChecking=accept-new
SSH_DEST  = $(ADMIN_USER)@$(HOST_IP)
REMOTE    = /home/$(ADMIN_USER)/iot

# El host entra en el grupo 'azure', el único que carga el vault
# (group_vars/azure/vault.yml).
INVENTORY_HOST   = $(HOST_IP)
INVENTORY_GROUPS = azure
VAULT_ARGS       = --vault-password-file $(VAULT_PASS_FILE)

define foundation_up
	cd $(TF_DIR) && terraform init -input=false && terraform apply -auto-approve
endef

define foundation_start
	$(call with_spinner,Arrancando $(VM_NAME)...,az vm start -g $(RG) -n $(VM_NAME))
endef

# deallocate (no stop): libera el cómputo y deja de cobrarse.
define foundation_stop
	$(call with_spinner,Deteniendo $(VM_NAME)...,az vm deallocate -g $(RG) -n $(VM_NAME))
endef

define foundation_destroy
	cd $(TF_DIR) && terraform destroy -auto-approve
endef

define foundation_after_provision
endef

define foundation_tunnel
	ssh $(SSH_OPTS) -L 8080:localhost:8080 -N $(SSH_DEST)
endef

BOOTSTRAP_EXTRA := ssh-key login

VAULT_PASS_FILE ?= $(HOME)/.iot42_vault_pass

.PHONY: infra-plan ssh-key login vault-pass vault-edit vault-view

vault-pass: ## [azure] Genera la contraseña del vault si no existe (fuera del repo)
	@if [ -f "$(VAULT_PASS_FILE)" ]; then \
	  printf "$(C_YELLOW)Ya existe:$(C_RESET) %s\n" "$(VAULT_PASS_FILE)"; \
	else \
	  openssl rand -base64 32 > "$(VAULT_PASS_FILE)"; \
	  chmod 600 "$(VAULT_PASS_FILE)"; \
	  printf "$(C_GREEN)Contraseña del vault creada.$(C_RESET) NUNCA se versiona.\n"; \
	fi

vault-edit: vault-pass ## [azure] Edita group_vars/azure/vault.yml cifrado
	cd $(ANSIBLE_DIR) && EDITOR=$${EDITOR:-vi} ansible-vault edit group_vars/azure/vault.yml --vault-password-file $(VAULT_PASS_FILE)

vault-view: vault-pass ## [azure] Muestra el vault descifrado (solo en tu terminal)
	cd $(ANSIBLE_DIR) && ansible-vault view group_vars/azure/vault.yml --vault-password-file $(VAULT_PASS_FILE)

infra-plan: ## [azure] Muestra el plan de Terraform sin aplicarlo
	cd $(TF_DIR) && terraform init -input=false && terraform plan

# RSA y no ed25519: el provider azurerm valida en el cliente que la clave de
# admin_ssh_key sea RSA y rechaza ed25519, aunque Azure lo acepta por API.
ssh-key: ## [azure] Genera la clave SSH del proyecto si no existe
	@if [ -f "$(SSH_KEY)" ]; then \
	  printf "$(C_YELLOW)Ya existe:$(C_RESET) %s\n" "$(SSH_KEY)"; \
	else \
	  mkdir -p $$(dirname $(SSH_KEY)); \
	  ssh-keygen -t rsa -b 4096 -f $(SSH_KEY) -C "iot-42" -N ""; \
	  chmod 600 $(SSH_KEY); \
	  printf "$(C_GREEN)Clave creada.$(C_RESET) La pública se pasa a Terraform, la privada NUNCA se versiona.\n"; \
	fi

login: ## [azure] Inicia sesión en Azure y muestra la suscripción activa
	@az account show >/dev/null 2>&1 || az login
	@az account show --query "{suscripcion:name, id:id}" -o table
