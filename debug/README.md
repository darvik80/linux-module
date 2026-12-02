# Отладка модуля в QEMU

Отдельное ядро 6.12.57 со символами для gdb. Это не ядро WSL: у ядра Microsoft нет отладочных символов и gdbstub. Гость — маленькая initramfs с busybox. Каталог `/mnt` в госте — это virtio-9p на `/opt/debug/share` в контейнере, оттуда берутся `hello.ko` и `hello_user`.

Образ большой: исходники ядра, `vmlinux` с debug info и инструменты сборки. Нужен запущенный Docker Desktop и примерно 20 ГБ в диске Docker.

Отладчик CLion для этой конфигурации — `/usr/bin/gdb` из WSL, потому что у конфигурации toolchain WSL. Пути в gdb поэтому `/mnt/c/...` и `/mnt/d/...`.

## Сборка и запуск

В PowerShell из корня репозитория:

```powershell
powershell -ExecutionPolicy Bypass -File debug\up.ps1
```

Первая сборка качает и компилирует ядро. Повторный запуск берёт ядро из кэша Docker, пересобирает модуль и initramfs и поднимает QEMU заново. Гость при этом перезагружается.

Дождитесь приглашения `~ #`. В госте каждая команда — отдельная строка:

```sh
insmod /mnt/hello.ko
/mnt/hello_user
/mnt/hello_user ping
```

Первая команда `hello_user` печатает текущее сообщение, вторая записывает `ping` и печатает его. `cat /dev/hello` и `echo text > /dev/hello` делают то же самое.

Выход из QEMU: `Ctrl-a`, затем `x`.

## Правка модуля без перезапуска QEMU

Пока контейнер `hello-debug` работает:

```powershell
powershell -ExecutionPolicy Bypass -File debug\module.ps1
```

Скрипт собирает только `hello.ko` и `hello_user` внутри уже запущенного контейнера. Ядро, образ и QEMU не трогает. Новый `hello.ko` попадает в `/mnt` гостя и в `%USERPROFILE%\hello-debug\module`, откуда его читает gdb.

В госте, если модуль уже загружен:

```sh
rmmod hello
insmod /mnt/hello.ko
```

`debug\up.ps1` для такой правки не нужен: он перезапускает гостя. `modules_prepare` выполняется только если в дереве ядра ещё нет `scripts/module.lds`.

Модуль собирается с `-Og -fno-omit-frame-pointer -fno-inline`. `-O0` это ядро не собирает: встроенные проверки `copy_from_user` не проходят компиляцию.

## CLion

CLion не запускает QEMU. Он подключается к уже работающему gdbstub `127.0.0.1:1234` конфигурацией **Remote Debug** (в русской локали «Удаленная отладка»). Пункта GDB Remote Debug в списке нет.

Один раз, пока контейнер запущен, скопируйте символы. Повторно это нужно только после смены ядра в образе: скрипт заменяет и `vmlinux`, и `scripts\gdb`.

```powershell
powershell -ExecutionPolicy Bypass -File debug\export-symbols.ps1
```

Файлы оказываются в `%USERPROFILE%\hello-debug`. В `vmlinux` уже есть секция `.gdb_index`, поэтому следующий запуск отладки не разбирает всю отладочную информацию заново. Новый `export-symbols.ps1` приносит `vmlinux` из образа без этой секции. Индекс возвращается так:

```powershell
wsl -e bash -lc "gdb-add-index /mnt/c/Users/darvik/hello-debug/vmlinux"
```

Тот же экспорт заменяет `scripts\gdb`. В рабочей копии `symbols.py` есть раскладка секций модуля и вызов `debug/prepare_ko.py`. Свежий файл из ядра этого не содержит, и часы глобальных переменных снова показывают байты кода.

В CLion: **Settings → Build, Execution, Deployment → Toolchains → WSL**, Debugger: `/usr/bin/gdb`. В CLion 2026.2 и новее отладчик выбирается в **Settings → Debugger → Debug Profiles**: профиль GDB с тем же путём. Адрес `127.0.0.1:1234` туда не пишется. Затем **Run → Edit Configurations → + → Remote Debug**:

| Поле | Значение |
|---|---|
| target remote args | `127.0.0.1:1234` |
| Symbol file | `%USERPROFILE%\hello-debug\vmlinux` |
| Path mapping | `:/opt/debug/modbuild/module` → `/mnt/d/Projects/linux/linux-module/module` |
| Path mapping | `:/opt/debug/modbuild/include` → `/mnt/d/Projects/linux/linux-module/include` |

Локальная сторона — путь WSL. Путь `D:\...` gdb из WSL не открывает, и `hello.c` остаётся неизвестным. Удалённая сторона в сохранённой конфигурации начинается с двоеточия. `debug/gdbinit` к конфигурации не подключать: CLion сам выполняет `target remote`.

WSL gdb при старте читает `~/.config/gdb/gdbinit`, а тот подключает `debug/wsl-gdbinit`. Этот файл держит точки останова в ожидании модуля, поправляет пути к исходникам, после остановки загружает скрипты ядра и символы `hello.ko`, и перед чтением отладочной информации разводит секции модуля по разным адресам. Вручную во вкладке GDB те же команды не вводятся.

Порядок:

1. `debug\up.ps1` и дождаться `~ #`.
2. Запустить конфигурацию QEMU. Гость остановится, это нормально. Resume отпускает его.
3. В госте: `insmod /mnt/hello.ko`.
4. Точка в `hello.c` встаёт в момент загрузки модуля. До `insmod` адреса модуля ещё нет, строка `No source file named .../hello.c` в этот момент ожидаема.

Пока эта сессия подключена к порту 1234, второй gdb к тому же порту её отключает. `docker exec hello-debug /opt/debug/gdb.sh` — отдельный сеанс без CLion, не параллельно ему.

## Что видно в отладчике

`message` — буфер в `.bss`. Часы показывают текст, который модуль туда скопировал (`hello from WSL`, пока его не заменили). `ret` после чтения — длина этого текста, для исходного приветствия это 14.

`buf` и `file` на строке `return` остаются `<optimized out>`: к этому месту их регистры уже заняты. Указатель `buf` виден на строке с `simple_read_from_buffer`.

Синяя строка на открывающей скобке `hello_read` — пролог функции. Точка останова на вызове `simple_read_from_buffer` срабатывает после Resume, это другое место остановки.
