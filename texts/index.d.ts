/** The texts of one app, or of one package the apps share. */
export type TextsTable = {
	/** Where the words the Android app registers are written: `…/resources/texts/customer.json`. */
	android?: string
	/** A text file with the keys that read apart on Android: what names Apple's store or device. */
	androidChanges?: string
	/** The code that reads the texts: a key it names and the source does not have is refused. */
	code?: {
		folder: string
		/** A glob from `folder`: every `*.swift` or `*.kt` under it. */
		pattern: string
	}[]
	/** The app's String Catalog: `…/Localizable.xcstrings`. */
	ios?: string
	/** The text file, or a folder of `*.txt`, one text a line: `key|word in each language`. */
	source: string
}

/** Every path is relative to the project's root. */
export type TextsConfig = {
	/** The functions the code reads a text with, by a literal key. Defaults to `['word']`. */
	functions?: string[]
	/** The languages, in the order each line writes them; the first is the source language. */
	languages: string[]
	tables: TextsTable[]
}

/** A text file the generator refuses: the message says what to fix. */
export class TextsError extends Error {}

/** The words of each key, in the order of the languages. */
export type Texts = Map<string, string[]>

/** Identity: gives the config its types. */
export function defineTexts(config: TextsConfig): TextsConfig
export function readTexts(source: string, languages: readonly string[]): Texts
export function stringCatalog(texts: Texts, languages: readonly string[]): string
export function wordsByLanguage(texts: Texts, languages: readonly string[]): string
/** The generated files of every table, by their path from `root`; writes nothing. */
export function textFiles(root: string, config: TextsConfig): Record<string, string>
/** The generated files that are missing or differ, by their path from `root`. */
export function staleTexts(root: string, config: TextsConfig): string[]
/** Writes the ones that changed, and answers which. */
export function generateTexts(root: string, config: TextsConfig): string[]
