# RemoteClass

RemoteClass - это набор Flutter-приложений для управления учебным классом в
локальной сети. По идее и интерфейсу проект ориентируется на Veyon: есть
отдельная управляющая консоль преподавателя и отдельная клиентская служба
ученика.

Цель проекта - дать преподавателю возможность видеть компьютеры учеников,
получать миниатюры экранов, отправлять команды, блокировать и разблокировать
экраны, отправлять сообщения и в дальнейшем выполнять настоящее удаленное
управление мышью и клавиатурой.

## Что уже реализовано

- Отдельный запуск приложений:
  - `RemoteClass Master` - консоль преподавателя;
  - `RemoteClass Student Service` - клиент ученика.
- Общий dev-режим с выбором роли оставлен только для разработки.
- Поиск преподавателя в локальной сети через UDP.
- TCP-канал сообщений между преподавателем и учеником.
- Подключение ученика через handshake с PIN занятия и постоянным ключом класса.
- Отклонение подключения при неверном PIN или ключе класса.
- Heartbeat между Master и Student Service.
- Автоматическое переподключение Student Service к последнему занятию.
- Список подключенных компьютеров в Master Console.
- Режим мониторинга с сеткой компьютеров.
- Статусы компьютеров: online/offline/locked.
- Передача миниатюр экрана от Student Service в Master Console.
- Оптимизация кадров перед отправкой.
- Переключаемые профили качества трансляции:
  - `Low` - 480px, JPEG 35, интервал 1800 мс;
  - `Balanced` - 960px, JPEG 55, интервал 1500 мс;
  - `High` - 1280px, JPEG 70, интервал 1000 мс.
- Экран Remote View с крупным live-просмотром экрана ученика.
- Блокировка и разблокировка одного компьютера.
- Групповые команды `Lock all` и `Unlock all`.
- Отправка текстовых сообщений ученику.
- Запрос помощи от ученика.
- Автозапуск Student Service при входе в Windows для текущего пользователя.
- Удаленный ввод на Windows через Win32 `SendInput`:
  - левый клик мыши;
  - правый клик мыши;
  - движение/перетаскивание мыши;
  - отправка текста клавиатуры.

## Важные ограничения текущей версии

Удаленный ввод сейчас выполняется на Windows. `Student Service` получает события
мыши и клавиатуры от `Master Console` и вызывает Win32 API для движения курсора,
кликов и ввода текста.

Для macOS и Linux пока нужен отдельный платформенный слой:

- macOS;
- Linux.

Координаты мыши передаются в нормализованном виде от `0` до `1` и сейчас
пересчитываются на основной экран ученика.

Захват экрана зависит от desktop-платформы и разрешений для `screen_capturer`.
Если ОС не разрешает захват экрана, в Master Console вместо live-миниатюры будет
показана fallback-иконка компьютера.

Кадры экрана перед отправкой уменьшаются и кодируются в JPEG. Профиль качества
можно менять из `Master Console`; `Student Service` применяет новые параметры
без переподключения.

## Требования

- Установленный Flutter SDK.
- Включенная поддержка desktop-приложений.
- Для текущего тестирования лучше использовать Windows.
- Для сборки Windows exe нужен Visual Studio Build Tools workload
  `Desktop development with C++` и компоненты:
  - MSVC C++ x64/x86 build tools;
  - C++ CMake tools for Windows;
  - Windows 10 SDK или Windows 11 SDK.

Проверить окружение:

```bash
flutter doctor
```

Установить зависимости:

```bash
flutter pub get
```

## Как запустить для теста

Самый простой способ проверки - запустить два разных entrypoint'а на одном
компьютере: один как `RemoteClass Master`, второй как
`RemoteClass Student Service`.

Ученику не нужно выбирать роль: при запуске student-приложения сразу открывается
экран клиента.

### 1. Запуск Master Console

Откройте первый терминал в папке проекта:

```bash
flutter run -d windows -t lib/main_master.dart
```

В открывшемся приложении:

1. Нажмите кнопку запуска службы.
2. Посмотрите PIN занятия и ключ класса в верхней части Master Console.
3. Оставьте это окно открытым.

### 2. Запуск Student Service

Откройте второй терминал в той же папке проекта:

```bash
flutter run -d windows -t lib/main_student.dart
```

Во втором окне приложения:

1. Нажмите кнопку поиска занятия.
2. Выберите найденное занятие преподавателя.
3. Нажмите кнопку подключения.
4. Введите PIN занятия и ключ класса, которые показаны в Master Console.
5. При необходимости включите переключатель `Запускать при входе в Windows`.

После подключения в `Master Console` должен появиться компьютер ученика. Через
несколько секунд, если захват экрана разрешен, в плитке компьютера появится
миниатюра экрана.

## Что проверить вручную

В `Master Console`:

- выбрать плитку ученика;
- открыть `Remote View` двойным кликом по плитке;
- отправить сообщение ученику;
- заблокировать и разблокировать ученика;
- проверить `Lock all` и `Unlock all`;
- переключить качество трансляции через меню `Low / Balanced / High`;
- проверить, что подключение с неверным PIN или ключом класса отклоняется;
- временно оборвать соединение и проверить, что Student Service показывает
  `Нет связи с Master`;
- восстановить связь с тем же занятием и проверить автоматическое
  переподключение;
- кликнуть или потянуть мышью по live-просмотру в `Remote View`;
- отправить текст через кнопку ввода текста.

В `Student Service`:

- проверить получение сообщения от преподавателя;
- проверить отображение последнего удаленного ввода;
- включить или выключить автозапуск при входе в Windows;
- нажать кнопку запроса помощи.

## Автозапуск Student Service

В Student Service есть переключатель `Запускать при входе в Windows`.

На Windows он создает или удаляет запись:

```text
HKCU\Software\Microsoft\Windows\CurrentVersion\Run\RemoteClassStudentService
```

Используется `HKCU`, поэтому права администратора не нужны. Автозапуск
настраивается только для текущего пользователя Windows.

Важно: запись автозапуска указывает на текущий исполняемый файл приложения. Для
реального использования включайте автозапуск у собранного или установленного
`Student Service`, а не у временного запуска через `flutter run`.

## Безопасное подключение через PIN и ключ класса

Master Console хранит постоянный ключ класса локально и показывает его в верхней
части окна преподавателя. Ключ можно скопировать, заменить вручную или
сгенерировать заново. При запуске службы Master Console дополнительно генерирует
6-значный PIN занятия.

Student Service может найти занятие через UDP discovery, но при подключении
должен отправить правильный PIN и ключ класса в handshake. Student Service
хранит ключ класса локально, поэтому обычно его нужно ввести один раз. Если PIN
или ключ неверный, Master Console:

- не добавляет компьютер в список;
- отправляет отказ подключения;
- показывает статус `Отклонено подключение: неверный PIN` или
  `Отклонено подключение: неверный ключ класса`.

Student Service при отказе закрывает соединение и показывает причину.

## Heartbeat и переподключение

После успешного handshake Master и Student Service обмениваются heartbeat каждые
5 секунд. Если Master не получает сообщений от ученика дольше 15 секунд,
компьютер помечается как `Offline`. Если Student Service не получает сообщений
от Master дольше 15 секунд или TCP-соединение закрывается, он показывает статус
`Нет связи с Master` и каждые 5 секунд пробует переподключиться к последнему
занятию с тем же PIN и ключом класса.

Кнопка `Отключиться` останавливает автоматическое переподключение и возвращает
Student Service к поиску занятий.

Текущая реализация подходит для MVP и локального класса. Для более строгой
защиты позже стоит добавить шифрование обмена и список доверенных устройств.

## Команды проверки проекта

Статический анализ:

```bash
flutter analyze
```

Тесты:

```bash
flutter test
```

Если менялись модели с JSON-сериализацией:

```bash
dart run build_runner build --delete-conflicting-outputs
```

## Entry points

В проекте есть три точки входа:

- `lib/main_master.dart` - отдельное приложение преподавателя.
- `lib/main_student.dart` - отдельное приложение ученика.
- `lib/main.dart` - общий dev-режим с выбором роли.

Для обычного тестирования используйте `main_master.dart` и `main_student.dart`.
`main.dart` нужен только как удобный режим разработки.

## Сборка отдельных приложений

Для Windows добавлены отдельные build-скрипты. Они выставляют нужную переменную
окружения, очищают Windows build-cache и собирают exe с правильным именем.

Сборка Master-приложения:

```bash
powershell -ExecutionPolicy Bypass -File scripts/build_master_windows.ps1
```

Результат:

```text
build/windows/x64/runner/Release/RemoteClassMaster.exe
```

Сборка Student-приложения:

```bash
powershell -ExecutionPolicy Bypass -File scripts/build_student_windows.ps1
```

Результат:

```text
build/windows/x64/runner/Release/RemoteClassStudent.exe
```

Внутри Windows CMake используется переменная окружения `REMOTE_CLASS_APP`:

- `master` -> `RemoteClassMaster.exe`;
- `student` -> `RemoteClassStudent.exe`;
- без переменной -> `RemoteClassDev.exe`.

Обычный `flutter build windows -t ...` без переменной окружения соберет dev-имя,
поэтому для финальных сборок используйте скрипты выше.

### Linux: Lubuntu Master и RedOS Student

Для Linux добавлены отдельные точки сборки под схему развертывания:

- Lubuntu -> `RemoteClass Master`;
- RedOS -> `RemoteClass Student Service`.

Debug-запуск Master на Lubuntu:

```bash
bash scripts/run_master_debug_lubuntu.sh
```

Debug-запуск Student на RedOS:

```bash
bash scripts/run_student_debug_redos.sh
```

Portable-сборка Master на Lubuntu:

```bash
bash scripts/build_master_lubuntu.sh
```

Результат:

```text
build/linux/x64/release/bundle/RemoteClassMaster
```

Portable-сборка Student на RedOS:

```bash
bash scripts/build_student_redos.sh
```

Результат:

```text
build/linux/x64/release/bundle/RemoteClassStudent
```

Сборка `.deb`-пакета для Lubuntu Master:

```bash
bash scripts/package_master_lubuntu_deb.sh
```

Результат:

```text
dist/remoteclass-master-lubuntu_0.1.0_amd64.deb
```

Установка на Lubuntu:

```bash
sudo apt install ./dist/remoteclass-master-lubuntu_0.1.0_amd64.deb
```

Сборка `.rpm`-пакета для RedOS Student:

```bash
bash scripts/package_student_redos_rpm.sh
```

Результат:

```text
dist/remoteclass-student-redos-0.1.0-1.x86_64.rpm
```

Установка на RedOS:

```bash
sudo dnf install ./dist/remoteclass-student-redos-0.1.0-1.x86_64.rpm
```

Student-пакет для RedOS добавляет ярлык приложения и autostart-файл
`/etc/xdg/autostart/remoteclass-student.desktop`, чтобы Student Service
запускался при входе пользователя в графическую сессию.

Внутри Linux CMake используется та же переменная окружения `REMOTE_CLASS_APP`:

- `master` -> `RemoteClassMaster`;
- `student` -> `RemoteClassStudent`;
- без переменной -> `RemoteClassDev`.

## Сборка и установка на компьютеры

### Быстрая сборка (Portable)

Простой способ — собрать portable-версии, которые можно скопировать на любой компьютер без установки.

**Master (консоль преподавателя):**

```powershell
powershell -ExecutionPolicy Bypass -File scripts/build_master_windows.ps1
```

Результат: `build\windows\x64\runner\Release\RemoteClassMaster.exe`

**Student Service (клиент ученика):**

```powershell
powershell -ExecutionPolicy Bypass -File scripts/build_student_windows.ps1
```

Результат: `build\windows\x64\runner\Release\RemoteClassStudent.exe`

Перенесите папку `build\windows/x64/runner/Release` целиком на нужный компьютер и запустите соответствующий `.exe`. Для Student Service создайте ярлык на рабочем столе.

---

### Установщики (Setup.exe)

Для удобной установки на ученические компьютеры соберите `.exe`-установщик.

**Student Installer:**

```powershell
powershell -ExecutionPolicy Bypass -File scripts/package_student_installer_windows.ps1
```

Результат: `dist\RemoteClassStudentSetup.exe`

Установщик:
- распаковывает приложение в `%LOCALAPPDATA%\Programs\RemoteClassStudent`;
- создаёт ярлык в меню Пуск;
- создаёт ярлык на рабочем столе;
- автоматически запускает Student Service после установки.

**Master Installer** (аналогично):

```powershell
# Сначала соберите Master
powershell -ExecutionPolicy Bypass -File scripts/build_master_windows.ps1
# Затем соберите установщик аналогично package_student_installer_windows.ps1
# (скрипт для Master аналогичный — уберите student и создайте RemoteClassMasterSetup)
```

---

### Что нужно для сборки

- Установленный Flutter SDK с поддержкой desktop.
- Visual Studio Build Tools с workload `Desktop development with C++`.
- Для установщиков: установленный .NET SDK 9.
- Для Lubuntu-сборки: `clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev`, `dpkg-dev`.
- Для RedOS-сборки: `clang`, `cmake`, `ninja-build`, `pkgconfig`, `gtk3-devel`, `rpm-build`.

Проверить окружение:

```bash
flutter doctor
```

---

## Структура проекта

```text
lib/
  app.dart
  router.dart
  core/
    constants/
    models/
  services/
    discovery_service.dart
    network_service.dart
    screen_capture_service.dart
  features/
    role_selection/
    teacher/
    student/
```

Ключевые файлы:

- `lib/services/discovery_service.dart` - поиск занятий через UDP.
- `lib/services/network_service.dart` - TCP-транспорт JSON-сообщений.
- `lib/services/screen_capture_service.dart` - захват экрана.
- `lib/services/autostart_service.dart` - автозапуск Student Service через реестр Windows.
- `lib/features/teacher/teacher_dashboard_screen.dart` - Master Console.
- `lib/features/teacher/remote_control_screen.dart` - Remote View.
- `lib/features/student/student_client_screen.dart` - интерфейс Student Service.
- `lib/features/student/cubit/student_cubit.dart` - обработка команд на стороне ученика.
- `lib/features/teacher/cubit/teacher_cubit.dart` - логика устройств и команд преподавателя.

## Следующие шаги разработки

- Добавить `InputControlService` для macOS/Linux.
- Улучшить пересчет координат мыши с учетом соотношения сторон live-просмотра.
- Добавить скрытый режим/иконку в трее для Student Service.
- Автоматически подбирать качество кадров под скорость сети.
- Добавить авторизацию или подтверждение подключения ученика.
- Добавить группы классов и сохраненный список компьютеров.
- Добавить настройку интервалов heartbeat/reconnect и backoff для долгих обрывов.
