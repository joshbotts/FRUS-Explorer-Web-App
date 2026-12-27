// The marks around a name the reader gave, as the app sets them (the kit's `SemanticMapPlateScope.insideQuotes`): a period
// or a comma goes inside the closing quotation mark, “Saved “Berlin.””, and a name that ends in a question mark or an
// exclamation point takes neither. A name the app gives has its mark in the sentence itself (PLAN's S38a).

/** `sentence` with the period or the comma after its last closing quotation mark set inside it. */
export function insideQuotes(sentence: string): string {
  const close = sentence.lastIndexOf('”');
  const mark = sentence.charAt(close + 1);
  if (close < 0 || (mark !== '.' && mark !== ',')) return sentence;
  const name = sentence.slice(0, close);
  const rest = sentence.slice(close + 2);
  const ends = name.at(-1);
  if (ends === '?' || ends === '!' || (ends === '.' && mark === '.')) return `${name}”${rest}`;
  return `${name}${mark}”${rest}`;
}

/** `names` as a sentence lists them, each in its marks, with the commas between them set inside: “A,” “B,” and “C”. */
export function quotedNames(names: readonly string[], joined: 'and' | 'or' = 'and'): string {
  const marked = names.map((name) => `“${name}”`);
  if (marked.length < 3) return marked.join(` ${joined} `);
  return `${marked.slice(0, -1).map((name) => insideQuotes(`${name},`)).join(' ')} ${joined} ${marked.at(-1)}`;
}
