# 10. Calidad

Cada meta de la sección [1](01-introduccion-y-metas.md) se convierte aquí en una situación concreta con un resultado que se puede comprobar. Las cifras marcadas como "por medir" las rellenaremos cuando la parte correspondiente funcione.

## Árbol de calidad

| Meta | Aspecto | Escenario |
|---|---|---|
| Se puede defender | Comprensión | C1 |
| Se puede defender | Demostración en vivo | C2 |
| Se puede defender | En el campus | C9 |
| Se puede reconstruir | Desde cero | C3 |
| Se puede reconstruir | Repetición | C4 |
| Dura | En otro ordenador | C5 |
| Dura | Con el paso del tiempo | C6 |
| Lo ejecuta otra persona | Requisitos | C7 |
| No expone nada | Secretos | C8 |

## Escenarios

| N.º | Situación | Resultado esperado | Cómo se comprueba |
|---|---|---|---|
| C1 | El que de los dos no escribió una parte tiene que explicarla | La explica sin ayuda y responde a las preguntas de la sección [5](05-vista-de-bloques.md) | Ensayo de defensa entre los dos |
| C2 | Cambiamos `v1` por `v2` en el repositorio y hacemos push | La aplicación responde `v2` sin tocar el clúster, en un tiempo por medir | Cronómetro durante el ensayo |
| C3 | Destruimos todo y lanzamos la reconstrucción completa | El proyecto vuelve a funcionar sin tocar el teclado, en un tiempo por medir | `make rebuild`, con el tiempo anotado |
| C4 | Ejecutamos dos veces seguidas la preparación de la máquina | La segunda vez no cambia nada | Resumen final de Ansible |
| C5 | Una persona clona el repositorio en una máquina Ubuntu x86 que no es la nuestra | Despliega las tres partes sin recibir ningún secreto ni editar ningún fichero | Prueba en un ordenador distinto al habitual |
| C6 | Reconstruimos el proyecto después del 31 de diciembre de 2026 | p1 y p2 arrancan sin usar el registro público de boxes | Prueba con el registro público desactivado o tras esa fecha |
| C7 | A la máquina le falta un requisito | El proyecto se detiene al principio y dice qué falta, o lo instala y dice qué ha instalado | Prueba quitando un requisito a propósito |
| C8 | Alguien revisa el repositorio y su historial | No hay contraseñas, claves ni direcciones reales | Búsqueda automática de secretos antes de cada entrega |
| C9 | Creamos la máquina virtual en un ordenador del campus, sin permisos de administrador fuera de ella | p1 y p2 arrancan dentro y las tres partes funcionan | Ensayo completo en el campus antes de la defensa |

## Qué significa "funciona" en cada parte

Estas son las comprobaciones que ejecutamos para dar una parte por buena. Coinciden con lo que enseñamos en la defensa.

| Parte | Comprobación | Resultado |
|---|---|---|
| p1 | `kubectl get nodes -o wide` | Dos máquinas en `Ready`, con `192.168.56.110` y `192.168.56.111` |
| p1 | Entrar por SSH en las dos | Sin contraseña |
| p2 | Petición con el nombre `app1.com` | Responde app1 |
| p2 | Petición con el nombre `app2.com` | Responde app2, que tiene 3 pods |
| p2 | Petición con otro nombre | Responde app3 |
| p3 | `kubectl get ns` | Existen `argocd` y `dev` |
| p3 | Cambio de `v1` a `v2` en GitHub | La aplicación pasa a `v2` sola |
| bonus | Cambio de `v1` a `v2` en el GitLab propio | La aplicación pasa a `v2` sola |
