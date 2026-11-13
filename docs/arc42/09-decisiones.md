# 9. Decisiones

Las decisiones 1 a 3 son anteriores a este documento y siguen en [decisiones.md](../decisiones.md). Las decisiones 4 a 15 las planteamos el 13 de noviembre de 2026. Las ha aceptado uno de nosotros y falta que el otro las revise.

| N.º | Decisión | Estado |
|---|---|---|
| 1 | [La máquina base está en Azure en lugar de usar VirtualBox en local](../decisiones.md) | Aceptada |
| 2 | [Ansible instala KVM antes que Vagrant](../decisiones.md) | Aceptada |
| 3 | [La instancia de Azure es de una familia con virtualización anidada](../decisiones.md) | Aceptada |
| 4 | [Dos versiones: azure y local](#adr-004-dos-versiones-azure-y-local) | Aceptada |
| 5 | [Local significa estar dentro de una máquina Ubuntu x86](#adr-005-local-significa-estar-dentro-de-una-máquina-ubuntu-x86) | Aceptada |
| 6 | [Un solo proveedor de Vagrant: libvirt](#adr-006-un-solo-proveedor-de-vagrant-libvirt) | Propuesta |
| 7 | [De dónde sale el box](#adr-007-de-dónde-sale-el-box) | En revisión |
| 8 | [Memoria de las máquinas de p1](#adr-008-memoria-de-las-máquinas-de-p1) | Aceptada |
| 9 | [Versiones fijadas en un solo sitio](#adr-009-versiones-fijadas-en-un-solo-sitio) | Aceptada |
| 10 | [Aplicación de p3](#adr-010-aplicación-de-p3) | Aceptada |
| 11 | [Bonus con GitLab propio](#adr-011-bonus-con-gitlab-propio) | Aceptada, con el método por decidir |
| 12 | [La comprobación previa también arregla](#adr-012-la-comprobación-previa-también-arregla) | Aceptada |
| 13 | [Los secretos de Azure no intervienen en la versión local](#adr-013-los-secretos-de-azure-no-intervienen-en-la-versión-local) | Aceptada |
| 14 | [Diagramas con LikeC4](#adr-014-diagramas-con-likec4) | Aceptada |
| 15 | [La documentación de arquitectura sigue arc42](#adr-015-la-documentación-de-arquitectura-sigue-arc42) | Aceptada |

## ADR-004: Dos versiones, azure y local

Contexto. El proyecto nació con una sola forma de desplegarse: una instancia de Azure. Esa instancia depende de una cuenta de estudiante con crédito limitado. El mismo trabajo se presenta al RNCP, cuyo jurado puede revisarlo meses después de la defensa en 42, cuando la cuenta ya no exista.

Opciones consideradas:

| Opción | A favor | En contra |
|---|---|---|
| Solo `azure` | Ya está construida. Un solo camino que probar | El proyecto deja de funcionar cuando se acaba la cuenta |
| Solo `local` | Sin coste ni dependencia externa | No le sirve al que de los dos usa un Mac con procesador Apple |
| Las dos | Cubre la defensa y la revisión posterior | Dos caminos que mantener y probar |

Decisión. Mantenemos las dos. `azure` es la versión de la defensa en 42. `local` es la que debe seguir funcionando después.

Consecuencias. Aplicamos la regla de destruir y reconstruir a las dos. La versión `local` no puede depender de nada de Azure, tampoco de sus credenciales.

## ADR-005: Local significa estar dentro de una máquina Ubuntu x86

Contexto. "Local" puede significar muchas cosas según el ordenador. En el campus los equipos son Ubuntu sin permisos de administrador y la corrección exige una máquina virtual. Uno de nosotros usa Windows con WSL2.

Opciones consideradas:

| Opción | A favor | En contra |
|---|---|---|
| El proyecto crea también la máquina virtual local | Todo automático | Cada ordenador tiene un programa de máquinas virtuales distinto. Habría que mantener un camino por programa |
| El proyecto empieza dentro de una máquina Ubuntu x86 que ya existe | Un solo camino. Lo que se ejecuta es igual que en `azure` | Crear esa máquina queda en manos de quien use el proyecto |

Decisión. La segunda. La versión `local` da por hecho que se está dentro de una máquina Ubuntu x86 con virtualización anidada. A partir de ahí comprueba, arregla y despliega. La versión `azure` es lo mismo más un paso previo: crear la instancia y entrar en ella.

Consecuencias. Defendemos las dos versiones igual porque son iguales de la máquina hacia dentro. Tenemos que documentar cómo crear la máquina en los casos habituales (campus, WSL2) y comprobar que el programa de máquinas virtuales del campus permite virtualización anidada.

## ADR-006: Un solo proveedor de Vagrant, libvirt

Contexto. Vagrant no ejecuta máquinas virtuales por sí mismo: se lo encarga a otro programa, al que llama proveedor. El ejemplo del subject usa VirtualBox. Nosotros usamos libvirt, que es el proveedor natural en Linux cuando se trabaja con KVM. Parte de un Vagrantfile es común a todos los proveedores y parte es específica de cada uno, de modo que el ejemplo del subject no se puede copiar tal cual.

Opciones consideradas:

| Opción | A favor | En contra |
|---|---|---|
| Solo libvirt | Un solo camino. Dentro de la máquina Ubuntu controlamos qué se instala | El Vagrantfile no se parece al ejemplo del subject. Hay que saber explicar por qué |
| libvirt y VirtualBox en el mismo Vagrantfile | Funcionaría también en un ordenador que solo tenga VirtualBox | El doble de pruebas. Con tres semanas, el segundo camino quedaría sin probar |

Decisión propuesta. Solo libvirt. La versión 4.1 del subject nos lo pone más fácil: pide la dirección de cada máquina en una tarjeta de red dedicada, y con libvirt la tarjeta principal la ocupa una red de gestión propia. El subject lo permite de forma expresa: "You can use any tools you want to set up your host virtual machine as well as the provider used in Vagrant".

Estado. Propuesta. La aceptaremos cuando los dos entendamos la diferencia entre proveedores lo bastante para defenderla.

## ADR-007: De dónde sale el box

Contexto. Un box es la imagen de sistema operativo a partir de la cual Vagrant crea cada máquina. Hasta ahora se descargaba de un registro público de HashiCorp, que dejó de admitir boxes nuevos el 1 de octubre de 2026 y cesa su actividad el 31 de diciembre de 2026.

Nuestra primera decisión, con la versión 4.0 del subject, fue guardar una copia propia de un box de ese registro. La versión 4.1 lo regula: el Vagrantfile tiene que indicar la procedencia del box con `config.vm.box_url`, y solo admite dos orígenes. Uno es una imagen publicada por la propia distribución. El otro es un box construido por nosotros, por ejemplo con Packer. Una copia de un box hecho por terceros no encaja en ninguno de los dos.

Opciones consideradas:

| Opción | A favor | En contra |
|---|---|---|
| Box publicado por la distribución en sus propios servidores | Poco trabajo. Lo mantiene la distribución | Limita qué distribución podemos usar |
| Box construido por nosotros a partir de la imagen oficial de una distribución | Vale para cualquier distribución. Aprendemos qué lleva un box por dentro. No depende de nadie | Más trabajo, y hay que saber explicarlo |
| Copia en nuestro repositorio de un box de terceros | Era lo decidido | Ya no cumple el subject 4.1 |

Lo que sabemos de la primera opción, comprobado el 13 de noviembre de 2026 en los servidores de cada distribución:

| Distribución | Publica un box para libvirt en sus propios servidores |
|---|---|
| Rocky Linux | Sí. Hay un box de Rocky Linux 10.2 para libvirt en [dl.rockylinux.org](https://dl.rockylinux.org/pub/rocky/10/images/x86_64/). No lo hemos probado todavía |
| AlmaLinux | No. Sus boxes oficiales están solo en el registro de HashiCorp |
| Debian | No. Publica imágenes para la nube, pero ningún box |
| Ubuntu | No. Canonical dejó de publicar boxes a partir de Ubuntu 24.04 |

Decisión. Pendiente. La tercera opción queda descartada.

Estado. En revisión desde el 13 de noviembre de 2026, por el cambio del subject.

Consecuencias. Elegir la primera opción significa que las máquinas de p1 y p2 serían Rocky Linux y no Ubuntu. La máquina base sobre la que corre todo seguiría siendo Ubuntu. En cualquiera de los dos casos fijamos la versión del box y comprobamos antes de entregar que es la última estable.

## ADR-008: Memoria de las máquinas de p1

Contexto. El subject recomienda 1 CPU y 512 MB de memoria, o 1024 MB. La documentación actual de K3s pide 2 GB para una máquina en modo server.

Opciones consideradas:

| Opción | A favor | En contra |
|---|---|---|
| 512 MB | Lo más ajustado al subject | Riesgo alto de que K3s no arranque |
| 1024 MB | Dentro de lo que admite el subject | Por debajo de lo que pide K3s. Hay que medirlo |
| 2048 MB | Lo que pide K3s | Fuera de lo que recomienda el subject. Hay que justificarlo |

Decisión. Empezamos con 1024 MB y una versión fijada de K3s. Tienen que cumplirse las dos cosas: respetar el subject y que el clúster no se caiga. Si con 1024 MB no arranca de forma estable, subimos lo mínimo necesario y explicamos en la defensa que el motivo son los recursos.

Consecuencias. Anotamos el resultado de la prueba en el diario, con las cifras medidas.

## ADR-009: Versiones fijadas en un solo sitio

Contexto. El subject pide versiones recientes. La meta de que el proyecto dure pide versiones que no cambien solas.

Decisión. Fijamos todas las versiones y las anotamos juntas. Antes de entregar comprobamos cuál es la última disponible de cada herramienta, actualizamos y volvemos a probar todo.

Consecuencias. El día de la defensa cumplimos "última versión". Después, el proyecto se reconstruye siempre con las mismas piezas.

## ADR-010: Aplicación de p3

Contexto. El subject permite usar la aplicación de Wil (`wil42/playground`) o una propia publicada en Docker Hub con las etiquetas `v1` y `v2`. La imagen de Wil es de 2021, solo existe para procesadores x86 y pertenece a un tercero.

Opciones consideradas:

| Opción | A favor | En contra |
|---|---|---|
| La de Wil | Ningún trabajo. Los evaluadores la conocen | Puede desaparecer. No funciona en ARM |
| Una propia | Se aprende a construir, publicar y mantener imágenes | Más trabajo en un plazo corto |

Decisión. Empezamos con la de Wil. Nuestras dos versiones son x86, donde funciona. Si nos sobra tiempo la sustituimos por una propia.

Consecuencias. La dependencia de un tercero queda anotada como riesgo.

## ADR-011: Bonus con GitLab propio

Contexto. La nota máxima exige el bonus. El subject pide un GitLab en su última versión, ejecutándose en local dentro de un namespace llamado `gitlab`, y que todo lo de p3 funcione con él. Desde la versión 19 de GitLab, de mayo de 2026, su chart oficial ya no incluye la base de datos, Redis ni el almacenamiento de objetos: hay que aportarlos aparte.

Opciones consideradas:

| Opción | A favor | En contra |
|---|---|---|
| Chart oficial de Helm | Es el método que GitLab recomienda para Kubernetes | Hay que montar aparte tres servicios más. Mucha memoria |
| Imagen única de GitLab desplegada en el namespace `gitlab` | Una sola pieza. Se configura con una variable de entorno | Menos habitual en Kubernetes |
| GitLab con `docker run`, fuera del clúster | Lo más sencillo | El namespace `gitlab` quedaría vacío, y el subject lo pide expresamente |

Decisión. Hacemos el bonus. Elegiremos el método cuando p3 funcione, con un límite de días. La tercera opción la descartamos.

Consecuencias. Probamos el bonus en un ordenador aparte de 16 GB, para separar entornos y comprobar que funciona de verdad. En `azure` hará falta una instancia con más memoria que la actual. El ejemplo de estructura de la versión 4.1 ya no incluye un Vagrantfile en `bonus`, así que lo planteamos como p3: sobre K3d, sin máquinas de Vagrant.

## ADR-012: La comprobación previa también arregla

Contexto. Antes de desplegar conviene saber si la máquina cumple los requisitos. La versión `azure` ya tiene una comprobación de nuestro ordenador. La versión `local` no tiene ninguna.

Opciones consideradas:

| Opción | A favor | En contra |
|---|---|---|
| Solo avisar | No toca la máquina de nadie | Quien lo use tiene que instalar a mano lo que falte |
| Avisar y arreglar | Un solo comando deja la máquina lista | Cambia la máquina y pide permisos de administrador |

Decisión. Avisar y arreglar, sobre todo en `local`. El comando muestra primero qué falta y qué va a cambiar, y después lo instala. Usa las mismas instrucciones de Ansible que ya preparan la instancia de Azure.

Consecuencias. Hay una sola lista de requisitos para las dos versiones. Los roles de Ansible tienen que dejar de dar por hecho que la máquina es la de Azure.

## ADR-013: Los secretos de Azure no intervienen en la versión local

Contexto. El vault cifrado de Ansible guarda credenciales de Azure y se carga para cualquier máquina. Hoy nadie puede ejecutar Ansible sin la contraseña del vault, aunque no vaya a usar Azure.

Decisión. El vault se carga solo cuando el destino es la instancia de Azure.

Consecuencias. Cualquier otra persona puede ejecutar la versión `local` sin que le pasemos ningún secreto. Pendiente de implementar.

## ADR-014: Diagramas con LikeC4

Contexto. Los diagramas tienen que verse bien en GitHub y llevar los iconos de cada tecnología. GitHub muestra diagramas Mermaid sin instalar nada, incluidos los de tipo C4, pero ese tipo no admite iconos.

Opciones consideradas:

| Opción | A favor | En contra |
|---|---|---|
| Mermaid, dibujado por GitHub | No hay que generar imágenes | Sin iconos en los diagramas C4 |
| LikeC4 | Trae los iconos de K3s, Argo CD, Vagrant, Ansible, Terraform, GitLab, Docker y Azure. Un solo modelo para todos los diagramas | Herramienta joven. Hay que generar las imágenes y guardarlas |
| C4-PlantUML | La opción más veterana | Aspecto más tosco. Iconos de calidad desigual |

Decisión. LikeC4, con las imágenes guardadas en `docs/arc42/img`.

Consecuencias. Cuando cambia un fichero `.c4` hay que ejecutar `generar.sh` y subir las imágenes nuevas.

## ADR-015: La documentación de arquitectura sigue arc42

Contexto. El repositorio ya tenía documentos de arquitectura y de decisiones. Necesitamos una estructura que nos sirva a nosotros para aprender y al jurado del RNCP para evaluar.

Decisión. Plantilla arc42 con un fichero por sección en `docs/arc42`, y diagramas del modelo C4 en sus cuatro niveles. La escribimos en una rama aparte, `docs/arc42`, para revisarla entre los dos antes de unirla a `main`.

Consecuencias. Mantenemos de momento los documentos anteriores. Trasladaremos aquí las decisiones 1 a 3 cuando aceptemos la rama.
