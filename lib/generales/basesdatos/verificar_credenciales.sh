#!/bin/bash
# verificar_credenciales.sh — Verifica usuario+contraseña contra databases/<tenant>/seguridad.fdb
# Uso:     verificar_credenciales.sh <tenant> <usuario> <contraseña>
# Ejemplo: verificar_credenciales.sh cluny admin 1234
#
# Códigos de salida:
#   0  credenciales válidas (usuario existe, contraseña correcta y activo)
#   1  contraseña incorrecta o usuario inactivo
#   2  usuario inexistente
#   3  tenant o BD de seguridad inexistente
#   4  error de uso o de entorno (ISC_PASSWORD sin definir)
#   5  error de Firebird/isql (conexión o SQL)
#
# La contraseña NUNCA se imprime ni queda en la línea de comandos de isql:
# la autenticación al servidor va por ISC_USER/ISC_PASSWORD del entorno, igual que hace la API Dart.
set -u
umask 077

ISQL="${ISQL:-/opt/firebird/bin/isql}"                    # sobreescribible, para pruebas
RAIZ="${RAIZ:-/var/lib/firebird/vs_conta/databases}"      # idem

# 1) Argumentos
if [ $# -ne 3 ]; then
  echo "Uso: $0 <tenant> <usuario> <contraseña>" >&2
  exit 4
fi
TENANT="$1"
USUARIO="$2"
CLAVE="$3"

# 2) El tenant arma una ruta de archivo: whitelist estricta (anti path-traversal)
if [[ ! "$TENANT" =~ ^[a-z][a-z0-9_]{0,29}$ ]]; then
  echo "[XX] Nombre de tenant inválido: '$TENANT' (solo minúsculas, números y _)" >&2
  exit 4
fi

# 3) La BD de seguridad del tenant debe existir
BD="$RAIZ/$TENANT/seguridad.fdb"
if [ ! -f "$BD" ]; then
  echo "[XX] No existe la BD de seguridad: $BD" >&2
  exit 3
fi

# 4) Credenciales del servidor: del entorno o de /root/.vs_conta.env (para cron)
if [ -z "${ISC_PASSWORD:-}" ] && [ -f /root/.vs_conta.env ]; then
  . /root/.vs_conta.env
fi
if [ -z "${ISC_PASSWORD:-}" ]; then
  echo "[XX] ISC_PASSWORD no definida (exportala o creá /root/.vs_conta.env)" >&2
  exit 4
fi
export ISC_USER="${ISC_USER:-SYSDBA}"
export ISC_PASSWORD

# 5) Escapar comillas simples para el SQL (Firebird las duplica)
uSql="${USUARIO//\'/\'\'}"
cSql="${CLAVE//\'/\'\'}"

consulta="SELECT USR_IDENTI, USR_ACTIVO, USR_ADMINX, USR_IDEBDD,
       CASE WHEN USR_PASSWO = '$cSql' THEN 'S' ELSE 'N' END AS COINCIDE
  FROM USUARIOS
 WHERE USR_NOMBRE = '$uSql'"

# 6) Ejecutar (SET LIST ON: una línea "COLUMNA  valor" por campo, el mismo formato que lee la API)
salida=$(printf 'SET LIST ON;\nSET HEADING OFF;\nSET ECHO OFF;\n%s;\nQUIT;\n' "$consulta" \
           | "$ISQL" -q "127.0.0.1:$BD" 2>&1)
codigo=$?

if [ "$codigo" -ne 0 ]; then
  echo "[XX] Firebird/isql falló (exit $codigo):" >&2
  printf '%s\n' "$salida" >&2
  exit 5
fi

# 7) Interpretar la salida del LIST
valor() {  # valor <nombreDeColumna> <salidaCompleta> → devuelve el valor de esa columna
  printf '%s\n' "$2" | awk -v c="$1" '$1 == c { print $2 }'
}

if ! printf '%s\n' "$salida" | grep -q '^USR_IDENTI'; then
  echo "Tenant  : $TENANT"
  echo "Base    : $BD"
  echo "[XX] El usuario '$USUARIO' NO existe en la tabla USUARIOS"
  exit 2
fi

iIdenti=$(valor USR_IDENTI "$salida")
sActivo=$(valor USR_ACTIVO  "$salida")
sAdminx=$(valor USR_ADMINX  "$salida")
iIdeBdd=$(valor USR_IDEBDD  "$salida")
sCoincide=$(valor COINCIDE  "$salida")

echo "Tenant  : $TENANT"
echo "Base    : $BD"
echo "Usuario : $USUARIO (USR_IDENTI=$iIdenti, admin=$sAdminx, BD inicial=$iIdeBdd)"

if [ "$sCoincide" != "S" ]; then
  echo "[XX] Contraseña INCORRECTA"
  exit 1
fi
echo "[OK] Contraseña correcta (texto plano, etapa de pruebas)"

if [ "$sActivo" != "T" ]; then
  echo "[XX] El usuario está INACTIVO (USR_ACTIVO=$sActivo)"
  exit 1
fi
echo "[OK] Usuario activo"
echo "==> CREDENCIALES VÁLIDAS"
exit 0
