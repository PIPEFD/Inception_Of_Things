# ingress.yaml

# confs/ingress.yaml

## Qué es

El Ingress es la hoja de reglas que dice a dónde va cada petición HTTP que llega desde fuera. Decide entre app1, app2 o app3 según la cabecera `Host` (el dominio) de la petición.

El Ingress no recibe tráfico. Quien recibe las peticiones es Traefik, el controlador que trae K3s: lee esta hoja y reparte.

## La analogía del edificio

Un edificio con una sola puerta (la IP de la VM) y oficinas en varias plantas:

* planta 1: app1, para quien pregunta por `app1.com`
* planta 2: app2, para quien pregunta por `app2.com`
* planta 3: app3, para cualquier otro

Nadie sube directo a las oficinas. En la puerta está el recepcionista (Traefik), que mira a quién buscas y te manda a tu planta con su hoja de instrucciones (este archivo).

Así muchas aplicaciones comparten una misma puerta, en vez de tener una IP para cada una.

## El archivo

```yaml
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: app-per-host
  namespace: "42"
  annotations:
    traefik.ingress.kubernetes.io/router.entrypoints: web
spec:
  ingressClassName: traefik
  rules:
    - host: app1.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: app1
                port:
                  number: 80
    - host: app2.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: app2
                port:
                  number: 80
    - http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: app3
                port:
                  number: 80
```

## Cabecera

`apiVersion: networking.k8s.io/v1`

La API de red de Kubernetes, donde vive el Ingress.

`kind: Ingress`

Reglas de enrutamiento HTTP (capa 7: mira el dominio y la ruta, no solo IP y puerto).

`name: app-per-host`

Nombre del Ingress.

`namespace: "42"`

Tiene que estar en el mismo namespace que los Services a los que apunta. Un Ingress no puede mandar a un Service de otro namespace.

`annotations: traefik.ingress.kubernetes.io/router.entrypoints: web`

Las anotaciones no las lee Kubernetes, las lee el controlador. Esta le dice a Traefik que atienda estas reglas solo por `web`, el HTTP del puerto 80. Por HTTPS (443) responde 404.

## Reglas

`ingressClassName: traefik`

Qué controlador debe leer este Ingress. Traefik es el que viene en K3s.

`- host: app1.com`

La regla solo vale si la petición trae `Host: app1.com`.

`path: /` `pathType: Prefix`

Todo lo que empiece por `/`, es decir, cualquier ruta: `/`, `/loquesea`...

`backend: service: name: app1 port: number: 80`

A dónde va: al Service app1, puerto 80. El Service lo pasa al 8080 del contenedor.

`- host: app2.com`

Igual, para app2.

`- http:` (sin `host`)

La regla por defecto. Al no tener host vale para cualquier petición: otro dominio, o entrar por la IP sin dominio. Va a app3.

No pisa a [app1.com](http://app1.com) ni a [app2.com](http://app2.com) porque Traefik prueba primero las reglas más concretas: una regla con host gana a una sin host.

## Cómo se ve

```
$ kubectl get ingress -n 42
NAME           CLASS     HOSTS               ADDRESS          PORTS   AGE
app-per-host   traefik   app1.com,app2.com   192.168.56.110   80      2d16h

$ curl -s -H "Host: app1.com" http://192.168.56.110/ | grep -o "Hello from app[0-9]."
Hello from app1.
$ curl -s -H "Host: app2.com" http://192.168.56.110/ | grep -o "Hello from app[0-9]."
Hello from app2.
$ curl -s -H "Host: hola.com" http://192.168.56.110/ | grep -o "Hello from app[0-9]."
Hello from app3.
$ curl -s http://192.168.56.110/ | grep -o "Hello from app[0-9]."
Hello from app3.
```

La regla sin host no sale en HOSTS, pero funciona: la IP sola y `hola.com` llegan a app3.

## Comunicación

```mermaid
graph LR
    cliente["curl / navegador"]
    traefik["Traefik :80"]
    ing["Ingress app-per-host"]
    s1["Service app1"]
    s2["Service app2"]
    s3["Service app3"]
    cliente --> traefik
    ing -. "reglas" .-> traefik
    traefik --> s1
    traefik --> s2
    traefik --> s3

    classDef base fill:#eeeeee,stroke:#555555,color:#111111
    classDef nuestro fill:#e3f1e3,stroke:#3c6e3c,color:#111111
    class cliente,traefik base
    class ing,s1,s2,s3 nuestro
```

### Cómo se lee

Todo entra por Traefik en el puerto 80. Traefik lee las reglas del Ingress y manda cada petición al Service que toca.

## Proceso

```mermaid
graph TD
    pet["llega una petición al puerto 80"]
    h1{"¿Host app1.com?"}
    h2{"¿Host app2.com?"}
    a1["app1"]
    a2["app2"]
    a3["app3"]
    pet --> h1
    h1 -- sí --> a1
    h1 -- no --> h2
    h2 -- sí --> a2
    h2 -- no --> a3

    classDef base fill:#eeeeee,stroke:#555555,color:#111111
    classDef decision fill:#fff4d6,stroke:#8a6d1f,color:#111111
    class pet,a1,a2,a3 base
    class h1,h2 decision
```

### Cómo se lee

Traefik mira la cabecera Host. Si coincide con un dominio, va a su app. Si no coincide con ninguno, va a app3.