# minor_changes

# Cambios pequeños

Una sola tabla para los archivos que apenas cambian.

| Archivo | Cambio | Por qué |
|---------|--------|---------|
| confs/app3.yaml | Igual que app1.yaml salvo el nombre y el MESSAGE | Es la app de la regla sin host del Ingress |
| tools/down.sh | Ya no borra ningún token | En p2 no hay agente, así que no se genera token |
| tools/lint.sh | Lista `YAML_FILES` y función `lint_yaml`; los `*.yaml` entran en el aviso de archivos sin revisar | Los YAML se validan con yamllint antes del up: así salió el `---` que faltaba en el Ingress |
| tools/host.sh | `yamllint` en PKGS, memoria recomendada de 3 GB y los textos pasan de p1 a p2 | `make lint` necesita yamllint; la VM usa 2 GB y hay que dejar margen al host |
| tools/help.txt | Textos de p2 y chuleta con `kubectl -n 42` y el túnel socat | Los comandos que más uso para mirar las apps y abrirlas desde Windows |

El Makefile y `tools/lib.sh` son iguales que en p1: ver el documento de p1.