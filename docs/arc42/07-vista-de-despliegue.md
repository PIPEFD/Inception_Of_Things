# 7. Vista de despliegue

Esta sección responde a una sola pregunta: en qué máquina vive cada pieza.

## Por pisos: de Azure al contenedor

![Por pisos: de Azure al contenedor](img/pisos.svg)

Este diagrama sigue a una aplicación de p2 en la versión `azure`. Las placas están apiladas, y cada una vive dentro de la que tiene debajo.

| Piso | Qué es | Quién lo crea |
|---|---|---|
| 1 | Azure | Microsoft |
| 2 | Instancia Ubuntu x86 | Terraform |
| 3 | KVM y libvirt | Ansible |
| 4 | Máquina virtual `<login>S` | Vagrant |
| 5 | K3s | El script de `p2/scripts` |
| 6 | Pod | Kubernetes, a partir de los ficheros de `p2/confs` |
| 7 | Contenedor | containerd, dentro del pod |

En la versión `local`, los pisos 1 y 2 se sustituyen por el propio ordenador y una máquina virtual Ubuntu. Del piso 3 hacia dentro no cambia nada.

Los pisos 2 y 4 son dos máquinas virtuales, una dentro de la otra. A eso se le llama virtualización anidada, y no todas las máquinas la permiten. En Azure solo la ofrecen algunas familias de instancias, como recoge la [decisión 3](../decisiones.md).

## Versión azure

![Despliegue: versión azure](img/despliegue_azure.png)

Nuestro ordenador solo da órdenes. Todo lo que se evalúa ocurre dentro de la instancia, a la que se llega por SSH.

## Versión local

![Despliegue: versión local](img/despliegue_local.png)

El puesto de mando está dentro de la misma máquina virtual que el resto. No hay nada fuera salvo el ordenador que la aloja.

## Qué cambia entre las dos versiones

| Aspecto | `azure` | `local` |
|---|---|---|
| Quién crea la máquina Ubuntu | Terraform | Quien use el proyecto, con el programa de máquinas virtuales que tenga |
| Desde dónde se dan las órdenes | Desde nuestro ordenador, por SSH | Desde dentro de la máquina |
| Cuenta de Azure | Necesaria | No interviene |
| Secretos | Credenciales de Azure, fuera del repositorio | Ninguno |
| Coste | Por hora de uso | Ninguno |
| Cómo se ven las aplicaciones en un navegador | A través de un túnel SSH | Desde la propia máquina |
| Lo que hay de KVM hacia dentro | Igual | Igual |

## Dónde puede ejecutarse la versión local

| Ordenador | Qué hace de máquina virtual | Estado |
|---|---|---|
| Ubuntu del campus, sin permisos de administrador | Una máquina virtual Ubuntu creada con el programa que tenga instalado el campus | Por confirmar: qué programa hay y si permite virtualización anidada |
| Windows con WSL2 | El propio WSL2, que ya es una máquina virtual | Por probar. El ordenador de uno de nosotros cumple los requisitos, pero no hay casos publicados de Vagrant con libvirt dentro de WSL2 |
| Linux propio con permisos de administrador | Una máquina virtual Ubuntu, o el propio sistema | Por probar |
| Mac con procesador Apple | Ninguna opción x86 a velocidad normal | Fuera de alcance. Para eso está la versión `azure` |

## Dos avisos

p1 y p2 no pueden estar encendidas a la vez. El server de p1 y la máquina de p2 usan la misma dirección, `192.168.56.110`, porque así lo fija el subject.

El bonus necesita más memoria que todo lo demás junto. La documentación de GitLab da 6 GB como mínimo absoluto y 10 GB como recomendado para una instalación pequeña. Lo probaremos en un ordenador aparte de 16 GB.

## Preguntas para investigar

1. ¿Qué comparte un contenedor con la máquina que lo aloja que una máquina virtual no comparte?
2. En p3 no hay piso 4: K3d no usa máquinas virtuales. ¿Cómo quedarían entonces los pisos de la aplicación de p3?
3. ¿Qué hace falta para que una máquina virtual pueda crear otras dentro? ¿Cómo lo compruebas antes de empezar?
4. En la versión `azure`, la dirección `192.168.56.110` no es visible desde tu ordenador. ¿Por qué, y cómo se resuelve durante la defensa?
