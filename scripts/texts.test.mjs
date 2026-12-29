import assert from 'node:assert/strict'
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { afterEach, beforeEach, test } from 'node:test'

import { defineTexts, generateTexts, staleTexts, textFiles, TextsError } from '../texts/index.mjs'

const CONFIG = defineTexts({
	languages: ['en', 'pt-BR'],
	tables: [
		{
			android: 'android/texts/customer.json',
			androidChanges: 'texts/android.txt',
			code: [
				{ folder: 'ios', pattern: '**/*.swift' },
				{ folder: 'android', pattern: '**/*.kt' },
			],
			ios: 'ios/Localizable.xcstrings',
			source: 'texts/customer',
		},
	],
})

let root

function write(path, content) {
	mkdirSync(dirname(join(root, path)), { recursive: true })
	writeFileSync(join(root, path), content)
}

const read = (path) => JSON.parse(readFileSync(join(root, path), 'utf8'))

beforeEach(() => {
	root = mkdtempSync(join(tmpdir(), 'native-texts-'))
	write('texts/customer/store.txt', 'store.name|App Store|App Store\n')
	write('texts/customer/order.txt', 'order.title|Order|Pedido\norder.empty|No orders|Nenhum pedido\n')
	write('texts/android.txt', 'store.name|Google Play|Google Play\n')
	write('ios/Order.swift', 'Text(word("order.title"))')
	write('android/Order.kt', 'Text(word("order.empty"))')
})

afterEach(() => rmSync(root, { force: true, recursive: true }))

test('one text file becomes the String Catalog and the words of Android, its own changes on top', () => {
	assert.deepEqual(generateTexts(root, CONFIG).sort(), [
		'android/texts/customer.json',
		'ios/Localizable.xcstrings',
	])

	const catalog = read('ios/Localizable.xcstrings')

	assert.equal(catalog.sourceLanguage, 'en')
	assert.deepEqual(Object.keys(catalog.strings), ['order.empty', 'order.title', 'store.name'])
	assert.equal(catalog.strings['order.title'].localizations['pt-BR'].stringUnit.value, 'Pedido')
	assert.equal(catalog.strings['store.name'].localizations.en.stringUnit.value, 'App Store')
	assert.deepEqual(read('android/texts/customer.json')['pt-BR'], {
		'order.empty': 'Nenhum pedido',
		'order.title': 'Pedido',
		'store.name': 'Google Play',
	})
})

test('the check names what is out of date, and a second run writes nothing', () => {
	assert.equal(staleTexts(root, CONFIG).length, 2)
	generateTexts(root, CONFIG)
	assert.deepEqual(staleTexts(root, CONFIG), [])
	assert.deepEqual(generateTexts(root, CONFIG), [])

	write('texts/android.txt', '')
	assert.deepEqual(staleTexts(root, CONFIG), ['android/texts/customer.json'])
})

test('a single file and one platform are enough', () => {
	write('one.txt', 'a|A|Á')

	const files = textFiles(root, {
		languages: ['en', 'pt-BR'],
		tables: [{ android: 'a.json', source: 'one.txt' }],
	})

	assert.deepEqual(JSON.parse(files['a.json']), { en: { a: 'A' }, 'pt-BR': { a: 'Á' } })
	assert.equal(Object.keys(files).length, 1)
})

for (const [title, path, content, message] of [
	['a text without every language', 'texts/customer/order.txt', 'order.title|Order\norder.empty|a|b', /is not a key and its 2 languages/],
	['a text with an empty language', 'texts/customer/order.txt', 'order.title|Order|\norder.empty|a|b', /is not a key and its 2 languages/],
	['a key written twice, in two files', 'texts/customer/store.txt', 'order.title|a|b', /order\.title is written twice/],
	['a key the code reads and nobody wrote', 'ios/Order.swift', 'word("order.missing")', /ios reads texts that do not exist: order\.missing/],
	['an Android change of a key that does not exist', 'texts/android.txt', 'store.nome|a|b', /texts\/android\.txt changes keys that do not exist: store\.nome/],
]) {
	test(`refuses ${title}, naming the table`, () => {
		write(path, content)
		assert.throws(
			() => generateTexts(root, CONFIG),
			(error) => error instanceof TextsError && error.message.startsWith('texts/customer: ') && message.test(error.message),
		)
	})
}

test('refuses a source that is not there, and reads the functions the code uses', () => {
	assert.throws(
		() => textFiles(root, { languages: ['en'], tables: [{ source: 'none.txt' }] }),
		/none\.txt does not exist/,
	)

	write('ios/Order.swift', 'phrase("order.missing")')
	assert.doesNotThrow(() => textFiles(root, CONFIG))
	assert.throws(() => textFiles(root, { ...CONFIG, functions: ['word', 'phrase'] }), /order\.missing/)
})
