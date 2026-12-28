#!/usr/bin/env bash
# Installer GoTools untuk Termux

C_OK=$'\033[38;5;42m' C_ERR=$'\033[38;5;196m' C_BLUE=$'\033[38;5;39m'
C_CMD=$'\033[1;38;5;220m'
C_DIM=$'\033[2m' C_OFF=$'\033[0m'
LOG="$HOME/.go_install.log"
STEP=0 TOTAL=0 PID=""

# step "Keterangan" perintah...  : jalankan perintah dengan spinner
step() {
  local label="$1" frames=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏) k=0 rc
  shift
  STEP=$((STEP + 1))
  printf '\n### %s\n' "$label" >> "$LOG"
  "$@" </dev/null >> "$LOG" 2>&1 &
  PID=$!
  while kill -0 "$PID" 2>/dev/null; do
    printf '\r\033[2K %s%s%s %s[%d/%d]%s %s' "$C_BLUE" "${frames[k]}" "$C_OFF" \
      "$C_DIM" "$STEP" "$TOTAL" "$C_OFF" "$label"
    k=$(( (k + 1) % ${#frames[@]} ))
    sleep 0.1
  done
  wait "$PID"; rc=$?
  PID=""
  if [ "$rc" -eq 0 ]; then printf '\r\033[2K %s✔%s ' "$C_OK" "$C_OFF"
  else printf '\r\033[2K %s✘%s ' "$C_ERR" "$C_OFF"; fi
  printf '%s[%d/%d]%s %s\n' "$C_DIM" "$STEP" "$TOTAL" "$C_OFF" "$label"
  return "$rc"
}

fail() {
  printf '\n%s✘ %s%s\n%s' "$C_ERR" "$1" "$C_OFF" "$C_DIM"
  tail -n 5 "$LOG"
  printf '%sLog lengkap: ~/.go_install.log\n' "$C_OFF"
}

cleanup() {
  [ -n "$PID" ] && kill "$PID" 2>/dev/null
  printf '\033[?25h'
}

install_pkg() {
  pkg install -y -o Dpkg::Options::=--force-confold "$1"
}

setup_storage() {
  local n
  [ -d "$HOME/storage/shared" ] && return 0
  termux-setup-storage
  for ((n=0;n<30;n++)); do
    [ -d "$HOME/storage/shared" ] && return 0
    sleep 1
  done
  return 1
}

download() {
  curl -fsSL "$1/go.sh" -o "$2" && bash -n "$2" && grep -q '^go() {' "$2"
}

configure() {
  if [ -f "$HOME/.go.sh" ]; then cp "$HOME/.go.sh" "$HOME/.go.sh.bak" || return 1; fi
  cp "$1" "$HOME/.go.sh" || return 1
  if ! grep -qE '^[^#]*\.go\.sh' "$HOME/.bashrc" 2>/dev/null; then
    printf '\n[ -f "$HOME/.go.sh" ] && . "$HOME/.go.sh"\n' >> "$HOME/.bashrc" || return 1
  fi
  if [ -d "$HOME/storage/shared" ]; then mkdir -p "$HOME/storage/shared/Acode" || return 1; fi
}

main() {
  local raw="${GO_RAW:-https://raw.githubusercontent.com/lptech22/GoTools/main}" tmp item name cmd
  local -a need=()
  : > "$LOG"
  trap cleanup EXIT
  trap 'exit 130' INT TERM

  # paket:perintah
  for item in git:git curl:curl gum:gum fzf:fzf nano:nano ncurses-utils:tput; do
    command -v "${item#*:}" >/dev/null 2>&1 || need+=("${item%:*}")
  done
  TOTAL=$(( ${#need[@]} + 3 ))
  [ "${#need[@]}" -gt 0 ] && TOTAL=$((TOTAL + 1))

  printf '\033[H\033[2J\033[?25l %sGoTools%s · pemasangan\n\n' "$C_BLUE" "$C_OFF"

  if [ "${#need[@]}" -gt 0 ]; then
    step "Memperbarui daftar paket" pkg update -y ||
      { fail "Gagal memperbarui. Cek internet atau jalankan: termux-change-repo"; return 1; }
    for name in "${need[@]}"; do
      step "Memasang $name" install_pkg "$name" ||
        { fail "Gagal memasang $name. Coba: pkg upgrade, lalu ulangi"; return 1; }
    done
  fi

  local storage_ok=1
  step "Akses penyimpanan (pilih Izinkan)" setup_storage || storage_ok=0

  tmp=$(mktemp) || return 1
  step "Mengunduh GoTools" download "$raw" "$tmp" ||
    { rm -f "$tmp"; fail "Unduhan gagal atau rusak"; return 1; }
  step "Mengatur Termux" configure "$tmp" ||
    { rm -f "$tmp"; fail "Gagal mengatur"; return 1; }
  rm -f "$tmp"

  [ "$storage_ok" -eq 1 ] ||
    printf '\n Izin penyimpanan belum aktif. Jalankan: termux-setup-storage\n'
  printf '\n %s✔ Selesai.%s\n   Ketik %sgo%s untuk memulai\n   Ketik %sgo help%s untuk bantuan\n\n' \
    "$C_OK" "$C_OFF" "$C_CMD" "$C_OFF" "$C_CMD" "$C_OFF"
}
main "$@"
