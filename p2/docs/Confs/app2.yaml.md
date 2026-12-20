# app2.yaml

# confs/app2.yaml

## Qué es

Es lo mismo que app1, pero con balanceo de carga: en vez de un pod tenemos 3 copias iguales de la misma app, que llamamos réplicas. Sirven para repartir las peticiones, y si una cae, las otras dos siguen respondiendo.

Solo explico lo que cambia respecto a app1.

## El archivo

```yaml
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app2
  namespace: "42"
  labels:
    app: app2
spec:
  replicas: 3
  selector:
    matchLabels:
      app: app2
  template:
    metadata:
      labels:
        app: app2
    spec:
      containers:
        - name: hello-kubernetes
          image: paulbouwer/hello-kubernetes:1.11.0
          env:
            - name: MESSAGE
              value: "Hello from app2."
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
  name: app2
  namespace: "42"
spec:
  selector:
    app: app2
  ports:
    - port: 80
      targetPort: 8080
```

## Qué cambia respecto a app1

La única diferencia real es `replicas: 3`. Lo demás son nombres, para que app2 no se mezcle con app1.

| Campo | Para qué |
|-------|----------|
| `name: app2` (Deployment y Service) | Si se llamara app1, el apply pisaría a app1 en el namespace 42. El Service tiene su propio DNS: `app2.42.svc.cluster.local` |
| `app: app2` (labels, selector, template, selector del Service) | El Deployment y el Service solo cogen los pods de app2 |
| `value: "Hello from app2."` | Para saber qué app me responde en el navegador o con curl |

`replicas: 3`

Kubernetes mantiene 3 pods iguales a la vez. Cada uno tiene su propio nombre, que la página enseña en `KUBERNETES_POD_NAME`. Si uno cae, Kubernetes levanta otro hasta volver a 3.

## Cómo se reparte

El Service guarda la lista de pods de app2 que están listos. Traefik lee esa lista y manda cada petición a un pod por turnos.

Si un pod no pasa la readinessProbe, sale de la lista y las peticiones van a los otros dos.

Ojo: los 3 pods están en el mismo nodo (`cbustamas`). Me protegen si cae un pod, no si cae la VM.

## Cómo se ve

```
$ kubectl get pods -n 42 -l app=app2 -o wide
NAME                    READY   STATUS    IP           NODE
app2-645ff58cdb-th4vr   1/1     Running   10.42.0.35   cbustamas
app2-645ff58cdb-tw2lt   1/1     Running   10.42.0.31   cbustamas
app2-645ff58cdb-wkww4   1/1     Running   10.42.0.36   cbustamas
#realiza 6 peticiones seguidas a app2.com para comprobar cómo se distribuye el tráfico entre
sus distintos servidores o contenedores (balanceo de carga).
$ for i in 1 2 3 4 5 6; do curl -s -H "Host: app2.com" http://192.168.56.110/ | grep -oE "app2-[a-z0-9]+-[a-z0-9]+" | head -1; done
app2-645ff58cdb-th4vr
app2-645ff58cdb-wkww4
app2-645ff58cdb-tw2lt
app2-645ff58cdb-wkww4
app2-645ff58cdb-tw2lt
app2-645ff58cdb-th4vr
```

En cada tanda de 3 peticiones contesta cada pod una vez.

## Comunicación

```mermaid
graph LR
    svc["Service app2"]
    traefik["Traefik"]
    p1["pod th4vr"]
    p2["pod tw2lt"]
    p3["pod wkww4"]
    svc -. "pods listos" .-> traefik
    traefik --> p1
    traefik --> p2
    traefik --> p3

    classDef base fill:#eeeeee,stroke:#555555,color:#111111
    classDef nuestro fill:#e3f1e3,stroke:#3c6e3c,color:#111111
    class traefik base
    class svc,p1,p2,p3 nuestro
```

### Cómo se lee

El Service le da a Traefik la lista de pods listos, y Traefik reparte las peticiones entre los tres.

## Proceso

```mermaid
graph TD
    cae["un pod cae"]
    fuera["sale de la lista del Service"]
    dos["Traefik reparte entre los otros dos"]
    nuevo["Kubernetes levanta otro para volver a 3"]
    sonda{"¿pasa la readinessProbe?"}
    vuelve["entra en la lista: otra vez 3"]
    cae --> fuera
    fuera --> dos
    dos --> nuevo
    nuevo --> sonda
    sonda -- no --> sonda
    sonda -- sí --> vuelve

    classDef base fill:#eeeeee,stroke:#555555,color:#111111
    classDef decision fill:#fff4d6,stroke:#8a6d1f,color:#111111
    class cae,fuera,dos,nuevo,vuelve base
    class sonda decision
```

### Cómo se lee

Mientras falta un pod, la app sigue respondiendo con dos. Cuando el nuevo pasa la sonda, vuelve a haber tres.