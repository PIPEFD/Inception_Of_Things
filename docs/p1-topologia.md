# Topología de p1 (estado real)

> Generado por `make p1-topology` el 2026-12-29 16:58, preguntando al host, a cada
> VM y a Kubernetes. Las IPs de la red de gestión y de los pods cambian en cada
> despliegue: regenéralo en vez de editarlo. Explicación en `docs/red.md`.

```mermaid
flowchart TB
  mac["Mac · cliente<br/>make · limactl"]
  inet(("internet"))
  subgraph H["lima-iot-local · VM de Lima"]
    direction TB
    H_eth0["eth0 192.168.5.15/24"]
    N1["virbr2 · red <b>p10</b><br/>192.168.56.1/24 · nat · dhcp"]
    N2["virbr1 · red <b>vagrant-libvirt</b><br/>192.168.121.1/24 · nat · dhcp"]
    subgraph V1["dbonillaS · control-plane"]
      direction TB
      V1_eth0["eth0 192.168.121.111/24<br/>gestión de Vagrant"]
      V1_eth1["eth1 192.168.56.110/24<br/>IP del subject"]
      V1_fl["flannel.1 10.42.0.0/32<br/>VXLAN 1 · MTU 1450"]
      V1_cni0["cni0 10.42.0.1/24<br/>puente de los pods"]
      subgraph V1P["pods · 10.42.0.0/24"]
        P3["svclb-traefik<br/>10.42.0.9"]
        P4["coredns<br/>10.42.0.11"]
        P5["metrics-server<br/>10.42.0.10"]
      end
    end
    subgraph V2["dbonillaSW · worker"]
      direction TB
      V2_eth0["eth0 192.168.121.160/24<br/>gestión de Vagrant"]
      V2_eth1["eth1 192.168.56.111/24<br/>IP del subject"]
      V2_fl["flannel.1 10.42.1.0/32<br/>VXLAN 1 · MTU 1450"]
      V2_cni0["cni0 10.42.1.1/24<br/>puente de los pods"]
      subgraph V2P["pods · 10.42.1.0/24"]
        P6["local-path-provisioner<br/>10.42.1.10"]
        P7["svclb-traefik<br/>10.42.1.9"]
        P8["traefik<br/>10.42.1.11"]
      end
    end
  end
  subgraph SVC["Services · IPs virtuales, no existen en ninguna interfaz"]
    S1["kubernetes 10.43.0.1<br/>443/TCP"]
    S2["kube-dns 10.43.0.10<br/>53/UDP, 53/TCP, 9153/TCP"]
    S3["metrics-server 10.43.58.2<br/>443/TCP"]
    S4["traefik 10.43.88.82<br/>80/TCP, 443/TCP"]
  end
  mac -->|"limactl shell · SSH"| H_eth0
  H_eth0 -->|"salida por la NAT de Lima · gw 192.168.5.2"| inet
  V1_eth0 --- N2
  V1_eth1 --- N1
  V1_cni0 --- V1P
  V2_eth0 --- N2
  V2_eth1 --- N1
  V2_cni0 --- V2P
  V1_fl <-.->|"VXLAN 1 · UDP 8472 · por eth1"| V2_fl
  S4 -.->|"servicelb"| V1_eth1
  S4 -.->|"servicelb"| V2_eth1
  classDef subj fill:#e8f4ea,stroke:#2e7d32
  classDef pod fill:#eef3fb,stroke:#3b6fb6
  classDef svc fill:#fff6e0,stroke:#b7791f,stroke-dasharray:4 3
  class V1_eth1,V2_eth1 subj
  class P3,P4,P5,P6,P7,P8 pod
  class S1,S2,S3,S4 svc
```

## Comprobaciones

- ✔ dbonillaS: tiene IP en 192.168.56.0/24 (eth1 192.168.56.110)
- ✔ dbonillaS: el nodo anuncia la IP privada (192.168.56.110)
- ✔ dbonillaS: el túnel VXLAN sale por la red privada (eth1 192.168.56.110)
- ✔ dbonillaS: la salida a internet va por la red de gestión, no por la privada (eth0 gw 192.168.121.1)
- ✔ dbonillaS: ruta a los pods de dbonillaSW (10.42.1.0/24) por flannel.1
- ✔ dbonillaSW: tiene IP en 192.168.56.0/24 (eth1 192.168.56.111)
- ✔ dbonillaSW: el nodo anuncia la IP privada (192.168.56.111)
- ✔ dbonillaSW: el túnel VXLAN sale por la red privada (eth1 192.168.56.111)
- ✔ dbonillaSW: la salida a internet va por la red de gestión, no por la privada (eth0 gw 192.168.121.1)
- ✔ dbonillaSW: ruta a los pods de dbonillaS (10.42.0.0/24) por flannel.1

### Interfaces de cada VM

| VM | Interfaz | IP | Papel |
|---|---|---|---|
| dbonillaS | `eth0` | 192.168.121.111/24 | gestión de Vagrant (NAT, DHCP); ruta por defecto |
| dbonillaS | `eth1` | 192.168.56.110/24 | **red del subject** |
| dbonillaS | `flannel.1` | 10.42.0.0/32 | túnel VXLAN 1 (UDP 8472) por eth1, MTU 1450 |
| dbonillaS | `cni0` | 10.42.0.1/24 | puente donde se enchufan los pods del nodo |
| dbonillaSW | `eth0` | 192.168.121.160/24 | gestión de Vagrant (NAT, DHCP); ruta por defecto |
| dbonillaSW | `eth1` | 192.168.56.111/24 | **red del subject** |
| dbonillaSW | `flannel.1` | 10.42.1.0/32 | túnel VXLAN 1 (UDP 8472) por eth1, MTU 1450 |
| dbonillaSW | `cni0` | 10.42.1.1/24 | puente donde se enchufan los pods del nodo |

### Redes de libvirt en el host

| Red | Bridge | IP del host | Modo | DHCP |
|---|---|---|---|---|
| p10 | `virbr2` | 192.168.56.1 | nat | dhcp |
| vagrant-libvirt | `virbr1` | 192.168.121.1 | nat | dhcp |

### Pods

| Namespace | Pod | Nodo | IP | Estado |
|---|---|---|---|---|
| kube-system | `helm-install-traefik-pb2qp` | dbonillas |  | Completed |
| kube-system | `helm-install-traefik-crd-m8s9c` | dbonillasw |  | Completed |
| kube-system | `svclb-traefik-bb2986a8-7qzhz` | dbonillas | 10.42.0.9 | Running |
| kube-system | `coredns-77ccd57875-hddf8` | dbonillas | 10.42.0.11 | Running |
| kube-system | `metrics-server-648b5df564-qpdcb` | dbonillas | 10.42.0.10 | Running |
| kube-system | `local-path-provisioner-957fdf8bc-k9l4l` | dbonillasw | 10.42.1.10 | Running |
| kube-system | `svclb-traefik-bb2986a8-krnfb` | dbonillasw | 10.42.1.9 | Running |
| kube-system | `traefik-64f55bb67d-rjkth` | dbonillasw | 10.42.1.11 | Running |

### Services

| Namespace | Service | Tipo | ClusterIP | Puertos | Entrada externa |
|---|---|---|---|---|---|
| default | kubernetes | ClusterIP | 10.43.0.1 | 443/TCP | - |
| kube-system | kube-dns | ClusterIP | 10.43.0.10 | 53/UDP, 53/TCP, 9153/TCP | - |
| kube-system | metrics-server | ClusterIP | 10.43.58.2 | 443/TCP | - |
| kube-system | traefik | LoadBalancer | 10.43.88.82 | 80/TCP, 443/TCP | 192.168.56.110,192.168.56.111 |
