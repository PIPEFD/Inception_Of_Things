# 2. Restricciones

Lo que aparece aquí viene impuesto. Las decisiones que sí tomamos nosotros están en la sección [9](09-decisiones.md).

## Del subject (versión 4.1)

| Ámbito | Restricción |
|---|---|
| General | Todo el proyecto se hace dentro de una máquina virtual |
| General | Las carpetas se llaman `p1`, `p2`, `p3` y `bonus`, y están en la raíz del repositorio |
| General | Los scripts van en una carpeta `scripts` y los ficheros de configuración en una carpeta `confs` |
| General | La evaluación se hace en el ordenador del grupo evaluado |
| General | Se puede usar cualquier herramienta para preparar la máquina y cualquier proveedor de Vagrant |
| p1 | Dos máquinas creadas con Vagrant, con la última versión estable de la distribución elegida |
| p1 | Recursos mínimos: 1 CPU y 512 MB de memoria, o 1024 MB |
| p1 | Nombres `<login>S` y `<login>SW`, con el login de uno de nosotros |
| p1 | Direcciones `192.168.56.110` y `192.168.56.111`, cada una en una tarjeta de red dedicada |
| p1 | El Vagrantfile indica de dónde sale el box: una imagen publicada por la propia distribución, o un box construido por nosotros |
| p1 | Entrar por SSH en las dos máquinas sin contraseña |
| p1 | K3s en modo server en la primera y en modo agent en la segunda, con `kubectl` instalado |
| p2 | Una sola máquina, `<login>S`, con K3s en modo server |
| p2 | Tres aplicaciones web accesibles en `192.168.56.110` según el nombre pedido: `app1.com`, `app2.com` y cualquier otro |
| p2 | La segunda aplicación tiene 3 réplicas |
| p3 | Sin Vagrant. K3d sobre Docker |
| p3 | Un script instala todo lo necesario durante la defensa |
| p3 | Dos namespaces: uno para Argo CD y otro llamado `dev` |
| p3 | Argo CD despliega la aplicación desde un repositorio público de GitHub cuyo nombre incluye el login de uno de nosotros |
| p3 | La aplicación tiene dos versiones, `v1` y `v2`, publicadas en Docker Hub. Puede ser la de Wil (`wil42/playground`, puerto 8888) o una propia |
| p3 | Cambiar la versión en el repositorio de GitHub actualiza la aplicación desplegada |
| bonus | GitLab se ejecuta en local, en su última versión, dentro de un namespace llamado `gitlab` |
| bonus | Todo lo que funciona en p3 funciona con ese GitLab |
| bonus | Solo se evalúa si la parte obligatoria no tiene ningún fallo |

### Qué cambió de la versión 4.0 a la 4.1

Empezamos el proyecto con la versión 4.0. El 13 de noviembre de 2026 comparamos los dos textos línea a línea y encontramos cinco cambios.

| Cambio | Qué nos afecta |
|---|---|
| La dirección de cada máquina va en una tarjeta de red "dedicada". Antes decía "principal" | Nos favorece: con libvirt la tarjeta principal la ocupa una red de gestión propia |
| El Vagrantfile tiene que indicar de dónde sale el box, porque el registro público de HashiCorp no está garantizado después de 2026 | Nos obliga a revisar la [decisión 7](09-decisiones.md#adr-007-de-dónde-sale-el-box) |
| p3 pasa de llamarse "integración continua" a "despliegue continuo" | Cambia una de las preguntas de la defensa |
| El ejemplo de estructura ya no incluye un Vagrantfile en `bonus` | El bonus se plantea como p3, sin máquinas de Vagrant |
| El Vagrantfile de ejemplo aplica los scripts a cada máquina por separado, y se corrige una errata en las carpetas de p2 | Ninguno. Son correcciones del ejemplo |

## Del entorno

| Restricción | Consecuencia |
|---|---|
| Uno de nosotros trabaja con un Mac de procesador Apple (ARM) | Su ordenador no puede ejecutar máquinas virtuales x86 a velocidad normal. Fue el origen de la versión `azure`, ya retirada |
| Los ordenadores del campus son Ubuntu y no dan permisos de administrador | No se puede instalar nada en ellos directamente. El proyecto tiene que vivir dentro de una máquina virtual donde sí haya permisos |
| El campus exige que la corrección se haga en una máquina virtual | Esa máquina virtual Ubuntu es donde se ejecuta todo el proyecto |
| Vagrant llega al final de su vida útil a finales de 2026 | El subject lo exige, así que lo usamos. Ver [riesgos](11-riesgos-y-deuda.md) |
| Nuestra suscripción de estudiante de Azure caducó el 4 de diciembre de 2026 | No tenemos nube. Todo tiene que funcionar en un ordenador nuestro o del campus |
| Entrega entre finales de noviembre y principios de diciembre de 2026 | Unas tres semanas desde el inicio de este documento |

## Las que nos ponemos nosotros

| Restricción | Motivo |
|---|---|
| El Vagrantfile, los manifiestos y los scripts que se evalúan los escribimos nosotros, sin que nadie nos los dé hechos | Tenemos que poder explicar cada línea en la defensa |
| Damos una parte por cerrada solo si funciona después de destruirla y reconstruirla | "Funciona ahora mismo" no demuestra nada |
| Cada parte la verifica y la explica quien no la escribió | Los dos tenemos que dominar las tres partes |
| Ningún secreto entra en el repositorio | Lo exige el subject y lo vigila el RNCP |
