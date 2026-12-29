<div align="center">
  <a href="https://tury.dev"><img src="https://tury.dev/logo.svg" alt="Turystack" width="88" height="88" /></a>
  <h1>@turystack/native-i18n</h1>
  <p>The words the native components say on their own, in five languages, for SwiftUI and Compose.</p>
  <p>
    <a href="https://www.npmjs.com/package/@turystack/native-i18n"><img src="https://img.shields.io/npm/v/@turystack/native-i18n" alt="npm version" /></a>
    <a href="https://github.com/turystack/native-i18n/actions/workflows/tests.yml"><img src="https://github.com/turystack/native-i18n/actions/workflows/tests.yml/badge.svg?branch=main" alt="Tests" /></a>
    <a href="https://github.com/turystack/native-i18n/actions/workflows/ios.yml"><img src="https://github.com/turystack/native-i18n/actions/workflows/ios.yml/badge.svg?branch=main" alt="iOS" /></a>
    <a href="https://github.com/turystack/native-i18n/actions/workflows/android.yml"><img src="https://github.com/turystack/native-i18n/actions/workflows/android.yml/badge.svg?branch=main" alt="Android" /></a>
    <a href="https://www.swift.org"><img src="https://img.shields.io/badge/Swift-F05138?logo=swift&amp;logoColor=white" alt="Swift" /></a>
    <a href="https://kotlinlang.org"><img src="https://img.shields.io/badge/Kotlin-7F52FF?logo=kotlin&amp;logoColor=white" alt="Kotlin" /></a>
    <a href="https://github.com/turystack/native-i18n/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license" /></a>
  </p>
  <p>
    <a href="https://tury.dev/libs/native-i18n">Documentation</a> ·
    <a href="https://www.npmjs.com/package/@turystack/native-i18n">npm</a> ·
    <a href="https://github.com/turystack/native-i18n/issues">Issues</a>
  </p>
</div>

## What it solves

- **Five languages:** English, Portuguese, Spanish, French and German.
- **The web's words:** they are generated from react-i18n, so the app and the site say the same.
- **Your own words:** change one message and keep the rest.
- **Plurals of each language:** a count takes the form its language asks for.
- **Text for errors:** `TuryErrorText` turns an error code into a sentence.

## Installation

```bash
pnpm add -D @turystack/native-i18n
```

`@turystack/native-ui` reads this package and re-exports it: an app that uses native-ui only installs it. On its own, Xcode and Gradle read it from `node_modules`:

```swift
// Package.swift, iOS 18 or later
.package(path: "node_modules/@turystack/native-i18n"),  // product NativeI18n
```

```kotlin
// settings.gradle.kts
include(":nativei18n")
project(":nativei18n").projectDir = file("node_modules/@turystack/native-i18n/android/nativei18n")
```

## Example

```swift
TuryProvider(messages: { $0.common.cancel = "Fechar" }) { RootView() }
```

```kotlin
TuryProvider(messages = { it.copy(common = it.common.copy(cancel = "Fechar")) }) { RootView() }
```

The labels follow the effective locale: `TuryFormat.locale` when the app sets one, the system's otherwise. A region reads
its language (pt-PT reads pt, es-AR es, fr-CA fr, de-AT de). A language the package does not have reads English.

## Where the words come from

`scripts/generate.mjs` reads react-i18n's sources (`component-messages.<locale>.ts`, `library-error-messages.<locale>.ts`)
and writes, for en, pt-br, es, fr and de:

- iOS: `ios/Sources/NativeI18n/Resources/Localizable.xcstrings` (en, pt-BR, pt, es, fr, de) and `Generated/*.swift`.
- Android: `android/nativei18n/src/main/res/values{,-pt,-es,-fr,-de}/tury_labels.xml` and `generated/*.kt`.

Another language of react-i18n is one line of `LOCALES` in the script, plus its `extra-labels.<locale>.json`.

`keys.json` lists the labels the native kit reads. A key with `args` is a function in react-i18n and in Swift and
Kotlin (`carousel.slide(index:total:)`); each argument is `int` or `string`, in the order the function takes them.
A key with `values` (one `string` argument) is a lookup: react-i18n's `transfer.rowError(code)` reads a map of codes
and falls back to a format. Each value's words ship as their own key (`transfer.rowError.too_small`) and in
`rowErrorWords`, which `transfer.rowError(code)` reads first; the fallback is the format (`Could not be processed
(%1$@)`). A value react-i18n has no words of its own for fails the generation. The values are the validation issue
codes native-molda's `ValidationIssue.messageKey` gives.

A key with `plural` (its one `int` argument) is a counted text. react-i18n writes it as a function that branches on
the count (`transfer.previewRows`, `notifications.trigger`); the generator calls it at sample counts, groups the texts
by each count's CLDR plural category in the language (`Intl.PluralRules`), and ships one form per category: plural
variations in the String Catalog, `<plurals>` on Android. When 0 reads apart from its category (pt-BR's "Primeiras 0
linhas" against `one`'s "Primeira linha") it ships as an exact-zero form too (`zero`, which iOS gives 0 in every
language; `<string name="…_zero">` on Android, which reads a plurals' `zero` only where CLDR has one). A function
that reads two counts of one category apart fails the generation: a native plural has one form per category.
`Resources/TuryPlural.xcstrings` is the table iOS answers a count's category from.

`extra-labels.<locale>.json` holds only the keys react-i18n does not have (the native kit's own: the video's sound,
the file picker's sources…), in the same shape, an argument written `{name}`. The generator fails when a key is in
both: once react-i18n gains it, delete it here.

## Words by key

`TuryWords` reads any key: the app's own words first, then the package's (every `TuryMessages` key,
`transfer.rowError.<code>` and `molda.enums.unknown` included, and every library error key), then nothing. native-molda's
generated `label` and `message` (`nativeI18n: true`) read `TuryWords.current`:

```swift
TuryWords.register(bundle: .main)                                              // the app's String Catalog
TuryWords.register(["order.enums.OrderStatus.shipped": "Enviado"], localization: "pt-BR")
TuryWords.locale = locale                                                      // nil: the system's
TuryWords.current("order.enums.OrderStatus.shipped")                           // "Enviado"
```

```kotlin
TuryWords.register("pt-BR", mapOf("order.enums.OrderStatus.shipped" to "Enviado"))   // a map per language
TuryWords.install(context, locale)                                                  // in Application.onCreate
TuryWords.current("order.enums.OrderStatus.shipped")                                // "Enviado"
```

The app's words are read in its best match for the locale (pt-PT reads pt-BR when that is all it has, English when it
has neither); a later registration wins over an earlier one. On Android a resource name cannot hold a dot, so the app's
words come in as maps (from a JSON asset, a remote catalogue, its own code); until `install` runs, `current` holds only
those.

## Counted text

A counted text never goes through `count == 1 ? … : …`, which knows English's two forms only. `TuryWords` reads it
with the count, in the form the count takes in the locale's language: the app's String Catalog plural variations,
a registered ICU plural message (the web's words, as they are: `=0`, `one`, `few`, `#`), then the package's.
react-i18n's counted labels are functions of `TuryMessages`, backed by a `TuryPlural` an app can replace:

```swift
TuryWords.register(["orders.count": "{count, plural, =0 {No orders} one {# order} other {# orders}}"], localization: "en")
TuryWords.current("orders.count", count: orders.count)          // "1 order", "12 orders"
labels.transfer.previewRows(rows)                               // pt-BR: "Primeira linha", "Primeiras 3 linhas"
TuryPluralCategory.of(22, locale: Locale(identifier: "ru"))     // .few
```

```kotlin
TuryWords.register("en", mapOf("orders.count" to "{count, plural, =0 {No orders} one {# order} other {# orders}}"))
TuryWords.current.text("orders.count", count = orders.size)    // "1 order", "12 orders"
labels.transfer.previewRows(rows)
TuryPluralCategory.of(22, Locale.forLanguageTag("ru"))          // Few
```

The category is the platform's CLDR rules: iOS's (the probe table), `android.icu.text.PluralRules` on Android. The
count is written for the locale (`1.000.000` in pt-BR) on both.

## The app's own texts, from one file

An app for both platforms writes each text once, one a line: the key, then its words in each language.

```text
order.title|Order|Pedido
order.empty|No orders yet|Nenhum pedido ainda
```

`@turystack/native-i18n/texts` turns it into the app's String Catalog and into the words Android registers:

```ts
import { defineTexts, generateTexts, staleTexts } from '@turystack/native-i18n/texts'

const texts = defineTexts({
  languages: ['en', 'pt-BR'],
  tables: [
    {
      source: 'apps/customer/texts',                                    // a file, or a folder of *.txt
      ios: 'apps/customer/ios/CustomerApp/Localizable.xcstrings',
      android: 'apps/customer/android/src/main/resources/texts/customer.json',
      androidChanges: 'apps/customer/texts-android.txt',                // what names Apple's store or device
      code: [{ folder: 'apps/customer/ios', pattern: '**/*.swift' }],   // word("order.titel") is refused
    },
  ],
})

generateTexts(root, texts)  // writes the ones that changed, and answers which
staleTexts(root, texts)     // the ones out of date: for a check, writes nothing
```

It refuses a line without every language, a key written twice, a key the code reads and nobody wrote, and an Android
change of a key that does not exist. `@turystack/native-config` runs both with the rest of an app's generated files.

## Error text

`TuryErrorText` turns an error into words as react-i18n's `useErrorText`: a code's prefix is its namespace
(`access.forbidden` → `access.errors.forbidden`), a code with no words shows the API's message, anything that is not
an API exception reads `errorText.unexpected`; `reasonOf` makes a verdict a `disabledReason`, and `denied` tells a
refusal from a failure as `useDataOutcomeConfig` (native-ui's `LoadState` reads it).

## Documentation

Options, API reference and examples:

**https://tury.dev/libs/native-i18n**

## Development

```bash
pnpm generate          # write the files
pnpm check:generated   # fail if a file differs from react-i18n
pnpm test              # the divergence tests
```

- `pnpm test`: the generated files match react-i18n; react-i18n's shared words are in the iOS and Android tables,
  each value of a lookup key (`transfer.rowError`) included.
- iOS, from `native-i18n/` (the `Package.swift` is at the root): `xcodebuild test -scheme NativeI18n -destination 'platform=iOS Simulator,name=…'`.
  The suites also pass with `swift test` on a Mac, given a manifest that adds `.macOS(.v15)` and the catalogs
  compiled into the built bundle (`xcrun xcstringstool compile <catalog> --output-directory <bundle>`): SwiftPM's
  command line copies a `.xcstrings` as it is.
- Android, from native-ui's build: `./gradlew :nativei18n:testDebugUnitTest` (JVM; the plural categories from
  ICU4J, the rules android.icu carries) and
  `:nativei18n:connectedDebugAndroidTest` (the locale's resource folder, on a device).

## License

[MIT](https://github.com/turystack/native-i18n/blob/main/LICENSE) © Turystack
