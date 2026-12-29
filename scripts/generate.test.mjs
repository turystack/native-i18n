/**
 * The divergence check: the generated tables say what react-i18n says, and the
 * extra labels hold only what react-i18n does not have. `node --test scripts/*.test.mjs` (pnpm test).
 */
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { test } from 'node:test'

import {
  LOCALES,
  PLURAL_CATEGORIES,
  ROOT,
  countPattern,
  pluralLocale,
  readExtra,
  readKeys,
  readReact,
  resolveErrors,
  resolveMessages,
  sentinelOf,
  staleFiles,
} from './generate.mjs'

const keys = readKeys()
const react = await readReact()
const extra = readExtra()

test('every generated file matches react-i18n and extra-labels', async () => {
  assert.deepEqual(await staleFiles(), [])
})

test('the iOS table holds react-i18n’s words for every key it shares, in every language', () => {
  const table = JSON.parse(
    readFileSync(resolve(ROOT, 'ios/Sources/NativeI18n/Resources/Localizable.xcstrings'), 'utf8'),
  )
  const { origin } = resolveMessages(keys, react.labels, extra)
  const shared = keys.filter((entry) => origin[entry.key] === 'react-i18n' && !entry.plural)
  assert.ok(shared.length > 50, `only ${shared.length} keys come from react-i18n`)

  for (const { react: locale, ios } of LOCALES) {
    for (const entry of shared) {
      const words = entry.path.reduce((node, part) => node[part], react.labels[locale])
      const markers = entry.args.map((arg) => `\u0002${arg.name}\u0002`)
      // An int is called as a number and found back as the locale writes it, or as bare digits.
      let expected =
        typeof words === 'function'
          ? words(...entry.args.map((arg, index) => (arg.type === 'int' ? sentinelOf(index) : markers[index])))
          : words
      entry.args.forEach((arg, index) => {
        if (arg.type === 'int') {
          expected = expected.replace(countPattern(sentinelOf(index), locale), markers[index])
        }
      })
      for (const tag of ios) {
        let value = table.strings[entry.key].localizations[tag].stringUnit.value
        entry.args.forEach((arg, index) => {
          value = value.replace(`%${index + 1}$${arg.type === 'int' ? 'lld' : '@'}`, markers[index])
        })
        if (entry.args.length > 0) value = value.replaceAll('%%', '%')
        assert.equal(value, expected, `${entry.key} (${tag})`)
      }
    }
  }
})

test('the Android table holds react-i18n’s library error words', () => {
  const errors = resolveErrors(react.errors)
  for (const { react: locale, android } of LOCALES) {
    const xml = readFileSync(
      resolve(ROOT, `android/nativei18n/src/main/res/${android}/tury_labels.xml`),
      'utf8',
    )
    for (const code of errors.codes) {
      const text = errors.flat[locale][code].replaceAll("'", "\\'")
      assert.ok(xml.includes(`>${text}</string>`), `${code} (${locale})`)
    }
  }
})

test('an extra label that react-i18n gains fails the generation', () => {
  const doubled = structuredClone(extra)
  doubled.en.common = { ...doubled.en.common, cancel: 'Cancel' }
  assert.throws(() => resolveMessages(keys, react.labels, doubled), /common\.cancel is in react-i18n \(en\) now/)
})

test('a key in neither source, or a branching function, fails the generation', () => {
  assert.throws(
    () => resolveMessages([...keys, { args: [], key: 'video.rewind', path: ['video', 'rewind'] }], react.labels, extra),
    /video\.rewind is in neither/,
  )
  const branching = Object.fromEntries(
    Object.entries(react.labels).map(([locale, labels]) => [
      locale,
      { ...labels, carousel: { ...labels.carousel, slide: (index) => (index === 1 ? 'First' : `Slide ${index}`) } },
    ]),
  )
  assert.throws(() => resolveMessages(keys, branching, extra), /carousel\.slide uses total 0 times/)
})

test('a key with values ships react-i18n’s words for each, in the iOS and Android tables, in every language', () => {
  const table = JSON.parse(
    readFileSync(resolve(ROOT, 'ios/Sources/NativeI18n/Resources/Localizable.xcstrings'), 'utf8'),
  )
  const lookups = keys.filter((entry) => entry.values.length > 0)
  assert.ok(lookups.some((entry) => entry.key === 'transfer.rowError'), 'transfer.rowError has values')

  for (const { react: locale, ios, android } of LOCALES) {
    const xml = readFileSync(
      resolve(ROOT, `android/nativei18n/src/main/res/${android}/tury_labels.xml`),
      'utf8',
    )
    for (const entry of lookups) {
      const lookup = entry.path.reduce((node, part) => node[part], react.labels[locale])
      for (const { key, path, value } of entry.values) {
        const expected = lookup(value)
        assert.notEqual(expected, lookup(`\u0002${value}`).replace(`\u0002${value}`, value), `${key} (${locale}) is the fallback`)
        for (const tag of ios) {
          assert.equal(table.strings[key].localizations[tag].stringUnit.value, expected, `${key} (${tag})`)
        }
        const name = `tury_label_${path.map((part) => part.replace(/([A-Z])/g, '_$1').toLowerCase()).join('_')}`
        assert.ok(xml.includes(`<string name="${name}">${expected.replaceAll("'", "\\'")}</string>`), `${key} (${android})`)
      }
    }
  }
})

test('a value react-i18n has no words of its own for fails the generation', () => {
  const unknown = keys.map((entry) =>
    entry.key === 'transfer.rowError'
      ? { ...entry, values: [...entry.values, { key: 'transfer.rowError.no_such_code', path: [...entry.path, 'no_such_code'], value: 'no_such_code' }] }
      : entry,
  )
  assert.throws(() => resolveMessages(unknown, react.labels, extra), /has no words of its own for transfer\.rowError\(no_such_code\)/)
})

/** A table's forms filled for `count` as each platform picks: the exact zero, else the count's CLDR category. */
function pick(forms, count, locale) {
  if (count === 0 && forms.zero !== undefined) return forms.zero
  return forms[new Intl.PluralRules(pluralLocale(locale)).select(count)] ?? forms.other
}

const COUNTS = [...Array.from({ length: 1001 }, (_, count) => count), 1000000, 2000000, 1234567]

test('a counted key reads, on iOS and Android, what react-i18n reads for every count, in every language', () => {
  const table = JSON.parse(
    readFileSync(resolve(ROOT, 'ios/Sources/NativeI18n/Resources/Localizable.xcstrings'), 'utf8'),
  )
  const counted = keys.filter((entry) => entry.plural)
  assert.deepEqual(counted.map((entry) => entry.key).sort(), ['bulkActions.selected', 'notifications.trigger', 'transfer.previewRows', 'transfer.previewWarnings'])

  for (const { react: locale, ios, android } of LOCALES) {
    const xml = readFileSync(resolve(ROOT, `android/nativei18n/src/main/res/${android}/tury_labels.xml`), 'utf8')
    for (const entry of counted) {
      const words = entry.path.reduce((node, part) => node[part], react.labels[locale])
      const name = `tury_label_${entry.path.map((part) => part.replace(/([A-Z])/g, '_$1').toLowerCase()).join('_')}`
      const plurals = xml.match(new RegExp(`<plurals name="${name}">([\\s\\S]*?)</plurals>`))
      assert.ok(plurals, `${name} (${android})`)
      const androidForms = Object.fromEntries(
        [...plurals[1].matchAll(/<item quantity="([a-z]+)">(.*?)<\/item>/g)].map(([, category, text]) => [category, text.replaceAll("\\'", "'")]),
      )
      const zero = xml.match(new RegExp(`<string name="${name}_zero">(.*?)</string>`))
      if (zero) androidForms.zero = zero[1].replaceAll("\\'", "'")
      // Android lists exactly its language's categories; the exact zero is a string of its own.
      assert.deepEqual(
        Object.keys(androidForms).filter((category) => category !== 'zero').sort(),
        new Intl.PluralRules(pluralLocale(locale)).resolvedOptions().pluralCategories.slice().sort(),
        `${name} (${android}) categories`,
      )
      for (const tag of ios) {
        const variations = table.strings[entry.key].localizations[tag].variations.plural
        assert.ok(Object.keys(variations).every((category) => PLURAL_CATEGORIES.includes(category)), `${entry.key} (${tag})`)
        const iosForms = Object.fromEntries(Object.entries(variations).map(([category, { stringUnit }]) => [category, stringUnit.value]))
        // The platforms fill the count written for the locale (String(format:locale:), NumberFormat), as use-intl does.
        const written = new Intl.NumberFormat(pluralLocale(locale))
        for (const count of COUNTS) {
          const expected = words(count)
          assert.equal(pick(iosForms, count, locale).replace('%1$lld', written.format(count)), expected, `${entry.key}(${count}) (${tag})`)
          assert.equal(pick(androidForms, count, locale).replace('%1$d', written.format(count)), expected, `${entry.key}(${count}) (${android})`)
        }
      }
    }
  }
})

test('a counted function that reads two counts of one CLDR category apart fails the generation', () => {
  const splitting = Object.fromEntries(
    Object.entries(react.labels).map(([locale, labels]) => [
      locale,
      { ...labels, transfer: { ...labels.transfer, previewRows: (rows) => (rows === 2 ? 'Two rows' : `First ${rows} rows`) } },
    ]),
  )
  assert.throws(() => resolveMessages(keys, splitting, extra), /transfer\.previewRows reads 2 and 3 apart, both CLDR "other" in en/)
  const twice = Object.fromEntries(
    Object.entries(react.labels).map(([locale, labels]) => [
      locale,
      { ...labels, transfer: { ...labels.transfer, previewRows: (rows) => `${rows} of ${rows}` } },
    ]),
  )
  assert.throws(() => resolveMessages(keys, twice, extra), /writes the count 2 times/)
})

test('a plural key takes its one int arg, and no values', () => {
  for (const spec of [
    { args: { rows: 'string' }, plural: 'rows' },
    { args: { rows: 'int', total: 'int' }, plural: 'rows' },
    { args: { count: 'int' }, plural: 'rows' },
  ]) {
    assert.throws(() => readKeys({ 'transfer.previewRows': spec }), /is plural by rows, so it takes that one int arg/)
  }
  assert.equal(readKeys({ 'transfer.previewRows': { args: { rows: 'int' }, plural: 'rows' } })[0].plural, 'rows')
})
