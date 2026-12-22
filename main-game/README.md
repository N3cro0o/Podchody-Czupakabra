# Podchody-Czupakabra
Projekt gry AR. Coś tu więcej trzeba napisać lul.

## Planowne minigry

* Zbieranie / szukanie kartki (Slenderman style XD)

* Znalezienie danego koloru w poblizu z rosnącym progiem błędu

* Rozproszenie się i znalezienie miejsca (Tutaj wymagany limit graczy w drużynie przeciwniej)

## Losowy event

* Atak *potwora*

# Przygotowanie środowiska

## Eksport do androida

* źródło: https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html

1. Pobrać JDK (wg. dokumentacji preferowalnie OpenJDK 17)
2. [Pobrać Android SDK](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html#download-the-android-sdk)
3. Przygotowanie Godota
  1. Wejść do Editor Settings 
  2. W menu Export -> Android...
  3. Uzupełnić `Java SDK Path` i `Android SDK Path`
4. (opcjonalnie) Wygenerować plik keystore. Potrzebne do zbudowania wersji releasae (do udostępnienia w Google Play, dosłownie jedyny wymóg)

Innym rozwiązaniem jest przygotowanie [zmiennych środowiskowych](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html#environment-variables)

## Pluginy 

* [Godot Native Camera](https://github.com/godot-mobile-plugins/godot-native-camera) - Ważne info. Z wersją 4.5 silnika należy pobrać wersję 1.0.
Godot 4.6 pozmieniał api androida i biblioteka nie działa kekw
* [Godot GPS Plugin](https://github.com/PraxisMapper/GodotGPSPlugin)
* [Netfox.Noray](https://godotengine.org/asset-library/asset/2376)

## Poradniki

* [Mobile Sensors Tutorial](https://github.com/ramatakinc/mobile-sensors-tutorial)
