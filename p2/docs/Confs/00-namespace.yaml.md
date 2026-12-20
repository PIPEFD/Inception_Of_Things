# 00-namespace.yaml

# confs/00-namespace.yaml

## Qué es

Kubernetes nos permite crear namespaces para organizar los recursos (pods, Deployments, Services, Ingress). Dentro de un namespace no se puede repetir un nombre, pero en namespaces distintos sí.

También nos vale para filtrar: cuando quieres ver un log o qué pasa, le dices a kubectl de qué namespace (`-n 42`) y ves solo eso. Por ejemplo, los namespaces podrían ser las sedes de una empresa, o varias aplicaciones con APIs de funciones distintas.

Ojo: separa nombres, no la red. Un pod de otro namespace puede llamar igualmente a nuestras apps.

En p2 lo usamos para separar nuestras apps de lo que trae K3s en `kube-system`. El subject no lo pide.

## El archivo

```yaml
---
apiVersion: v1
kind: Namespace
metadata:
  name: "42"
```

`---`

Marca el inicio del documento YAML. Con un solo objeto es buena práctica. Es obligatorio si hay varios objetos en el mismo archivo.

`apiVersion: v1`

Versión de la API. `v1` es el núcleo, donde viven `Namespace`, `Pod` o `Service`.

`kind: Namespace`

El tipo de objeto que quiero crear.

`metadata:`

Abre los datos que identifican al objeto: nombre, etiquetas, anotaciones.

`name: "42"`

El nombre del namespace. Entre comillas porque es numérico; en la terminal se escribe sin comillas.

## Por qué las comillas

Sin comillas, YAML lee `42` como número y Kubernetes exige texto. kubectl lo rechaza:

```
error: unable to decode "STDIN": json: cannot unmarshal number into Go struct field ObjectMeta.metadata.name of type string
```

## Qué pasa al aplicarlo

`server.sh` hace `kubectl apply -f /tmp/confs`.

Si no existe, lo crea y queda `Active`. Kubernetes mete dentro, solo, un ServiceAccount `default`.

Si ya existe, responde `namespace/42 unchanged` y sigue.

## Por qué 00-

`kubectl apply -f carpeta/` aplica los archivos en orden alfabético. Con `00-` el namespace va primero y las apps ya tienen dónde crearse. Si se llamara `namespace.yaml`, `app1.yaml` iría antes y fallaría con `namespaces "42" not found`.

## Cómo se ve

```
$ kubectl get ns
NAME              STATUS   AGE
42                Active   45h
default           Active   45h
kube-node-lease   Active   45h
kube-public       Active   45h
kube-system       Active   45h

$ kubectl get pods
No resources found in default namespace.

$ kubectl get pods -n 42
NAME                    READY   STATUS    RESTARTS      AGE
app1-74c556f884-f5ghw   1/1     Running   3 (66m ago)   45h
app2-645ff58cdb-th4vr   1/1     Running   3 (66m ago)   45h
...
```

## Comunicación

```mermaid
graph LR
    script["server.sh"]
    api["API de K3s"]
    subgraph ns42["namespace 42"]
        apps["app1, app2, app3"]
        ing["Ingress"]
    end
    subgraph ks["kube-system"]
        traefik["Traefik"]
    end
    script --> api
    api --> apps
    traefik --> ing
    ing --> apps

    classDef base fill:#eeeeee,stroke:#555555,color:#111111
    classDef nuestro fill:#e3f1e3,stroke:#3c6e3c,color:#111111
    class script,api,traefik base
    class apps,ing nuestro
```

### Cómo se lee

[server.sh](http://server.sh) manda los YAML a la API y las apps se crean dentro de 42. Traefik vive en kube-system pero lee nuestro Ingress: el namespace separa nombres, no la comunicación.

## Proceso

```mermaid
graph TD
    apply["kubectl apply -f /tmp/confs"]
    ns{"¿existe 42?"}
    crear["se crea"]
    igual["unchanged"]
    apps["se crean las apps dentro de 42"]
    apply --> ns
    ns -- no --> crear
    ns -- sí --> igual
    crear --> apps
    igual --> apps

    classDef base fill:#eeeeee,stroke:#555555,color:#111111
    classDef decision fill:#fff4d6,stroke:#8a6d1f,color:#111111
    class apply,crear,igual,apps base
    class ns decision
```

### Cómo se lee

El namespace se aplica el primero. Exista o no, al terminar está, y el resto de archivos ya puede crear sus objetos dentro.