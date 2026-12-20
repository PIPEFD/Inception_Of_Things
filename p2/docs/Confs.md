# Confs

# p2: introducción a la documentación

Aquí describo lo que he desarrollado para p2. No lo escribo todo desde cero, porque gran parte ya está documentada en p1. Solo explico lo nuevo, y para lo que ya existía enlazo el documento de p1.

## Documentos completos

Estos archivos no tienen nada parecido en p1, así que los explico enteros.

| Archivo | Qué explico |
|---------|-------------|
| `confs/00-namespace.yaml` | Qué es un namespace, por qué "42" va entre comillas y para qué sirve el prefijo `00-` |
| `confs/app1.yaml` | El Deployment y el Service: labels y selector, la imagen hello-kubernetes, la Downward API (`fieldRef`), `containerPort` 8080 y `targetPort`, la `readinessProbe` y los requests/limits medidos |
| `confs/app2.yaml` | Cómo es posible el balanceo de carga entre sus tres réplicas |
| `confs/ingress.yaml` | El Ingress, `ingressClassName`, las tres reglas, la regla sin host, `pathType: Prefix`, el backend como nombre del Service y el entrypoint `web` |

## Documentos con las diferencias respecto a p1

En estos archivos explico solo lo que cambia. Para lo común enlazo el documento de p1.

| Archivo | Qué cambia |
|---------|------------|
| `Vagrantfile` | Una sola VM, sin agente ni token. Provisioner `file` con `__dir__` y `CONFS_DIR`. 2048 MB decididos por medición, tras probar con 512 |
| `scripts/server.sh` | Firewall con 80/tcp y por qué ya no abro 8472 ni 10250. Traefik y ServiceLB activos. `CONFS_DIR` y `APPS_NS`. `kubectl apply` y `rollout status`. Igual que p1: `log`, `die`, `waiting`, la detección de `IFACE` y la instalación |
| `tools/verify.sh` | `server_ip` leída del Vagrantfile, `check_host` con cabecera Host y `TIMEOUT` en segundos, `check_replicas` y `show_apps`. Igual que p1: `check_vms_running` |

## Cambios pequeños

Una sola tabla para los archivos que apenas cambian.

| Archivo | Cambio |
|---------|--------|
| `confs/app3.yaml` | Igual que `app1.yaml` salvo el nombre y el `MESSAGE` |
| `tools/down.sh` | Ya no borra ningún token |
| `tools/lint.sh` | Lista `YAML_FILES` y función `lint_yaml`; los `*.yaml` entran en el aviso de archivos sin revisar |
| `tools/host.sh` | `yamllint` en `PKGS` y los textos pasan de p1 a p2 |
| `tools/help.txt` | Textos de p2 y chuleta con `kubectl -n 42` y el túnel `socat` |

## Sin cambios

`Makefile` y `tools/lib.sh` son idénticos a los de p1. Solo enlazo su documento.

## Documento de uso

| Documento | Qué explico |
|-----------|-------------|
| Despliegue y defensa | `make re`, y `make up` seguido de `make verify`. `kubectl -n 42`, y que `get all` no incluye el Ingress. `curl` con cabecera Host. El túnel `socat` en el 8081 y el archivo `hosts` de Windows para el navegador. Por qué después de un `halt` y un `up` hay que esperar |