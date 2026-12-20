# app1.yaml

# confs/app1.yaml

## Qué es

Es el archivo con el que creamos la aplicación y decimos cómo se comporta dentro de Kubernetes. Lo he hecho con las opciones más básicas.

Define dos objetos separados por `---`:

* un Deployment, que gestiona el pod y su contenedor;
* un Service, que le da una IP y un nombre DNS internos estables.

app2 y app3 son iguales. Solo cambian el nombre, el mensaje y las réplicas (app2 tiene 3).

## El archivo

```yaml
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app1
  namespace: "42"
  labels:
    app: app1
spec:
  replicas: 1
  selector:
    matchLabels:
      app: app1
  template:
    metadata:
      labels:
        app: app1
    spec:
      containers:
        - name: hello-kubernetes
          image: paulbouwer/hello-kubernetes:1.11.0
          env:
            - name: MESSAGE
              value: "Hello from app1."
            - name: KUBERNETES_NAMESPACE
              valueFrom:
                fieldRef:
                  fieldPath: metadata.namespace
            - name: KUBERNETES_POD_NAME
              valueFrom:
                fieldRef:
                  fieldPath: metadata.name
            - name: KUBERNETES_NODE_NAME
              valueFrom:
                fieldRef:
                  fieldPath: spec.nodeName
          ports:
            - containerPort: 8080
          readinessProbe:
            httpGet:
              path: /
              port: 8080
          resources:
            requests:
              cpu: 10m
              memory: 64Mi
            limits:
              memory: 128Mi
---
apiVersion: v1
kind: Service
metadata:
  namespace: "42"
  name: app1
spec:
  selector:
    app: app1
  ports:
    - port: 80
      targetPort: 8080
```

## Objeto 1: Deployment (la aplicación)

`apiVersion: apps/v1`

La API donde viven los controladores de carga de trabajo:

* Deployment;
* DaemonSet, que pone un pod en cada nodo;
* StatefulSet, para aplicaciones con identidad fija y almacenamiento propio.

`kind: Deployment`

Mantiene vivas las réplicas que le pida y gestiona las actualizaciones.

`metadata:` `name: app1` `namespace: "42"`

Nombre del Deployment y namespace donde se crea. El 42 va entre comillas para que sea texto.

`labels: app: app1`

Etiqueta del propio Deployment, para filtrarlo. No decide qué pods son suyos; eso lo hace el selector.

`replicas: 1`

Mantiene 1 pod funcionando. Si se cae, crea otro.

`selector: matchLabels: app: app1`

Dice qué pods son suyos: los que tienen la etiqueta `app: app1`. Tiene que coincidir con las etiquetas del `template`, o la API rechaza el Deployment.

`template:`

La plantilla con la que crea cada pod. Si cambio algo aquí, el Deployment crea pods nuevos y retira los viejos.

`metadata: labels: app: app1`

La etiqueta que lleva cada pod. Con ella lo encuentran el Deployment y el Service.

`containers: - name: hello-kubernetes`

Los contenedores del pod. Aquí solo hay uno, y este es su nombre dentro del pod.

`image: paulbouwer/hello-kubernetes:1.11.0`

La imagen que descarga y ejecuta. La versión va fijada para que siempre sea la misma.

`ports: - containerPort: 8080`

Solo documenta el puerto. La app escucha en 8080 porque su creador lo dejó así por defecto, no por esta línea.

`readinessProbe: httpGet: path: / port: 8080`

El kubelet hace un GET a `/` cada 10 segundos. Hasta que responde bien (código 200-399), el pod no recibe tráfico del Service.

`requests: cpu: 10m memory: 64Mi`

Lo que el scheduler reserva en el nodo para colocar el pod: 10m es el 1 % de un núcleo, y 64 MiB de RAM.

`limits: memory: 128Mi`

El tope de memoria. Si lo pasa, el kernel mata el proceso (OOMKilled) y Kubernetes lo reinicia. No pongo límite de CPU: si hay CPU libre, la usa. En mi VM la app gasta entre 29 y 50 MiB, con un pico de 70.

## Las variables de entorno (env)

Los nombres de las variables los define el creador de la imagen, y los explica en su README. Yo no los elijo: pongo los valores, y el kubelet los mete en el contenedor al arrancar el pod.

Si no pongo una, la app usa su valor por defecto:

| Variable | Si no la pongo |
|----------|----------------|
| `MESSAGE` | `Hello world!` |
| `KUBERNETES_NAMESPACE` | `-`            |
| `KUBERNETES_POD_NAME` | el hostname    |
| `KUBERNETES_NODE_NAME` | `-`            |
| `PORT`   | `8080`         |

Si pongo una con un nombre que la imagen no conoce, existe en el contenedor pero la app no la usa.

`value: "Hello from app1."`

Valor fijo escrito por mí.

`valueFrom: fieldRef: fieldPath: ...`

Valor que saca Kubernetes del propio pod (Downward API). No lo escribo a mano, porque no lo sé hasta que el pod existe:

* `metadata.namespace` → 42
* `metadata.name` → `app1-74c556f884-f5ghw`
* `spec.nodeName` → el nodo donde cayó

Las variables solo se leen al arrancar. Para cambiarlas, edito el YAML y hago apply, y el Deployment crea pods nuevos.

### Cómo se ve

```
$ kubectl exec -n 42 deploy/app1 -- env
MESSAGE=Hello from app1.
KUBERNETES_NAMESPACE=42
KUBERNETES_POD_NAME=app1-74c556f884-f5ghw
KUBERNETES_NODE_NAME=cbustamas
APP1_SERVICE_HOST=10.43.252.133
APP1_SERVICE_PORT=80
NODE_VERSION=24.22.1
...
```

En el contenedor hay de tres tipos:

* las mías (las cuatro primeras);
* las que pone Kubernetes de cada Service (`APP1_SERVICE_HOST`...);
* las que ya trae la imagen (`NODE_VERSION`).

## Objeto 2: Service (la red interna)

`apiVersion: v1` `kind: Service`

API del núcleo. Crea una IP virtual fija y un nombre DNS interno: `app1.42.svc.cluster.local`. Por defecto es de tipo ClusterIP, así que solo se llega desde dentro del clúster o a través del Ingress.

`metadata: namespace: "42" name: app1`

Mismo namespace que el Deployment. Este nombre es el que usa el Ingress como backend.

`selector: app: app1`

Busca los pods de 42 con esa etiqueta y reparte el tráfico entre los que están listos.

`port: 80` `targetPort: 8080`

Quien llama al Service usa el 80, y el Service lo manda al 8080 del contenedor.

## Comunicación

```mermaid
graph LR
    traefik["Traefik"]
    svc["Service app1 :80"]
    pod["Pod app1 :8080"]
    kubelet["kubelet"]
    traefik --> svc
    svc --> pod
    kubelet -- "GET / cada 10 s" --> pod

    classDef base fill:#eeeeee,stroke:#555555,color:#111111
    classDef nuestro fill:#e3f1e3,stroke:#3c6e3c,color:#111111
    class traefik,kubelet base
    class svc,pod nuestro
```

### Cómo se lee

Traefik llama al Service por el 80 y el Service pasa al pod por el 8080. A la vez, el kubelet comprueba que el pod responde.

## Proceso

```mermaid
graph TD
    apply["kubectl apply"]
    dep["Deployment app1"]
    pod["Pod con sus variables"]
    ready{"¿responde GET / en 8080?"}
    fuera["sin tráfico, vuelve a probar"]
    dentro["el Service le manda tráfico"]
    apply --> dep
    dep --> pod
    pod --> ready
    ready -- no --> fuera
    fuera --> ready
    ready -- sí --> dentro

    classDef base fill:#eeeeee,stroke:#555555,color:#111111
    classDef decision fill:#fff4d6,stroke:#8a6d1f,color:#111111
    class apply,dep,pod,fuera,dentro base
    class ready decision
```

### Cómo se lee

El apply crea el Deployment, y este crea el pod con las variables ya dentro. El pod no recibe tráfico hasta que pasa la sonda.