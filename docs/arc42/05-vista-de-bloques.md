# 5. Vista de bloques

Esta sección abre la caja del proyecto en tres pasos, que son los niveles 2, 3 y 4 del modelo C4. Cada diagrama indica qué piezas hay y cómo se relacionan. Cómo funciona cada pieza por dentro queda como pregunta para investigar.

Los colores significan lo mismo en todos los diagramas:

| Color | Qué representa |
|---|---|
| Verde | Personas |
| Gris | Servicios de fuera del proyecto |
| Azul vivo | Partes del proyecto (nivel 2) |
| Azul turquesa | Piezas de una parte (nivel 3) |
| Marrón | Elementos internos y objetos de Kubernetes (nivel 4) |

## Nivel 2: las partes del proyecto

![Nivel 2: partes del proyecto](img/contenedores.png)

El proyecto tiene cinco partes. Cuatro son las carpetas que se evalúan. La quinta, el puesto de mando, es el conjunto de herramientas que las despliega y no se evalúa en 42, aunque sí cuenta para el RNCP.

| Parte | Carpeta | Usa máquinas de Vagrant |
|---|---|---|
| Puesto de mando | `Makefile`, `infra/` | No |
| p1 | `p1/` | Sí, dos |
| p2 | `p2/` | Sí, una |
| p3 | `p3/` | No. Usa contenedores Docker |
| bonus | `bonus/` | No. Como p3, usa contenedores Docker |

## Nivel 3: el puesto de mando

![Nivel 3: puesto de mando](img/mando.png)

El Makefile es la única puerta de entrada. Terraform solo interviene en la versión `azure`. Ansible y Vagrant intervienen en las dos. Vagrant crea las máquinas de p1 y p2; p3 y el bonus no las necesitan.

Preguntas para investigar:

1. ¿Qué diferencia hay entre lo que hace Terraform y lo que hace Ansible? ¿Por qué no basta con uno de los dos?
2. Ansible puede ejecutarse dos veces seguidas sin romper nada. ¿Cómo se llama esa propiedad y por qué importa en un comando que "comprueba y arregla"?
3. ¿Por qué el orden en que Ansible instala las cosas importa en este proyecto? La [decisión 2](../decisiones.md) da la pista.

## Nivel 3: p1

![Nivel 3: p1](img/p1.png)

Qué tenemos que construir en `p1/`:

| Fichero o carpeta | Para qué |
|---|---|
| `Vagrantfile` | Describe las dos máquinas: de qué box salen, nombre, dirección, memoria y qué script ejecuta cada una |
| `scripts/` | Los scripts que instalan K3s en modo server y en modo agent |
| `confs/` | Ficheros de configuración, si hacen falta |

Qué se comprueba en la defensa:

| Comprobación | Resultado esperado |
|---|---|
| Entrar en cada máquina con `vagrant ssh` | Entra sin pedir contraseña |
| Mirar el nombre y la dirección de cada máquina | `<login>S` con `192.168.56.110` y `<login>SW` con `192.168.56.111` |
| `kubectl get nodes -o wide` en el server | Aparecen las dos máquinas en estado `Ready` |

Preguntas para investigar:

1. ¿Qué diferencia hay entre Vagrant y el programa que ejecuta de verdad las máquinas (el proveedor)?
2. Cada máquina tiene más de una tarjeta de red. ¿Por cuál se hablan entre ellas, y cómo sabe K3s cuál usar?
3. El agent necesita un token para unirse al server. ¿Dónde nace ese token y cómo llega de una máquina a la otra si se crean por separado?
4. ¿Qué tiene que ocurrir para que una máquina pase a `Ready`?
5. El subject dice que hay que instalar `kubectl`. ¿Lo trae ya K3s?
6. El subject pide indicar de dónde sale el box con `config.vm.box_url`. ¿Qué diferencia hay entre `config.vm.box` y `config.vm.box_url`, y qué lleva un box por dentro?

## Nivel 4: K3s por dentro

![Nivel 4: K3s por dentro](img/k3s_por_dentro.png)

K3s es Kubernetes empaquetado en un solo programa. El diagrama muestra qué lleva dentro ese programa en el server y qué lleva en el agent. Las dos cajas de Flannel aparecen sin flecha a propósito.

Preguntas para investigar:

1. ¿Por qué todas las flechas del server acaban en la API de Kubernetes y ninguna pieza habla directamente con otra?
2. El server tiene kubelet y containerd, igual que el agent. ¿Significa eso que el server también ejecuta aplicaciones?
3. ¿Cómo se comunican los pods de una máquina con los de la otra? Ahí entra Flannel.
4. ¿Qué diferencia hay entre el planificador y los controladores?
5. De los añadidos que K3s trae de serie, ¿cuál vas a necesitar en p2?

## Nivel 3: p2

![Nivel 3: p2](img/p2.png)

Qué tenemos que construir en `p2/`:

| Fichero o carpeta | Para qué |
|---|---|
| `Vagrantfile` | Describe una sola máquina, `<login>S`, con la dirección `192.168.56.110` |
| `scripts/` | El script que instala K3s y aplica la configuración |
| `confs/` | Los ficheros que describen las tres aplicaciones y las reglas de entrada |

Qué se comprueba en la defensa:

| Petición a `192.168.56.110` | Quién responde |
|---|---|
| Con el nombre `app1.com` | app1 |
| Con el nombre `app2.com` | app2, que tiene 3 copias |
| Con cualquier otro nombre, o sin nombre | app3 |

El subject no nombra Traefik: habla del Ingress de K3s. Traefik es el programa que K3s instala por defecto para atender ese Ingress, y por eso aparece en el diagrama.

En la defensa tenemos que enseñar además el Ingress. El subject avisa de que no da el comando para hacerlo.

## Nivel 4: los objetos de Kubernetes de p2

![Nivel 4: objetos de Kubernetes en p2](img/p2_objetos.png)

Cada aplicación se describe con tres objetos, y hay un objeto más, el Ingress, con las reglas de entrada. Estos son los ficheros que van en `confs/`.

Preguntas para investigar:

1. Si creas un Ingress en un clúster que no tiene controlador de Ingress, ¿qué ocurre?
2. ¿Cómo sabe un Service cuáles son sus pods? En el diagrama hay una flecha, pero en los ficheros no existe ninguna flecha.
3. El Ingress no tiene flecha hacia los Services. ¿Cómo indica entonces a qué Service va cada nombre?
4. ¿Qué regla hace que app3 responda a cualquier nombre? ¿Por qué se escribe como una regla sin nombre y no como una tercera regla con uno?
5. Si borras a mano una de las tres copias de app2, ¿quién la repone y cuánto tarda?
6. ¿Cómo pruebas el nombre `app1.com` desde la terminal sin tocar el DNS de tu ordenador?

## Nivel 3: p3

![Nivel 3: p3](img/p3.png)

Qué tenemos que construir en `p3/`:

| Fichero o carpeta | Para qué |
|---|---|
| `scripts/` | El script que instala Docker, K3d y las demás herramientas, y el que crea el clúster y despliega Argo CD |
| `confs/` | La configuración de Argo CD que le dice qué repositorio leer y dónde desplegar |
| Repositorio público aparte en GitHub | Los ficheros que describen la aplicación. Su nombre incluye el login de uno de nosotros |

Qué se comprueba en la defensa:

| Comprobación | Resultado esperado |
|---|---|
| `kubectl get ns` | Existen `argocd` y `dev` |
| `kubectl get pods -n dev` | Hay al menos un pod de la aplicación |
| Abrir Argo CD en el navegador | Se entra con usuario y contraseña y la aplicación aparece sincronizada |
| Cambiar `v1` por `v2` en el repositorio y hacer push | Argo CD actualiza la aplicación y `curl` devuelve la versión nueva |

## Nivel 4: Argo CD por dentro

![Nivel 4: Argo CD por dentro](img/argocd_por_dentro.png)

Preguntas para investigar:

1. El subject pide entender la diferencia entre K3s y K3d. ¿Cuál es?
2. ¿Qué datos mínimos necesita Argo CD para saber qué desplegar y dónde?
3. ¿Cada cuánto mira Argo CD el repositorio? ¿Qué opciones hacen que aplique los cambios sin que nadie pulse un botón?
4. La aplicación escucha en el puerto 8888 dentro de un contenedor que está dentro de otro contenedor. ¿Cómo se llega a ese puerto desde fuera? ¿Qué le pasa a ese camino cuando el pod de `v1` se sustituye por el de `v2`?
5. La versión 4.0 del subject llamaba a esto "integración continua" y la 4.1 lo corrige a "despliegue continuo". ¿Qué diferencia hay entre las dos cosas, y por qué Argo CD es la segunda?
6. ¿Qué gana un equipo al desplegar así en lugar de ejecutar `kubectl apply` a mano?

## Nivel 3: bonus

![Nivel 3: bonus](img/bonus.png)

El bonus repite p3 con un cambio: el repositorio que lee Argo CD está en un GitLab instalado dentro del propio clúster, en el namespace `gitlab`. Cómo instalarlo sigue abierto en la [decisión 11](09-decisiones.md#adr-011-bonus-con-gitlab-propio).

Preguntas para investigar:

1. ¿Qué piezas necesita GitLab para arrancar y cuánta memoria consumen entre todas?
2. Argo CD y GitLab viven en el mismo clúster. ¿Con qué dirección encuentra uno al otro?
3. ¿Qué diferencia hay entre instalar GitLab con su chart de Helm y desplegar su imagen única?
4. Si GitLab se ejecutara con `docker run` fuera del clúster, ¿qué habría dentro del namespace `gitlab`?
