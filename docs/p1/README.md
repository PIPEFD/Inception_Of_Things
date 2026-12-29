# Documentación de la versión de p1 de Cristian (cbustama)

Estos ficheros vienen de `p1/docs/` de la rama `p1_cbustama` (commit
`aba8ad3`) y se integraron en `feat/p1` con un merge. Se movieron aquí para
que la carpeta evaluada `p1/` contenga solo lo que se ejecuta.

**Describen su versión, no la que hay ahora en `p1/`.** En particular:

- Su versión usa Rocky 10 (x86, libvirt), 2048 MB en el server y un
  `p1/Makefile` con `tools/` (`host.sh`, `lint.sh`, `verify.sh`, `down.sh`).
- `p1/Makefile` y `p1/tools/` **no** se integraron. Siguen en la historia
  (rama `p1_cbustama`). Motivos:
  - duplicaban el `Makefile` raíz y `make p1-check`;
  - `host.sh` instala paquetes con `apt`, y en el campus no hay sudo.
- Lo que sí está en el `p1/` actual sale en buena parte de su código:
  - interfaz detectada por la IP;
  - `config.yaml`;
  - token de agente creado con `File::EXCL`;
  - esperas con límite (`waiting`);
  - `INSTALL_K3S_SKIP_START` + `--no-block`.

Ideas de `tools/` pendientes de llevar al `Makefile` raíz:

- que `make p1-down` borre también el token;
- un `make lint` (Vagrantfile, scripts, permisos);
- exigir Vagrant ≥ 2.4.

El contrato común entre versiones está en [`../contrato.md`](../contrato.md).
