import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { Prisma } from "@prisma/client";
import { prisma } from "../src/lib/prisma.js";
import { optimizeImageBuffer } from "../src/services/image-optimizer.service.js";

interface CrawledVariant {
  variantName: string;
  option1Name: string;
  option1Value: string;
  price: number;
}

interface CrawledProduct {
  slug: string;
  name: string;
  sourceUrl: string;
  categoryName: string;
  parentCategoryName: string | null;
  brandName: string;
  kind: string;
  price: number;
  imageUrl: string;
  description: string;
  isFeatured: boolean;
  variants: CrawledVariant[];
}

interface CrawledCatalog {
  source: string;
  crawledAt: string;
  products: CrawledProduct[];
}

function makeProductSku(slug: string, variantIndex: number): string {
  const hash = crypto.createHash("sha1").update(slug).digest("hex").slice(0, 10).toUpperCase();
  return `VNB-${hash}-V${variantIndex + 1}`;
}

function makeMediaFilename(slug: string): string {
  const hash = crypto.createHash("sha1").update(slug).digest("hex").slice(0, 10);
  const safePrefix = slug
    .replace(/[^a-z0-9-]+/gi, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 60);
  return `prod-${safePrefix}-${hash}.webp`;
}

async function storeProductImageInTiDb(sourceUrl: string, slug: string): Promise<string> {
  if (!sourceUrl.startsWith("http")) return sourceUrl;

  const filename = makeMediaFilename(slug);
  const existing = await prisma.media_file.findUnique({
    where: { filename },
    select: { filename: true },
  });
  if (existing) {
    return `/uploads/images/${filename}`;
  }

  try {
    const response = await fetch(sourceUrl, {
      headers: {
        "User-Agent":
          "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/124.0.0.0 Safari/537.36",
        Referer: "https://shopvnb.com/",
      },
      signal: AbortSignal.timeout(15000),
    });
    if (!response.ok) {
      return sourceUrl;
    }

    const mimeType = response.headers.get("content-type")?.split(";")[0]?.trim() || "image/webp";
    const rawBuffer = Buffer.from(await response.arrayBuffer());
    const optimized = await optimizeImageBuffer(rawBuffer, mimeType, "general");

    await prisma.media_file.upsert({
      where: { filename },
      create: {
        filename,
        mime_type: optimized.mimeType,
        size_bytes: optimized.sizeBytes,
        width: optimized.width,
        height: optimized.height,
        data: new Uint8Array(optimized.buffer),
      },
      update: {
        mime_type: optimized.mimeType,
        size_bytes: optimized.sizeBytes,
        width: optimized.width,
        height: optimized.height,
        data: new Uint8Array(optimized.buffer),
      },
    });

    return `/uploads/images/${filename}`;
  } catch (err) {
    console.warn(`  ! Failed downloading image for ${slug}:`, err instanceof Error ? err.message : err);
    return sourceUrl;
  }
}

async function ensureBrand(name: string): Promise<bigint> {
  const existing = await prisma.brand.findUnique({ where: { name } });
  if (existing) return existing.id;

  const created = await prisma.brand.create({
    data: {
      name,
      description: `Thương hiệu ${name}`,
      is_active: true,
    },
  });
  return created.id;
}

async function ensureCategory(name: string, parentId: bigint | null, sortOrder: number): Promise<bigint> {
  const existing = await prisma.category.findFirst({
    where: { name },
    orderBy: { id: "asc" },
  });
  if (existing) return existing.id;

  const created = await prisma.category.create({
    data: {
      name,
      parent_id: parentId,
      description: `Danh mục ${name}`,
      sort_order: sortOrder,
      is_active: true,
    },
  });
  return created.id;
}

async function main() {
  const catalogPath = path.resolve(process.cwd(), "../data-crawl/vnb-catalog.json");
  if (!fs.existsSync(catalogPath)) {
    throw new Error(`Missing catalog file: ${catalogPath}`);
  }

  const catalog = JSON.parse(fs.readFileSync(catalogPath, "utf-8")) as CrawledCatalog;
  console.log(`[import-vnb] Loaded ${catalog.products.length} products from ${catalogPath}`);

  const brandIdCache = new Map<string, bigint>();
  const categoryIdCache = new Map<string, bigint>();
  let createdProducts = 0;
  let createdVariants = 0;
  let storedMediaCount = 0;

  let sortCounter = 10;
  for (const item of catalog.products) {
    // 1. Ensure brand
    let brandId = brandIdCache.get(item.brandName);
    if (!brandId) {
      brandId = await ensureBrand(item.brandName);
      brandIdCache.set(item.brandName, brandId);
    }

    // 2. Ensure parent + target category
    let parentId: bigint | null = null;
    if (item.parentCategoryName) {
      let cachedParent = categoryIdCache.get(item.parentCategoryName);
      if (!cachedParent) {
        cachedParent = await ensureCategory(item.parentCategoryName, null, sortCounter++);
        categoryIdCache.set(item.parentCategoryName, cachedParent);
      }
      parentId = cachedParent;
    }

    let categoryId = categoryIdCache.get(item.categoryName);
    if (!categoryId) {
      categoryId = await ensureCategory(item.categoryName, parentId, sortCounter++);
      categoryIdCache.set(item.categoryName, categoryId);
    }

    // 3. Optimize image & store into TiDB media_file
    const resolvedImageUrl = await storeProductImageInTiDb(item.imageUrl, item.slug);
    if (resolvedImageUrl.startsWith("/uploads/images/")) {
      storedMediaCount += 1;
    }

    // 4. Upsert product + variants cleanly (preserving any existing data)
    let product = await prisma.product.findFirst({
      where: { name: item.name },
      orderBy: { id: "asc" },
    });

    if (!product) {
      product = await prisma.product.create({
        data: {
          name: item.name,
          category_id: categoryId,
          brand_id: brandId,
          description: item.description,
          image_url: resolvedImageUrl,
          is_active: true,
          is_featured: item.isFeatured,
        },
      });
      createdProducts += 1;
    } else {
      await prisma.product.update({
        where: { id: product.id },
        data: {
          image_url: resolvedImageUrl,
          description: item.description,
          category_id: categoryId,
          brand_id: brandId,
          updated_at: new Date(),
        },
      });
    }

    const skus = item.variants.map((_, idx) => makeProductSku(item.slug, idx));
    const existingVariants = await prisma.product_variant.findMany({
      where: { sku: { in: skus } },
      select: { sku: true },
    });
    const existingSkuSet = new Set(existingVariants.map((v) => v.sku));

    await prisma.$transaction(
      async (tx) => {
        for (let idx = 0; idx < item.variants.length; idx++) {
          const variant = item.variants[idx];
          const sku = skus[idx];
          if (existingSkuSet.has(sku)) continue;

          const stock = 8 + ((idx * 5 + item.name.length) % 18);
          await tx.product_variant.create({
            data: {
              product_id: product.id,
              sku,
              variant_name: variant.variantName,
              option_1_name: variant.option1Name,
              option_1_value: variant.option1Value,
              price: new Prisma.Decimal(variant.price),
              image_url: resolvedImageUrl,
              is_active: true,
              inventory: {
                create: { quantity: stock },
              },
            },
          });
          createdVariants += 1;
        }
      },
      { maxWait: 15000, timeout: 60000 },
    );
  }

  const totalProducts = await prisma.product.count({ where: { is_active: true } });
  const totalVariants = await prisma.product_variant.count({ where: { is_active: true } });
  const mediaAgg = await prisma.media_file.aggregate({
    _count: true,
    _sum: { size_bytes: true },
  });

  console.log(
    `[import-vnb] Done! Created ${createdProducts} products, ${createdVariants} variants, stored ${storedMediaCount} images.`,
  );
  console.log(
    `[import-vnb] TiDB totals -> active products: ${totalProducts}, active variants: ${totalVariants}, media_file rows: ${mediaAgg._count} (${((mediaAgg._sum.size_bytes ?? 0) / 1024 / 1024).toFixed(2)} MB)`,
  );
}

main()
  .catch((err) => {
    console.error("[import-vnb] Failed:", err);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
