# wlroots 0.20.2

Pluggable, composable, unopinionated modules for building a Wayland
compositor. Upstream project: <https://gitlab.freedesktop.org/wlroots/wlroots>.

Этот репозиторий содержит исходники upstream wlroots 0.20.2. Ниже — полная
инструкция по сборке и установке в Termux (Android).

## Содержание

- [Важно знать](#важно-знать)
- [Быстрый вариант: готовый пакет](#быстрый-вариант-готовый-пакет)
- [Сборка из этого репозитория](#сборка-из-этого-репозитория)
  - [1. Зависимости](#1-зависимости)
  - [2. Termux-патчи](#2-termux-патчи)
  - [3. Конфигурация, сборка и установка](#3-конфигурация-сборка-и-установка)
  - [4. Проверка](#4-проверка)
  - [5. Вариант без Termux:GUI](#5-вариант-без-termuxgui)
  - [6. Пересборка и обновление](#6-пересборка-и-обновление)
  - [7. Откат к пакету Termux](#7-откат-к-пакету-termux)
  - [8. Устранение неполадок](#8-устранение-неполадок)
- [Что устанавливается](#что-устанавливается)
- [Проверенное окружение](#проверенное-окружение)
- [Лицензия](#лицензия)

## Важно знать

- В Termux используется bionic libc, в которой нет `shm_open()`/`shm_unlink()`.
  Поэтому upstream-дерево «как есть» не собирается: нужен патч
  `0002-impl-shm-open.patch` из официального репозитория Termux.
- В Termux нет libinput, libseat, libdisplay-info и hwdata, поэтому бэкенды
  `drm` и `libinput` здесь не собираются. Используйте бэкенды `x11` и
  `termuxgui`. Опция `-Dsession=disabled` обязательна.
- Официальный пакет Termux дополнительно содержит backend Termux:GUI и
  исправленные пути Xwayland. Патчи ниже воспроизводят именно его.
- Все команды рассчитаны на Termux. Префикс установки — `$PREFIX`
  (`/data/data/com.termux/files/usr`), `sudo` не нужен.

## Быстрый вариант: готовый пакет

Если не нужно собирать именно это дерево, готовый wlroots ставится из репозитория
Termux:

```bash
pkg install x11-repo
pkg install wlroots
```

Проверка:

```bash
pkg show wlroots
pkg-config --modversion wlroots-0.20
```

## Сборка из этого репозитория

Дальнейшие команды выполняются из корня репозитория:

```bash
cd ~/Projects/wlroots-0.20
```

Дерево должно быть чистым. Если вы уже применяли патчи и хотите начать заново:

```bash
git reset --hard HEAD
git clean -fd
```

### 1. Зависимости

```bash
pkg install x11-repo
pkg install meson ninja clang pkg-config patch git curl \
  libwayland libwayland-protocols libdrm libxkbcommon libpixman \
  libglvnd-dev mesa-dev vulkan-loader-generic vulkan-headers glslang \
  libxcb xcb-util-renderutil xcb-util-wm xwayland littlecms termux-gui-c
```

Пояснения по пакетам:

| Пакет | Что даёт |
| --- | --- |
| `libwayland`, `libwayland-protocols` | Wayland server/client, `wayland-scanner`, протоколы |
| `libdrm`, `libxkbcommon`, `libpixman` | обязательные зависимости wlroots |
| `libglvnd-dev`, `mesa-dev` | EGL, GLES2, GBM для GLES2-рендерера и аллокатора GBM |
| `vulkan-loader-generic`, `vulkan-headers`, `glslang` | Vulkan-рендерер |
| `libxcb`, `xcb-util-renderutil`, `xcb-util-wm` | X11-бэкенд и Xwayland |
| `xwayland` | Xwayland и его pkg-config |
| `littlecms` | color-management (lcms2) |
| `termux-gui-c` | библиотека Termux:GUI для бэкенда `termuxgui` |

### 2. Termux-патчи

Скачиваются три официальных патча Termux и overlay с исходниками backend
Termux:GUI:

| Патч | Назначение |
| --- | --- |
| `0001-fix-hardcoded-paths.patch` | пути Xwayland и курсоров в `$PREFIX` |
| `0002-impl-shm-open.patch` | реализация `shm_open`/`shm_unlink` через файлы в `$PREFIX/tmp` |
| `0003-impl-termux-gui-backend.patch` | backend Termux:GUI и правки EGL/Vulkan/allocator |
| `src/` (overlay) | исходники `backend/termuxgui` и заголовки |

```bash
BASE=https://raw.githubusercontent.com/termux/termux-packages/master/x11-packages/wlroots
P="${TMPDIR:-$PREFIX/tmp}/wlroots-patches"
mkdir -p "$P"

curl -fsSL "$BASE/0001-fix-hardcoded-paths.patch"     -o "$P/1.patch"
curl -fsSL "$BASE/0002-impl-shm-open.patch"           -o "$P/2.patch"
curl -fsSL "$BASE/0003-impl-termux-gui-backend.patch" -o "$P/3.patch"

sed -i "s|@TERMUX_PREFIX@|$PREFIX|g" "$P/1.patch" "$P/2.patch"

patch -p1 < "$P/1.patch"
patch -p1 < "$P/2.patch"
patch -p1 < "$P/3.patch"

rm -rf "$P/tp"
git clone --depth 1 --filter=blob:none --sparse \
  https://github.com/termux/termux-packages "$P/tp"
git -C "$P/tp" sparse-checkout set x11-packages/wlroots/src
cp -r "$P/tp/x11-packages/wlroots/src/." .
```

Не применяйте патчи повторно на уже пропатченное дерево — `patch` завершится
ошибкой. Сбросить изменения можно командами из начала раздела.

### 3. Конфигурация, сборка и установка

В этом окружении каталог `/data/data/com.termux/files/lib` существует с правами
`000`, из-за чего Meson падает с `PermissionError`. Каталог пустой; достаточно
выдать владельцу доступ:

```bash
chmod 700 /data/data/com.termux/files/lib
```

Конфигурация:

```bash
meson setup build --prefix="$PREFIX" \
  -Dexamples=false \
  -Dxwayland=enabled \
  -Dsession=disabled \
  -Dbackends=x11,termuxgui \
  -Drenderers=gles2,vulkan \
  -Dwerror=false
```

`-Dwerror=false` нужен потому, что Termux-патч использует `alloca()`, а wlroots
по умолчанию собирается с `werror=true` и `-Walloca`.

Сборка и установка:

```bash
ninja -C build
ninja -C build install
```

Если каталог `build` уже существует после изменений настроек:

```bash
meson setup --reconfigure build --prefix="$PREFIX" \
  -Dexamples=false \
  -Dxwayland=enabled \
  -Dsession=disabled \
  -Dbackends=x11,termuxgui \
  -Drenderers=gles2,vulkan \
  -Dwerror=false
```

С нуля:

```bash
rm -rf build
```

### 4. Проверка

```bash
pkg-config --modversion wlroots-0.20
pkg-config --cflags --libs wlroots-0.20
ls -l "$PREFIX/lib/libwlroots-0.20.so"
ls "$PREFIX/include/wlroots-0.20/wlr/backend/termuxgui.h"
```

Ожидаемая версия — `0.20.2`. Заголовок `termuxgui.h` присутствует, если
применялся патч `0003`.

Проверка, что библиотека видит Termux:GUI:

```bash
readelf -d "$PREFIX/lib/libwlroots-0.20.so" | grep termuxgui
```

### 5. Вариант без Termux:GUI

Если backend Termux:GUI не нужен, нужен только патч `shm`:

```bash
BASE=https://raw.githubusercontent.com/termux/termux-packages/master/x11-packages/wlroots
P="${TMPDIR:-$PREFIX/tmp}/wlroots-patches"
mkdir -p "$P"

curl -fsSL "$BASE/0002-impl-shm-open.patch" -o "$P/2.patch"
sed -i "s|@TERMUX_PREFIX@|$PREFIX|g" "$P/2.patch"
patch -p1 < "$P/2.patch"

meson setup build --prefix="$PREFIX" \
  -Dexamples=false \
  -Dxwayland=enabled \
  -Dsession=disabled \
  -Dbackends=x11 \
  -Drenderers=gles2,vulkan \
  -Dwerror=false

ninja -C build
ninja -C build install
```

В этом варианте не нужны патчи `0001`/`0003`, overlay `src/` и пакет
`termux-gui-c`. Xwayland при этом будет использовать стандартные пути `/tmp`,
что в Termux обычно не работает, поэтому патч `0001` всё же рекомендуется.

### 6. Пересборка и обновление

После изменения исходников:

```bash
ninja -C build
ninja -C build install
```

После изменения `meson.options`, `meson.build` или состава патчей:

```bash
meson setup --reconfigure build --prefix="$PREFIX" \
  -Dexamples=false \
  -Dxwayland=enabled \
  -Dsession=disabled \
  -Dbackends=x11,termuxgui \
  -Drenderers=gles2,vulkan \
  -Dwerror=false
ninja -C build
ninja -C build install
```

### 7. Откат к пакету Termux

Сборка из исходников заменяет файлы пакета `wlroots`. Вернуть пакетный вариант:

```bash
pkg reinstall wlroots
```

или:

```bash
apt reinstall wlroots
```

Проверить, какой файл установлен:

```bash
dpkg -S "$PREFIX/lib/libwlroots-0.20.so"
pkg-config --modversion wlroots-0.20
```

### 8. Устранение неполадок

**`PermissionError: '/data/data/com.termux/files/lib'` при `meson setup`**

В этом окружении есть пустой каталог с правами `000`, который Meson пытается
прочитать при поиске библиотек:

```bash
chmod 700 /data/data/com.termux/files/lib
```

**`error: use of undeclared identifier 'shm_open'`**

Не применён патч `0002-impl-shm-open.patch`. Примените его и пересоберите с нуля
(`rm -rf build`).

**`ERROR: Dependency "wayland-server" ... not found`**

Не установлены зависимости:

```bash
pkg install libwayland libwayland-protocols libdrm libxkbcommon libpixman
```

**`Dependency "xcb-renderutil" not found`**

```bash
pkg install libxcb xcb-util-renderutil xcb-util-wm
```

**`Dependency "vulkan" not found` или `glslang not found`**

```bash
pkg install vulkan-loader-generic vulkan-headers glslang
```

Либо отключите Vulkan-рендерер: `-Drenderers=gles2`.

**`Dependency "termuxgui" not found`**

```bash
pkg install termux-gui-c
```

Либо используйте вариант без Termux:GUI из раздела 5.

**`patch` не применяется / `Reversed (or previously applied) patch detected`**

Дерево уже пропатчено. Сбросьте его:

```bash
git reset --hard HEAD
git clean -fd
```

**`ERROR: Session support is required for the DRM or libinput backends`**

На Android эти бэкенды не поддерживаются. Уберите их из `-Dbackends` и оставьте
`-Dsession=disabled`.

**Warnings `-Walloca` превращаются в ошибки**

Добавьте `-Dwerror=false` или соберите с
`CFLAGS="-Wno-alloca -Wno-strict-prototypes"`.

## Что устанавливается

| Путь | Содержимое |
| --- | --- |
| `$PREFIX/lib/libwlroots-0.20.so` | разделяемая библиотека |
| `$PREFIX/include/wlroots-0.20/wlr/` | публичные заголовки |
| `$PREFIX/lib/pkgconfig/wlroots-0.20.pc` | pkg-config для композиторов |

Композиторы, которые собираются против wlroots, после установки находят его так:

```bash
pkg-config --modversion wlroots-0.20
```

## Проверенное окружение

- Termux, Android, `aarch64`
- clang 21.1.8
- Meson 1.12.1, Ninja 1.12.1
- wlroots 0.20.2
- Wayland 1.26.0, wayland-protocols 1.49
- libdrm 2.4.134, libxkbcommon 1.13.2, pixman 0.46.4
- Mesa/GBM 26.2.6, Vulkan loader 1.4.368, glslang
- Xwayland 24.1.14, xcb 1.17.0
- termux-gui-c 0.1.3-9

Проверенная конфигурация Meson:

```text
drm-backend      : NO
x11-backend      : YES
libinput-backend : NO
termuxgui-backend: YES
xwayland         : YES
gles2-renderer   : YES
vulkan-renderer  : YES
gbm-allocator    : YES
udmabuf-allocator: NO
session          : NO
color-management : YES
```

## Лицензия

MIT. См. [LICENSE](LICENSE).
