# AraChat Android

Нативный Android-клиент AraChat на React Native. Минимальная версия ОС — Android 8.0 (API 26), идентификатор приложения — `arachat.messenger`.

Реализация Android v1 завершена. До публичного релиза остаются проверки на
физических устройствах, настройка production-инфраструктуры push, выпуск
подписанного APK и публикация в RuStore; полный чек-лист находится в
`../../plans/android-rustore-plan.md`.

## Локальная подготовка

Перед первой сборкой нужны Node.js 22+, JDK 17 и Android SDK. Для текущей версии React Native установите следующие пакеты SDK:

```sh
sdkmanager "platforms;android-37.0" "build-tools;37.0.0" "ndk;27.1.12297006" "cmake;3.22.1"
```

Задайте `JAVA_HOME`, `ANDROID_HOME` и `ANDROID_SDK_ROOT` для JDK 17 и корня Android SDK. Затем из корня репозитория установите зависимости. Gradle настроен на корневой `node_modules` монорепозитория:

```sh
npm install
```

## Адрес API

Клиент не содержит встроенного адреса production API. Передайте согласованный **HTTPS**-адрес при сборке через Gradle-свойство `ARACHAT_API_BASE_URL`:

```sh
./android/gradlew -p android assembleDebug -PARACHAT_API_BASE_URL=https://<your-api-host>
```

Значение является конфигурацией, а не секретом. Не добавляйте в него токены, пароли или query-параметры. Без адреса API экран входа честно сообщит, что подключение ещё не настроено.

## Обновления Android

APK не содержит URL страницы загрузки или карточки RuStore. После входа клиент получает metadata обновления из защищённого `GET /api/releases/android`. Сборки `direct` и `rustore` запрашивают metadata своего канала, поэтому их version code не смешиваются. Серверу передаются только подтверждённые значения окружения:

- `NEXUS_ANDROID_DIRECT_LATEST_VERSION_CODE` и `NEXUS_ANDROID_DIRECT_LATEST_VERSION_NAME`;
- `NEXUS_ANDROID_RUSTORE_LATEST_VERSION_CODE` и `NEXUS_ANDROID_RUSTORE_LATEST_VERSION_NAME`;
- `NEXUS_ANDROID_DIRECT_DOWNLOAD_URL` для официальной HTTPS-страницы загрузки;
- `NEXUS_ANDROID_RUSTORE_APP_URL` и `NEXUS_ANDROID_RUSTORE_INSTALLER_PACKAGE` для RuStore.

Для совместимости уже выпущенной версии без канала оставьте `NEXUS_ANDROID_LATEST_VERSION_CODE` и `NEXUS_ANDROID_LATEST_VERSION_NAME` равными актуальному direct-релизу. Подтверждённая официальная страница прямого APK — `https://aramsg.ru/download`. RuStore — основной магазинный канал, но URL карточки и package installer не вносятся до её публикации и проверки фактических значений. Можно настроить только direct APK или только RuStore. Для APK из RuStore приложение предлагает страницу RuStore, для прямой установки — официальную страницу загрузки; при неопределённом источнике ссылка не показывается. Клиент не скачивает и не устанавливает APK самостоятельно: установку всегда подтверждает Android.

## Локальная конфигурация push и release-подписи

Для прямого APK скачайте из Firebase файл `google-services.json` для приложения `arachat.messenger` и поместите в `android/app/google-services.json`. Файл исключён из Git; direct release без него не собирается. Debug без файла собирается, но FCM не работает. Service account JSON используется только на сервере и не должен попадать в APK или репозиторий.

Для RuStore Push один раз создайте `android/push.properties` из `android/push.properties.example` и укажите ID проекта из кабинета RuStore. Этот ID передаётся в APK как конфигурация SDK, но файл всё равно исключён из Git, чтобы настройки окружений не смешивались. Его также можно передать при сборке как `-PARACHAT_RUSTORE_PUSH_PROJECT_ID=...`. Не добавляйте в этот файл service token или другие секреты.

Для доставки FCM на API нужны `NEXUS_MOBILE_PUSH_ENABLED=true`, `NEXUS_FCM_PUSH_ENABLED=true`, `NEXUS_FCM_PUSH_PROJECT_ID` и `NEXUS_FCM_SERVICE_ACCOUNT_FILE`; в Compose также задаётся `NEXUS_FCM_SERVICE_ACCOUNT_HOST_FILE`. Используйте проект, соответствующий `google-services.json`, храните ключ вне Git и проверьте доступ API к Google OAuth и RuStore Universal Push. FCM-предпросмотр может содержать текст сообщения. Включайте его в окружении только после подтверждения допустимости передачи данных. Старые FCM-токены деактивированы и регистрируются заново после обновления приложения.

Release-сборка использует только production-ключ. Она не может подписываться debug-ключом. Один раз создайте локальный файл из шаблона и заполните его данными своего ключа:

```sh
cd apps/android
cp android/release-signing.properties.example android/release-signing.properties
chmod 600 android/release-signing.properties
```

В `android/release-signing.properties` укажите абсолютный путь к `.p12`, alias и оба пароля. Этот файл исключён из Git; не отправляйте его содержимое в чат.

## Команды

Из `apps/android`:

```sh
npm run start
npm run android
npm run typecheck
npm test
npm run android:assemble:debug
npm run android:lint
npm run android:assemble:release:direct
npm run android:assemble:release:rustore
```

`android:assemble:debug` и `npm run android` используют direct-вариант. Release APK находятся в `android/app/build/outputs/apk/direct/release/` и `android/app/build/outputs/apk/rustore/release/`. Для `android:assemble:debug` и запуска на устройстве при необходимости передавайте `-PARACHAT_API_BASE_URL` напрямую в Gradle, как в примере выше. Обе release-сборки используют один production-ключ и `applicationId`: direct — версия `1.1.1`, code `12`, RuStore — `1.1`, code `11`. При следующем релизе учитывайте оба канала: APK с одинаковой подписью могут обновлять друг друга, если version code не уменьшается.

## Границы текущей основы

- Сессия и app-scoped `device_id` хранятся через Android Keystore (`react-native-keychain`), не в `AsyncStorage`.
- Обычный вход с e-mail и паролем использует существующий `/api/auth/login` после настройки адреса API.
- Навигация включает «Чаты», «Поиск», «Профиль» и «Настройки»; широкий экран использует двухпанельную композицию для чатов.
- После входа приложение открывает один защищённый WebSocket к `/ws`: новые сообщения, изменения, прочтение и presence синхронизируются без ручного обновления. В фоне соединение закрывается, а при возврате приложение переподключается и повторно синхронизирует чаты.
- Android выбирает RuStore Push для точного installer package `ru.vk.store`, а для прямой, Google Play и неопределённой установки — FCM. Для FCM необходимы настроенный Firebase-проект и поддерживаемые сервисы Google на устройстве. При обновлении пользователю прямого APK предлагается системное разрешение, если оно ещё не выдано; отказ можно изменить в настройках Android. Доставка RuStore требует `NEXUS_RUSTORE_PUSH_PROJECT_ID` и `NEXUS_RUSTORE_PUSH_SERVICE_TOKEN`.
- Личные звонки 1:1 используют relay-only TURN, а native-аудиосессия запрашивает audio focus и позволяет выбрать телефон, динамик, проводную или Bluetooth-гарнитуру. Во время активного вызова Android foreground service удерживает медиа и защищённый WebSocket в фоне; видеозвонок при уходе из приложения переходит в системную картинку-в-картинке. Входящие вызовы после выгрузки процесса по-прежнему требуют отдельной проверки полного push/call-flow на физических устройствах. До Android-to-Web и Android-to-Android проверки через coturn на физических устройствах эта функция не должна заявляться как готовая для RuStore.
