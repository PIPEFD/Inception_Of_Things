# 4. Estrategia de solución

Seis ideas ordenan nuestro diseño.

## Una misma base para las dos versiones

Todo lo que se evalúa se ejecuta dentro de una máquina Ubuntu x86 capaz de crear máquinas virtuales en su interior. Esa máquina es el suelo común. Lo que ocurre de ahí hacia dentro es idéntico en `azure` y en `local`, así que defendemos un solo proyecto.

## Las versiones solo se distinguen en cómo se consigue esa máquina

En `azure`, Terraform crea la instancia y nuestro ordenador le da órdenes a distancia. En `local`, la máquina virtual ya existe en el propio ordenador y damos las órdenes desde dentro. El diagrama de [despliegue](07-vista-de-despliegue.md) muestra las dos situaciones.

## Un único punto de entrada

Quien llega al repositorio usa `make` y elige versión. No necesita conocer Terraform, Ansible ni Vagrant para desplegar, aunque sí para explicar lo que ocurre.

## Comprobar antes de actuar, y arreglar lo que falte

Antes de desplegar, el proyecto mira si la máquina cumple los requisitos. Si falta algo, lo dice y lo instala. Las instrucciones de instalación son las mismas en las dos versiones, para que no se desincronicen.

## Versiones fijadas

Instalamos cada herramienta en una versión concreta, anotada en un único sitio. Antes de entregar las actualizamos a la última disponible y volvemos a probar todo. Así cumplimos lo que pide el subject el día de la defensa y dejamos algo reconstruible después.

## No depender de lo que tiene fecha de caducidad

Lo que depende de un servicio con fecha de cierre conocida lo sustituimos por una fuente que mantenga la propia distribución o que controlemos nosotros. El primer caso es el box de Vagrant: su registro público cierra el 31 de diciembre de 2026 y la versión 4.1 del subject ya exige indicar otra procedencia.

## Cómo responde cada idea a las metas

| Meta | Ideas que la sostienen |
|---|---|
| Se puede defender | Una misma base, un único punto de entrada |
| Se puede reconstruir | Comprobar y arreglar, versiones fijadas |
| Dura | Versión `local`, versiones fijadas, nada con fecha de caducidad |
| Lo ejecuta otra persona | Un único punto de entrada, comprobar y arreglar |
| No expone nada | Los secretos de Azure no intervienen en la versión `local` |
