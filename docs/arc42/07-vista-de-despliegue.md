# 7. Vista de despliegue

Esta sección responde a una sola pregunta: en qué máquina vive cada pieza.

## Por pisos: del ordenador al contenedor

![Por pisos: del ordenador al contenedor](img/pisos.svg)

Este diagrama sigue a una aplicación de p2. Las placas están apiladas, y cada una vive dentro de la que tiene debajo.

| Piso | Qué es | Quién lo crea |
|---|---|---|
| 1 | Ordenador x86, del campus o nuestro | Ya existe |
| 2 | Máquina virtual Ubuntu x86 | Nosotros, con el programa de máquinas virtuales que tenga el ordenador. En Windows es el propio WSL2 |
| 3 | KVM y libvirt | Ansible |
| 4 | Máquina virtual `<login>S` | Vagrant |
| 5 | K3s | El script de `p2/scripts` |
| 6 | Pod | Kubernetes, a partir de los ficheros de `p2/confs` |
| 7 | Contenedor | containerd, dentro del pod |

Los pisos 2 y 4 son dos máquinas virtuales, una dentro de la otra. A eso se le llama virtualización anidada, y no todos los programas de máquinas virtuales la permiten. Es lo primero que tenemos que comprobar en el campus ([riesgo R6](11-riesgos-y-deuda.md#riesgos)).

## Qué hay dentro de la máquina virtual

![Despliegue](img/despliegue.png)

El puesto de mando está dentro de la misma máquina virtual que el resto. No hay nada fuera salvo el ordenador que la aloja.

## Dónde puede ejecutarse

| Ordenador | Qué hace de máquina virtual | Estado |
|---|---|---|
| Ubuntu del campus, sin permisos de administrador | Una máquina virtual Ubuntu creada con el programa que tenga instalado el campus | Por confirmar: qué programa hay y si permite virtualización anidada. Es la comprobación más urgente, porque la defensa depende de ella |
| Windows con WSL2 | El propio WSL2, que ya es una máquina virtual | Por probar. La virtualización anidada funciona en el ordenador de uno de nosotros, pero aún no hemos levantado ninguna máquina con Vagrant, y no hay casos publicados de Vagrant con libvirt dentro de WSL2 |
| Linux propio con permisos de administrador | Una máquina virtual Ubuntu, o el propio sistema | Por probar |
| Mac con procesador Apple | Ninguna opción x86 a velocidad normal | Fuera de alcance. Hasta diciembre lo cubría la versión `azure`. Falta decidir dónde trabaja el que de los dos usa un Mac ([riesgo R14](11-riesgos-y-deuda.md#riesgos)) |

## Dos avisos

p1 y p2 no pueden estar encendidas a la vez. El server de p1 y la máquina de p2 usan la misma dirección, `192.168.56.110`, porque así lo fija el subject.

El bonus necesita más memoria que todo lo demás junto. La documentación de GitLab da 6 GB como mínimo absoluto y 10 GB como recomendado para una instalación pequeña. Lo probaremos en un ordenador aparte de 16 GB, y tenemos que averiguar cuánta memoria tienen los ordenadores del campus.

## Preguntas para investigar

1. ¿Qué comparte un contenedor con la máquina que lo aloja que una máquina virtual no comparte?
2. En p3 no hay piso 4: K3d no usa máquinas virtuales. ¿Cómo quedarían entonces los pisos de la aplicación de p3?
3. ¿Qué hace falta para que una máquina virtual pueda crear otras dentro? ¿Cómo lo compruebas antes de empezar?
4. Si trabajas en WSL2, ¿puedes abrir desde el navegador de Windows una aplicación que vive en `192.168.56.110`? ¿Por qué?
