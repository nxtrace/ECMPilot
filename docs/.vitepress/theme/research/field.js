import targetCSV from '../../../public/data/day-targets.csv?raw'

// The checked-in aggregate tables contain only numbers and anonymous IDs.
export function read(csv) {
  const [header, ...lines] = csv.trim().split(/\r?\n/)
  const fields = header.split(',')
  return lines.map(line => {
    const values = line.split(',')
    return Object.fromEntries(fields.map((key, i) =>
      [key, key === 'group' || key === 'target' ? values[i] : Number(values[i])]))
  })
}

export const dayTargets = read(targetCSV)
