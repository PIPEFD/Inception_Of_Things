# Arquitectura de Inception-of-Things (arc42)

Este documento explica cómo hemos organizado el proyecto, por qué tomamos cada decisión y qué riesgos tiene. Sigue la plantilla [arc42](https://arc42.org) y usa diagramas del [modelo C4](https://c4model.com) en sus cuatro niveles.

Lo escribimos los dos autores del proyecto. A nosotros nos sirve de mapa para construir cada parte y preparar la defensa. Al jurado del RNCP le sirve para ver qué decidimos y con qué criterio.

## Cómo leerlo

Para entender el proyecto por primera vez, este orden funciona mejor que el numérico:

1. [Contexto](03-contexto-y-alcance.md): quién usa el proyecto y de qué depende.
2. [Vista de despliegue](07-vista-de-despliegue.md): dónde se ejecuta cada cosa. Empieza por el diagrama por pisos.
3. [Vista de bloques](05-vista-de-bloques.md): qué hay que construir en cada carpeta.
4. [Vista de ejecución](06-vista-de-ejecucion.md): qué pasa, paso a paso, en los tres recorridos que se enseñan en la defensa.

Cada diagrama va seguido de una lista de preguntas para investigar. Son las preguntas que tenemos que saber responder en la defensa. Las respuestas no están escritas a propósito: buscarlas es parte de nuestro trabajo.

## Secciones

| N.º | Sección | Qué responde |
|---|---|---|
| 1 | [Introducción y metas](01-introduccion-y-metas.md) | Qué se pide y qué se considera un buen resultado |
| 2 | [Restricciones](02-restricciones.md) | Qué viene impuesto y no se puede cambiar |
| 3 | [Contexto y alcance](03-contexto-y-alcance.md) | Qué queda dentro del proyecto y qué fuera |
| 4 | [Estrategia de solución](04-estrategia-de-solucion.md) | Las ideas que ordenan todo lo demás |
| 5 | [Vista de bloques](05-vista-de-bloques.md) | Las piezas y cómo se relacionan |
| 6 | [Vista de ejecución](06-vista-de-ejecucion.md) | Qué ocurre y en qué orden |
| 7 | [Vista de despliegue](07-vista-de-despliegue.md) | En qué máquina vive cada pieza |
| 8 | [Conceptos transversales](08-conceptos-transversales.md) | Reglas que se aplican en todas las partes |
| 9 | [Decisiones](09-decisiones.md) | Qué se eligió, qué se descartó y por qué |
| 10 | [Calidad](10-calidad.md) | Cómo se comprueba que las metas se cumplen |
| 11 | [Riesgos y deuda técnica](11-riesgos-y-deuda.md) | Qué puede fallar y qué queda por arreglar |
| 12 | [Glosario](12-glosario.md) | Los términos de Kubernetes y del subject, en una línea |

## Estado y vigencia

Empezamos este documento el 13 de noviembre de 2026, con la versión 4.0 del subject. Ese mismo día salió la 4.1 y lo adaptamos; los cambios están en [restricciones](02-restricciones.md#qué-cambió-de-la-versión-40-a-la-41). Tenemos prevista la entrega entre la última semana de noviembre y la primera de diciembre de 2026.

Al principio el proyecto tenía dos versiones: una en Azure y otra en una máquina virtual local. El 4 de diciembre de 2026 caducó nuestra suscripción de estudiante de Azure y nos quedamos solo con la local. El motivo y lo que cambió están en la [decisión 16](09-decisiones.md#adr-016-retiramos-azure-y-queda-solo-la-versión-local). Las decisiones de la etapa con Azure siguen en el documento, marcadas como sustituidas.

El subject nos obliga a usar Vagrant. HashiCorp anunció el 12 de noviembre de 2026 que Vagrant llega al final de su vida útil a finales de 2026, y su registro público de boxes deja de funcionar el 31 de diciembre de 2026. La versión 4.1 del subject ya lo tiene en cuenta y pide que el box no dependa de ese registro. Si alguien reconstruye este proyecto más adelante y Vagrant falla, la causa más probable es que ha dejado de tener soporte. Los detalles y lo que hemos hecho para reducir el problema están en [riesgos](11-riesgos-y-deuda.md) y en la [decisión 7](09-decisiones.md#adr-007-de-dónde-sale-el-box).

## Cómo se generan los diagramas

Escribimos los diagramas como texto en [diagramas/](diagramas/) y los convertimos en imágenes con [LikeC4](https://likec4.dev). Guardamos las imágenes en [img/](img/) para que GitHub las muestre sin instalar nada.

Para regenerarlas después de cambiar un fichero `.c4` hace falta Node 20 o superior:

```bash
./docs/arc42/diagramas/generar.sh
```

| Fichero | Contenido |
|---|---|
| `especificacion.c4` | Los tipos de caja y su color |
| `modelo.c4` | Las piezas del proyecto y sus relaciones |
| `despliegue.c4` | Dónde se ejecuta cada pieza |
| `vistas.c4` | Qué muestra cada diagrama |
| `fondo-blanco.mjs` | Pone fondo blanco a las imágenes para que se lean en el modo oscuro de GitHub |
| `pisos-isometrico.mjs` | Dibuja el diagrama por pisos, que LikeC4 no sabe hacer |
| `iconos.mjs` | Los iconos de marca que usa el diagrama por pisos |
