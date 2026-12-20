# Kuchnia+ na Androidzie

## Przed aktualizacją

Aplikacja korzysta z Firebase Authentication i Firestore. Do przypomnień wystarcza Android. Nie są potrzebne Cloud Functions, Cloud Scheduler ani zmiana planu Firebase. Synchronizacja oraz zapis preferencji korzystają ze zwykłych limitów Firestore.

1. W projekcie `kuchnia-b1e17` otwórz **Firestore Database → Reguły** i zachowaj kopię obecnych reguł. Porównaj je z [firestore.rules](../firestore.rules). Plik obejmuje kolekcje używane przez tę aplikację. Jeżeli ten sam projekt obsługuje inne aplikacje lub kolekcje, zachowaj również ich wymagane reguły.
2. Opublikuj sprawdzone reguły w konsoli Firebase. Możesz też uruchomić poniższe polecenie z katalogu projektu po zalogowaniu do Firebase CLI. Polecenie zastępuje reguły projektu treścią lokalnego pliku.
   ```sh
   firebase deploy --only firestore:rules --project kuchnia-b1e17
   ```
3. W Android Studio pobierz zależności i uruchom aplikację od nowa. Zmiany obejmują manifest i kod Androida, więc samo Hot Reload nie wystarczy.
   ```sh
   flutter pub get
   flutter run
   ```

Dane dotychczasowych domów pozostają w tych samych kolekcjach. Nowe ustawienia są odczytywane z `users/{uid}.preferences`. Przy pierwszym odczycie aplikacja korzysta z wartości domyślnych. Nie trzeba migrować produktów. Imiona w domu pojawią się po zapisaniu nazwy wyświetlanej przez daną osobę. Inni domownicy nie mają dostępu do prywatnego dokumentu użytkownika.

## Sprawdzenie na telefonie

- **Profil → Spiżarnia i Start**. Zmień zakres dni, minimalną liczbę pozycji, grupowanie kategorii i motyw. Domyślne okno obejmuje dzisiaj i kolejne sześć dni, a lista jest uzupełniana do trzech produktów, o ile są dostępne.
- **Profil → Powiadomienia**. Włącz przypomnienia i zezwól na nie w Androidzie. Wybierz godzinę, następnie zaznacz dni dla wybranej kategorii. Np. dla nabiału można ustawić 7, 3 i 1 dzień. Kolor ostrzegawczy działa od siódmego dnia do dnia terminu włącznie. Wyciszenie zachowuje kolory. Czerwone pozostają wyłącznie produkty po terminie.
- **Próba alarmu**. Dodaj dwa produkty z terminem jutro w kategorii z progiem jednego dnia. Ustaw godzinę kilka minut do przodu, poczekaj na synchronizację i zamknij aplikację. Sprawdź jedno zbiorcze powiadomienie. Android może opóźniać zwykłe alarmy, zwłaszcza w trybie oszczędzania baterii. Wymuszenie zatrzymania w ustawieniach systemu blokuje alarmy do ponownego otwarcia aplikacji.
- **Profil → nazwa domu → Zaproś domownika**. Przekaż kod prywatnie. Druga osoba wybiera „Mam kod zaproszenia” po rejestracji lub „Dołącz do innego domu” w jednoosobowym domu. Kod wygasa po 24 godzinach i jest jednorazowy. Kolejny kod unieważnia poprzedni. Właściciel może zmienić nazwę domu, usuwać domowników i przekazać własność. Domownik może wyjść i wrócić do zachowanej prywatnej spiżarni.
- **Zakupy**. Połącz dwa konta i dodaj kilka pozycji w ciągu dwóch minut. Sprawdź dzwonek na drugim koncie. Oznacz mleko jako kupione i ponownie dodaj je po nazwie. Alert powinien wskazać osobę, która teraz dodała mleko. Samo cofnięcie zaznaczenia nie tworzy nowego powiadomienia.

Telefon planuje alarmy lokalnie na podstawie ostatnio zsynchronizowanej spiżarni. Zmiana dokonana przez inną osobę podczas zamknięcia aplikacji może być widoczna dopiero po kolejnej synchronizacji. Dzwonek pokazuje nieprzeczytane dodatki do bieżącej listy zakupów. Kupione lub usunięte pozycje znikają. Nie wysyłamy zdalnych powiadomień o zakupach. Po wylogowaniu lokalny plan jest czyszczony.

## Testy

```sh
flutter analyze
flutter test
```

Testy reguł używają wyłącznie lokalnego emulatora Firestore pod adresem `127.0.0.1:8787`, w testowym projekcie `demo-kuchnia`. Czyszczą dane tego projektu w emulatorze. Wymagają Node.js 22 lub nowszego, Firebase CLI i Javy zgodnej z wersją emulatora. W osobnym terminalu uruchom emulator Firestore na porcie 8787 lub użyj polecenia z katalogu głównego projektu.

```sh
npm --prefix narzedzia/firestore install
firebase emulators:exec --only firestore --project demo-kuchnia "npm --prefix narzedzia/firestore test"
```
