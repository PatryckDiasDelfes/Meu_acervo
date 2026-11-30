

export function clean({ value }: { value: unknown }) {
  return typeof value === 'string' ? value.trim() : value;
}
