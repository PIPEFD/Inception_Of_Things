# 11. Riesgos y deuda técnica

Estado a 4 de diciembre de 2026. Cada dato externo lleva el enlace de donde se tomó.

## Riesgos

| N.º | Riesgo | Probabilidad | Efecto | Qué se hace |
|---|---|---|---|---|
| R1 | El registro público de boxes de Vagrant cierra el 31 de diciembre de 2026 | Segura | p1 y p2 pueden dejar de reconstruirse | El box no saldrá de ese registro ([decisión 7](09-decisiones.md#adr-007-de-dónde-sale-el-box)) |
| R2 | Vagrant deja de recibir correcciones a finales de 2026 | Segura | Con el tiempo dejará de funcionar en sistemas nuevos | Versiones fijadas. Constancia de la fecha en el [README](README.md#estado-y-vigencia) |
| R3 | El plugin de Vagrant para libvirt no publica versión desde 2023 | Media | Puede fallar al instalarse en un sistema reciente | Probar pronto en la máquina base |
| R4 | Vagrant con libvirt dentro de WSL2 no tiene casos publicados | Media | No podríamos trabajar desde Windows. Quedarían el campus y un Linux propio | Primera prueba del plan |
| R5 | K3s no arranca de forma estable con 1024 MB | Media | Hay que subir la memoria por encima de lo que recomienda el subject | Medirlo y anotarlo ([decisión 8](09-decisiones.md#adr-008-memoria-de-las-máquinas-de-p1)) |
| R6 | El programa de máquinas virtuales del campus no permite virtualización anidada | Desconocida | No podemos hacer la defensa | Comprobarlo cuanto antes en un ordenador del campus. Desde la [decisión 16](09-decisiones.md#adr-016-retiramos-azure-y-queda-solo-la-versión-local) no hay alternativa en la nube |
| R7 | La imagen `wil42/playground` desaparece de Docker Hub | Baja | p3 no arranca | Aplicación propia si sobra tiempo ([decisión 10](09-decisiones.md#adr-010-aplicación-de-p3)) |
| R8 | El bonus no cabe en la memoria disponible | Alta en 11 GB, media en 16 GB | El bonus no se puede enseñar | Probarlo en el ordenador de 16 GB. Averiguar cuánta memoria tienen los ordenadores del campus |
| R9 | Los tutoriales de GitLab para este proyecto anteriores a mayo de 2026 ya no funcionan tal cual | Alta | El bonus lleva más tiempo del previsto | Límite de días para el bonus. Seguir la documentación oficial |
| R10 | El crédito o los límites de la cuenta de Azure de estudiante no alcanzan | Ocurrió el 4 de diciembre de 2026: la suscripción caducó | Ya no podemos crear la instancia | Retiramos Azure y seguimos con la versión `local`, que era la reserva prevista ([decisión 16](09-decisiones.md#adr-016-retiramos-azure-y-queda-solo-la-versión-local)) |
| R11 | La hoja de evaluación de la versión 4.1 del subject no es pública | Segura | Puede haber comprobaciones que no se han previsto | Ceñirse al texto del subject. Las hojas antiguas solo orientan |
| R12 | Poco tiempo para p1, p2, p3 y el bonus | Alta | Algo queda sin probar | Orden fijo: primero las tres partes obligatorias, al final el bonus |
| R13 | El subject vuelve a cambiar antes de la entrega, como pasó con la 4.1 | Baja | Algún requisito nuevo nos pilla sin tiempo | Volver a comparar el subject la semana de la entrega |
| R14 | Uno de nosotros trabaja con un Mac de procesador Apple, que no ejecuta máquinas x86 a velocidad normal | Segura | Sin Azure, no puede probar p1 y p2 en su ordenador. Se complica que cada parte la verifique quien no la escribió | Pendiente de decidir dónde trabaja |

Desde que retiramos Azure, R6 es el riesgo más serio: si el campus no permite virtualización anidada, no tenemos dónde enseñar p1 y p2.

Fuentes:

- R1: [HCP Vagrant end of life](https://developer.hashicorp.com/hcp/docs/vagrant/hcp-vagrant-eol) y [fechas del cierre](https://www.hashicorp.com/en/blog/hcp-vagrant-deprecation-important-dates-and-migration-guidance).
- R2: [anuncio del 12 de noviembre de 2026](https://discuss.hashicorp.com/t/vagrant-is-moving-to-an-open-source-model/78189).
- R3: [vagrant-libvirt en RubyGems](https://rubygems.org/gems/vagrant-libvirt).
- R5: [requisitos de K3s](https://docs.k3s.io/installation/requirements).
- R7: [etiquetas de wil42/playground](https://hub.docker.com/r/wil42/playground/tags).
- R8: [requisitos del chart de GitLab en un clúster pequeño](https://docs.gitlab.com/charts/development/minikube/).
- R9: [cambios del chart 10.0 de GitLab](https://docs.gitlab.com/charts/releases/10_0/).
- R10: [renovación de Azure for Students](https://learn.microsoft.com/azure/education-hub/faq).

## Deuda técnica

Cosas que hoy están hechas de una forma que tendremos que cambiar.

| N.º | Qué | Dónde | Por qué importa |
|---|---|---|---|
| D1 | El rol que instala Vagrant tiene escrito a mano el nombre de Ubuntu 22.04 | `infra/ansible/roles/vagrant` | En una máquina base con Ubuntu 24.04 o posterior instala desde el sitio equivocado |
| D2 | Ansible sigue cargando el vault con las credenciales de Azure, que ya no se usan | `infra/ansible/group_vars/all` | Nadie puede preparar la máquina sin la contraseña de un secreto que ya no sirve |
| D3 | El Makefile da por hecho que todo se ejecuta por SSH en una máquina remota | `Makefile` | Sin Azure es la única forma de desplegar, y el Makefile todavía no la tiene |
| D4 | Terraform, el usuario `azureuser` y los pasos remotos del Makefile siguen en el repositorio | `infra/terraform`, `infra/ansible/group_vars/iot_host.yml`, `Makefile` | Ansible usa `azureuser` si nadie le dice otro usuario. Quien lea el repositorio puede pensar que Azure sigue en el proyecto |
| D5 | Las comprobaciones de p1, p2 y p3 del Makefile están vacías | `Makefile` | `make verify` anuncia "Todo verificado" cuando solo ha comprobado que la máquina puede crear máquinas virtuales |
| D6 | No hay ningún sitio único con las versiones de las herramientas | Varios | Contradice la [decisión 9](09-decisiones.md#adr-009-versiones-fijadas-en-un-solo-sitio) |
| D7 | Las decisiones 1 a 3 siguen en un documento aparte | `docs/decisiones.md` | Dos sitios donde buscar decisiones |
| D8 | El Vagrantfile de `bonus/` es un marcador vacío, creado cuando el ejemplo del subject 4.0 lo incluía. Las instrucciones del repositorio también cuentan el bonus entre las partes con máquinas virtuales | `bonus/Vagrantfile`, `CLAUDE.md` | El ejemplo de la versión 4.1 ya no lo incluye. Cuando lleguemos al bonus decidimos si se queda o se borra |
| D9 | Los documentos anteriores a este siguen describiendo el proyecto con Azure | `CLAUDE.md`, `docs/arquitectura.md`, `docs/decisiones.md`, `docs/seguridad.md`, `docs/cli-cheatsheet.md` | Contradicen la [decisión 16](09-decisiones.md#adr-016-retiramos-azure-y-queda-solo-la-versión-local) |

D3 es la más urgente: hasta que el Makefile funcione dentro de la propia máquina, no hay forma de desplegar con un solo comando. D5 es la más seria de cara a la defensa, porque un comando que anuncia éxito sin haber comprobado las tres partes es el tipo de fallo silencioso que el proyecto quiere evitar.
