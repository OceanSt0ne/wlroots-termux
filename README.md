# wlroots 0.20.2 (Termux)

Pluggable, composable, unopinionated modules for building a Wayland
compositor. Upstream project: <https://gitlab.freedesktop.org/wlroots/wlroots>.

В этом репозитории уже применены официальные Termux-патчи для wlroots 0.20.2:
реализация `shm_open`, исправленные пути Xwayland и backend Termux:GUI.
Дополнительно патчить ничего не нужно — можно сразу собирать.

## Содержание

- [Важно знать](#важно-знать)
- [Быстрый вариант: готовый пакет](#быстрый-вариант-готовый-пакет)
- [Сборка из этого репозитория](#сборка-из-этого-репозитория)
  - [1. Зависимости](#1-зависимости)
  - [2. Конфигурация, сборка и установка](#2-конфигурация-сборка-и-установка)
  - [3. Проверка](#3-проверка)
  - [4. Пересборка и сброс](#4-пересборка-и-сброс)
  - [5. Откат к пакету Termux](#5-откат-к-пакету-termux)
  - [6. Устранение неполадок](#6-устранение-неполадок)
- [Что устанавливается](#что-устанавливается)
- [Применённые Termux-патчи](#применённые-termux-патчи)
- [Проверенное окружение](#проверенное-окружение)
- [Лицензия](#лицензия)

## Важно знать

- В Termux используется bionic libc, в которой нет `shm_open()`/`shm_unlink()`.
  В этом репозитории уже есть патч, реализующий их через файлы в `$PREFIX/tmp`.
  Без него upstream-дерево не собирается.
- В Termux нет libinput, libseat, libdisplay-info и hwdata, поэтому бэкенды
  `drm` и `libinput` здесь не собираются. Используйте бэкенды `x11` и
  `termuxgui`, а также `-Dsession=disabled`.
- Патчи соответствуют официальному пакету Termux `wlroots 0.20.2` и добавляют
  backend Termux:GUI, исправленные пути Xwayland и курсоров.
- Все команды рассчитаны на Termux. Префикс установки — `$PREFIX`
  (`/data/data/com.termux/files/usr`), `sudo` не нужен.
- Сборка проверена: `meson setup` и `ninja` завершаются успешно.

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

Все команды выполняются из корня репозитория:

```bash
cd ~/Projects/wlroots-0.20
```

### 1. Зависимости

```bash
pkg install x11-repo
pkg install meson ninja clang pkg-config patch git \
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

### 2. Конфигурация, сборка и установка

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

Если каталог `build` уже существует после изменения настроек:

```bash
meson setup --reconfigure build --prefix="$PREFIX" \
  -Dexamples=false \
  -Dxwayland=enabled \
  -Dsession=disabled \
  -Dbackends=x11,termuxgui \
  -Drenderers=gles2,vulkan \
  -Dwerror=false
```

### 3. Проверка

```bash
pkg-config --modversion wlroots-0.20
pkg-config --cflags --libs wlroots-0.20
ls -l "$PREFIX/lib/libwlroots-0.20.so"
ls "$PREFIX/include/wlroots-0.20/wlr/backend/termuxgui.h"
```

Ожидаемая версия — `0.20.2`. Заголовок `termuxgui.h` должен присутствовать.

Проверка, что библиотека видит Termux:GUI:

```bash
readelf -d "$PREFIX/lib/libwlroots-0.20.so" | grep termuxgui
```

### 4. Пересборка и сброс

После изменения исходников:

```bash
ninja -C build
ninja -C build install
```

После изменения `meson.options`, `meson.build` или настроек:

```bash
rm -rf build
```

и повторите конфигурацию из раздела 2.

Сбросить локальные изменения, сохранив уже применённые Termux-патчи:

```bash
git reset --hard HEAD
git clean -fd
```

Патчи находятся в коммите, поэтому `git reset` их не удаляет.

Если вы ранее применяли патчи вручную по старой инструкции, сначала сбросьте
дерево:

```bash
git reset --hard HEAD
git clean -fd
```

### 5. Откат к пакету Termux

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

### 6. Устранение неполадок

**`PermissionError: '/data/data/com.termux/files/lib'` при `meson setup`**

В этом окружении есть пустой каталог с правами `000`, который Meson пытается
прочитать при поиске библиотек:

```bash
chmod 700 /data/data/com.termux/files/lib
```

**`error: use of undeclared identifier 'shm_open'`**

Вы собираете не это дерево или откатили патч `shm`. Убедитесь, что находитесь в
корне этого репозитория и файл `util/shm.c` содержит блок `#ifdef __ANDROID__`.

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

**`ERROR: Session support is required for the DRM or libinput backends`**

На Android эти бэкенды не поддерживаются. Уберите их из `-Dbackends` и оставьте
`-Dsession=disabled`.

**Warnings `-Walloca` превращаются в ошибки**

Добавьте `-Dwerror=false` или соберите с
`CFLAGS="-Wno-alloca -Wno-strict-prototypes"`.

**`patch`/старые команды из интернета не применяются**

Не нужно применять патчи повторно: они уже в этом репозитории. Сбросьте дерево
командами из раздела 4.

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

## Применённые Termux-патчи

Источник: <https://github.com/termux/termux-packages/tree/master/x11-packages/wlroots>

| Патч | Назначение |
| --- | --- |
| `0001-fix-hardcoded-paths.patch` | пути Xwayland и курсоров в `$PREFIX` |
| `0002-impl-shm-open.patch` | `shm_open`/`shm_unlink` через файлы в `$PREFIX/tmp` |
| `0003-impl-termux-gui-backend.patch` | backend Termux:GUI и правки EGL/Vulkan/allocator |
| `src/` (overlay) | исходники `backend/termuxgui` и заголовки |

Применённые изменения:

- `util/shm.c` — реализация `shm_open`/`shm_unlink` для Android.
- `xwayland/sockets.c`, `xwayland/server.c`, `xcursor/xcursor.c` — пути Termux.
- `backend/termuxgui/` — новый backend Termux:GUI.
- `include/backend/termuxgui.h`, `include/wlr/backend/termuxgui.h` — заголовки.
- `backend/backend.c`, `backend/meson.build`, `meson.build`, `meson.options`,
  `include/meson.build`, `include/wlr/config.h.in` — подключение backend.
- `render/allocator/allocator.c`, `render/egl.c`,
  `render/vulkan/renderer.c`, `render/vulkan/vulkan.c`,
  `render/wlr_renderer.c`, `types/wlr_linux_dmabuf_v1.c` — правки для Android.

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
