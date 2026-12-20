import { Prisma } from "@prisma/client";
import { prisma } from "./prisma.js";

export interface JoinedProductRow {
  id: bigint;
  category_id: bigint;
  brand_id: bigint | null;
  name: string;
  description: string | null;
  image_url: string | null;
  is_active: boolean;
  is_featured: boolean;
  created_at: Date;
  updated_at: Date;
  category_name: string;
  brand_name: string | null;
  min_price: Prisma.Decimal | string | number | null;
}

export interface ProductQueryFilter {
  productId?: bigint | null;
  categoryIds?: bigint[] | null;
  brandId?: bigint | null;
  featured?: boolean | null;
  orderBy?: "latest" | "featured";
  limit?: number | null;
}

const normalizeMinPrice = (
  value: Prisma.Decimal | string | number | null | undefined,
): string | null => {
  if (value === null || value === undefined) return null;
  return new Prisma.Decimal(value.toString()).toString();
};

export const formatJoinedProduct = (row: JoinedProductRow) => ({
  id: row.id.toString(),
  categoryId: row.category_id.toString(),
  brandId: row.brand_id?.toString() ?? null,
  name: row.name,
  description: row.description,
  imageUrl: row.image_url,
  isActive: row.is_active,
  isFeatured: row.is_featured,
  createdAt: row.created_at,
  updatedAt: row.updated_at,
  minPrice: normalizeMinPrice(row.min_price),
  category: {
    id: row.category_id.toString(),
    name: row.category_name,
  },
  brand:
    row.brand_id !== null
      ? {
          id: row.brand_id.toString(),
          name: row.brand_name ?? "",
        }
      : null,
});

/**
 * Queries active products with their category, brand, and minimum active variant price
 * in a single JOIN round-trip to avoid Prisma nested `take: 1` N+1 queries.
 */
export const queryJoinedProducts = async (filter: ProductQueryFilter = {}) => {
  if (filter.categoryIds && filter.categoryIds.length === 0) {
    return [];
  }

  const conditions: Prisma.Sql[] = [Prisma.sql`p.is_active = true`];

  if (filter.productId !== undefined && filter.productId !== null) {
    conditions.push(Prisma.sql`p.id = ${filter.productId}`);
  }
  if (filter.featured !== undefined && filter.featured !== null) {
    conditions.push(Prisma.sql`p.is_featured = ${filter.featured}`);
  }
  if (filter.categoryIds && filter.categoryIds.length > 0) {
    conditions.push(Prisma.sql`p.category_id IN (${Prisma.join(filter.categoryIds)})`);
  }
  if (filter.brandId !== undefined && filter.brandId !== null) {
    conditions.push(Prisma.sql`p.brand_id = ${filter.brandId}`);
  }

  const whereClause = Prisma.join(conditions, " AND ");
  const orderClause =
    filter.orderBy === "featured"
      ? Prisma.sql`p.updated_at DESC, p.id DESC`
      : Prisma.sql`p.id DESC`;
  const limitClause =
    filter.limit !== undefined && filter.limit !== null
      ? Prisma.sql`LIMIT ${filter.limit}`
      : Prisma.empty;

  const rows = await prisma.$queryRaw<JoinedProductRow[]>`
    SELECT
      p.id,
      p.category_id,
      p.brand_id,
      p.name,
      p.description,
      p.image_url,
      p.is_active,
      p.is_featured,
      p.created_at,
      p.updated_at,
      cat.name AS category_name,
      b.name AS brand_name,
      vp.min_price
    FROM product p
    INNER JOIN category cat ON cat.id = p.category_id
    LEFT JOIN brand b ON b.id = p.brand_id
    LEFT JOIN (
      SELECT product_id, MIN(price) AS min_price
      FROM product_variant
      WHERE is_active = true
      GROUP BY product_id
    ) vp ON vp.product_id = p.id
    WHERE ${whereClause}
    ORDER BY ${orderClause}
    ${limitClause}
  `;

  return rows.map(formatJoinedProduct);
};
