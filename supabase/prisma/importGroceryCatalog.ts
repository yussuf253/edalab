import path from 'node:path';
import dotenv from 'dotenv';
import { ModuleType, Prisma, PrismaClient } from '@prisma/client';
import catalog from './grocery_catalog.json';

dotenv.config({ path: path.resolve(__dirname, '..', '.env') });
dotenv.config();

const prisma = new PrismaClient();

/**
 * Every grocery item is tagged with the capital and the active Ali Sabieh zone
 * so it stays visible in the app (same visibility rule as the city listings).
 */
const ZONES = ['djibouti_ville', 'ali_sabieh'];

function productData(
  item: (typeof catalog.products)[number],
): Prisma.ProductUncheckedCreateInput {
  return {
    id: item.id,
    moduleType: ModuleType.GROCERY,
    categoryId: item.categoryId,
    name: item.name,
    brand: null,
    cityZone: ZONES,
    description: item.description,
    price: item.price,
    originalPrice: null,
    unit: item.unit,
    dosage: null,
    packageSize: null,
    requiresPrescription: false,
    rating: item.rating,
    reviewCount: item.reviewCount,
    imageUrlsJson: [item.imageUrl],
    colorsJson: [],
    sizesJson: [],
    tagsJson: item.isOrganic ? ['organic'] : [],
    featuresJson: [],
    badge: null,
    inStock: true,
    isOrganic: item.isOrganic,
    metadata: {
      imageSource: item.imageSource,
      imageCredit: 'Wikimedia Commons',
      catalog: 'grocery',
    },
    shopId: null,
  };
}

async function main() {
  const before = await prisma.product.count({
    where: { moduleType: ModuleType.GROCERY },
  });

  for (const category of catalog.categories) {
    const data = {
      moduleType: ModuleType.GROCERY,
      name: category.name,
      slug: category.id,
      sortOrder: category.sortOrder,
      active: true,
    };
    await prisma.productCategory.upsert({
      where: { id: category.id },
      update: data,
      create: { id: category.id, ...data },
    });
  }

  for (const item of catalog.products) {
    const data = productData(item);
    await prisma.product.upsert({
      where: { id: item.id },
      update: data,
      create: data,
    });
  }

  // Remove legacy grocery rows that still point at placeholder images.
  const placeholder = await prisma.product.findMany({
    where: { moduleType: ModuleType.GROCERY },
    select: { id: true, imageUrlsJson: true },
  });
  const staleIds = placeholder
    .filter((row) =>
      JSON.stringify(row.imageUrlsJson ?? []).includes('via.placeholder.com'),
    )
    .map((row) => row.id)
    .filter((id) => !catalog.products.some((item) => item.id === id));
  if (staleIds.length > 0) {
    await prisma.product.deleteMany({ where: { id: { in: staleIds } } });
  }

  const after = await prisma.product.count({
    where: { moduleType: ModuleType.GROCERY },
  });
  const categoryCount = await prisma.productCategory.count({
    where: { moduleType: ModuleType.GROCERY, active: true },
  });
  console.log(
    `Grocery catalog: ${categoryCount} active categories, products ${before} -> ${after} (${catalog.products.length} upserted).`,
  );
}

main()
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
