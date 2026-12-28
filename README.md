# GoTools

File manager mini + Git untuk Termux, dengan tampilan `fzf` dan `gum`.

## Pasang

```bash
curl -sL https://github.com/lptech22/GoTools/raw/main/i | bash && source ~/.bashrc
```

Installer otomatis memasang paket yang belum ada (`git curl gum fzf nano ncurses-utils`) satu per satu dengan spinner, meminta izin penyimpanan, menyimpan tools ke `~/.go.sh`, dan menyambungkannya ke `~/.bashrc`. Jika gagal, lihat `~/.go_install.log`.

## Perintah

| Perintah | Fungsi |
|---|---|
| `go` | Buka file manager |
| `go co [pesan]` | Commit dan push |
| `go new nama` | Buat proyek baru di folder Acode |
| `go nama` | Buka proyek atau bookmark |
| `go add nama` | Bookmark folder ini |
| `go del nama` | Hapus bookmark |
| `go list` | Menu bookmark |
| `go up` | Update dari GitHub |
| `go acode` / `go ss` / `go home` | Pindah ke folder Acode / penyimpanan / home |
| `go help` | Bantuan |
| `c` | Bersihkan layar |
| `go uninstall` | Hapus GoTools |

## Tombol di file manager

| Tombol | Fungsi |
|---|---|
| `←` / `→` | Naik folder / buka |
| `Enter` | Menu aksi |
| `⌫` (kolom cari kosong) / `Del` | Hapus item (dengan konfirmasi) |
| `Ctrl-N` | Buat folder atau file |
| `Ctrl-P` | Commit dan push |
| `Ctrl-B` | Bookmark |
| `Ctrl-T` | Tampilkan file tersembunyi |
| `Ctrl-U` | Cek update |
| `Esc` | Keluar |

## Menyiapkan Git

```bash
git config --global user.name "Nama Kamu"
git config --global user.email "email@contoh.com"
git config --global --add safe.directory '*'
```

`go co` butuh folder git yang sudah memiliki remote `origin`.
`safe.directory '*'` mematikan pemeriksaan pemilik folder Git, diperlukan untuk folder di penyimpanan bersama.

## Uninstall

```bash
go uninstall
```

Menghapus `~/.go.sh`, cadangannya, log pemasangan, dan baris pemuat di `~/.bashrc` (disalin dulu ke `~/.bashrc.go-bak`). Bookmark hanya dihapus jika kamu setuju. Paket Termux dan folder proyek tidak dihapus.

## Update

Setiap `go` dibuka, versi terbaru dicek. Jika ada, muncul changelog dengan pilihan **Update** atau **Nanti**. Tanpa internet, pengecekan dilewati.

Versi lama disimpan di `~/.go.sh.bak`. Untuk kembali:

```bash
cp ~/.go.sh.bak ~/.go.sh && source ~/.bashrc
```

## Merilis versi baru (pemilik repo)

1. Naikkan `GO_VERSION` di `go.sh`.
2. Tambahkan bagian `## <versi>` paling atas di `CHANGELOG.md`.
3. Commit dan push ke branch `main`. GitHub bisa butuh beberapa menit sampai file baru terbaca.
