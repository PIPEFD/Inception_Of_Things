# deploy_and_test

# p2: despliegue

## Levantar

Desde cero, destruye lo que haya, levanta y comprueba:

```bash
make re
```

Es `make down`, `make up` y `make verify` seguidos. En mi máquina tarda unos 133 s.

Si la VM ya existe y solo quiero arrancarla y comprobar:

```bash
make up
make verify
```

### Cómo se ve

```
$ make verify
[verify] OK  Host: app1.com → app1 (0 s)
[verify] OK  Host: app2.com → app2 (0 s)
[verify] OK  Host: hola.com → app3 (0 s)
[verify] OK  app2 con 3 réplicas listas
NAME                   READY   UP-TO-DATE   AVAILABLE   AGE
deployment.apps/app1   1/1     1            1           2d16h
deployment.apps/app2   3/3     3            3           2d16h
deployment.apps/app3   1/1     1            1           2d16h
...
ingress.networking.k8s.io/app-per-host   traefik   app1.com,app2.com   192.168.56.110   80   2d16h
[verify] p2 listo: las tres apps responden por su Host
```

## Mirar dentro de la VM

```bash
vagrant ssh
```

Las apps están en el namespace 42. Sin `-n 42`, kubectl mira en `default` y no ve nada:

```
$ kubectl get pods
No resources found in default namespace.

$ kubectl get pods -n 42
NAME                    READY   STATUS    RESTARTS      AGE
app1-74c556f884-f5ghw   1/1     Running   3 (20h ago)   2d16h
app2-645ff58cdb-th4vr   1/1     Running   3 (20h ago)   2d16h
app2-645ff58cdb-tw2lt   1/1     Running   3 (20h ago)   2d16h
app2-645ff58cdb-wkww4   1/1     Running   3 (20h ago)   2d16h
app3-588f6687bd-k5mvc   1/1     Running   3 (20h ago)   2d16h
```

`get all` enseña pods, Services, Deployments y ReplicaSets, pero no el Ingress. Hay que pedirlo aparte:

```
$ kubectl get ingress -n 42
NAME           CLASS     HOSTS               ADDRESS          PORTS   AGE
app-per-host   traefik   app1.com,app2.com   192.168.56.110   80      2d16h
```

Para ver a qué pods manda cada regla:

```
$ kubectl describe ingress -n 42
Rules:
  Host        Path  Backends
  ----        ----  --------
  app1.com
              /   app1:80 (10.42.0.34:8080)
  app2.com
              /   app2:80 (10.42.0.31:8080,10.42.0.35:8080,10.42.0.36:8080)
  *
              /   app3:80 (10.42.0.30:8080)
```

El `*` es la regla sin host. app2 tiene 3 pods detrás.

## Probar desde el host con curl

No tengo los dominios en DNS, así que pongo yo la cabecera Host:

```
$ curl -s -H "Host: app1.com" http://192.168.56.110/ | grep -o "Hello from app[0-9]."
Hello from app1.
```

Sin `-H`, la cabecera Host es la IP y cae en app3.

## Verlo en el navegador de Windows

La IP 192.168.56.110 solo existe dentro de WSL, y Windows no llega a ella. Hacen falta dos cosas.

Primero, un túnel en WSL que escuche en el 8081 y pase al 80 de la VM:

```bash
socat TCP-LISTEN:8081,fork,reuseaddr TCP:192.168.56.110:80
```

Uso el 8081 porque en mi máquina el 80 lo ocupa otro proyecto y el 8080 una regla vieja de Windows.

Segundo, en `C:\Windows\System32\drivers\etc\hosts` (abierto como administrador), esta línea:

```
127.0.0.1 app1.com app2.com
```

Y en el navegador abro `http://app1.com:8081`. El navegador manda `Host: app1.com:8081`, pero Traefik quita el puerto antes de comparar, así que llega a app1.

## Por qué después de un halt y un up hay que esperar

Los provisioners tienen `run: "once"`: solo corren en el primer up. En los siguientes nadie espera a las apps:

* `vagrant up` termina en unos 20 s, cuando arranca la VM;
* K3s arranca después, y vuelve a levantar los pods (por eso pone RESTARTS 3);
* cada pod tiene que pasar su readinessProbe;
* Traefik tiene que cargar las rutas.

Medido: app1 tardó 16 s más en responder. Por eso verify reintenta hasta 120 s, en vez de fallar a la primera.

## Comunicación

```mermaid
graph LR
    nav["navegador Windows"]
    hosts["hosts: app1.com = 127.0.0.1"]
    socat["socat en WSL :8081"]
    traefik["Traefik 192.168.56.110:80"]
    app["app1"]
    nav -. "consulta" .-> hosts
    nav --> socat
    socat --> traefik
    traefik --> app

    classDef base fill:#eeeeee,stroke:#555555,color:#111111
    classDef nuestro fill:#e3f1e3,stroke:#3c6e3c,color:#111111
    class nav,hosts,socat base
    class traefik,app nuestro
```

### Cómo se lee

El archivo hosts manda [app1.com](http://app1.com) a mi propio equipo. socat pasa la petición a la VM y Traefik la manda a app1 por la cabecera Host.

## Proceso

```mermaid
graph TD
    up["vagrant up tras un halt"]
    vm["la VM arranca: el up termina"]
    k3s["K3s arranca y levanta los pods"]
    ready{"¿pasan la readinessProbe?"}
    espera["verify reintenta cada 2 s"]
    ok["verify OK"]
    up --> vm
    vm --> k3s
    k3s --> ready
    ready -- no --> espera
    espera --> ready
    ready -- sí --> ok

    classDef base fill:#eeeeee,stroke:#555555,color:#111111
    classDef decision fill:#fff4d6,stroke:#8a6d1f,color:#111111
    class up,vm,k3s,espera,ok base
    class ready decision
```

### Cómo se lee

Que el up termine no quiere decir que las apps estén listas. verify espera hasta que responden, con un tope de 120 s.

## Problemas y cómo los resolví

| Síntoma | Causa | Arreglo |
|---------|-------|---------|
| `kubectl get pods` no enseña nada | Mira en `default` | `-n 42` |
| `get all` no enseña el Ingress | `get all` no incluye el Ingress | `kubectl get ingress -n 42` |
| curl a la IP responde app3 | Sin `-H` el Host es la IP | `-H "Host: app1.com"` |
| Pod en `ImagePullBackOff` y curl rechazado al momento | Tag de imagen que no existe | `kubectl describe pod -n 42`, corregir el tag |
| `make lint` avisa de claves duplicadas en un YAML | Falta el `---` entre dos objetos; kubectl se queda solo con el último | Poner el `---` |
| verify falla tras un halt + up | Las apps aún arrancan | Esperar; verify ya reintenta 120 s |
| socat: `Address already in use` | El puerto lo usa otro proceso; las distros de WSL comparten red | Usar otro puerto: 8081 |
| Con 512 MB el nodo nunca llega a Ready | K3s necesita 2 GB para un server | `lv.memory = 2048` |

## Riesgos en la defensa

Cosas que no fallan, pero que pueden pillarme si no las sé.

| Qué puede pasar | Por qué | Qué hago |
|-----------------|---------|----------|
| `kubectl get all` no enseña las apps | Están en el namespace 42, no en `default` | `kubectl get all -n 42` y explicar por qué uso un namespace |
| Piden `ifconfig eth1` | Rocky 10 no trae `ifconfig` y la interfaz se llama `ens6` | `ip a show ens6` |
| Al reprovisionar sale `Error: No matching Packages to list` | Lo escribe el instalador oficial de K3s al buscar `k3s-selinux`; no es mi script y no rompe nada | Nada: el provisioner termina bien |
| Pods en `ImagePullBackOff` tras un `make re` | Cada `make re` descarga la imagen de Docker Hub; sin red o con límite de descargas no llega | Hacer el `make re` antes de la defensa, no durante |
| verify tarda en el primer Host tras un halt + up | Las apps aún arrancan; un día tarda 16 s y otro 21 s | Esperar: verify reintenta hasta 120 s |
