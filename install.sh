#!/usr/bin/env bash
# ==============================================================================
# eco-ini — Bootstrap público del ecosistema (Termux puro, cero secretos)
# Uso: curl -sL https://raw.githubusercontent.com/nube50/eco-ini/main/install.sh | bash
# ==============================================================================
set -euo pipefail

DISCO_REPO="https://github.com/nube50/disco-ecosistema.git"
CORE_REPO="https://github.com/nube50/core-agy-tel.git"
DISCO_DIR="/sdcard/DISCO-ECOSISTEMA"
if [ -d "/data/data/com.termux/files/home" ]; then
  CORE_DIR="/data/data/com.termux/files/home/core-agy-tel"
else
  CORE_DIR="$HOME/core-agy-tel"
fi
ACTION=""

for arg in "$@"; do
  case "$arg" in
    --only-red|--red) ACTION="1" ;;
    --only-core|--core) ACTION="2" ;;
    --both|--all) ACTION="3" ;;
    --help|-h)
      echo "Uso: bash install.sh [--only-red | --only-core | --both]"
      exit 0
      ;;
  esac
done

log() { echo "[eco-ini] $*"; }
warn() { echo "[eco-ini][AVISO] $*" >&2; }
die() { echo "[eco-ini][ERROR] $*" >&2; exit 1; }

# Lectura segura desde /dev/tty cuando el script corre por pipe (curl | bash)
ask_tty() {
  local prompt="$1" var_name="$2" secret="${3:-0}" val=""
  if [ -r /dev/tty ]; then
    if [ "$secret" = "1" ]; then
      read -r -s -p "$prompt" val </dev/tty || true
      echo "" >/dev/tty
    else
      read -r -p "$prompt" val </dev/tty || true
    fi
  else
    if [ "$secret" = "1" ]; then
      read -r -s -p "$prompt" val || true
      echo ""
    else
      read -r -p "$prompt" val || true
    fi
  fi
  printf -v "$var_name" '%s' "$val"
}

retry_cmd() {
  local intento=1 max=3 espera
  while [ "$intento" -le "$max" ]; do
    if "$@"; then
      return 0
    fi
    if [ "$intento" -lt "$max" ]; then
      espera=$((2 ** intento))
      warn "Reintentando ($intento/$max) en ${espera}s: $*"
      sleep "$espera"
    fi
    intento=$((intento + 1))
  done
  return 1
}

ensure_pkgs() {
  local need=() pkg_bin
  for pkg_bin in git curl openssl tar gzip; do
    command -v "$pkg_bin" >/dev/null 2>&1 || need+=("$pkg_bin")
  done
  if [ "${#need[@]}" -eq 0 ]; then
    return 0
  fi
  if command -v pkg >/dev/null 2>&1; then
    log "Instalando dependencias en Termux: ${need[*]}..."
    retry_cmd pkg update -y || warn "pkg update falló; continuando con caché local."
    retry_cmd pkg install -y "${need[@]}" || die "No se pudieron instalar: ${need[*]}"
  elif command -v apt-get >/dev/null 2>&1; then
    log "Instalando dependencias: ${need[*]}..."
    retry_cmd apt-get update -qq || true
    DEBIAN_FRONTEND=noninteractive retry_cmd apt-get install -y -qq "${need[@]}" || die "No se pudieron instalar: ${need[*]}"
  else
    die "Faltan comandos requeridos: ${need[*]}"
  fi
}

github_auth_ok() {
  if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
    gh auth setup-git >/dev/null 2>&1 || true
    return 0
  fi
  if GIT_TERMINAL_PROMPT=0 timeout 12 git ls-remote --exit-code "$DISCO_REPO" HEAD >/dev/null 2>&1; then
    return 0
  fi
  if GIT_TERMINAL_PROMPT=0 timeout 12 git ls-remote --exit-code "$CORE_REPO" HEAD >/dev/null 2>&1; then
    return 0
  fi
  return 1
}

auth_github() {
  if github_auth_ok; then
    log "Autenticación GitHub ya activa."
    return 0
  fi

  local attempt=1 choice="" pat=""
  while [ "$attempt" -le 3 ]; do
    echo ""
    log "Se requiere acceso a repos privados de GitHub (intento $attempt/3):"
    echo "  a) GitHub CLI web (gh auth login)"
    echo "  b) Personal Access Token (PAT) guardado en ~/.git-credentials"
    ask_tty "Elige método [a/b] (default a): " choice
    choice="${choice:-a}"

    case "$choice" in
      a|A|1)
        if ! command -v gh >/dev/null 2>&1; then
          if command -v pkg >/dev/null 2>&1; then
            retry_cmd pkg install -y gh || warn "No se pudo instalar gh."
          else
            warn "gh no está disponible; usa opción b (PAT)."
          fi
        fi
        if command -v gh >/dev/null 2>&1; then
          if [ -r /dev/tty ]; then
            gh auth login -p https -w </dev/tty && gh auth setup-git >/dev/null 2>&1 || true
          else
            gh auth login -p https -w && gh auth setup-git >/dev/null 2>&1 || true
          fi
        fi
        ;;
      b|B|2)
        ask_tty "Pega tu GitHub PAT (oculto): " pat 1
        if [ -z "$pat" ]; then
          warn "Token vacío."
        else
          umask 077
          touch "$HOME/.git-credentials"
          chmod 600 "$HOME/.git-credentials"
          # Reemplazar entrada previa de github.com si existe
          grep -v '@github\.com$' "$HOME/.git-credentials" > "$HOME/.git-credentials.tmp" 2>/dev/null || true
          printf 'https://x-access-token:%s@github.com\n' "$pat" >> "$HOME/.git-credentials.tmp"
          mv -f "$HOME/.git-credentials.tmp" "$HOME/.git-credentials"
          chmod 600 "$HOME/.git-credentials"
          git config --global credential.helper store
          unset pat
        fi
        ;;
      *)
        warn "Opción inválida: $choice"
        ;;
    esac

    if github_auth_ok; then
      log "GitHub autenticado correctamente."
      return 0
    fi
    warn "Aún sin acceso verificado a repos privados."
    attempt=$((attempt + 1))
  done

  die "No se pudo autenticar en GitHub tras 3 intentos."
}

ensure_storage() {
  if [ -d "/sdcard" ] && [ -w "/sdcard" ]; then
    return 0
  fi
  if command -v termux-setup-storage >/dev/null 2>&1; then
    log "Solicitando permiso de almacenamiento Android..."
    echo "   → Acepta la ventana de permiso que aparecerá en pantalla."
    termux-setup-storage >/dev/null 2>&1 || true
    local _dummy=""
    ask_tty "Presiona Enter cuando hayas aceptado el permiso de almacenamiento..." _dummy
  fi
  if [ ! -d "/sdcard" ] || [ ! -w "/sdcard" ]; then
    die "/sdcard no está accesible o sin permiso de escritura. Activa permisos de almacenamiento para Termux."
  fi
}

ensure_safe_dir() {
  local dir="$1" d
  local -a dirs=("$dir")
  if [ "$dir" = "/sdcard/DISCO-ECOSISTEMA" ]; then
    dirs+=("/mnt/sdcard/DISCO-ECOSISTEMA" "/storage/emulated/0/DISCO-ECOSISTEMA")
  fi
  for d in "${dirs[@]}"; do
    if ! git config --global --get-all safe.directory 2>/dev/null | grep -Fxq "$d"; then
      git config --global --add safe.directory "$d" 2>/dev/null || true
    fi
  done
}

clone_or_update() {
  local url="$1" dest="$2"
  ensure_safe_dir "$dest"
  if [ -d "$dest/.git" ]; then
    log "Actualizando repo existente en $dest..."
    retry_cmd git -C "$dest" pull --rebase || warn "pull falló en $dest; usando copia local."
  elif [ -d "$dest" ] && [ "$(ls -A "$dest" 2>/dev/null | wc -l)" -gt 0 ]; then
    warn "$dest ya existe y no es un repo git; se clona en respaldo temporal."
    local tmp_clone
    tmp_clone="$(mktemp -d "$HOME/.eco-clone.XXXXXX")"
    retry_cmd git clone "$url" "$tmp_clone/repo" || { rm -rf "$tmp_clone"; die "Fallo clonando $url"; }
    cp -rn "$tmp_clone/repo/." "$dest/" 2>/dev/null || cp -r "$tmp_clone/repo/." "$dest/"
    cp -rf "$tmp_clone/repo/.git" "$dest/.git"
    [ -f "$tmp_clone/repo/.gitignore" ] && cp -f "$tmp_clone/repo/.gitignore" "$dest/.gitignore"
    rm -rf "$tmp_clone"
  else
    mkdir -p "$(dirname "$dest")"
    log "Clonando $url → $dest..."
    retry_cmd git clone "$url" "$dest" || die "No se pudo clonar $url"
  fi
}

run_only_red() {
  ensure_storage
  clone_or_update "$DISCO_REPO" "$DISCO_DIR"
  if [ -f "$DISCO_DIR/rescate-red.sh" ]; then
    log "Ejecutando rescate-red.sh..."
    if [ -r /dev/tty ]; then
      bash "$DISCO_DIR/rescate-red.sh" </dev/tty
    else
      bash "$DISCO_DIR/rescate-red.sh"
    fi
  else
    warn "No se encontró $DISCO_DIR/rescate-red.sh"
  fi
}

run_only_core() {
  clone_or_update "$CORE_REPO" "$CORE_DIR"
  if [ -f "$CORE_DIR/restore.sh" ]; then
    log "Ejecutando restore.sh --all..."
    if [ -r /dev/tty ]; then
      bash "$CORE_DIR/restore.sh" --all </dev/tty
    else
      bash "$CORE_DIR/restore.sh" --all
    fi
  else
    die "No se encontró $CORE_DIR/restore.sh"
  fi
}

main() {
  echo "=============================================="
  echo "  eco-ini — Restauración del Ecosistema"
  echo "=============================================="
  ensure_pkgs
  auth_github

  if [ -z "$ACTION" ]; then
    echo ""
    echo "Selecciona qué deseas restaurar:"
    echo "  1) Solo Red/Disco (2 min)"
    echo "     → Clona DISCO-ECOSISTEMA en /sdcard/DISCO-ECOSISTEMA y corre rescate-red.sh"
    echo "  2) Ecosistema completo"
    echo "     → Clona core-agy-tel en ~/core-agy-tel y corre restore.sh --all"
    echo "  3) Ambos (Red/Disco + Ecosistema completo)"
    echo ""
    ask_tty "Opción [1/2/3] (default 3): " ACTION
    ACTION="${ACTION:-3}"
  fi

  case "$ACTION" in
    1) run_only_red ;;
    2) run_only_core ;;
    3) run_only_red; run_only_core ;;
    *) die "Opción inválida: $ACTION (usa 1, 2 o 3)" ;;
  esac

  log "Proceso eco-ini finalizado."
}

main "$@"
