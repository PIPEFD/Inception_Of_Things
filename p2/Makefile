export VAGRANT_DEFAULT_PROVIDER := libvirt
export LIBVIRT_DEFAULT_URI := qemu:///system

#host 

setup:
		@tools/host.sh setup
check:
		@tools/host.sh check

#codigo

lint:
		@tools/lint.sh
fmt:
		rubocop -x Vagrantfile

#cluster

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

#ayuda

help:
		@cat tools/help.txt

.DEFAULT_GOAL := help

.PHONY: setup check lint fmt up stop status verify down re help
