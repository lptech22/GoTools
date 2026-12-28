#!/usr/bin/env bash
# Installer GoTools untuk Termux
main() {
  local raw="${GO_RAW:-https://raw.githubusercontent.com/lptech22/GoTools/main}" tmp
  echo "• Memasang paket..."
  pkg install -y gum fzf git curl </dev/null || { echo "✘ Gagal memasang paket. Coba: pkg update"; return 1; }

  if [ ! -d "$HOME/storage/shared" ]; then
    echo "• Izinkan akses penyimpanan di layar HP..."
    termux-setup-storage </dev/null
    sleep 5
  fi

  tmp=$(mktemp) || return 1
  echo "• Mengunduh go.sh..."
  if ! curl -fsSL "$raw/go.sh" -o "$tmp" || ! bash -n "$tmp" || ! grep -q '^go() {' "$tmp"; then
    rm -f "$tmp"; echo "✘ Unduhan gagal atau rusak"; return 1
  fi
  [ -f "$HOME/.go.sh" ] && cp "$HOME/.go.sh" "$HOME/.go.sh.bak"
  cp "$tmp" "$HOME/.go.sh" || { rm -f "$tmp"; echo "✘ Gagal menyimpan"; return 1; }
  rm -f "$tmp"

  if ! grep -qE '^[^#]*\.go\.sh' "$HOME/.bashrc" 2>/dev/null; then
    printf '\n[ -f "$HOME/.go.sh" ] && . "$HOME/.go.sh"\n' >> "$HOME/.bashrc"
  fi
  [ -d "$HOME/storage/shared" ] && mkdir -p "$HOME/storage/shared/Acode"

  echo "✔ Selesai. Jalankan: source ~/.bashrc && go"
}
main "$@"
