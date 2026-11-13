# 8. Conceptos transversales

Reglas que valen para todas las partes del proyecto.

## Un valor, un solo sitio

Escribimos cada dato una sola vez. La dirección de la instancia de Azure sale de Terraform y nadie la copia a mano. El nombre de usuario y la ruta de la clave salen del Makefile y Ansible los lee de ahí. Las versiones de las herramientas irán juntas en un único fichero.

El motivo es práctico: un valor repetido en cuatro sitios acaba siendo distinto en alguno de ellos.

## Versiones fijadas

Los instaladores de K3s, K3d y Argo CD descargan por defecto la última versión que exista ese día. Un proyecto que hoy funciona puede dejar de hacerlo dentro de seis meses sin que nadie haya tocado nada.

Por eso instalamos cada herramienta en una versión concreta. El subject pide la "última versión estable" de la distribución y la última de GitLab, así que la semana anterior a la entrega las revisamos todas, las subimos a la última disponible y volvemos a probar el proyecto completo. Anotamos la fecha de esa revisión.

## Secretos

Ningún secreto entra en el repositorio sin cifrar. El detalle está en [seguridad.md](../seguridad.md); en resumen:

| Qué | Dónde vive |
|---|---|
| Clave SSH del proyecto | En el ordenador de cada uno de nosotros, fuera del repositorio |
| Credenciales de Azure | En un fichero `.env` que Git ignora, y cifradas en el vault de Ansible |
| Contraseña del vault | En el ordenador de cada uno de nosotros, fuera del repositorio |

La versión `local` no debe necesitar ninguno de ellos. Hoy todavía pide la contraseña del vault, y está anotado como [deuda](11-riesgos-y-deuda.md).

El repositorio público de p3 solo contiene los ficheros de la aplicación. Nada de `infra/` va allí.

## Fallar pronto y con un mensaje claro

Un fallo que aparece tarde y sin explicación cuesta horas. Preferimos que el proyecto se pare al principio y diga qué falta.

El ejemplo que ya existe: si la instancia de Azure es de una familia que no permite virtualización anidada, Azure la crea sin protestar y el problema aparece mucho después, al levantar la primera máquina de Vagrant. El proyecto lo comprueba nada más instalar KVM y se detiene ahí con un mensaje que lo explica.

La comprobación previa de la versión `local` sigue la misma idea.

## Superficie de red mínima

La instancia de Azure solo abre el puerto de SSH. Las aplicaciones y la página de Argo CD no se publican en internet: se llega a ellas a través de un túnel SSH. Dentro de la instancia hay además un cortafuegos propio, por si la regla de Azure fallara.

## Destruir y reconstruir

No damos una parte por terminada hasta que funciona después de borrarla y volver a crearla desde cero. Aplicamos esta regla a las dos versiones. Una versión que no se reconstruye con regularidad deja de funcionar sin que nadie lo note.

## Trazabilidad

| Dónde | Qué anotamos |
|---|---|
| [Decisiones](09-decisiones.md) | Qué elegimos, qué alternativas había y por qué las descartamos |
| [Diario](../diario.md) | Cada problema que encontramos y cómo lo resolvimos |
| Mensajes de commit | El porqué del cambio, con referencia al issue |

Esto es lo que lee el jurado del RNCP, y también lo que nos permite a cada uno entender lo que hizo el otro.
