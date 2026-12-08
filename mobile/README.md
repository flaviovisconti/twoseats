# TwoSeats – App Flutter

App di [TwoSeats](../README.md), pubblicata su [twoseatsapp.com](https://twoseatsapp.com).

Gli indirizzi del backend sono in `lib/config/api_config.dart`: la versione web usa lo stesso indirizzo della pagina, le app installate usano il server pubblico. Per provarla con il backend locale:

```
flutter pub get
flutter run --dart-define=API_HOST=localhost:8080
```
