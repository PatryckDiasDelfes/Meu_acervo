

export function trim({ value }: { value: unknown }) { return typeof value === 'string' ? value.trim() : value; }
