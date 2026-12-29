import {
	existsSync,
	globSync,
	mkdirSync,
	readFileSync,
	statSync,
	writeFileSync,
} from 'node:fs'
import { dirname, join } from 'node:path'

/** A text file the generator refuses: the message says what to fix. */
export class TextsError extends Error {
	name = 'TextsError'
}

/** The order of the web's and the native toolchains: by character, never by locale. */
function byKey(left, right) {
	if (left === right) {
		return 0
	}

	return left < right ? -1 : 1
}

/** Identity: gives the table of an app or a package its types. */
export function defineTexts(config) {
	return config
}

/**
 * Reads a text file, one text a line: the key, then its words in each
 * language, in the order the languages are declared, `|` between them.
 */
export function readTexts(source, languages) {
	const texts = new Map()

	for (const line of source.split(/\r?\n/u)) {
		if (line === '') {
			continue
		}

		const [key, ...words] = line.split('|')
		const isComplete =
			key !== '' &&
			words.length === languages.length &&
			words.every((word) => word !== '')

		if (!isComplete) {
			throw new TextsError(
				`"${line}" is not a key and its ${languages.length} languages (${languages.join(', ')})`,
			)
		}

		if (texts.has(key)) {
			throw new TextsError(`the key ${key} is written twice`)
		}

		texts.set(key, words)
	}

	return texts
}

/** Apple's String Catalog, as Xcode writes it. */
export function stringCatalog(texts, languages) {
	const strings = Object.fromEntries(
		[...texts.keys()].sort(byKey).map((key) => [
			key,
			{
				extractionState: 'manual',
				localizations: Object.fromEntries(
					languages.map((language, index) => [
						language,
						{
							stringUnit: {
								state: 'translated',
								value: texts.get(key)[index],
							},
						},
					]),
				),
			},
		]),
	)

	return `${JSON.stringify({ sourceLanguage: languages[0], strings, version: '1.0' }, null, 2)}\n`
}

/** One map of words per language, what `TuryWords.register` takes on Android. */
export function wordsByLanguage(texts, languages) {
	return `${JSON.stringify(
		Object.fromEntries(
			[...languages]
				.sort(byKey)
				.map((language) => [
					language,
					Object.fromEntries(
						[...texts.keys()]
							.sort(byKey)
							.map((key) => [key, texts.get(key)[languages.indexOf(language)]]),
					),
				]),
		),
		null,
		1,
	)}\n`
}

/** The texts of a file, or of every `*.txt` of a folder. */
function readSource(path) {
	if (!existsSync(path)) {
		throw new TextsError(`${path} does not exist`)
	}

	return statSync(path).isDirectory()
		? globSync('*.txt', { cwd: path })
				.sort(byKey)
				.map((file) => readFileSync(join(path, file), 'utf8'))
				.join('\n')
		: readFileSync(path, 'utf8')
}

/** The keys a code reads by a literal, `word("order.title")`, and the texts do not have. */
function missingKeys(root, { folder, pattern }, functions, texts) {
	const call = new RegExp(`\\b(?:${functions.join('|')})\\("([\\w.]+)"`, 'gu')
	const code = globSync(pattern, { cwd: join(root, folder) })
		.sort(byKey)
		.map((file) => readFileSync(join(root, folder, file), 'utf8'))
		.join('\n')

	return [...new Set([...code.matchAll(call)].map((match) => match[1]))]
		.filter((key) => !texts.has(key))
		.sort(byKey)
}

/** The generated files of every table, by their path from `root`; writes nothing. */
export function textFiles(root, { functions = ['word'], languages, tables }) {
	const files = {}

	for (const table of tables) {
		try {
			const texts = readTexts(readSource(join(root, table.source)), languages)

			for (const code of table.code ?? []) {
				const missing = missingKeys(root, code, functions, texts)

				if (missing.length > 0) {
					throw new TextsError(
						`${code.folder} reads texts that do not exist: ${missing.join(', ')}`,
					)
				}
			}

			if (table.ios) {
				files[table.ios] = stringCatalog(texts, languages)
			}

			if (table.android) {
				const changesFile = join(root, table.androidChanges ?? '')
				const changes =
					table.androidChanges && existsSync(changesFile)
						? readTexts(readFileSync(changesFile, 'utf8'), languages)
						: new Map()
				const unknown = [...changes.keys()].filter((key) => !texts.has(key))

				if (unknown.length > 0) {
					throw new TextsError(
						`${table.androidChanges} changes keys that do not exist: ${unknown.join(', ')}`,
					)
				}

				files[table.android] = wordsByLanguage(
					new Map([...texts, ...changes]),
					languages,
				)
			}
		} catch (error) {
			if (error instanceof TextsError) {
				throw new TextsError(`${table.source}: ${error.message}`)
			}

			throw error
		}
	}

	return files
}

/** The generated files that are missing or differ, by their path from `root`. */
export function staleTexts(root, config) {
	return Object.entries(textFiles(root, config))
		.filter(([path, content]) => {
			const file = join(root, path)

			return !existsSync(file) || readFileSync(file, 'utf8') !== content
		})
		.map(([path]) => path)
}

/** Writes the ones that changed, and answers which. */
export function generateTexts(root, config) {
	const files = textFiles(root, config)
	const stale = staleTexts(root, config)

	for (const path of stale) {
		mkdirSync(dirname(join(root, path)), { recursive: true })
		writeFileSync(join(root, path), files[path])
	}

	return stale
}
