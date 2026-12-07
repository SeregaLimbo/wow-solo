# WoW Solo

Локальная одиночная кампания для World of Warcraft: Wrath of the Lich King 3.3.5a (12340) на Windows. Сервер работает на AzerothCore. В комплекте исходники модулей, клиентские аддоны, патч ручного боя и сценарии запуска.

- Опыт за обычные квесты ×3, за убийства ×1. AutoBalance и Solo LFG для одиночных подземелий.
- Ручной ближний бой для воина с одним оружием. Привязка удара к клавише, переключаемая камера со взмахом на ЛКМ.
- Консоль F3 для предметов, золота, GM-режима, телепорта, опыта, способностей, характеристик и скорости.
- F7 переключает полёт ×20. При выключении возвращаются гравитация и скорость ×1.

## Установка на Windows

Понадобятся Git, запущенный Docker Desktop с Linux-контейнерами и собственный клиент WoW 3.3.5a (12340). Для готовых сценариев запуска используется русская локализация `ruRU`. Первый запуск Docker потребует подключения к интернету для базовых образов и серверных карт.

1. Склонируйте этот репозиторий в отдельную папку. Из неё запустите подготовку, указав путь к своему клиенту.

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\Prepare Server.ps1" -ClientFolder "C:\Games\World of Warcraft"
   ```

2. Откройте PowerShell в созданной папке `AzerothCore-Solo`. В первый раз соберите образы и дождитесь запуска мира.

   ```powershell
   docker --context desktop-linux compose build ac-db-import ac-authserver ac-worldserver ac-client-data-init
   docker --context desktop-linux compose up -d --no-build --wait --wait-timeout 600
   ```

3. Сохраните копию исходного `Data\ruRU\realmlist.wtf` вне репозитория и укажите в игровом файле локальный сервер.

   ```text
   set realmlist 127.0.0.1
   set patchlist 127.0.0.1
   set realmlistbn ""
   ```

4. Откройте консоль мира через `docker --context desktop-linux attach wow-solo-ac-worldserver-1` и создайте свой аккаунт. Вместо `YOUR_PASSWORD` подставьте новый пароль длиной до 16 символов. Для выхода из консоли нажмите `Ctrl+P`, затем `Ctrl+Q`.

   ```text
   account create SOLOADMIN YOUR_PASSWORD
   account set gmlevel SOLOADMIN 3 -1
   ```

5. Запустите `Play WoW Solo.cmd` из папки клиента и войдите в игру. Сценарий ждёт готовности мира перед открытием клиента.

## Игра и настройки

- **F6** или `/solomouse` включает боевой обзор и ручной бой. ЛКМ — удар по выбранной цели, ПКМ или повторное F6 — вернуть курсор. Tab выбирает ближайшего противника. Чтобы оставить только удар на клавише, используйте `.solomelee on` и назначьте «Manual melee swing» в настройках клавиш WoW. Команда `.solomelee off` возвращает штатную автоатаку. В режиме с курсором интерфейс доступен как обычно.
- **F3** открывает консоль. Во вкладке «Движение» регулируется скорость. **F7** включает полёт ×20, Пробел поднимает персонажа, повторное F7 возвращает гравитацию и ×1.
- Множители опыта меняются в `AzerothCore-Solo/.env` через `SOLO_XP_QUEST` и `SOLO_XP_KILL`. После правки перезапустите мир командой `docker compose up -d --no-build --no-deps ac-worldserver`. Изменения через F3 действуют до перезапуска или перезагрузки конфигурации.
- Для резервной копии персонажей и аккаунтов запустите `Back Up WoW Solo.cmd`. SQL-файл появится в папке `WoW-Solo-Backups`.
- Для автовхода сначала сохраните имя `SOLOADMIN` на экране входа клиента и один раз войдите в игру. Затем при желании создайте файл `AzerothCore-Solo\var\solo-login.txt` с двумя строками `Account: SOLOADMIN` и `Password: YOUR_PASSWORD`. Храните файл только локально. Автовход выполняется после запуска игры через `Play WoW Solo.cmd`. Параметр `--manual` запускает клиент с обычным входом.

## Исходники

Версии [AzerothCore](https://github.com/azerothcore/azerothcore-wotlk), [AutoBalance](https://github.com/azerothcore/mod-autobalance) и [Solo LFG](https://github.com/azerothcore/mod-solo-lfg) зафиксированы в `Prepare Server.ps1`. Проект поставляется с лицензией GPL-2.0. В репозитории есть только исходники и сценарии проекта. Игровой клиент и личные данные хранятся отдельно.
