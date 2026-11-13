# 1. Introducción y metas

## Qué se pide

Inception-of-Things es un proyecto de 42 que sirve de introducción a Kubernetes. El subject (versión 4.1) lo divide en tres partes obligatorias y una opcional:

| Carpeta | Qué hay que conseguir |
|---|---|
| `p1` | Dos máquinas virtuales creadas con Vagrant que forman un clúster de K3s |
| `p2` | Una máquina con K3s y tres aplicaciones web, elegidas según el nombre que pide el visitante |
| `p3` | Un clúster hecho con K3d en el que Argo CD despliega una aplicación leyendo un repositorio de GitHub |
| `bonus` | Lo mismo que `p3`, con un GitLab propio instalado dentro del clúster en lugar de GitHub |

Hemos decidido hacer también el bonus.

## Qué añadimos nosotros

El subject deja libre cómo preparar la máquina sobre la que se trabaja. Nosotros ofrecemos dos versiones del mismo proyecto:

| Versión | Dónde se ejecuta | Para qué sirve |
|---|---|---|
| `azure` | En una instancia de Azure creada para la ocasión | La defensa en 42: un entorno igual para los dos |
| `local` | En una máquina virtual Ubuntu del propio ordenador | Que el proyecto siga funcionando cuando ya no haya cuenta de Azure |

Las dos versiones despliegan exactamente lo mismo. Solo cambia quién crea la máquina y dónde está.

## Metas de calidad

Estas cinco metas ordenan nuestras decisiones. Van por prioridad.

| N.º | Meta | Qué significa aquí |
|---|---|---|
| 1 | Se puede defender | Los dos sabemos explicar cada línea de lo que se evalúa |
| 2 | Se puede reconstruir | Tras borrarlo todo, un solo comando lo deja funcionando otra vez |
| 3 | Dura | Funciona sin Azure y después de que cambien las versiones de las herramientas |
| 4 | Lo ejecuta otra persona | Otra persona lo despliega sin editar ningún fichero y sin preguntarnos |
| 5 | No expone nada | El repositorio no contiene contraseñas, claves ni direcciones reales |

La sección [10](10-calidad.md) convierte cada meta en una comprobación concreta.

## A quién le importa

| Quién | Qué espera del proyecto |
|---|---|
| Nosotros dos, estudiantes de 42 | Aprender Kubernetes y aprobar con la nota máxima |
| El evaluador de 42 | Ver cada parte funcionando en vivo y recibir respuestas correctas a sus preguntas |
| El jurado del RNCP | Leer decisiones justificadas, problemas resueltos y pruebas de que lo construido funciona |
| El que de los dos no escribió una parte | Entenderla lo bastante para verificarla y explicarla |
