#!/usr/bin/env bash
# ==============================================================================
# ini-vps-eco.sh — Bootstrap público configurable para VPS cultura (cero secretos)
# Uso: curl -sL https://raw.githubusercontent.com/nube50/eco-ini/main/ini-vps-eco.sh | bash
# ==============================================================================
set -euo pipefail

VPS_REPO="https://github.com/nube50/cultura-respaldo.git"
VPS_DIR="/root/cultura-respaldo"
CRED_FILE="/root/.git-credentials"
SUDO=""
IS_CODESPACE=0
if [ -n "${CODESPACES:-}" ] || [ -n "${CODESPACE_NAME:-}" ]; then
  IS_CODESPACE=1
fi
if [ "$(id -u)" -ne 0 ]; then
  VPS_DIR="$HOME/cultura-respaldo"
  CRED_FILE="$HOME/.git-credentials"
  command -v sudo >/dev/null 2>&1 && SUDO="sudo"
fi

MODE_FLAG=""
SKIP_VERIFY=0
NEW_IP=""
VAULT_PASS=""
CF_TUNNEL_TOKEN_ARG=""
CF_QUICK_TUNNEL=0
EXTRA_ARGS=()

while [ "$#" -gt 0 ]; do
  case "$1" in
    --all)         MODE_FLAG="--all" ;;
    --only-vpn)    MODE_FLAG="--only-vpn" ;;
    --only-apps)   MODE_FLAG="--only-apps" ;;
    --pos-2apps)   MODE_FLAG="--pos-2apps" ;;
    --skip-vpn)    MODE_FLAG="--skip-vpn" ;;
    --codespace)   IS_CODESPACE=1 ;;
    --cf-quick-tunnel) CF_QUICK_TUNNEL=1 ;;
    --ip)
      [ "$#" -ge 2 ] || { echo "[ini-vps-eco][ERROR] Falta valor para --ip" >&2; exit 1; }
      NEW_IP="$2"
      shift
      ;;
    --vault-pass)
      [ "$#" -ge 2 ] || { echo "[ini-vps-eco][ERROR] Falta valor para --vault-pass" >&2; exit 1; }
      VAULT_PASS="$2"
      shift
      ;;
    --cf-tunnel-token)
      [ "$#" -ge 2 ] || { echo "[ini-vps-eco][ERROR] Falta valor para --cf-tunnel-token" >&2; exit 1; }
      CF_TUNNEL_TOKEN_ARG="$2"
      shift
      ;;
    --no-sessions) EXTRA_ARGS+=("--no-sessions") ;;
    --skip-verify) SKIP_VERIFY=1 ;;
    --help|-h)
      cat <<'EOF'
Uso: bash ini-vps-eco.sh [--all | --only-vpn | --only-apps | --pos-2apps | --skip-vpn] [opciones]
  --all                    Todo completo (Apps POS + v2ray/x-ui + qwen)
  --only-vpn               Solo VPN (deja x-ui/v2ray con usuario actual corriendo)
  --only-apps              Solo Apps POS (tenampa, jmbar, tenampa-club)
  --pos-2apps              Solo 2 Apps POS producción (bar50 + jmbar, VPS o Codespace)
  --skip-vpn               Todo excepto x-ui/v2ray/stunnel/ws-epro
  --codespace              Fuerza modo GitHub Codespaces (auto-detectado si CODESPACE_NAME existe)
  --cf-tunnel-token <TOK>  Token de túnel Cloudflare (para --pos-2apps)
  --cf-quick-tunnel        Túnel rápido trycloudflare.com sin token (para --pos-2apps)
  --vault-pass <PASS>      Clave de vps-vault.enc (para --pos-2apps)
  --ip <IP>                IP pública destino (usado con --pos-2apps en VPS)
  --no-sessions            Omite sesiones agy/qwen de GitHub Release
  --skip-verify            Omite verify-vps-restore.sh al final
EOF
      exit 0
      ;;
  esac
  shift
done

log()  { echo "[ini-vps-eco] $*"; }
warn() { echo "[ini-vps-eco][AVISO] $*" >&2; }
die()  { echo "[ini-vps-eco][ERROR] $*" >&2; exit 1; }

if [ "$(id -u)" -ne 0 ] && [ "$IS_CODESPACE" -eq 0 ]; then
  die "Este script debe ejecutarse como root en el VPS destino (o usa --pos-2apps --codespace en Codespaces)."
fi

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

ensure_base_pkgs() {
  local need=() cmd
  for cmd in git curl openssl tar gzip zstd jq; do
    command -v "$cmd" >/dev/null 2>&1 || need+=("$cmd")
  done
  [ "${#need[@]}" -eq 0 ] && return 0

  if command -v apt-get >/dev/null 2>&1; then
    log "Instalando dependencias base: ${need[*]}..."
    retry_cmd $SUDO apt-get update -qq || warn "apt-get update falló; continuando."
    DEBIAN_FRONTEND=noninteractive retry_cmd $SUDO apt-get install -y -qq "${need[@]}" ca-certificates || \
      die "No se pudieron instalar dependencias base: ${need[*]}"
  else
    die "Faltan comandos requeridos (${need[*]}) y no se detectó apt-get."
  fi
}

install_gh_if_missing() {
  command -v gh >/dev/null 2>&1 && return 0
  log "Instalando GitHub CLI (gh)..."
  if command -v apt-get >/dev/null 2>&1; then
    $SUDO mkdir -p -m 755 /etc/apt/keyrings
    curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
      | $SUDO tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null
    $SUDO chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
      | $SUDO tee /etc/apt/sources.list.d/github-cli.list >/dev/null
    retry_cmd $SUDO apt-get update -qq
    DEBIAN_FRONTEND=noninteractive retry_cmd $SUDO apt-get install -y -qq gh
  else
    die "No se pudo instalar gh automáticamente."
  fi
}

github_auth_ok() {
  if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
    gh auth setup-git >/dev/null 2>&1 || true
    return 0
  fi
  if GIT_TERMINAL_PROMPT=0 timeout 12 git ls-remote --exit-code "$VPS_REPO" HEAD >/dev/null 2>&1; then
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
    log "Acceso requerido a nube50/cultura-respaldo (intento $attempt/3):"
    echo "  a) GitHub CLI web (gh auth login -p https -w)"
    echo "  b) Personal Access Token (PAT) guardado en ~/.git-credentials"
    ask_tty "Elige método [a/b] (default a): " choice
    choice="${choice:-a}"

    case "$choice" in
      a|A|1)
        install_gh_if_missing
        if [ -r /dev/tty ]; then
          gh auth login -p https -w </dev/tty && gh auth setup-git >/dev/null 2>&1 || true
        else
          gh auth login -p https -w && gh auth setup-git >/dev/null 2>&1 || true
        fi
        ;;
      b|B|2)
        ask_tty "Pega tu GitHub PAT (oculto): " pat 1
        if [ -z "$pat" ]; then
          warn "Token vacío."
        else
          umask 077
          touch "$CRED_FILE"
          chmod 600 "$CRED_FILE"
          grep -v '@github\.com$' "$CRED_FILE" > "${CRED_FILE}.tmp" 2>/dev/null || true
          printf 'https://x-access-token:%s@github.com\n' "$pat" >> "${CRED_FILE}.tmp"
          mv -f "${CRED_FILE}.tmp" "$CRED_FILE"
          chmod 600 "$CRED_FILE"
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
    warn "Aún sin acceso verificado a $VPS_REPO."
    attempt=$((attempt + 1))
  done

  die "No se pudo autenticar en GitHub tras 3 intentos."
}

choose_mode() {
  [ -n "$MODE_FLAG" ] && return 0
  local choice=""
  echo ""
  echo "Selecciona el modo de restauración para el VPS cultura:"
  echo "  1) Todo completo (Apps + v2ray/x-ui + qwen)"
  echo "  2) Solo VPN (dejar x-ui/v2ray con usuario actual corriendo)"
  echo "  3) Solo Apps POS (tenampa, jmbar, tenampa-club)"
  echo "  4) Solo 2 Apps POS (bar50 + jmbar, Nginx directo, sin club/VPN)"
  echo ""
  ask_tty "Opción [1/2/3/4] (default 1): " choice
  choice="${choice:-1}"
  case "$choice" in
    1) MODE_FLAG="--all" ;;
    2) MODE_FLAG="--only-vpn" ;;
    3) MODE_FLAG="--only-apps" ;;
    4) MODE_FLAG="--pos-2apps" ;;
    *) die "Opción inválida: $choice (usa 1, 2, 3 o 4)" ;;
  esac
}

clone_or_update() {
  if [ -d "$VPS_DIR/.git" ]; then
    log "Actualizando repo existente en $VPS_DIR..."
    retry_cmd git -C "$VPS_DIR" pull --rebase || warn "git pull falló; continuando con copia local."
  else
    mkdir -p "$(dirname "$VPS_DIR")"
    log "Clonando $VPS_REPO → $VPS_DIR..."
    retry_cmd git clone "$VPS_REPO" "$VPS_DIR" || die "No se pudo clonar $VPS_REPO."
  fi
}

main() {
  echo "=============================================="
  echo "  ini-vps-eco — Restauración VPS cultura"
  echo "=============================================="
  choose_mode
  ensure_base_pkgs
  auth_github
  clone_or_update

  if [ "$MODE_FLAG" = "--pos-2apps" ]; then
    if [ ! -f "$VPS_DIR/deploy-pos-2apps.sh" ]; then
      die "No se encontró $VPS_DIR/deploy-pos-2apps.sh."
    fi
    local pos_args=(--repo-dir "$VPS_DIR")
    [ "$IS_CODESPACE" -eq 1 ] && pos_args+=(--codespace)
    [ -n "$NEW_IP" ] && pos_args+=(--ip "$NEW_IP")
    [ -n "$VAULT_PASS" ] && pos_args+=(--vault-pass "$VAULT_PASS")
    [ -n "$CF_TUNNEL_TOKEN_ARG" ] && pos_args+=(--cf-tunnel-token "$CF_TUNNEL_TOKEN_ARG")
    [ "$CF_QUICK_TUNNEL" -eq 1 ] && pos_args+=(--cf-quick-tunnel)
    log "Ejecutando deploy-pos-2apps.sh (--repo-dir $VPS_DIR${IS_CODESPACE:+ --codespace})..."
    if [ -r /dev/tty ]; then
      bash "$VPS_DIR/deploy-pos-2apps.sh" "${pos_args[@]}" </dev/tty
    else
      bash "$VPS_DIR/deploy-pos-2apps.sh" "${pos_args[@]}"
    fi
  else
    if [ ! -f "$VPS_DIR/restore-vps.sh" ]; then
      die "No se encontró $VPS_DIR/restore-vps.sh."
    fi

    log "Ejecutando restore-vps.sh ${MODE_FLAG} --no-verify ${EXTRA_ARGS[*]:-}..."
    if [ -r /dev/tty ]; then
      bash "$VPS_DIR/restore-vps.sh" "$MODE_FLAG" --no-verify "${EXTRA_ARGS[@]}" </dev/tty
    else
      bash "$VPS_DIR/restore-vps.sh" "$MODE_FLAG" --no-verify "${EXTRA_ARGS[@]}"
    fi

    if [ "$SKIP_VERIFY" -eq 0 ] && [ -f "$VPS_DIR/verify-vps-restore.sh" ]; then
      log "Ejecutando verificación post-restore (verify-vps-restore.sh ${MODE_FLAG})..."
      bash "$VPS_DIR/verify-vps-restore.sh" "$MODE_FLAG" || warn "La verificación reportó advertencias/errores; revisa arriba."
    fi
  fi

  log "Proceso ini-vps-eco (${MODE_FLAG}) finalizado."
}

main "$@"
