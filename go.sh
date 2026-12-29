# go.sh - file manager mini + git untuk Termux (perlu: gum, fzf, git, curl)
# File ini di-source dari ~/.bashrc, bukan dijalankan langsung.
GO_VERSION="1.21"
GO_RAW="${GO_RAW:-https://raw.githubusercontent.com/lptech22/GoTools/main}"
GO_ROOT="$HOME/storage/shared/Acode"
GO_BM="$HOME/.go_bookmarks"

alias c='clear'

_go_ok()   { gum style --foreground 42  "✔ $*"; }
_go_err()  { gum style --foreground 196 "✘ $*"; }
_go_info() { gum style --foreground 39  "• $*"; }
_go_ask()  { gum input --header "$1" --value "$2"; }

_go_validname() {
  case "$1" in
    ''|.|..|*/*) _go_err "Nama tidak valid"; return 1 ;;
  esac
}

_go_header() {
  local w dot="🔴"
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 && dot="🟢"
  w=$(( ${COLUMNS:-$(tput cols)} - 2 ))
  gum style --width "$w" --border rounded --border-foreground 39 --padding "0 1" \
    "$dot ${PWD/#$HOME/\~} · v$GO_VERSION"
}

# Isi _go_list dengan item tampilan folder saat ini: folder dulu, lalu file, urut abjad
_go_collect() {
  local p
  local -a dirs files
  for p in * .[!.]* ..?*; do
    [ -e "$p" ] || continue
    [ "${_go_hidden:-0}" -eq 0 ] && [[ $p == .* ]] && continue
    if [ -d "$p" ]; then dirs+=("$p"); else files+=("$p"); fi
  done
  _go_list=("⬆  ..")
  if [ "${#dirs[@]}" -gt 0 ]; then
    while IFS= read -r p; do
      [ -n "$p" ] && _go_list+=("📁 $p")
    done < <(printf '%s\n' "${dirs[@]}" | sort -f)
  fi
  if [ "${#files[@]}" -gt 0 ]; then
    while IFS= read -r p; do
      [ -n "$p" ] && _go_list+=("📄 $p")
    done < <(printf '%s\n' "${files[@]}" | sort -f)
  fi
}

# Footer fzf: tombol di kiri, "by lptech" di kanan (turun baris jika layar sempit)
_go_footer() {
  local keys="← naik  → buka  Enter aksi  ⌫ hapus" by="by lptech" w gap
  w=$(( ${COLUMNS:-$(tput cols 2>/dev/null || echo 80)} - 4 ))
  gap=$(( w - ${#keys} - ${#by} ))
  if [ "$gap" -ge 2 ]; then
    printf '%s%*s%s' "$keys" "$gap" '' "$by"
  else
    gap=$(( w - ${#by} ))
    [ "$gap" -ge 0 ] || gap=0
    printf '%s\n%*s%s' "$keys" "$gap" '' "$by"
  fi
}

# Pindahkan kursor ke bawah panel fzf yang tetap tampil (--no-clear)
_go_below_fzf() {
  [ "${_go_fzf_moved:-0}" -eq 1 ] && return 0
  [ "${_go_fzf_h:-0}" -gt 0 ] && printf '\033[%dB\r' "$_go_fzf_h"
  _go_fzf_moved=1
}

# Menu aksi horizontal dalam kotak. Pakai: act=$(_go_pick "Header" "Pilihan 1" ...)
_go_pick() {
  local header="$1"; shift
  local -a opts=("$@")
  local -a row_of widths row_w
  local n=${#opts[@]} cur=0 key key2 key3 i r rows=1 used cols oldstty first
  local max_cw cw hdr pad dashes box_lines top bottom
  [ "$n" -gt 0 ] || return 1
  oldstty=$(stty -g 2>/dev/null) || oldstty=""
  if [ -n "$oldstty" ]; then
    trap "stty $oldstty 2>/dev/null" EXIT
    stty -echo -icanon min 1 time 0 2>/dev/null
  fi
  cols=${COLUMNS:-$(tput cols 2>/dev/null || echo 80)}
  case "$cols" in ''|*[!0-9]*) cols=80 ;; esac
  [ "$cols" -ge 24 ] || cols=80
  # Lebar kotak disamakan dengan kotak header: total = kolom - 2
  max_cw=$((cols - 6))
  [ "$max_cw" -ge 14 ] || max_cw=14
  cw=$max_cw
  used=0; rows=1
  for ((i=0;i<n;i++)); do
    widths[i]=$(( ${#opts[i]} + 2 ))
    if [ "$used" -gt 0 ] && [ $((used + widths[i])) -gt "$max_cw" ]; then
      rows=$((rows + 1)); used=0
    fi
    row_of[i]=$((rows - 1))
    used=$((used + widths[i]))
    if [ "$used" -gt "$max_cw" ]; then used=$max_cw; fi
    row_w[row_of[i]]=$used
  done
  hdr="$header"
  if [ "${#hdr}" -gt "$max_cw" ]; then
    hdr="${hdr:0:$((max_cw - 1))}…"
  fi
  printf -v dashes '%*s' "$((cw + 2))" ''
  dashes="${dashes// /─}"
  top="╭${dashes}╮"
  bottom="╰${dashes}╯"
  box_lines=$((rows + 3))
  _go_pick_draw() {
    local j r gap lpad rpad
    printf '\r\033[2K\033[38;5;39m%s\033[0m\n' "$top" >&2
    gap=$((cw - ${#hdr}))
    printf -v lpad '%*s' "$((gap / 2))" ''
    printf -v rpad '%*s' "$((gap - gap / 2))" ''
    printf '\r\033[2K\033[38;5;39m│\033[0m %s\033[1;38;5;220m%s\033[0m%s \033[38;5;39m│\033[0m\n' "$lpad" "$hdr" "$rpad" >&2
    for ((r=0;r<rows;r++)); do
      gap=$((cw - row_w[r]))
      printf -v lpad '%*s' "$((gap / 2))" ''
      printf -v rpad '%*s' "$((gap - gap / 2))" ''
      printf '\r\033[2K\033[38;5;39m│\033[0m %s' "$lpad" >&2
      for ((j=0;j<n;j++)); do
        [ "${row_of[j]}" -eq "$r" ] || continue
        if [ "$j" -eq "$cur" ]; then
          printf '\033[38;5;16;48;5;39m %s \033[0m' "${opts[$j]}" >&2
        else
          printf ' %s ' "${opts[$j]}" >&2
        fi
      done
      printf '%s \033[38;5;39m│\033[0m\n' "$rpad" >&2
    done
    printf '\r\033[2K\033[38;5;39m%s\033[0m\n' "$bottom" >&2
    printf '\r\033[%dA' "$box_lines" >&2
  }
  _go_pick_end() {
    printf '\r\033[%dB' "$box_lines" >&2
  }
  while true; do
    _go_pick_draw
    IFS= read -rsn1 key || { _go_pick_end; return 1; }
    if [ -z "$key" ]; then
      _go_pick_end
      printf '%s' "${opts[$cur]}"
      return 0
    fi
    case "$key" in
      $'\x1b')
        if IFS= read -rsn1 -t 0.05 key2; then
          if [ "$key2" = "[" ] || [ "$key2" = "O" ]; then
            IFS= read -rsn1 -t 0.05 key3 || key3=""
            case "$key3" in
              D|A) cur=$(( (cur + n - 1) % n )) ;;
              C|B) cur=$(( (cur + 1) % n )) ;;
            esac
          else
            _go_pick_end; return 1
          fi
        else
          _go_pick_end; return 1
        fi ;;
      h|k) cur=$(( (cur + n - 1) % n )) ;;
      l|j) cur=$(( (cur + 1) % n )) ;;
      q|Q) _go_pick_end; return 1 ;;
      [1-9])
        i=$((key - 1))
        if [ "$i" -lt "$n" ]; then
          _go_pick_end
          printf '%s' "${opts[$i]}"
          return 0
        fi ;;
    esac
  done
}

# Return 0 jika file sebaiknya dibuka aplikasi lain (bukan ditampilkan sebagai teks)
_go_is_external() {
  local ext="${1##*.}"
  case "${ext,,}" in
    png|jpg|jpeg|gif|webp|bmp|svg|pdf|html|htm|zip|rar|7z|tar|gz|tgz|apk) return 0 ;;
    mp3|m4a|wav|ogg|mp4|mkv|webm|3gp|doc|docx|xls|xlsx|ppt|pptx) return 0 ;;
  esac
  [ -s "./$1" ] && ! grep -Iq . "./$1"
}

# Buka atau jalankan file sesuai jenisnya (shebang/ekstensi)
_go_open_run() {
  local f="$1" line ext low r p
  local -a sb cmd
  [ -f "./$f" ] || { _go_err "Bukan file: $f"; return 1; }
  if [ -x "./$f" ]; then
    cmd=("./$f")
  else
    IFS= read -r line < "./$f" 2>/dev/null || line=""
    if [[ $line == '#!'* ]]; then
      read -r -a sb <<< "${line#\#!}"
      if [ "${#sb[@]}" -gt 0 ] && [ "${sb[0]##*/}" = "env" ]; then
        sb=("${sb[@]:1}")
        while [ "${#sb[@]}" -gt 0 ] && [[ ${sb[0]} == -* ]]; do
          sb=("${sb[@]:1}")
        done
      fi
      if [ "${#sb[@]}" -gt 0 ]; then
        p="${sb[0]##*/}"
        if [ -x "${sb[0]}" ]; then
          cmd=("${sb[@]}" "./$f")
        elif command -v "$p" >/dev/null 2>&1; then
          cmd=("$p" "${sb[@]:1}" "./$f")
        fi
      fi
    fi
  fi
  if [ "${#cmd[@]}" -eq 0 ]; then
    ext="${f##*.}"
    low="${ext,,}"
    case "$low" in
      js|mjs|cjs|jsx)
        for r in node bun; do
          if command -v "$r" >/dev/null 2>&1; then
            [ "$r" = bun ] && cmd=(bun run "./$f") || cmd=(node "./$f")
            break
          fi
        done ;;
      ts|mts|cts|tsx)
        for r in bun tsx deno; do
          if command -v "$r" >/dev/null 2>&1; then
            case "$r" in
              bun) cmd=(bun run "./$f") ;;
              tsx) cmd=(tsx "./$f") ;;
              deno) cmd=(deno run "./$f") ;;
            esac
            break
          fi
        done ;;
      py|pyw)
        if command -v python >/dev/null 2>&1; then cmd=(python "./$f")
        elif command -v python3 >/dev/null 2>&1; then cmd=(python3 "./$f")
        fi ;;
      sh|bash) cmd=(bash "./$f") ;;
      zsh)
        if command -v zsh >/dev/null 2>&1; then cmd=(zsh "./$f")
        else cmd=(bash "./$f"); fi ;;
      php) command -v php >/dev/null 2>&1 && cmd=(php "./$f") ;;
      rb) command -v ruby >/dev/null 2>&1 && cmd=(ruby "./$f") ;;
      pl|pm) command -v perl >/dev/null 2>&1 && cmd=(perl "./$f") ;;
      lua) command -v lua >/dev/null 2>&1 && cmd=(lua "./$f") ;;
    esac
  fi
  if [ "${#cmd[@]}" -eq 0 ]; then
    if _go_is_external "$f"; then
      if command -v termux-open >/dev/null 2>&1; then
        termux-open "./$f" && _go_ok "Dibuka dengan aplikasi: $f"
      else
        _go_err "termux-open tidak ada (pkg install termux-tools)"
      fi
      sleep 0.7
    else
      gum pager < "./$f"
    fi
    return 0
  fi
  _go_ok "Menjalankan: $f"
  "${cmd[@]}"
  r=$?
  if [ "$r" -eq 0 ]; then _go_ok "Selesai: $f"
  else _go_err "Selesai dengan kode $r: $f"; fi
  _go_pause
}

_go_file() {
  local f="$1" new act
  _go_below_fzf
  act=$(_go_pick "Kelola file: $f" "Buka/jalankan" "Edit" "Ganti nama" "Hapus") || return
  case "$act" in
    "Buka/jalankan") _go_open_run "$f" ;;
    Edit)  "${EDITOR:-nano}" "./$f" ;;
    "Ganti nama")
      new=$(_go_ask "Nama baru" "$f") || return
      _go_validname "$new" || return
      [ -e "$new" ] && { _go_err "Sudah ada: $new"; return; }
      if mv -- "$f" "$new"; then
        _go_ok "Diganti: $new"
        focus="${PWD%/}/$new"  # fokus milik _go_browse (dynamic scope)
      fi ;;
    Hapus)
      if gum confirm --default=false "Hapus file $f?"; then
        rm -- "$f" && _go_ok "Dihapus" && focus=""
      fi ;;
  esac
}

_go_folder_item() {
  local name="$1" new act target="${PWD%/}/$1"
  _go_below_fzf
  act=$(_go_pick "Kelola folder: $name" "Pilih" "Bookmark" "Ganti nama" "Hapus") || return
  case "$act" in
    Pilih)
      cd -- "./$name" || { _go_err "Gagal membuka: $name"; sleep 0.7; return 1; }
      return 2 ;;  # keluar dari go, shell tetap di folder yang dipilih
    Bookmark)
      new=$(_go_ask "Nama bookmark" "$name") || return
      [ -n "$new" ] && _go_bm_add "$new" "$target" ;;
    "Ganti nama")
      new=$(_go_ask "Nama baru" "$name") || return
      _go_validname "$new" || return
      [ -e "$new" ] && { _go_err "Sudah ada: $new"; return; }
      if mv -- "./$name" "./$new"; then
        _go_ok "Diganti: $new"
        focus="${PWD%/}/$new"  # fokus milik _go_browse (dynamic scope)
      fi ;;
    Hapus)
      if _go_delete "$name" && [ ! -e "./$name" ]; then focus=""; fi ;;
  esac
}

_go_new() {
  local kind name
  _go_below_fzf
  kind=$(_go_pick "Buat baru:" "Folder" "File") || return
  name=$(_go_ask "Nama $kind" "") || return
  _go_validname "$name" || return
  [ -e "$name" ] && { _go_err "Sudah ada: $name"; return 1; }
  if [ "$kind" = "Folder" ]; then
    mkdir -- "$name" && cd -- "./$name"
  else
    touch -- "$name" && _go_ok "Dibuat: $name" && focus="${PWD%/}/$name"
  fi
}

_go_delete() {
  local t="$1" full="${PWD%/}/$1" what="file" ss="$HOME/storage/shared"
  case "$full" in
    "$GO_ROOT"|"$HOME/storage"|"$ss"|"$ss/Android"|"$ss/DCIM"|"$ss/Download"|"$ss/Pictures"|"$ss/Documents"|"$ss/Music"|"$ss/Movies")
      _go_err "Folder ini dilindungi"; return 1 ;;
  esac
  [ -d "$t" ] && [ ! -L "$t" ] && what="folder beserta SELURUH isinya"
  gum confirm --default=false "Hapus $what: $t ?" || return 0
  rm -rf -- "./$t" && _go_ok "Dihapus: $t"
}

_go_pause() { gum input --placeholder "Enter untuk kembali" >/dev/null; }

# Unduh $1 dari repo ke file $2. $3 = batas waktu (detik)
_go_fetch() {
  curl -fsSL --connect-timeout 3 --max-time "${3:-20}" "$GO_RAW/$1" -o "$2" 2>/dev/null
}

_go_ver_of() { sed -n 's/^GO_VERSION="\([0-9.]*\)".*/\1/p' "$1" | head -n 1; }

# Return 0 jika versi $1 lebih baru dari $2
_go_newer() {
  [ -n "$1" ] && [ "$1" != "$2" ] &&
    [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n 1)" = "$1" ]
}

# Tampilkan catatan CHANGELOG.md untuk semua versi di atas yang terpasang
_go_changelog() {
  local f="$1" line v show=0
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    if [[ $line == '## '* ]]; then
      v="${line#\#\# }"; v="${v#v}"; v="${v%% *}"
      if _go_newer "$v" "$GO_VERSION"; then show=1; else show=0; fi
    fi
    [ "$show" -eq 1 ] && [ -n "$line" ] && printf '%s\n' "$line"
  done < "$f"
}

# Pasang file go.sh hasil unduhan
_go_install_file() {
  if ! bash -n "$1" || ! grep -q '^go() {' "$1"; then
    _go_err "File unduhan rusak, update dibatalkan"; return 1
  fi
  if [ -f "$HOME/.go.sh" ]; then
    cp "$HOME/.go.sh" "$HOME/.go.sh.bak" || { _go_err "Backup gagal"; return 1; }
  fi
  cp "$1" "$HOME/.go.sh" && . "$HOME/.go.sh" && _go_ok "Terpasang: v$GO_VERSION"
}

# Cek versi di GitHub. $1 = "manual" (go up) atau "auto" (saat go dibuka).
# Return 0 hanya jika versi baru terpasang.
_go_update() {
  local mode="${1:-manual}" tmp ver wait=20 notes
  [ "$mode" = auto ] && wait=4
  tmp=$(mktemp -d) || return 1
  if ! _go_fetch go.sh "$tmp/go.sh" "$wait"; then
    [ "$mode" = manual ] && _go_err "Gagal mengunduh (cek internet / repo)"
    rm -rf -- "$tmp"; return 1
  fi
  ver=$(_go_ver_of "$tmp/go.sh")
  if ! _go_newer "$ver" "$GO_VERSION"; then
    [ "$mode" = manual ] && _go_info "Sudah versi terbaru (v$GO_VERSION)"
    rm -rf -- "$tmp"; return 1
  fi
  gum style --border rounded --border-foreground 220 --padding "0 1" \
    "Update tersedia: v$GO_VERSION → v$ver"
  if _go_fetch CHANGELOG.md "$tmp/log" "$wait"; then
    notes=$(_go_changelog "$tmp/log")
    [ -n "$notes" ] && printf '%s\n\n' "$notes"
  fi
  if ! gum confirm --affirmative "Update" --negative "Nanti" "Pasang v$ver?"; then
    rm -rf -- "$tmp"; return 1
  fi
  _go_install_file "$tmp/go.sh"
  local rc=$?
  rm -rf -- "$tmp"
  return "$rc"
}

_go_browse() {
  local start="$PWD" out key pick focus="" focus_name="" pos=0 i lines fzf_h
  local _go_hidden=0
  local -a items fzf_args
  [ -d "$HOME/storage/shared" ] && cd "$HOME/storage/shared"
  while true; do
    _go_collect
    items=("${_go_list[@]}")
    # Cari posisi folder/item terakhir yang dibuka/dipilih agar kursor langsung ke sana
    pos=0
    focus_name=""
    if [ -n "$focus" ] && [ "${focus%/*}" = "${PWD%/}" ]; then
      focus_name="${focus##*/}"
    fi
    if [ -n "$focus_name" ]; then
      for i in "${!items[@]}"; do
        if [ "${items[$i]}" = "📁 $focus_name" ] || [ "${items[$i]}" = "📄 $focus_name" ]; then
          pos=$((i + 1)); break
        fi
      done
    fi
    lines=${LINES:-$(tput lines 2>/dev/null || echo 24)}
    case "$lines" in ''|*[!0-9]*) lines=24 ;; esac
    fzf_h=$(( lines * 65 / 100 ))
    [ "$fzf_h" -ge 8 ] || fzf_h=8
    _go_fzf_h=$fzf_h
    _go_fzf_moved=0
    clear
    _go_header
    fzf_args=(
      --layout=reverse --height="$fzf_h" --no-clear --no-sort --prompt="Cari: "
      --footer="$(_go_footer)"
      --highlight-line --color="fg+:16,bg+:39,hl+:16,pointer:39"
      --expect=left,right,ctrl-p,ctrl-n,ctrl-b,ctrl-t,ctrl-u,del
      --bind 'backward-eof:become(printf "del\n%s\n" {})'
    )
    [ "$pos" -gt 0 ] && fzf_args+=(--bind "load:pos($pos)")
    out=$(printf '%s\n' "${items[@]}" |
      sed '/^$/d' |
      fzf "${fzf_args[@]}") || { cd "$start"; return; }
    _go_below_fzf
    key=$(sed -n 1p <<<"$out"); pick=$(sed -n 2p <<<"$out")
    case "$key" in
      left) focus="$PWD"; cd ..; continue ;;
      ctrl-p) _go_co; _go_pause; continue ;;
      ctrl-n) if _go_new; then sleep 0.4; else sleep 1; fi; continue ;;
      ctrl-b) _go_bm_open; sleep 0.5; continue ;;
      ctrl-t) _go_hidden=$((1-_go_hidden)); continue ;;
      ctrl-u) _go_update manual && { sleep 1; return; }; _go_pause; continue ;;
      right) ;;
      del) if [[ $pick == "📁 "* || $pick == "📄 "* ]]; then
             _go_delete "${pick#* }" && focus=""
             sleep 0.7
           fi
           continue ;;
      *)  # Enter: kelola item terpilih (atau kembali jika di "..")
          case "$pick" in
            "⬆  ..") focus="$PWD"; cd .. ;;
            "📁 "*)
              focus="${PWD%/}/${pick#* }"
              _go_folder_item "${pick#* }"
              [ $? -eq 2 ] && return
              sleep 0.4 ;;
            "📄 "*) focus="${PWD%/}/${pick#* }"; _go_file "${pick#* }"; sleep 0.4 ;;
          esac
          continue ;;
    esac
    case "$pick" in
      "⬆  ..") focus="$PWD"; cd .. ;;
      "📁 "*) focus=""; cd -- "./${pick#* }" || sleep 1 ;;
      "📄 "*) focus="${PWD%/}/${pick#* }"; _go_file "${pick#* }"; sleep 0.5 ;;
    esac
  done
}

_go_bm_get() { awk -F'|' -v n="$1" '$1==n {sub(/^[^|]*\|/,""); print; exit}' "$GO_BM" 2>/dev/null; }

_go_bm_drop() {
  touch "$GO_BM"
  awk -F'|' -v n="$1" '$1!=n' "$GO_BM" > "$GO_BM.tmp" && mv "$GO_BM.tmp" "$GO_BM"
}

_go_bm_add() {
  local name="$1" path="${2:-$PWD}"
  case "$name" in *'|'*) _go_err "Nama tidak boleh memakai |"; return 1 ;; esac
  _go_bm_drop "$name"
  echo "$name|$path" >> "$GO_BM"
  _go_ok "Tersimpan: $name"
}

_go_bm_open() {
  local pick name act p
  [ -s "$GO_BM" ] || { _go_info "Belum ada bookmark"; return; }
  pick=$(sed 's/|/  →  /' "$GO_BM" | gum filter --header "Bookmark") || return
  name="${pick%%  →  *}"
  act=$(_go_pick "Bookmark: $name" "Buka" "Hapus bookmark") || return
  case "$act" in
    Buka)
      p=$(_go_bm_get "$name")
      cd -- "$p" || _go_err "Folder tidak ada: $p" ;;
    "Hapus"*)
      _go_bm_drop "$name" && _go_ok "Bookmark dihapus" ;;
  esac
}

_go_co() {
  local branch msg ahead behind
  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    _go_err "Bukan folder git"
    _go_info "Jika muncul 'dubious ownership': git config --global --add safe.directory \"$PWD\""
    return 1
  fi
  if [ -z "$(git config user.name)" ] || [ -z "$(git config user.email)" ]; then
    _go_err "Isi dulu: git config --global user.name / user.email"; return 1
  fi
  git remote get-url origin >/dev/null 2>&1 || { _go_err "Remote origin belum ada"; return 1; }
  branch=$(git symbolic-ref --short -q HEAD) || { _go_err "Detached HEAD / rebase belum selesai"; return 1; }
  if [ -f "$(git rev-parse --git-path MERGE_HEAD)" ] ||
     [ -n "$(git diff --name-only --diff-filter=U)" ]; then
    _go_err "Ada merge/konflik belum selesai. Bereskan dulu."; return 1
  fi

  if [ -n "$(git status --porcelain)" ]; then
    git status --short
    gum confirm "Commit semua perubahan di atas?" || { _go_info "Dibatalkan"; return 1; }
    msg="$*"
    if [ -z "$msg" ]; then
      msg=$(gum input --header "Pesan commit" --placeholder "kosong = otomatis") || return 1
    fi
    [ -z "$msg" ] && msg="update $(date '+%Y-%m-%d %H:%M')"
    git add -A && git commit -q -m "$msg" || { _go_err "Commit gagal"; return 1; }
    _go_ok "Commit: $msg"
  fi

  _go_info "Menyelaraskan dengan GitHub..."
  if ! git fetch -q --prune origin; then
    _go_err "Fetch gagal. Commit tetap aman di lokal."; return 1
  fi
  if git rev-parse --verify -q "origin/$branch" >/dev/null; then
    behind=$(git rev-list --count "HEAD..origin/$branch")
    if [ "$behind" -gt 0 ]; then
      git pull --rebase --autostash origin "$branch" ||
        { _go_err "Rebase gagal. Selesaikan konflik lalu: git rebase --continue"; return 1; }
    fi
    ahead=$(git rev-list --count "origin/$branch..HEAD")
    [ "$ahead" -eq 0 ] && { _go_ok "Sudah sinkron dengan origin/$branch"; return 0; }
  fi
  git push -u origin "$branch" || { _go_err "Push gagal. Commit tetap aman di lokal."; return 1; }
  _go_ok "Terkirim ke origin/$branch"
  _go_info "Cloudflare Pages deploy otomatis sekitar 30-60 detik."
}

# Hapus GoTools. Paket Termux dan folder proyek tidak disentuh.
_go_uninstall() {
  local rc="$HOME/.bashrc" tmp f
  # baris pemuat go.sh: ". file" / "source file", boleh diawali "[ -f file ] &&"
  local re='^[[:space:]]*(\[[^]]*\.go\.sh[^]]*\][[:space:]]*&&[[:space:]]*)?(\.|source)[[:space:]]+[^ ;&|]*\.go\.sh["'\'']?[[:space:]]*(#.*)?$'
  gum confirm --default=false "Uninstall GoTools?" || { _go_info "Dibatalkan"; return 1; }

  if [ -f "$rc" ] && grep -qE "$re" "$rc"; then
    tmp=$(mktemp) || return 1
    cp "$rc" "$rc.go-bak" || { rm -f -- "$tmp"; _go_err "Backup .bashrc gagal"; return 1; }
    grep -vE "$re" "$rc" > "$tmp"
    [ $? -le 1 ] && cat "$tmp" > "$rc" || { rm -f -- "$tmp"; _go_err "Gagal mengubah .bashrc"; return 1; }
    rm -f -- "$tmp"
  fi
  if gum confirm --default=false "Hapus juga daftar bookmark?"; then rm -f -- "$GO_BM" "$GO_BM.tmp"; fi
  rm -f -- "$HOME/.go.sh" "$HOME/.go.sh.bak" "$HOME/.go_install.log" ||
    { _go_err "Gagal menghapus file"; return 1; }

  _go_ok "GoTools sudah dihapus"
  _go_info "Paket Termux dan folder proyek tetap ada"
  grep -qE '^[^#]*\.go\.sh([^.]|$)' "$rc" 2>/dev/null &&
    _go_info "Masih ada baris .go.sh di ~/.bashrc, hapus manual"

  # bersihkan dari sesi terminal ini
  [ "${BASH_ALIASES[c]:-}" = clear ] && unalias c
  unset GO_VERSION GO_RAW GO_ROOT GO_BM
  for f in $(compgen -A function | grep '^_go_'); do unset -f "$f"; done
  unset -f go
}

go() {
  if ! command -v gum >/dev/null || ! command -v fzf >/dev/null; then
    echo "Pasang dulu: pkg install gum fzf"; return 1
  fi
  local p
  local -x GUM_CHOOSE_CURSOR_FOREGROUND=16 GUM_CHOOSE_CURSOR_BACKGROUND=39
  local -x GUM_FILTER_CURSOR_TEXT_FOREGROUND=16 GUM_FILTER_CURSOR_TEXT_BACKGROUND=39
  case "$1" in
    "") _go_update auto && sleep 1
        _go_browse; clear ;;
    help) gum style --border rounded --padding "0 1" "go v$GO_VERSION" \
      "go              file manager" "go co [pesan]   commit & push" \
      "go new nama     proyek baru" "go nama         buka proyek/bookmark" \
      "go add nama     bookmark folder ini" "go del nama     hapus bookmark" \
      "go list         menu bookmark" "go up           update dari GitHub" "go acode | ss | home" "c               bersihkan layar" "go uninstall    hapus GoTools" ;;
    acode) cd "$GO_ROOT" ;;
    ss) cd "$HOME/storage/shared" ;;
    home) cd "$HOME" ;;
    co) shift; _go_co "$@" ;;
    up|update) _go_update manual ;;
    uninstall) _go_uninstall ;;
    new) _go_validname "$2" && mkdir -p -- "$GO_ROOT/$2" && cd -- "$GO_ROOT/$2" && _go_ok "Dibuat: $PWD" ;;
    add) [ -n "$2" ] && _go_bm_add "$2" || _go_info "Pakai: go add nama" ;;
    del)
      if [ -z "$2" ]; then _go_info "Pakai: go del nama"
      elif awk -F'|' -v n="$2" '$1==n {f=1} END {exit !f}' "$GO_BM" 2>/dev/null; then
        _go_bm_drop "$2" && _go_ok "Dihapus: $2"
      else _go_err "Bookmark tidak ada: $2"; return 1
      fi ;;
    list) _go_bm_open ;;
    *)
      if [ -d "$GO_ROOT/$1" ]; then cd -- "$GO_ROOT/$1"
      else
        p=$(_go_bm_get "$1")
        [ -n "$p" ] && [ -d "$p" ] && cd -- "$p" || { _go_err "Tidak ditemukan: $1"; return 1; }
      fi ;;
  esac
}
