#!/usr/bin/env bash

#revisa el codigo de p2 sin lanzar ninguna Vms

set -euo pipefail


ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT"

# shellcheck source=tools/lib.sh
. tools/lib.sh

# Ruby: el Vagrantfile

RUBY_FILES=(Vagrantfile)
VM_SCRIPTS=(scripts/server.sh)
HOST_SCRIPTS=(tools/down.sh tools/lint.sh tools/verify.sh tools/host.sh)

LIBS=(tools/lib.sh)
YAML_FILES=(confs/00-namespace.yaml confs/app1.yaml confs/app2.yaml confs/app3.yaml confs/ingress.yaml)

SHELL_FILES=("${VM_SCRIPTS[@]}" "${HOST_SCRIPTS[@]}" "${LIBS[@]}")
ALL_FILES=("${RUBY_FILES[@]}" "${SHELL_FILES[@]}" "${YAML_FILES[@]}")

# cuántas comprobaciones han fallado
FAILED=0


# resultado de cada comprobación

pass()
{
    log "OK     $*"
}
fail()
{
    log "FALLO  $*"
    FAILED=$((FAILED + 1))
}

# check descripción orden...: ejecuta la orden; si falla, enseña lo que ha dicho y sigue
check()
{
    local desc=$1
    local out
    shift
    if out=$("$@" 2>&1); then
        pass "$desc"
    else
        fail "$desc"
        echo "$out"
    fi
}

# si la lista nombra un archivo que no existe, la lista está mal: se para antes de revisar
check_listed_exist()
{
    local file
    for file in "${ALL_FILES[@]}"; do
        [ -f "$file" ] || die "${file} está en la lista pero no existe: créalo o quítalo de lint.sh"
    done
}

lint_ruby()
{
    local file
    for file in "${RUBY_FILES[@]}"; do
        check "rubocop      ${file}" rubocop --only Layout,Lint "$file"
    done
    # carga el Vagrantfile como lo haría "vagrant up"
    check "validate     Vagrantfile" vagrant validate
}

lint_shell()
{
    local file
    for file in "${SHELL_FILES[@]}"; do
        check "bash -n      ${file}" bash -n "$file"
        check "shellcheck   ${file}" shellcheck -x "$file"
    done
}

# solo sintaxis y estilo; lo que conoce Kubernetes lo comprueba el API (dry-run)
lint_yaml()
{
    local file
    for file in "${YAML_FILES[@]}"; do
        check "yamllint     ${file}" yamllint "$file"
    done
}

check_exec_bits()
{
    local file
    for file in "${HOST_SCRIPTS[@]}"; do
        if [ -x "$file" ]; then
            pass "ejecutable   ${file}"
        else
            fail "ejecutable   ${file}: prueba con chmod +x ${file}"
        fi
    done
}

# todos los archivos de código de p2, menos .vagrant/ (es de Vagrant, no nuestro)
code_files()
{
    find . -path ./.vagrant -prune -o \( -name '*.sh' -o -name '*.rb' -o -name '*.yaml' -o -name Vagrantfile \) -printf '%P\n' | sort
}

is_listed()
{
    local file
    for file in "${ALL_FILES[@]}"; do
        [ "$file" = "$1" ] && return 0
    done
    return 1
}

# avisa de los archivos que existen pero nadie revisa; no cuenta como fallo
warn_unlisted()
{
    local file
    code_files | while read -r file; do
        is_listed "$file" || log "AVISO  ${file} no está en ninguna lista: añádelo a lint.sh"
    done
}

show_summary()
{
    local dirs
    dirs=$(printf '%s\n' "${ALL_FILES[@]}" | xargs -n1 dirname | sort -u | xargs)
    log "revisados ${#ALL_FILES[@]} archivos en: ${dirs}"
    [ "$FAILED" -eq 0 ] || die "${FAILED} comprobaciones han fallado"
    log "todo correcto"
}

main()
{
    require_cmd rubocop shellcheck vagrant yamllint
    check_listed_exist
    lint_ruby
    lint_shell
    lint_yaml
    check_exec_bits
    warn_unlisted
    show_summary
}

main "$@"
