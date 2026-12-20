# Compare_Configs_app

# p2: diferencias con p1

En estos archivos explico solo lo que cambia. Para lo común enlazo el documento de p1.

| Archivo | Qué cambia |
|---------|------------|
| Vagrantfile | Una sola VM, sin agente ni token. Provisioner file con `__dir__` y `CONFS_DIR`. 2048 MB decididos por medición, tras probar con 512 |
| scripts/server.sh | Abro 80/tcp y ya no abro 8472 ni 10250. Quito el `disable` de Traefik y ServiceLB. `CONFS_DIR` y `APPS_NS`. `kubectl apply` y `rollout status`. Igual que p1: log, die, waiting, IFACE y la instalación |
| tools/verify.sh | `server_ip` leída del Vagrantfile, `check_host` con cabecera Host y `TIMEOUT` en segundos, `check_replicas` y `show_apps`. Igual que p1: `check_vms_running` |

## Vagrantfile

```ruby
CONFS_DIR = "/tmp/confs"
```

Dónde dejo los YAML dentro de la VM. Lo defino una vez y lo uso en los dos provisioners.

```ruby
lv.memory = 2048
```

K3s pide 2 GB como mínimo para un server. Lo probé con 512 MB y en 7 minutos el nodo no llegó a Ready.

```ruby
server.vm.provision "file", source: File.join(__dir__, "confs"),
                            destination: CONFS_DIR, run: "once"
```

Copia mi carpeta `confs/` a `/tmp/confs` en la VM. `__dir__` es la carpeta del Vagrantfile: la ruta no depende de desde dónde lance vagrant.

Va antes que el shell porque Vagrant ejecuta los provisioners en el orden en que están escritos: cuando arranca `server.sh`, los YAML ya están dentro.

```ruby
env: { "NODE_IP" => SERVER_IP,
       "K3S_VERSION" => K3S_VERSION,
       "CONFS_DIR" => CONFS_DIR }
```

Le paso `CONFS_DIR` al script, en vez de `AGENT_TOKEN`.

Lo que quito:

* el worker;
* el token y su generación;
* `VAGRANT_NO_PARALLEL`.

Con una sola VM no hay nadie que se tenga que unir al clúster.

`run: "once"` hace que esto solo pase en el primer `up`. En los siguientes no se copia ni se aplica nada: las apps ya están en el clúster y arrancan solas.

## scripts/server.sh

```bash
APPS_NS=42
[ -n "${CONFS_DIR:-}" ] || die "falta CONFS_DIR"
```

El namespace de las apps y la comprobación de que me llega la carpeta. Si falta, el script para con un mensaje claro.

```bash
firewall-cmd --quiet --permanent --add-port=80/tcp
```

Abro el 80 para que llegue Traefik desde fuera.

Ya no abro 8472/udp (la red entre nodos de flannel) ni 10250/tcp (el server hablando con el kubelet del agente): con un solo nodo, ese tráfico no sale de la VM.

En `config.yaml` quito `traefik` y `servicelb` de la lista `disable`. En p1 no hacían falta; en p2 Traefik es el que lee el Ingress, y ServiceLB le da el puerto 80 en la IP de la VM.

```bash
[ -d "$CONFS_DIR" ] || die "no existe ${CONFS_DIR}: ¿ha fallado el provisioner file?"
"$KUBECTL" apply -f "$CONFS_DIR"
```

Aplica todos los YAML de la carpeta en orden alfabético, con `00-namespace.yaml` el primero.

```bash
for deploy in $("$KUBECTL" get deployments -n "$APPS_NS" -o name); do
  "$KUBECTL" rollout status "$deploy" -n "$APPS_NS" --timeout=180s
done
```

`apply` vuelve enseguida, sin esperar a los pods. Aquí espero a que cada Deployment tenga sus pods listos, con un tope de 180 s. Si no llegan, el script falla y `vagrant up` lo enseña, en vez de dar por bueno algo que no funciona.

## tools/verify.sh

En p1 comprobaba que los nodos estaban Ready. En p2 eso ya lo hace `server.sh`. Aquí compruebo lo que pide el subject: que cada Host llega a su app y que app2 tiene 3 réplicas.

```bash
ip=$(awk -F'"' '/^SERVER_IP *=/ {print $2}' Vagrantfile)
```

Leo la IP del Vagrantfile para no escribirla dos veces.

```bash
until body=$(curl -s -m 5 -H "Host: ${host}" "http://${ip}/") &&
      [[ $body == *"Hello from ${app}."* ]]; do
    ((SECONDS - start < TIMEOUT)) || die "..."
    sleep "$PAUSE"
done
```

Pide la página con la cabecera Host y busca el mensaje de la app. Si no está, reintenta cada 2 s hasta 120 s.

Espero con tope, y no con un `sleep` fijo, porque el tiempo cambia según el caso:

* tras un `make re`, Traefik tarda unos segundos en cargar el Ingress;
* tras un halt + up, app1 tardó 16 s (medido).

`TIMEOUT` ahora es un número de segundos (`120`), no `120s` como en p1. Allí se lo pasaba a `kubectl wait`; aquí lo comparo con `SECONDS`.

```bash
check_host "$ip" app1.com app1
check_host "$ip" app2.com app2
check_host "$ip" hola.com app3
```

`hola.com` es un dominio cualquiera: comprueba que la regla sin host manda a app3.

```bash
kubectl get deploy app2 -n 42 -o jsonpath='{.status.readyReplicas}'
```

`check_replicas` comprueba que app2 tiene 3 pods listos, no solo 3 pedidos.

`show_apps` termina enseñando Deployments, pods, Services e Ingress del namespace 42.

## Comunicación

```mermaid
graph LR
    host["host: vagrant y verify.sh"]
    subgraph vm["VM cbustamaS"]
        confs["/tmp/confs"]
        script["server.sh"]
        api["API de K3s"]
        traefik["Traefik :80"]
    end
    host -- "provisioner file" --> confs
    host -- "provisioner shell" --> script
    script -- "apply de /tmp/confs" --> api
    host -- "curl con cabecera Host" --> traefik

    classDef base fill:#eeeeee,stroke:#555555,color:#111111
    classDef nuestro fill:#e3f1e3,stroke:#3c6e3c,color:#111111
    class host,api,traefik base
    class confs,script nuestro
```

### Cómo se lee

Vagrant sube los YAML y lanza [server.sh](http://server.sh), que los aplica en K3s. Después, [verify.sh](http://verify.sh) entra desde fuera por Traefik, como lo haría un usuario. A diferencia de p1, no hay segunda VM ni tráfico entre nodos.

## Proceso

```mermaid
graph TD
    up["vagrant up"]
    file["provisioner file: confs a /tmp/confs"]
    k3s["server.sh: instala K3s y espera Ready"]
    apply["kubectl apply -f /tmp/confs"]
    listos{"¿pods listos en 180 s?"}
    falla["falla el up"]
    verify["make verify: Host y réplicas"]
    up --> file
    file --> k3s
    k3s --> apply
    apply --> listos
    listos -- no --> falla
    listos -- sí --> verify

    classDef base fill:#eeeeee,stroke:#555555,color:#111111
    classDef decision fill:#fff4d6,stroke:#8a6d1f,color:#111111
    class up,file,k3s,apply,falla,verify base
    class listos decision
```

### Cómo se lee

Primero se copian los YAML y después arranca el script; por eso el file va antes. Si las apps no quedan listas a tiempo, el up falla y se ve. Si quedan listas, verify comprueba lo que pide el subject.