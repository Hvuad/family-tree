# ตระกูลของฉัน · My Family Clan

A fully animated Flutter game for building your family tree and learning what to call every relative in **Thai, Teochew (แต้จิ๋ว) and Hainanese (ไหหลำ)**. Runs on iOS, Android, web, macOS, Windows and Linux. The UI is in Thai and English.

## Run

```sh
flutter run -d macos      # or: ios, android, chrome, windows, linux
```

## Tests

```sh
flutter test                                          # unit and widget tests
flutter test integration_test -d flutter-tester       # end-to-end, headless
flutter test integration_test -d macos                # end-to-end on a real device
```

## Layout

- `lib/kinship/`: the kinship engine (shortest path → term key → Thai/Teochew/Hainanese term, plus birth-order prefixes 大/二/三) and the term table.
- `lib/models/`: `Person` and `Family` (father/mother/spouse links; siblings and children derived).
- `lib/game/quiz.dart`: quiz generation for the 5 levels.
- `lib/state/app_state.dart`: settings, progress, badges and cards, saved with `shared_preferences`.
- `lib/ui/`: the screens, the animated sky scene, cartoon avatars, the tree layout and branch painter, and the game widgets.
- `assets/sfx/`: synthesized sound effects.

## Kinship term sources

The sources are listed at the top of `lib/kinship/terms.dart`: five Thai-language Teochew guides and two Hainanese references (a blog with tone romanization, and 刘剑三, 海南大学学报 2001). In the app:

- `~` marks an approximate reading (Hainanese pronunciation varies by area).
- `?` marks a reading that no source confirms yet.
- `—` means no term is known. Such relatives show their Thai term on the tree instead.
