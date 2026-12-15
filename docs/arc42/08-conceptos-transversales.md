# 8. Conceptos transversales

Reglas que valen para todas las partes del proyecto.

## Un valor, un solo sitio

Escribimos cada dato una sola vez. El nombre de usuario de la máquina base sale del Makefile y Ansible lo lee de ahí. Las versiones de las herramientas irán juntas en un único fichero.

El motivo es práctico: un valor repetido en cuatro sitios acaba siendo distinto en alguno de ellos.

## Versiones fijadas

Los instaladores de K3s, K3d y Argo CD descargan por defecto la última versión que exista ese día. Un proyecto que hoy funciona puede dejar de hacerlo dentro de seis meses sin que nadie haya tocado nada.

Por eso instalamos cada herramienta en una versión concreta. El subject pide la "última versión estable" de la distribución y la última de GitLab, así que la semana anterior a la entrega las revisamos todas, las subimos a la última disponible y volvemos a probar el proyecto completo. Anotamos la fecha de esa revisión.

## Secretos

Ningún secreto entra en el repositorio. Desplegar no necesita que nadie nos pase uno: los que usa el proyecto, como el token de K3s de p1 o las contraseñas de Argo CD y GitLab, se generan durante el despliegue y no se guardan en el repositorio.

Queda un resto de la etapa con Azure: el vault de Ansible con las credenciales de Azure sigue en el repositorio, cifrado y sin uso, y Ansible todavía pide su contraseña. Está anotado como [deuda D2](11-riesgos-y-deuda.md#deuda-técnica).

El repositorio público de p3 solo contiene los ficheros de la aplicación. Nada de `infra/` va allí.

## Fallar pronto y con un mensaje claro

Un fallo que aparece tarde y sin explicación cuesta horas. Preferimos que el proyecto se pare al principio y diga qué falta.

El ejemplo más claro es la virtualización anidada. Si la máquina base no la permite, todo se instala sin protestar y el problema aparece mucho después, al levantar la primera máquina de Vagrant. Por eso el proyecto lo comprueba nada más instalar KVM y se detiene ahí con un mensaje que lo explica.

## Superficie de red mínima

No publicamos nada fuera de la máquina virtual donde se despliega. Las máquinas de p1 y p2 viven en una red privada dentro de ella, y las aplicaciones y la página de Argo CD se abren desde dentro.

## Destruir y reconstruir

No damos una parte por terminada hasta que funciona después de borrarla y volver a crearla desde cero. Una parte que no se reconstruye con regularidad deja de funcionar sin que nadie lo note.

## Trazabilidad

| Dónde | Qué anotamos |
|---|---|
| [Decisiones](09-decisiones.md) | Qué elegimos, qué alternativas había y por qué las descartamos |
| [Diario](../diario.md) | Cada problema que encontramos y cómo lo resolvimos |
| Mensajes de commit | El porqué del cambio, con referencia al issue |

Esto es lo que lee el jurado del RNCP, y también lo que nos permite a cada uno entender lo que hizo el otro.
