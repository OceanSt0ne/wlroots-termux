# wlroots 0.20.2 (Termux)

Pluggable, composable, unopinionated modules for building a Wayland
compositor. Upstream project: <https://gitlab.freedesktop.org/wlroots/wlroots>.

В этом репозитории уже применены официальные Termux-патчи для wlroots 0.20.2
(реализация `shm_open`, исправленные пути Xwayland и backend Termux:GUI), а
также дополнительные патчи, необходимые для корректной работы `noctalia` в
`mango-termux` на Android/Termux. Дополнительно патчить ничего не нужно —
можно сразу собирать.

## Содержание

- [Важно знать](#важно-знать)
- [Зачем нужен этот форк](#зачем-нужен-этот-форк)
- [Быстрый вариант: готовый пакет](#быстрый-вариант-готовый-пакет)
- [Сборка из этого репозитория](#сборка-из-этого-репозитория)
  - [1. Зависимости](#1-зависимости)
  - [2. Сборка и установка](#2-сборка-и-установка)
  - [3. Проверка](#3-проверка)
  - [4. Пересборка и сброс](#4-пересборка-и-сброс)
  - [5. Откат к пакету Termux](#5-откат-к-пакету-termux)
  - [6. Устранение неполадок](#6-устранение-неполадок)
- [Что устанавливается](#что-устанавливается)
- [Применённые Termux-патчи](#применённые-termux-патчи)
- [Дополнительные патчи для mango-termux / Noctalia](#дополнительные-патчи-для-mango-termux--noctalia)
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
- Сборка проверена: `./build-termux.sh` завершается успешно (конфигурация, сборка и установка).

## Зачем нужен этот форк

Базовый `mango` может работать и на стоковом пакете `wlroots` из репозитория
Termux. Этот форк нужен в первую очередь для **Noctalia** в `mango-termux`:
на Android/Termux без доступного `/dev/dri/renderD128` и DRI3 стоковый
`wlroots` 0.20.2 теряет буферы X11-вывода и не успевает освобождать слоты
swapchain, из-за чего оболочка Noctalia может не отрисоваться или получить
чёрный/пустой слой.

Дополнительные изменения в этом репозитории:

- `WLR_SWAPCHAIN_CAP` увеличен с 4 до 8 и добавлена переработка «застрявших»
  слотов swapchain — это устраняет исчерпание буферов при KGSL/Zink.
- X11-бэкенд освобождает буферы сразу, если DRI3 недоступен (события
  `Present` в этом случае не приходят).
- `WLR_SHM_8BIT_ONLY=1` ограничивает `wl_shm` форматами `ARGB8888`/`XRGB8888`,
  чтобы Mesa EGL выбирала 8-битные конфиги вместо 10-битных.
- `MANGO_NO_DMABUF` управляет глобалом `zwp_linux_dmabuf_v1`: в
  `mango-termux` по умолчанию `MANGO_NO_DMABUF=0` (dmabuf включён), а
  `1/true/yes/on` его отключают. В wlroots флаг подавляет дублирующее
  создание глобала; основной глобал создаёт `mango` в `src/main.c`.
- Диапазон Xwayland-дисплеев увеличен до `:256`, чтобы не конфликтовать с
  уже занятым `:0` от Termux:X11.
- Добавлена обработка 10-битных и 8-битных форматов с 2-битной альфой,
  которую Zink может записывать в старшие биты.

Если Noctalia не нужна, можно остаться на стоковом `wlroots` — см. раздел
[Откат к пакету Termux](#5-откат-к-пакету-termux).

## Быстрый вариант: готовый пакет

Если не нужно собирать именно это дерево, готовый wlroots ставится из репозитория
Termux:

```bash
apt install x11-repo
apt install wlroots
```

Проверка:

```bash
pkg show wlroots
pkg-config --modversion wlroots-0.20
```

Стоковый пакет подходит для базового `mango`, но не содержит патчей для
Noctalia. Для Noctalia собирайте этот репозиторий.

## Сборка из этого репозитория

Все команды выполняются из корня репозитория:

```bash
cd ~/wlroots-termux
```

### 1. Зависимости

```bash
apt install x11-repo tur-repo
apt install meson ninja clang pkg-config patch git \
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

### 2. Сборка и установка

Используйте скрипт:

```bash
./build-termux.sh
```

Он:
- при необходимости удаляет старый `build/` (`rm -rf build`);
- временно делает `/data/data/com.termux/files/lib` доступным для Meson и
  восстанавливает его режим при выходе;
- задаёт `PKG_CONFIG_PATH` / `PKG_CONFIG_LIBDIR` и передаёт
  `--pkg-config-path`, `--libdir="$PREFIX/lib"`, `--includedir="$PREFIX/include"`;
- запускает `meson setup build` с
  `--buildtype=release -Doptimization=3` и
  `-Dexamples=false -Dxwayland=enabled -Dsession=disabled -Dbackends=x11,termuxgui -Drenderers=gles2,vulkan -Dwerror=false`;
  при `--no-clean` на уже сконфигурированном `build/` используется
  `meson setup --reconfigure`;
- выполняет `ninja -C build` и `ninja -C build install`.

Полезные варианты:

```bash
./build-termux.sh --configure-only   # только meson setup
./build-termux.sh --no-clean        # переконфигурировать существующий build/ через --reconfigure
```

Если запускаете Meson вручную, сначала выдайте доступ каталогу и задайте пути:

```bash
chmod 700 /data/data/com.termux/files/lib
export PKG_CONFIG_PATH="$PREFIX/lib/pkgconfig:$PREFIX/share/pkgconfig"
export PKG_CONFIG_LIBDIR="$PKG_CONFIG_PATH"
meson setup build --prefix="$PREFIX" \
  --libdir="$PREFIX/lib" --includedir="$PREFIX/include" \
  --pkg-config-path="$PKG_CONFIG_PATH" \
  --buildtype=release -Doptimization=3 \
  -Dexamples=false -Dxwayland=enabled -Dsession=disabled \
  -Dbackends=x11,termuxgui -Drenderers=gles2,vulkan -Dwerror=false
ninja -C build
ninja -C build install
```

`-Dwerror=false` нужен потому, что Termux-патч использует `alloca()`, а wlroots
по умолчанию собирается с `werror=true` и `-Walloca`.

> Скрипт восстанавливает режим `000` у `/data/data/com.termux/files/lib` после
> завершения. Если запускаете Meson вручную, верните режим сами:
> `chmod 000 /data/data/com.termux/files/lib`.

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
./build-termux.sh --no-clean
```

Полная пересборка с нуля (скрипт сам удаляет `build/`):

```bash
./build-termux.sh
```

Если меняли `meson.options`, `meson.build` или настройки, используйте полную
пересборку или удалите каталог вручную:

```bash
rm -rf build
./build-termux.sh
```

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

Сборка из исходников заменяет файлы пакета `wlroots`. Вернуть стоковый
пакетный вариант:

```bash
apt install --reinstall wlroots
```

Убедиться, что установлен именно пакет:

```bash
dpkg -S "$PREFIX/lib/libwlroots-0.20.so"
pkg-config --modversion wlroots-0.20
```

### 6. Устранение неполадок

**`PermissionError: '/data/data/com.termux/files/lib'` при `meson setup`**

Meson 1.12+ читает `cc --print-search-dirs`, а Clang возвращает
`$PREFIX/bin/../../lib` → `/data/data/com.termux/files/lib`. Если этот каталог
существует с правами `000`, Meson падает с
`[Errno 13] Permission denied`.

Самый простой путь — `./build-termux.sh`: он временно выдаёт доступ и
восстанавливает режим. При ручном запуске:

```bash
chmod 700 /data/data/com.termux/files/lib
# ... meson setup / ninja ...
chmod 000 /data/data/com.termux/files/lib
```

Если каталога нет — ничего делать не нужно. Другой `--prefix` или
`PKG_CONFIG_LIBDIR` эту проблему не решает: путь приходит из
`cc --print-search-dirs`, а не из pkg-config.

**`error: use of undeclared identifier 'shm_open'`**

Вы собираете не это дерево или откатили патч `shm`. Убедитесь, что находитесь в
корне этого репозитория и файл `util/shm.c` содержит блок `#ifdef __ANDROID__`.

**`ERROR: Dependency "wayland-server" ... not found`**

Не установлены зависимости:

```bash
apt install libwayland libwayland-protocols libdrm libxkbcommon libpixman
```

**`Dependency "xcb-renderutil" not found`**

```bash
apt install libxcb xcb-util-renderutil xcb-util-wm
```

**`Dependency "vulkan" not found` или `glslang not found`**

```bash
apt install vulkan-loader-generic vulkan-headers glslang
```

Либо отключите Vulkan-рендерер: `-Drenderers=gles2`.

**`Dependency "termuxgui" not found`**

```bash
apt install termux-gui-c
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

## Дополнительные патчи для mango-termux / Noctalia

Эти изменения не входят в официальный пакет Termux и нужны для стабильной
работы Noctalia на Android:

| Файл | Изменение |
| --- | --- |
| `include/wlr/render/swapchain.h` | `WLR_SWAPCHAIN_CAP` 4 → 8 |
| `render/swapchain.c` | переработка «застрявших» слотов вместо ошибки `No free output buffer slot` |
| `backend/x11/output.c`, `include/backend/x11.h` | немедленное освобождение буфера при отсутствии DRI3 |
| `types/wlr_shm.c` | `WLR_SHM_8BIT_ONLY=1` → только `ARGB8888`/`XRGB8888` |
| `render/wlr_renderer.c` | `MANGO_NO_DMABUF` подавляет дублирующее создание `zwp_linux_dmabuf_v1` |
| `xwayland/sockets.c` | диапазон дисплеев Xwayland до `:256` |
| `render/gles2/texture.c`, `render/pixman/renderer.c` | обработка 2-битной альфы Zink в 10/8-битных форматах |

`WLR_SWAPCHAIN_CAP=8` и немедленное освобождение X11-буферов особенно важны
для `mango-termux`: без них при KGSL/Zink накапливаются занятые слоты, и
композитор перестаёт получать буферы для вывода.

## Проверенное окружение

- Termux, Android, `aarch64`
- clang 21.1.8
- Meson 1.12.1, Ninja 1.13.2
- wlroots 0.20.2
- Wayland 1.26.0, wayland-protocols 1.49
- libdrm 2.4.134, libxkbcommon 1.13.2, pixman 0.46.4
- Mesa/GBM 26.3.1, Vulkan loader 1.4.369, glslang 16.6.0
- Xwayland 24.1.15, xcb 1.17.0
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
