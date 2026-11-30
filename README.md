# TRX//HUB

Framework UI untuk Roblox yang **schema-driven**: seluruh tampilan (tab, group, widget, nilai, config) dibangun otomatis dari manifest fitur. Kamu tidak pernah menyentuh kode UI lagi — cukup daftarkan fitur, sisanya diurus builder.

```
TRX-HUB/
├── TRX-HUB.lua        ← satu file, tinggal execute
├── README.md
├── dump/
│   ├── TRX-DUMP.lua   ← deep runtime dumper ( cheat research )
│   └── README.md
└── tests/
    ├── mock.lua       ← mock runtime Roblox (untuk uji di Termux)
    └── run.lua        ← 20 skenario uji boot + interaksi + config
```

---

## 1. Cara pakai

1. Buka `TRX-HUB.lua`, scroll ke bagian **DEMO FEATURES**.
2. Hapus / kosongkan isi `registerDemo()` lalu daftarkan fiturmu sendiri, **atau** biarkan demo dan panggil API dari script lain.
3. Execute `TRX-HUB.lua` di executor.
4. `RightShift` untuk show/hide. Tombol `SAVE / LOAD / RESET` ada di bawah sidebar.

Re-execute aman: instance lama di-destroy otomatis lewat guard `getgenv().TRXHUB`.

---

## 2. Manifest — sumber kebenaran tunggal

```lua
TRXHUB:Register({
    id       = "aim_enabled",         -- wajib, unik
    name     = "Enabled",             -- label di UI
    type     = "toggle",              -- widget type
    tab      = "Combat",              -- tab
    group    = "Aimbot",              -- group di dalam tab
    order    = 1,                     -- urutan dalam group
    default  = false,                 -- nilai awal
    desc     = "Master switch.",      -- tooltip saat hover
    badge    = "NEW",                 -- opsional, label kecil
    visibleIf = function(flags)       -- opsional, sembunyikan baris
        return flags.aim_enabled == true
    end,
    callback = function(value, reason) -- reason: "init" | "set" | "press"
        print(value, reason)
    end,
})
```

### Field

| Field | Tipe | Keterangan |
|---|---|---|
| `id` | string | **wajib**, unik. Dipakai untuk `Get/Set/OnChanged`. |
| `name` | string | Label baris. Default: `id`. |
| `type` | string | `toggle`, `slider`, `dropdown`, `multi`, `color`, `keybind`, `button`, `textbox`, `label`, `divider`. |
| `tab` / `group` | string | Default `Main` / `General`. Tab & group dibuat otomatis. |
| `order` | number | Urutan di dalam group (kecil dulu). |
| `default` | any | Nilai awal. Untuk `multi`: table `{ Opsi = true }`. |
| `desc` | string | Tooltip. |
| `badge` | string | Label kecil (mis. `NEW`, `BETA`, `DANGER`). |
| `visibleIf` | function(flags) | Baris + group otomatis disembunyikan bila `false`. |
| `callback` | function(value, reason) | `init` saat boot, `set` saat nilai berubah, `press` khusus button/keybind. |

### Field per tipe

| Tipe | Field tambahan |
|---|---|
| `slider` | `min`, `max`, `step`, `suffix` (mis. `"°"`, `"ms"`) |
| `dropdown` | `options = { "A", "B" }` |
| `multi` | `options`, `default = { A = true }` |
| `color` | `default = Color3.fromRGB(...)` |
| `keybind` | `default = "E"` / `"MouseButton2"` / `nil` |
| `button` | `buttonText` |
| `textbox` | `placeholder` |

---

## 3. Widget

Semua widget punya baris nama + kontrol di kanan, tooltip otomatis, dan style yang konsisten.

- **toggle** — switch dengan animasi knob & warna accent.
- **slider** — drag di mana saja pada track, nilai dibulatkan sesuai `step`, suffix.
- **dropdown** — popup scroll, tanda pilihan aktif.
- **multi** — popup scroll multi-pilih, label `None / nama / N selected`, dot update realtime.
- **color** — swatch + hex, picker HSV lengkap (SV area, hue bar, preview).
- **keybind** — klik lalu tekan tombol; `Escape` untuk clear; mendukung mouse button.
- **button** — tombol accent dengan feedback tekan.
- **textbox** — commit saat focus lost.
- **label / divider** — elemen statis.

---

## 4. API publik

```lua
local hub = getgenv().TRXHUB

hub:Register(manifest)        -- daftar fitur (bisa kapan saja, UI auto-update)
hub:Get(id)                   -- baca nilai
hub:Set(id, value)            -- ubah nilai (menjalankan callback + listener)
hub:OnChanged(id, fn)         -- return fungsi unsubscribe
hub:OnPress(id, fn)           -- khusus button/keybind
hub:Notify(title, text, dur)  -- toast
hub:OpenTab("Visual")         -- pindah tab
hub:Toggle()                  -- show/hide window
hub:SaveConfig() / :LoadConfig() / :ResetConfig()
hub:Destroy()                 -- unload total

hub.Flags     -- table nilai semua fitur
hub.Registry  -- akses internal (features, tabs, listeners)
hub.Theme     -- token warna/font/ukuran
hub.Version
```

Contoh listener:

```lua
TRXHUB:OnChanged("aim_enabled", function(on)
    print("aimbot:", on)
end)

TRXHUB:OnPress("cfg_save", function()
    print("saved")
end)
```

---

## 5. Config

- Path: `TRXHUB/config.json` (via `writefile/readfile/isfile`, `makefolder` opsional).
- Auto-save debounce **1.2 detik** setiap ada perubahan.
- `Color3` diserialisasi sebagai `{ __type = "Color3", r, g, b }`.
- Menyimpan juga posisi, ukuran, dan tab terakhir window.
- Bila executor tidak punya file API, config otomatis nonaktif tanpa error.

---

## 6. Tema

Semua token ada di `Theme`:

```lua
hub.Theme.accent   = Color3.fromRGB(139, 92, 246)  -- violet
hub.Theme.accent2  = Color3.fromRGB(34, 211, 238)  -- cyan
hub.Theme.accentSoft = Color3.fromRGB(167, 139, 250)
hub.Theme.gold     = Color3.fromRGB(255, 212, 59)
hub.Theme.bg       = Color3.fromRGB(8, 8, 13)
hub.Theme.bg2      = Color3.fromRGB(13, 13, 21)
hub.Theme.panel    = Color3.fromRGB(15, 15, 23)
hub.Theme.panel2   = Color3.fromRGB(20, 20, 31)
hub.Theme.surface  = Color3.fromRGB(27, 27, 39)
hub.Theme.radius   = 16
hub.Theme.row      = 38
hub.Theme.sidebar  = 200
hub.Theme.header   = 62
hub.Theme.width    = 800
hub.Theme.height   = 520
hub.Theme.minWidth = 480
hub.Theme.minHeight = 340
```

Ubah sebelum `TRX-HUB.lua` dijalankan (atau sebelum UI dibangun) untuk hasil penuh — widget membaca token saat dibuat.

### Design v2.0

- Root pakai gradient gelap dua layer + border gradient violet → cyan, radius 16.
- Header 62px: ambient glow atas, logo berlapis, brand 18px, micro-label nama experience Roblox yang sedang dimainkan (deteksi via `MarketplaceService`, fallback PlaceId), control 30px.
- Sidebar 200px: search 36px dengan edge animation, label `NAVIGATION` + dot cyan, tab card 38px dengan ikon vektor + indicator + active stroke, profile card kiri-bawah (avatar thumbnail, nama, UserId, karakter, status `ONLINE`), footer config 30px.
- Content: breadcrumb micro, judul 18px, pill jumlah fitur, divider gradient; group card radius 16 dengan dot, count pill, dan chevron.
- Row 38px, toggle 46x24, slider fill gradient + knob 13px, button gradient solid, toast 312px dengan progress bar.
- Aksen dua warna (violet → cyan) dipakai konsisten di border, progress, toggle, divider, tooltip, popup, dan notifikasi.
- Font: Gotham / GothamMedium / GothamBold.

---

## 7. Detail teknis

- **Lazy tabs** — tab baru dibangun saat pertama dibuka; fitur yang didaftarkan setelah boot langsung nempel ke tab/group yang sudah ada.
- **Search** — kotak search di sidebar; hasil maksimal 8, klik untuk lompat ke tab + scroll + flash baris.
- **Popups** — dirender di ScreenGui (bukan root), jadi tidak terpotong `ClipsDescendants`; auto-flip bila tidak muat.
- **Window** — drag via header, resize handle kanan bawah, minimize, close. `AnchorPoint` root selalu `(0,0)`, posisi awal dikunci saat drag mulai, posisi/ukuran diklem ke viewport (dengan fallback `Camera.ViewportSize`), mendukung mouse + touch, dan config disimpan saat tombol dilepas. Ukuran logis tetap dipertahankan saat minimize.
- **Watermark** — pill kiri-atas dengan bar gradient, brand, nama player, dan separator.
- **Minimize** — window menyusut jadi logo teks `TH` tanpa background (T putih, H kuning); klik logo atau `RightShift` untuk balik.
- **Ikon** — semua ikon (search, tab, chevron, resize grip, close) digambar pakai Frame/UIStroke atau ASCII, jadi tidak pernah jadi kotak kosong di executor yang font-nya minim. Resize grip = tiga garis diagonal yang makin pendek.
- **Mount** — `gethui()` → `CoreGui` → `PlayerGui`, dengan `syn.protect_gui` bila tersedia.
- **Unload** — memutus semua koneksi input, menghapus GUI, membersihkan `getgenv()`.

---

## 8. Uji tanpa Roblox (Termux)

```bash
cd TRX-HUB
luac5.1 -p TRX-HUB.lua     # cek sintaks
lua5.1 tests/run.lua       # boot + 20 skenario
```

`tests/mock.lua` mengemulasi Instance, signal, tween, UIS, JSON, dan filesystem. Output yang diharapkan:

```
BOOT_OK
...
STEP_OK [persistence]
ALL_OK
```

Kalau semua `STEP_OK`, berarti alur boot, semua widget, search, tab, window control, late-register, reset, dan persistensi config berjalan tanpa error.

---

## 9. Catatan kompatibilitas

- Ditulis dengan sintaks **Lua 5.1-safe** (tanpa `+=`, `continue`, backtick, type annotation) agar bisa divalidasi `luac5.1` dan tetap jalan di Luau.
- Tidak memakai `require` eksternal — satu file mandiri.
- Font: Gotham / GothamMedium / GothamBold (bawaan Roblox).
- Semua akses executor dibungkus `pcall` dan dicek keberadaannya.
