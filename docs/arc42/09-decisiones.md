# 9. Decisiones

Las decisiones 1 a 3 son anteriores a este documento y siguen en [decisiones.md](../decisiones.md). Las decisiones 4 a 15 las planteamos el 13 de noviembre de 2026. Las ha aceptado uno de nosotros y falta que el otro las revise. La 16 la tomamos juntos el 4 de diciembre de 2026. La 6, la 7, la 8 y la 17 las cerramos el 11 de diciembre de 2026, después de probarlas en máquinas de prueba.

Cuando una decisión deja de valer no la borramos: la marcamos como sustituida y dejamos su texto, para que se vea qué pensábamos y por qué cambió.

| N.º | Decisión | Estado |
|---|---|---|
| 1 | [La máquina base está en Azure en lugar de usar VirtualBox en local](../decisiones.md) | Sustituida por la [16](#adr-016-retiramos-azure-y-queda-solo-la-versión-local) |
| 2 | [Ansible instala KVM antes que Vagrant](../decisiones.md) | Aceptada |
| 3 | [La instancia de Azure es de una familia con virtualización anidada](../decisiones.md) | Sustituida por la [16](#adr-016-retiramos-azure-y-queda-solo-la-versión-local) |
| 4 | [Dos versiones: azure y local](#adr-004-dos-versiones-azure-y-local) | Sustituida por la [16](#adr-016-retiramos-azure-y-queda-solo-la-versión-local) |
| 5 | [Local significa estar dentro de una máquina Ubuntu x86](#adr-005-local-significa-estar-dentro-de-una-máquina-ubuntu-x86) | Aceptada |
| 6 | [Un solo proveedor de Vagrant: libvirt](#adr-006-un-solo-proveedor-de-vagrant-libvirt) | Aceptada |
| 7 | [De dónde sale el box](#adr-007-de-dónde-sale-el-box) | Aceptada |
| 8 | [Memoria de las máquinas de p1](#adr-008-memoria-de-las-máquinas-de-p1) | Aceptada |
| 9 | [Versiones fijadas en un solo sitio](#adr-009-versiones-fijadas-en-un-solo-sitio) | Aceptada |
| 10 | [Aplicación de p3](#adr-010-aplicación-de-p3) | Aceptada |
| 11 | [Bonus con GitLab propio](#adr-011-bonus-con-gitlab-propio) | Aceptada, con el método por decidir |
| 12 | [La comprobación previa también arregla](#adr-012-la-comprobación-previa-también-arregla) | Aceptada |
| 13 | [Los secretos de Azure no intervienen en la versión local](#adr-013-los-secretos-de-azure-no-intervienen-en-la-versión-local) | Sustituida por la [16](#adr-016-retiramos-azure-y-queda-solo-la-versión-local) |
| 14 | [Diagramas con LikeC4](#adr-014-diagramas-con-likec4) | Aceptada |
| 15 | [La documentación de arquitectura sigue arc42](#adr-015-la-documentación-de-arquitectura-sigue-arc42) | Aceptada |
| 16 | [Retiramos Azure y queda solo la versión local](#adr-016-retiramos-azure-y-queda-solo-la-versión-local) | Aceptada |
| 17 | [Nombres de las máquinas y acceso por SSH](#adr-017-nombres-de-las-máquinas-y-acceso-por-ssh) | Aceptada |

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

Estado. Sustituida por la [decisión 16](#adr-016-retiramos-azure-y-queda-solo-la-versión-local) el 4 de diciembre de 2026, cuando caducó la suscripción de Azure.

## ADR-005: Local significa estar dentro de una máquina Ubuntu x86

Contexto. "Local" puede significar muchas cosas según el ordenador. En el campus los equipos son Ubuntu sin permisos de administrador y la corrección exige una máquina virtual. Uno de nosotros usa Windows con WSL2.

Opciones consideradas:

| Opción | A favor | En contra |
|---|---|---|
| El proyecto crea también la máquina virtual local | Todo automático | Cada ordenador tiene un programa de máquinas virtuales distinto. Habría que mantener un camino por programa |
| El proyecto empieza dentro de una máquina Ubuntu x86 que ya existe | Un solo camino. Lo que se ejecuta es igual que en `azure` | Crear esa máquina queda en manos de quien use el proyecto |

Decisión. La segunda. La versión `local` da por hecho que se está dentro de una máquina Ubuntu x86 con virtualización anidada. A partir de ahí comprueba, arregla y despliega.

Consecuencias. Tenemos que documentar cómo crear la máquina en los casos habituales (campus, WSL2) y comprobar que el programa de máquinas virtuales del campus permite virtualización anidada. Desde la [decisión 16](#adr-016-retiramos-azure-y-queda-solo-la-versión-local), esa comprobación decide si podemos hacer la defensa.

## ADR-006: Un solo proveedor de Vagrant, libvirt

Contexto. Vagrant no ejecuta máquinas virtuales por sí mismo: se lo encarga a otro programa, al que llama proveedor. El ejemplo del subject usa VirtualBox. Nosotros usamos libvirt, que es el proveedor natural en Linux cuando se trabaja con KVM. Parte de un Vagrantfile es común a todos los proveedores y parte es específica de cada uno, de modo que el ejemplo del subject no se puede copiar tal cual.

Opciones consideradas:

| Opción | A favor | En contra |
|---|---|---|
| Solo libvirt | Un solo camino. Dentro de la máquina Ubuntu controlamos qué se instala | El Vagrantfile no se parece al ejemplo del subject. Hay que saber explicar por qué |
| libvirt y VirtualBox en el mismo Vagrantfile | Funcionaría también en un ordenador que solo tenga VirtualBox | El doble de pruebas. Con tres semanas, el segundo camino quedaría sin probar |

Decisión. Solo libvirt. La versión 4.1 del subject nos lo pone más fácil: pide la dirección de cada máquina en una tarjeta de red dedicada, y con libvirt la tarjeta principal la ocupa una red de gestión propia. El subject lo permite de forma expresa: "You can use any tools you want to set up your host virtual machine as well as the provider used in Vagrant".

Lo probamos el 6 y el 7 de diciembre de 2026 en Ubuntu 22.04 dentro de WSL2, y apareció una razón más. Dentro de WSL, VirtualBox no puede funcionar desde Linux: Vagrant intenta usar el VirtualBox de Windows, y las máquinas quedarían fuera de la máquina virtual donde el subject exige el proyecto. libvirt funciona dentro de Ubuntu, sea en WSL2 o en la máquina del campus.

Estado. Aceptada el 11 de diciembre de 2026.

Consecuencias. En WSL, Vagrant no arranca si no se le dice el proveedor (`VAGRANT_DEFAULT_PROVIDER=libvirt`), y `virsh` no ve las máquinas de Vagrant si no se le dice la conexión (`LIBVIRT_DEFAULT_URI=qemu:///system`). Las dos variables tienen que estar exportadas. El Makefile tendrá que ponerlas él mismo, porque `make` no lee el `.bashrc` de nadie.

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
| Rocky Linux | Sí, en [dl.rockylinux.org](https://dl.rockylinux.org/pub/rocky/10/images/x86_64/). El 13 de noviembre vimos la 10.2. El 7 de diciembre de 2026 probamos la 10.3 con libvirt, con dos máquinas, y funciona |
| AlmaLinux | No. Sus boxes oficiales están solo en el registro de HashiCorp |
| Debian | No. Publica imágenes para la nube, pero ningún box |
| Ubuntu | No. Canonical dejó de publicar boxes a partir de Ubuntu 24.04 |

Decisión. La primera opción: el box de Rocky Linux 10.3 que publica Rocky. En `box_url` va el fichero con la versión y la fecha en el nombre (`Rocky-10-Vagrant-Libvirt-10.3-20261112.0.x86_64.vagrant.libvirt.box`), no el que se llama `latest`, porque ese cambia sin avisar. Hoy la 10.3 es la última estable, así que cumplimos a la vez el subject, que pide "the latest stable version", y la decisión 9. La tercera opción queda descartada.

Estado. Aceptada el 11 de diciembre de 2026. Estuvo en revisión desde el 13 de noviembre de 2026, por el cambio del subject.

Consecuencias. Las máquinas de p1 y p2 son Rocky Linux y no Ubuntu. La máquina base sobre la que corre todo sigue siendo Ubuntu. Antes de entregar comprobamos que la 10.3 sigue siendo la última estable.

## ADR-008: Memoria de las máquinas de p1

Contexto. El subject recomienda 1 CPU y 512 MB de memoria, o 1024 MB. La documentación actual de K3s pide 2 GB para una máquina en modo server.

Opciones consideradas:

| Opción | A favor | En contra |
|---|---|---|
| 512 MB | Lo más ajustado al subject | Riesgo alto de que K3s no arranque |
| 1024 MB | Dentro de lo que admite el subject | Por debajo de lo que pide K3s. Hay que medirlo |
| 2048 MB | Lo que pide K3s | Fuera de lo que recomienda el subject. Hay que justificarlo |

Decisión. La máquina en modo server empieza con 1024 MB, y la que va en modo agent con 512 MB, el mínimo del subject, porque K3s pide mucho menos al agent. Las dos con 1 CPU y una versión fijada de K3s. Tienen que cumplirse las dos cosas: respetar el subject y que el clúster no se caiga. Si alguna no arranca de forma estable, subimos lo mínimo necesario y explicamos en la defensa que el motivo son los recursos. Lo concretamos el 11 de diciembre de 2026; antes era 1024 MB para las dos.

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

Decisión. Empezamos con la de Wil. Nuestra máquina base es x86, donde funciona. Si nos sobra tiempo la sustituimos por una propia.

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

Consecuencias. Probamos el bonus en un ordenador aparte de 16 GB, para separar entornos y comprobar que funciona de verdad. Para la defensa necesitamos saber cuánta memoria tienen los ordenadores del campus. El ejemplo de estructura de la versión 4.1 ya no incluye un Vagrantfile en `bonus`, así que lo planteamos como p3: sobre K3d, sin máquinas de Vagrant.

## ADR-012: La comprobación previa también arregla

Contexto. Antes de desplegar conviene saber si la máquina cumple los requisitos. El Makefile comprobaba nuestro ordenador antes de conectarse a Azure, pero dentro de la máquina donde se despliega no comprueba nada.

Opciones consideradas:

| Opción | A favor | En contra |
|---|---|---|
| Solo avisar | No toca la máquina de nadie | Quien lo use tiene que instalar a mano lo que falte |
| Avisar y arreglar | Un solo comando deja la máquina lista | Cambia la máquina y pide permisos de administrador |

Decisión. Avisar y arreglar. El comando muestra primero qué falta y qué va a cambiar, y después lo instala. Usa las instrucciones de Ansible que preparaban la instancia de Azure.

Consecuencias. Hay una sola lista de requisitos, la de los roles de Ansible. Esos roles tienen que dejar de dar por hecho que la máquina es la de Azure.

## ADR-013: Los secretos de Azure no intervienen en la versión local

Contexto. El vault cifrado de Ansible guarda credenciales de Azure y se carga para cualquier máquina. Hoy nadie puede ejecutar Ansible sin la contraseña del vault, aunque no vaya a usar Azure.

Decisión. El vault se carga solo cuando el destino es la instancia de Azure.

Consecuencias. Cualquier otra persona puede ejecutar la versión `local` sin que le pasemos ningún secreto. Pendiente de implementar.

Estado. Sustituida por la [decisión 16](#adr-016-retiramos-azure-y-queda-solo-la-versión-local). Sin Azure, el vault no hace falta en ningún caso. Mientras siga en el repositorio, está anotado como deuda D2.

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

## ADR-016: Retiramos Azure y queda solo la versión local

Contexto. El 4 de diciembre de 2026 caducó nuestra suscripción de estudiante de Azure. Sin ella no podemos crear la instancia, y la versión `azure` deja de funcionar. Lo teníamos anotado como riesgo R10, con la versión `local` como reserva.

Opciones consideradas:

| Opción | A favor | En contra |
|---|---|---|
| Renovar la suscripción de estudiante | Todo vuelve a funcionar como estaba | Microsoft solo la renueva al cumplirse el año y si seguimos acreditados como estudiantes. El crédito anterior no vuelve |
| Pagar Azure por uso | Funciona en el momento | Cuesta dinero y mantiene una dependencia que el RNCP no tendrá cuando lo revise |
| Quedarnos solo con `local` | Ya estaba prevista. No cuesta nada. Es la versión que tiene que durar | La defensa depende de la máquina virtual del campus. El que de los dos usa un Mac no puede probar p1 y p2 en su ordenador |

Decisión. Nos quedamos solo con `local`.

Consecuencias.

- Las decisiones 1, 3, 4 y 13 quedan sustituidas.
- El riesgo R6, la virtualización anidada en el campus, pasa a ser el más serio. Hay que comprobarlo antes que nada.
- Terraform, el vault y los pasos remotos del Makefile se quedan sin uso. Están anotados como deuda (D2, D3 y D4) hasta que decidamos si los borramos.
- Los documentos anteriores a este siguen hablando de Azure (deuda D9).
- Falta decidir dónde prueba p1 y p2 el que de los dos usa un Mac (riesgo R14).

## ADR-017: Nombres de las máquinas y acceso por SSH

Contexto. El subject pide que las máquinas se llamen como el login de alguien del equipo, con una S detrás en la primera y SW en la segunda. También pide "Be able to connect with SSH on both machines with no password". Esa frase se puede leer de dos maneras, y en un documento anterior la habíamos leído como SSH entre las máquinas.

Opciones consideradas para el SSH:

| Opción | A favor | En contra |
|---|---|---|
| Desde nuestra máquina Ubuntu a cada máquina, con `vagrant ssh` | Es lo que comprueba la evaluación. Vagrant ya lo hace: genera una clave nueva para cada máquina y la guarda fuera del repositorio | Hay que saber explicar cómo lo consigue Vagrant |
| Además, de una máquina a la otra | Cubre la otra lectura | Habría que repartir claves entre las máquinas: más código y un secreto más que proteger. La frase dice "on both machines", no "between" |

Decisión. Usamos el login `cbustama`, así que las máquinas se llaman `cbustamaS` y `cbustamaSW`, igual en `config.vm.define` y en el hostname. El SSH sin contraseña es desde la máquina base a cada máquina, con `vagrant ssh <nombre>`, sin nada añadido.

Estado. Aceptada el 11 de diciembre de 2026.

Consecuencias.

- La máquina de p2 también se llama `cbustamaS`.
- Las claves privadas quedan en `.vagrant/`, que no va al repositorio.
- Corregimos [arquitectura.md](../arquitectura.md), que decía "SSH sin contraseña entre máquinas".
