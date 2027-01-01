# AraChat для iOS и iPadOS

Открывайте `AraChat.xcodeproj` и запускайте схему `AraChat` обычной кнопкой Run в Xcode. Для проверки из терминала в каталоге `apps/ios` выполните:

```sh
xcodebuild test -project AraChat.xcodeproj -scheme AraChat \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro'
```

Не отключайте подпись через `CODE_SIGNING_ALLOWED=NO` для сборки, которую будете запускать. Даже в симуляторе iOS проверяет право доступа приложения к Keychain. Если сборка без подписи уже установлена, запустите подписанную поверх неё, **не удаляя приложение и не сбрасывая симулятор**. Чтобы сохранить доступ к существующим записям Keychain, используйте те же Bundle ID и команду подписи, что и раньше.
