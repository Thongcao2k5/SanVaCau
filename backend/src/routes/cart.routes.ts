import { Prisma } from "@prisma/client";
import { Router } from "express";
import { prisma } from "../lib/prisma.js";
import { requireAuth } from "../middleware/auth.middleware.js";
import { requireRole } from "../middleware/role.middleware.js";

export const cartRouter = Router();

const parseBigIntId = (value: string | string[] | undefined | null) => {
  return typeof value === "string" && /^\d+$/.test(value) ? BigInt(value) : null;
};

interface CartJoinRow {
  cart_id: bigint;
  customer_id: bigint;
  updated_at: Date;
  item_id: bigint | null;
  product_variant_id: bigint | null;
  quantity: number | null;
  sku: string | null;
  variant_name: string | null;
  price: Prisma.Decimal | string | number | null;
  variant_image_url: string | null;
  product_id: bigint | null;
  product_name: string | null;
  product_image_url: string | null;
  category_id: bigint | null;
  category_name: string | null;
  brand_id: bigint | null;
  brand_name: string | null;
}

const formatJoinedCartRows = (rows: CartJoinRow[]) => {
  const first = rows[0];
  let totalAmount = 0;
  const items = rows
    .filter((row) => row.item_id !== null && row.product_variant_id !== null && row.product_id !== null)
    .map((row) => {
      const qty = row.quantity ?? 0;
      const unitPrice = Number(row.price ?? 0);
      const lineTotal = unitPrice * qty;
      totalAmount += lineTotal;

      return {
        id: row.item_id!.toString(),
        productVariantId: row.product_variant_id!.toString(),
        quantity: qty,
        unitPrice: unitPrice.toString(),
        lineTotal: lineTotal.toString(),
        variant: {
          id: row.product_variant_id!.toString(),
          sku: row.sku ?? "",
          variantName: row.variant_name ?? "",
          price: unitPrice.toString(),
          imageUrl: row.variant_image_url,
          product: {
            id: row.product_id!.toString(),
            name: row.product_name ?? "",
            imageUrl: row.product_image_url,
            category:
              row.category_id !== null
                ? {
                    id: row.category_id.toString(),
                    name: row.category_name ?? "",
                  }
                : null,
            brand:
              row.brand_id !== null
                ? {
                    id: row.brand_id.toString(),
                    name: row.brand_name ?? "",
                  }
                : null,
          },
        },
      };
    });

  return {
    id: first.cart_id.toString(),
    customerId: first.customer_id.toString(),
    updatedAt: first.updated_at.toISOString(),
    items,
    totalAmount: totalAmount.toString(),
  };
};

/**
 * Fetches the full cart payload in a single JOIN round-trip instead of nested Prisma includes.
 */
const fetchCartResponse = async (customerId: bigint) => {
  const rows = await prisma.$queryRaw<CartJoinRow[]>`
    SELECT
      c.id AS cart_id,
      c.customer_id,
      c.updated_at,
      ci.id AS item_id,
      ci.product_variant_id,
      ci.quantity,
      pv.sku,
      pv.variant_name,
      pv.price,
      pv.image_url AS variant_image_url,
      p.id AS product_id,
      p.name AS product_name,
      p.image_url AS product_image_url,
      cat.id AS category_id,
      cat.name AS category_name,
      b.id AS brand_id,
      b.name AS brand_name
    FROM cart c
    LEFT JOIN cart_item ci ON ci.cart_id = c.id
    LEFT JOIN product_variant pv ON pv.id = ci.product_variant_id
    LEFT JOIN product p ON p.id = pv.product_id
    LEFT JOIN category cat ON cat.id = p.category_id
    LEFT JOIN brand b ON b.id = p.brand_id
    WHERE c.customer_id = ${customerId}
    ORDER BY ci.id ASC
  `;

  if (rows.length > 0) {
    return formatJoinedCartRows(rows);
  }

  const created = await prisma.cart.upsert({
    where: { customer_id: customerId },
    update: {},
    create: { customer_id: customerId },
    select: { id: true, customer_id: true, updated_at: true },
  });

  return {
    id: created.id.toString(),
    customerId: created.customer_id.toString(),
    updatedAt: created.updated_at.toISOString(),
    items: [],
    totalAmount: "0",
  };
};

// GET /api/cart
cartRouter.get("/", requireAuth, requireRole("CUSTOMER"), async (req, res, next) => {
  try {
    const customerId = BigInt(req.user!.id);
    const cart = await fetchCartResponse(customerId);
    res.json({
      success: true,
      data: { cart },
    });
  } catch (error) {
    next(error);
  }
});

// POST /api/cart/items
cartRouter.post("/items", requireAuth, requireRole("CUSTOMER"), async (req, res, next) => {
  try {
    const customerId = BigInt(req.user!.id);
    const productVariantId = parseBigIntId(req.body?.productVariantId);
    const quantity = req.body?.quantity;

    if (!productVariantId) {
      res.status(400).json({ success: false, message: "Invalid productVariantId" });
      return;
    }
    if (!Number.isInteger(quantity) || quantity <= 0) {
      res.status(400).json({ success: false, message: "quantity must be an integer greater than 0" });
      return;
    }

    const [variantRows, cartItemRows] = await Promise.all([
      prisma.$queryRaw<
        Array<{ variant_active: boolean; product_active: boolean; stock: number | null }>
      >`
        SELECT
          pv.is_active AS variant_active,
          p.is_active AS product_active,
          inv.quantity AS stock
        FROM product_variant pv
        INNER JOIN product p ON p.id = pv.product_id
        LEFT JOIN inventory inv ON inv.product_variant_id = pv.id
        WHERE pv.id = ${productVariantId}
        LIMIT 1
      `,
      prisma.$queryRaw<
        Array<{ cart_id: bigint; item_id: bigint | null; item_quantity: number | null }>
      >`
        SELECT
          c.id AS cart_id,
          ci.id AS item_id,
          ci.quantity AS item_quantity
        FROM cart c
        LEFT JOIN cart_item ci
          ON ci.cart_id = c.id AND ci.product_variant_id = ${productVariantId}
        WHERE c.customer_id = ${customerId}
        LIMIT 1
      `,
    ]);

    const variantInfo = variantRows[0];
    if (!variantInfo || !variantInfo.variant_active || !variantInfo.product_active) {
      res.status(400).json({ success: false, message: "product variant is not available" });
      return;
    }

    const availableQuantity = variantInfo.stock ?? 0;
    if (availableQuantity <= 0) {
      res.status(400).json({ success: false, message: "product variant is out of stock" });
      return;
    }

    let cartId = cartItemRows[0]?.cart_id;
    if (!cartId) {
      const createdCart = await prisma.cart.upsert({
        where: { customer_id: customerId },
        update: {},
        create: { customer_id: customerId },
        select: { id: true },
      });
      cartId = createdCart.id;
    }

    const existingItem = cartItemRows[0]?.item_id
      ? { id: cartItemRows[0].item_id, quantity: cartItemRows[0].item_quantity ?? 0 }
      : null;
    const currentQuantity = existingItem?.quantity ?? 0;
    const finalQuantity = currentQuantity + quantity;

    if (finalQuantity > availableQuantity) {
      res.status(400).json({
        success: false,
        message: `cannot add ${quantity} items. Available quantity is ${availableQuantity}, and you already have ${currentQuantity} in your cart.`,
      });
      return;
    }

    await Promise.all([
      existingItem
        ? prisma.cart_item.update({
            where: { id: existingItem.id },
            data: { quantity: finalQuantity },
          })
        : prisma.cart_item.upsert({
            where: {
              cart_id_product_variant_id: {
                cart_id: cartId,
                product_variant_id: productVariantId,
              },
            },
            update: { quantity: { increment: quantity } },
            create: {
              cart_id: cartId,
              product_variant_id: productVariantId,
              quantity,
            },
          }),
      prisma.cart.update({
        where: { id: cartId },
        data: { updated_at: new Date() },
      }),
    ]);

    const updatedCart = await fetchCartResponse(customerId);
    res.status(200).json({
      success: true,
      message: "Item added to cart",
      data: { cart: updatedCart },
    });
  } catch (error) {
    next(error);
  }
});

// PATCH /api/cart/items/:id
cartRouter.patch("/items/:id", requireAuth, requireRole("CUSTOMER"), async (req, res, next) => {
  try {
    const customerId = BigInt(req.user!.id);
    const itemId = parseBigIntId(req.params.id);
    const quantity = req.body?.quantity;

    if (!itemId) {
      res.status(400).json({ success: false, message: "Invalid item id" });
      return;
    }
    if (!Number.isInteger(quantity) || quantity <= 0) {
      res.status(400).json({ success: false, message: "quantity must be an integer greater than 0" });
      return;
    }

    const rows = await prisma.$queryRaw<
      Array<{ cart_id: bigint; item_id: bigint; stock: number | null }>
    >`
      SELECT
        c.id AS cart_id,
        ci.id AS item_id,
        inv.quantity AS stock
      FROM cart_item ci
      INNER JOIN cart c ON c.id = ci.cart_id
      LEFT JOIN inventory inv ON inv.product_variant_id = ci.product_variant_id
      WHERE ci.id = ${itemId} AND c.customer_id = ${customerId}
      LIMIT 1
    `;

    const target = rows[0];
    if (!target) {
      res.status(404).json({ success: false, message: "Item not found in your cart" });
      return;
    }

    const availableQuantity = target.stock ?? 0;
    if (quantity > availableQuantity) {
      res.status(400).json({
        success: false,
        message: `Cannot set quantity to ${quantity}. Available quantity is ${availableQuantity}.`,
      });
      return;
    }

    await Promise.all([
      prisma.cart_item.update({
        where: { id: target.item_id },
        data: { quantity },
      }),
      prisma.cart.update({
        where: { id: target.cart_id },
        data: { updated_at: new Date() },
      }),
    ]);

    const updatedCart = await fetchCartResponse(customerId);
    res.json({
      success: true,
      message: "Cart item updated",
      data: { cart: updatedCart },
    });
  } catch (error) {
    next(error);
  }
});

// DELETE /api/cart/items/:id
cartRouter.delete("/items/:id", requireAuth, requireRole("CUSTOMER"), async (req, res, next) => {
  try {
    const customerId = BigInt(req.user!.id);
    const itemId = parseBigIntId(req.params.id);

    if (!itemId) {
      res.status(400).json({ success: false, message: "Invalid item id" });
      return;
    }

    const deleted = await prisma.cart_item.deleteMany({
      where: {
        id: itemId,
        cart: { customer_id: customerId },
      },
    });

    if (deleted.count === 0) {
      res.status(404).json({ success: false, message: "Item not found in your cart" });
      return;
    }

    await prisma.cart.update({
      where: { customer_id: customerId },
      data: { updated_at: new Date() },
    });

    const updatedCart = await fetchCartResponse(customerId);
    res.json({
      success: true,
      message: "Cart item removed",
      data: { cart: updatedCart },
    });
  } catch (error) {
    next(error);
  }
});

// DELETE /api/cart
cartRouter.delete("/", requireAuth, requireRole("CUSTOMER"), async (req, res, next) => {
  try {
    const customerId = BigInt(req.user!.id);

    await prisma.cart_item.deleteMany({
      where: { cart: { customer_id: customerId } },
    });

    await prisma.cart.updateMany({
      where: { customer_id: customerId },
      data: { updated_at: new Date() },
    });

    const updatedCart = await fetchCartResponse(customerId);
    res.json({
      success: true,
      message: "Cart cleared",
      data: { cart: updatedCart },
    });
  } catch (error) {
    next(error);
  }
});
