// Cuts one function, with its attributes and contract, out of a .rt file.
export function extractFn(source: string, name: string): string[] {
  const lines = source.split(/\r?\n/)
  let start = lines.findIndex((l) => l.trim().startsWith(`pub fn ${name}(`))
  if (start < 0) throw new Error(`no function ${name}`)
  const indent = lines[start].slice(0, lines[start].indexOf('pub'))
  const end = lines.indexOf(`${indent}}`, start)
  if (lines[start - 1]?.trim() === '#[total]') start -= 1
  return lines.slice(start, end + 1).map((l) => l.slice(indent.length))
}
