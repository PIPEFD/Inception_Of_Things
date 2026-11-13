# 3. Contexto y alcance

Este es el primer nivel del modelo C4: el proyecto visto desde fuera, como una sola caja.

![Nivel 1: contexto del proyecto](img/contexto.png)

## Quién lo usa

| Quién | Qué hace con el proyecto |
|---|---|
| Nosotros | Lo desplegamos con un comando, comprobamos que cada parte funciona y cambiamos la versión de la aplicación |
| Jurado del RNCP | Lee este documento y el diario. Puede que no ejecute nada |

Las comprobaciones que hacemos en los diagramas son las mismas que enseñamos en la defensa de 42.

## De qué depende

| Servicio | Para qué se usa | Qué pasa si falla |
|---|---|---|
| Azure | Aloja la instancia de la versión `azure` | La versión `azure` no funciona. La versión `local` no se ve afectada |
| GitHub | Guarda este repositorio y el repositorio público que lee Argo CD en p3 | p3 no puede detectar cambios. El bonus sí, porque usa su propio GitLab |
| Docker Hub | Sirve la imagen de la aplicación de p3 en sus dos versiones | La aplicación no arranca |
| Instaladores y box | De ahí se descargan K3s, K3d, Argo CD, GitLab y el box de Vagrant | No se puede reconstruir desde cero |

La última fila es la más delicada a largo plazo. Por eso fijamos las versiones y elegimos con cuidado de dónde sale el box, como recogen las decisiones [7](09-decisiones.md#adr-007-de-dónde-sale-el-box) y [9](09-decisiones.md#adr-009-versiones-fijadas-en-un-solo-sitio).

## Qué queda fuera

El proyecto no publica nada en internet: las aplicaciones solo se ven desde la propia máquina o a través de una conexión SSH. Tampoco incluye copias de seguridad, vigilancia del clúster ni alta disponibilidad. El subject lo presenta como una introducción mínima a Kubernetes y el alcance se queda ahí.

## Preguntas para investigar

1. El subject dice que todo se hace "en una máquina virtual". En cada versión, ¿cuál es exactamente esa máquina?
2. De los cuatro servicios externos, ¿cuáles hacen falta solo al construir y cuáles también mientras el proyecto está en marcha?
3. Si mañana desapareciera la imagen `wil42/playground` de Docker Hub, ¿qué parte dejaría de funcionar y en qué momento lo notarías?
