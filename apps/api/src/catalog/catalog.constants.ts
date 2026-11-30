

export const categories = ['book', 'manga', 'comic'] as const;

export type Category = typeof categories[number];

export const PAGE_SIZE = 30;
