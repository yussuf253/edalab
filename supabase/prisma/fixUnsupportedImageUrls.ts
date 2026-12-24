/**
 * Clears the SVG placeholder links from the catalogue rows already in the
 * database.
 *
 * The kikidrop workbook stores `https://www.kikidrop.com/en/assets/img/
 * image-placeholder.svg` for products without a photo. Android's image
 * decoder rejects SVG ("Format is not supported"), so store and menu pages
 * show a decode error for every such row. The `.avif` links are kept: they
 * serve JPEG/WebP/PNG bytes and display fine on the phone.
 *
 * String columns become NULL; JSON arrays lose their `.svg` entries.
 * Dry run by default; pass --apply to write.
 *
 *   npx tsx prisma/fixUnsupportedImageUrls.ts
 *   npx tsx prisma/fixUnsupportedImageUrls.ts --apply
 */
import path from 'node:path';
import dotenv from 'dotenv';
import { PrismaClient } from '@prisma/client';

dotenv.config({ path: path.resolve(__dirname, '..', '.env') });
dotenv.config();

const prisma = new PrismaClient();
const apply = process.argv.includes('--apply');

/** Same rule as utils/imageUrl.ts: only SVG links are dropped. */
const UNSUPPORTED_SQL = '\\.svg$';

/** Tables with a single `imageUrl` text column. */
const STRING_TABLES = [
  'Pharmacy',
  'ShoppingStore',
  'Restaurant',
  'RestaurantMenuItem',
  'Doctor',
  'HomeServiceProvider',
  'LabTest',
  'WishlistItem',
];

/** Tables with an `imageUrlsJson` jsonb array column. */
const JSON_TABLES = ['Medicine', 'Product', 'Hotel'];

async function countStringTable(table: string): Promise<number> {
  const url = `lower(split_part(coalesce("imageUrl", ''), '?', 1))`;
  const rows = await prisma.$queryRawUnsafe<Array<{ n: number }>>(`
    SELECT count(*)::int AS n
    FROM "${table}"
    WHERE ${url} ~ '${UNSUPPORTED_SQL}'
  `);
  return rows[0].n;
}

async function countJsonTable(table: string): Promise<number> {
  const rows = await prisma.$queryRawUnsafe<Array<{ n: number }>>(`
    SELECT count(*)::int AS n
    FROM "${table}"
    WHERE jsonb_typeof("imageUrlsJson") = 'array'
      AND EXISTS (
        SELECT 1 FROM jsonb_array_elements_text("imageUrlsJson") AS e(url)
        WHERE lower(split_part(e.url, '?', 1)) ~ '${UNSUPPORTED_SQL}'
      )
  `);
  return rows[0].n;
}

async function applyStringTable(table: string): Promise<void> {
  await prisma.$executeRawUnsafe(`
    UPDATE "${table}"
    SET "imageUrl" = NULL
    WHERE lower(split_part(coalesce("imageUrl", ''), '?', 1)) ~ '${UNSUPPORTED_SQL}'
  `);
}

async function applyJsonTable(table: string): Promise<void> {
  await prisma.$executeRawUnsafe(`
    UPDATE "${table}"
    SET "imageUrlsJson" = (
      SELECT coalesce(jsonb_agg(e.url ORDER BY e.ord), '[]'::jsonb)
      FROM jsonb_array_elements_text("imageUrlsJson") WITH ORDINALITY AS e(url, ord)
      WHERE lower(split_part(e.url, '?', 1)) !~ '${UNSUPPORTED_SQL}'
    )
    WHERE jsonb_typeof("imageUrlsJson") = 'array'
      AND EXISTS (
        SELECT 1 FROM jsonb_array_elements_text("imageUrlsJson") AS e(url)
        WHERE lower(split_part(e.url, '?', 1)) ~ '${UNSUPPORTED_SQL}'
      )
  `);
}

async function main() {
  console.log(apply ? 'Applying SVG link cleanup:' : 'Dry run (pass --apply to write):');
  const summary: Record<string, number> = {};

  for (const table of STRING_TABLES) {
    const rows = await countStringTable(table);
    summary[table] = rows;
    if (apply && rows > 0) await applyStringTable(table);
  }
  for (const table of JSON_TABLES) {
    const rows = await countJsonTable(table);
    summary[table] = rows;
    if (apply && rows > 0) await applyJsonTable(table);
  }

  let total = 0;
  for (const [table, rows] of Object.entries(summary)) {
    total += rows;
    if (rows > 0) console.log(`  ${table.padEnd(22)} rows=${rows}`);
  }
  console.log(`Total: ${total} rows with an SVG link.`);
}

main()
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
