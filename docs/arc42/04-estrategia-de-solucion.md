# 4. Estrategia de solución

Seis ideas ordenan nuestro diseño.

## Una sola base

Todo lo que se evalúa se ejecuta dentro de una máquina Ubuntu x86 capaz de crear máquinas virtuales en su interior. Esa máquina es el suelo del proyecto. Da igual si está en el campus o en nuestro ordenador: de ella hacia dentro todo es igual, así que defendemos un solo proyecto.

## La máquina base la crea quien usa el proyecto

El proyecto empieza dentro de esa máquina. Crearla queda fuera, porque cada ordenador tiene un programa de máquinas virtuales distinto ([decisión 5](09-decisiones.md#adr-005-local-significa-estar-dentro-de-una-máquina-ubuntu-x86)). Al principio teníamos además una versión que la creaba en Azure con Terraform. La retiramos en diciembre de 2026 ([decisión 16](09-decisiones.md#adr-016-retiramos-azure-y-queda-solo-la-versión-local)).

## Un único punto de entrada

Quien llega al repositorio usa `make`. No necesita conocer Ansible ni Vagrant para desplegar, aunque sí para explicar lo que ocurre.

## Comprobar antes de actuar, y arreglar lo que falte

Antes de desplegar, el proyecto mira si la máquina cumple los requisitos. Si falta algo, lo dice y lo instala. La lista de requisitos vive en un solo sitio, los roles de Ansible.

## Versiones fijadas

Instalamos cada herramienta en una versión concreta, anotada en un único sitio. Antes de entregar las actualizamos a la última disponible y volvemos a probar todo. Así cumplimos lo que pide el subject el día de la defensa y dejamos algo reconstruible después.

## No depender de lo que tiene fecha de caducidad

Lo que depende de un servicio con fecha de cierre conocida lo sustituimos por una fuente que mantenga la propia distribución o que controlemos nosotros. El primer caso es el box de Vagrant: su registro público cierra el 31 de diciembre de 2026 y la versión 4.1 del subject ya exige indicar otra procedencia. La cuenta de Azure fue el segundo, y caducó antes de la entrega.

## Cómo responde cada idea a las metas

| Meta | Ideas que la sostienen |
|---|---|
| Se puede defender | Una sola base, un único punto de entrada |
| Se puede reconstruir | Comprobar y arreglar, versiones fijadas |
| Dura | Una sola base sin servicios de pago, versiones fijadas, nada con fecha de caducidad |
| Lo ejecuta otra persona | Un único punto de entrada, comprobar y arreglar |
| No expone nada | Desplegar no necesita que nadie nos pase un secreto |
