# 6. Vista de ejecución

Los diagramas anteriores muestran qué piezas hay. Estos muestran qué ocurre y en qué orden. Los números de cada flecha indican el paso.

## De `make` al proyecto desplegado

![Recorrido: de make al proyecto desplegado](img/flujo_make.png)

El recorrido empieza dentro de la máquina base, que ya está creada.

Hoy el Makefile todavía está escrito para Azure: entra por SSH en la instancia y reparte los pasos en `make infra`, `make provision` y `make p1 p2 p3`. Adaptarlo para que se ejecute dentro de la propia máquina está anotado como [deuda D3](11-riesgos-y-deuda.md#deuda-técnica).

Preguntas para investigar:

1. Si el paso 2 encuentra que falta algo y lo instala, ¿cómo te enteras de qué ha cambiado en tu máquina?
2. ¿Qué pasos se pueden repetir sin efectos secundarios y cuáles no?
3. p1 y p2 usan la misma dirección, `192.168.56.110`. ¿Qué implica eso para el orden de los pasos 4 y 5?

## Una petición en p2

![Recorrido: una petición en p2](img/flujo_peticion.png)

Este es el recorrido de una petición a `app2.com`. Es la comprobación principal de p2.

Preguntas para investigar:

1. En el paso 1 la petición va a una dirección IP, no a un nombre. ¿Dónde viaja entonces el nombre `app2.com`?
2. En el paso 4, ¿con qué criterio se elige una de las tres copias?
3. ¿Cómo comprobarías que las tres copias están recibiendo peticiones?

## Cambiar de v1 a v2 en p3

![Recorrido: cambiar de v1 a v2](img/flujo_gitops.png)

Esta es la demostración central de p3. Nadie toca el clúster: el único gesto humano es el paso 1.

Preguntas para investigar:

1. Entre el paso 1 y el paso 2 puede pasar un rato. ¿De qué depende y cómo se acorta durante una defensa?
2. En el paso 3, ¿cómo llama Argo CD al estado en el que Git y el clúster no coinciden?
3. Si alguien cambia la aplicación a mano con `kubectl`, sin pasar por Git, ¿qué hace Argo CD? ¿De qué opción depende?
4. En el paso 5, ¿quién descarga la imagen: Argo CD, Kubernetes o Docker?
5. En el bonus este mismo recorrido cambia en un solo punto. ¿Cuál?
