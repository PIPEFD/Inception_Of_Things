# 12. Glosario

Una línea por término, para poder seguir el documento. Profundizar en cada uno es parte de nuestra preparación de la defensa.

## Máquinas y virtualización

| Término | Qué es |
|---|---|
| Máquina virtual | Un ordenador simulado dentro de otro, con su propio sistema operativo |
| Virtualización anidada | Crear una máquina virtual dentro de otra máquina virtual |
| KVM | La parte de Linux que permite ejecutar máquinas virtuales a velocidad casi normal |
| libvirt | El programa que gestiona las máquinas virtuales de KVM: las crea, las arranca y les da red |
| x86 y ARM | Dos familias de procesadores. Un programa hecho para una no funciona directamente en la otra |
| Instancia | El nombre que Azure da a una máquina virtual alquilada. Aparece en las decisiones de la etapa con Azure |
| WSL2 | Una máquina virtual con Linux que Windows trae integrada |

## Vagrant

| Término | Qué es |
|---|---|
| Vagrant | Herramienta que crea máquinas virtuales a partir de un fichero de texto |
| Vagrantfile | Ese fichero de texto: describe cuántas máquinas hay y cómo es cada una |
| Proveedor | El programa que ejecuta de verdad las máquinas que Vagrant pide. Aquí, libvirt |
| Box | La imagen de sistema operativo a partir de la cual Vagrant crea una máquina |

## Kubernetes

| Término | Qué es |
|---|---|
| Contenedor | Un programa empaquetado con todo lo que necesita, aislado del resto de la máquina |
| Imagen | La plantilla a partir de la cual se arranca un contenedor |
| Kubernetes | Sistema que reparte contenedores entre varias máquinas y los mantiene en marcha |
| Clúster | El conjunto de máquinas que Kubernetes gestiona como una sola |
| Nodo | Cada una de las máquinas de un clúster |
| K3s | Una versión ligera de Kubernetes que cabe en un solo programa |
| Server y agent | Los dos papeles de una máquina en K3s. El server dirige el clúster. El agent ejecuta lo que el server le encarga |
| kubectl | El programa de terminal con el que se consulta y se dan órdenes a un clúster |
| Pod | La unidad más pequeña que Kubernetes arranca: uno o varios contenedores que van juntos |
| Deployment | Objeto que dice qué imagen ejecutar y cuántas copias mantener |
| Réplica | Cada una de las copias de un mismo pod |
| Service | Objeto que da una dirección fija a un grupo de pods |
| Ingress | Objeto con las reglas que deciden a qué Service va cada petición que llega de fuera |
| Controlador de Ingress | El programa que lee esas reglas y las aplica. Sin él, un Ingress no hace nada |
| Traefik | El controlador de Ingress que K3s instala de serie |
| Namespace | Una carpeta lógica dentro del clúster para separar unas cosas de otras |
| Manifiesto | El fichero de texto que describe un objeto de Kubernetes |
| Host | El nombre de sitio web que acompaña a una petición. Permite que varias aplicaciones compartan una misma dirección IP |

## K3d, Argo CD y GitLab

| Término | Qué es |
|---|---|
| Docker | Programa que ejecuta contenedores en una máquina |
| K3d | Herramienta que monta un clúster de K3s usando contenedores Docker en lugar de máquinas virtuales |
| Docker Hub | Almacén público de imágenes de contenedores |
| Argo CD | Programa que mantiene el clúster igual que lo que está escrito en un repositorio de Git |
| GitOps | Forma de trabajar en la que Git es la única fuente de verdad de lo que debe estar desplegado |
| Sincronizar | Lo que hace Argo CD cuando aplica al clúster lo que dice Git |
| Helm | Gestor de paquetes de Kubernetes. Un paquete se llama chart |
| GitLab | Plataforma para alojar repositorios de Git, como GitHub, que se puede instalar en un servidor propio |

## Herramientas del puesto de mando

| Término | Qué es |
|---|---|
| Make | Programa que ejecuta listas de pasos definidas en un fichero llamado Makefile |
| Terraform | Herramienta que crea recursos en la nube a partir de ficheros de texto. La usamos para crear la instancia de Azure hasta que retiramos esa versión |
| Ansible | Herramienta que instala y configura programas en una máquina a partir de ficheros de texto |
| Rol de Ansible | Un bloque de instrucciones de Ansible dedicado a una sola cosa, por ejemplo instalar Docker |
| Vault de Ansible | Fichero cifrado donde Ansible guarda secretos |
| SSH | La forma habitual de entrar en otra máquina por la red y ejecutar órdenes en ella |
| Túnel SSH | Usar una conexión SSH para ver en tu ordenador una página que solo existe en la otra máquina |

## Proyecto

| Término | Qué es |
|---|---|
| Subject | El enunciado oficial del proyecto de 42 |
| Defensa | La evaluación en vivo ante otros estudiantes de 42 |
| RNCP | El registro francés de títulos profesionales. Presentamos este trabajo también para un título de nivel 7 |
| arc42 | La plantilla de doce secciones que sigue este documento |
| Modelo C4 | Forma de dibujar un sistema en cuatro niveles de detalle: contexto, contenedores, componentes y código |
| ADR | Registro de una decisión de arquitectura: qué se eligió y por qué |
