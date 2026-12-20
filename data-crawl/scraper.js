"use strict";
var __createBinding = (this && this.__createBinding) || (Object.create ? (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    var desc = Object.getOwnPropertyDescriptor(m, k);
    if (!desc || ("get" in desc ? !m.__esModule : desc.writable || desc.configurable)) {
      desc = { enumerable: true, get: function() { return m[k]; } };
    }
    Object.defineProperty(o, k2, desc);
}) : (function(o, m, k, k2) {
    if (k2 === undefined) k2 = k;
    o[k2] = m[k];
}));
var __setModuleDefault = (this && this.__setModuleDefault) || (Object.create ? (function(o, v) {
    Object.defineProperty(o, "default", { enumerable: true, value: v });
}) : function(o, v) {
    o["default"] = v;
});
var __importStar = (this && this.__importStar) || (function () {
    var ownKeys = function(o) {
        ownKeys = Object.getOwnPropertyNames || function (o) {
            var ar = [];
            for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) ar[ar.length] = k;
            return ar;
        };
        return ownKeys(o);
    };
    return function (mod) {
        if (mod && mod.__esModule) return mod;
        var result = {};
        if (mod != null) for (var k = ownKeys(mod), i = 0; i < k.length; i++) if (k[i] !== "default") __createBinding(result, mod, k[i]);
        __setModuleDefault(result, mod);
        return result;
    };
})();
var __importDefault = (this && this.__importDefault) || function (mod) {
    return (mod && mod.__esModule) ? mod : { "default": mod };
};
Object.defineProperty(exports, "__esModule", { value: true });
const axios_1 = __importDefault(require("axios"));
const cheerio = __importStar(require("cheerio"));
const utils_1 = require("./utils");
const BASE_URL = 'https://shopvnb.com';
const USER_AGENTS = [
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 14_4) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
    'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
];
const CRAWL_TARGETS = [
    {
        categoryName: 'Vợt Yonex',
        parentCategoryName: 'Vợt cầu lông',
        categoryUrl: `${BASE_URL}/vot-cau-long-yonex.html`,
        kind: 'racket',
        limit: 7,
        fallbackBrand: 'Yonex',
    },
    {
        categoryName: 'Vợt Lining',
        parentCategoryName: 'Vợt cầu lông',
        categoryUrl: `${BASE_URL}/vot-cau-long-lining.html`,
        kind: 'racket',
        limit: 5,
        fallbackBrand: 'Lining',
    },
    {
        categoryName: 'Vợt Victor',
        parentCategoryName: 'Vợt cầu lông',
        categoryUrl: `${BASE_URL}/vot-cau-long-victor.html`,
        kind: 'racket',
        limit: 4,
        fallbackBrand: 'Victor',
    },
    {
        categoryName: 'Vợt cầu lông',
        parentCategoryName: null,
        categoryUrl: `${BASE_URL}/vot-cau-long-mizuno.html`,
        kind: 'racket',
        limit: 2,
        fallbackBrand: 'Mizuno',
    },
    {
        categoryName: 'Vợt cầu lông',
        parentCategoryName: null,
        categoryUrl: `${BASE_URL}/vot-cau-long-kumpoo.html`,
        kind: 'racket',
        limit: 2,
        fallbackBrand: 'Kumpoo',
    },
    {
        categoryName: 'Vợt cầu lông',
        parentCategoryName: null,
        categoryUrl: `${BASE_URL}/vot-cau-long-vs.html`,
        kind: 'racket',
        limit: 2,
        fallbackBrand: 'VS',
    },
    {
        categoryName: 'Giày cầu lông',
        parentCategoryName: null,
        categoryUrl: `${BASE_URL}/giay-cau-long-yonex.html`,
        kind: 'shoe',
        limit: 4,
        fallbackBrand: 'Yonex',
    },
    {
        categoryName: 'Giày cầu lông',
        parentCategoryName: null,
        categoryUrl: `${BASE_URL}/giay-cau-long-lining.html`,
        kind: 'shoe',
        limit: 3,
        fallbackBrand: 'Lining',
    },
    {
        categoryName: 'Giày cầu lông',
        parentCategoryName: null,
        categoryUrl: `${BASE_URL}/giay-cau-long-victor.html`,
        kind: 'shoe',
        limit: 3,
        fallbackBrand: 'Victor',
    },
    {
        categoryName: 'Giày cầu lông',
        parentCategoryName: null,
        categoryUrl: `${BASE_URL}/giay-cau-long.html`,
        kind: 'shoe',
        limit: 2,
        fallbackBrand: 'Kawasaki',
    },
    {
        categoryName: 'Áo thể thao',
        parentCategoryName: null,
        categoryUrl: `${BASE_URL}/ao-cau-long.html`,
        kind: 'shirt',
        limit: 8,
        fallbackBrand: 'Yonex',
    },
    {
        categoryName: 'Balo & Túi vợt',
        parentCategoryName: 'Phụ kiện',
        categoryUrl: `${BASE_URL}/balo-cau-long.html`,
        kind: 'accessory',
        limit: 3,
        fallbackBrand: 'Yonex',
    },
    {
        categoryName: 'Balo & Túi vợt',
        parentCategoryName: 'Phụ kiện',
        categoryUrl: `${BASE_URL}/tui-vot-cau-long.html`,
        kind: 'accessory',
        limit: 3,
        fallbackBrand: 'Lining',
    },
    {
        categoryName: 'Cước đan vợt',
        parentCategoryName: 'Phụ kiện',
        categoryUrl: `${BASE_URL}/cuoc-dan-vot-cau-long.html`,
        kind: 'accessory',
        limit: 3,
        fallbackBrand: 'Yonex',
    },
    {
        categoryName: 'Phụ kiện',
        parentCategoryName: null,
        categoryUrl: `${BASE_URL}/quan-can-cau-long.html`,
        kind: 'accessory',
        limit: 3,
        fallbackBrand: 'VNB',
    },
    {
        categoryName: 'Ống cầu lông',
        parentCategoryName: 'Phụ kiện',
        categoryUrl: `${BASE_URL}/qua-cau-long.html`,
        kind: 'accessory',
        limit: 3,
        fallbackBrand: 'VNB',
    },
];
const KNOWN_BRANDS = [
    { name: 'Yonex', patterns: [/\byonex\b/i] },
    { name: 'Lining', patterns: [/\blining\b/i, /\bli-ning\b/i] },
    { name: 'Victor', patterns: [/\bvictor\b/i] },
    { name: 'Mizuno', patterns: [/\bmizuno\b/i] },
    { name: 'Kawasaki', patterns: [/\bkawasaki\b/i] },
    { name: 'Kumpoo', patterns: [/\bkumpoo\b/i] },
    { name: 'Kamito', patterns: [/\bkamito\b/i] },
    { name: 'VS', patterns: [/\bvs\b/i] },
    { name: 'Apacs', patterns: [/\bapacs\b/i] },
    { name: 'Proace', patterns: [/\bproace\b/i] },
    { name: 'Felet', patterns: [/\bfelet\b/i] },
    { name: 'Gosen', patterns: [/\bgosen\b/i] },
    { name: 'Taro', patterns: [/\btaro\b/i] },
    { name: 'VNB', patterns: [/\bvnb\b/i] },
];
function sleep(ms) {
    return new Promise((resolve) => setTimeout(resolve, ms));
}
function getHeaders() {
    const ua = USER_AGENTS[Math.floor(Math.random() * USER_AGENTS.length)];
    return {
        'User-Agent': ua,
        Accept: 'text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,*/*;q=0.8',
        'Accept-Language': 'vi-VN,vi;q=0.9,en-US;q=0.8,en;q=0.7',
    };
}
async function fetchHtml(url, attempt = 1) {
    try {
        const { data } = await axios_1.default.get(url, {
            headers: getHeaders(),
            timeout: 15000,
        });
        return data;
    }
    catch (error) {
        if (attempt < 3) {
            await sleep(1200 * attempt);
            return fetchHtml(url, attempt + 1);
        }
        throw error;
    }
}
function normalizeAbsoluteUrl(raw) {
    if (!raw)
        return '';
    const trimmed = raw.trim();
    if (!trimmed)
        return '';
    if (trimmed.startsWith('//'))
        return `https:${trimmed}`;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
        return trimmed.replace('https://shopvnb.com//', 'https://cdn.shopvnb.com/');
    }
    return `${BASE_URL}/${trimmed.replace(/^\/+/, '')}`;
}
function upgradeThumbnailUrl(raw) {
    const normalized = normalizeAbsoluteUrl(raw);
    return normalized.replace(/\/img\/\d+x\d+\//, '/');
}
function extractSlug(url) {
    const last = url.split('/').pop() ?? url;
    return last.replace(/\.html.*$/, '').trim().toLowerCase();
}
function parsePrice(text) {
    const clean = text.replace(/\s+/g, ' ').trim();
    const dotted = clean.match(/(\d{1,3}(?:\.\d{3})+)/);
    if (dotted) {
        const value = Number(dotted[1].replace(/\./g, ''));
        if (Number.isFinite(value) && value >= 1000)
            return value;
    }
    const plain = clean.match(/\b(\d{4,9})\b/);
    if (plain) {
        const value = Number(plain[1]);
        if (Number.isFinite(value) && value >= 1000)
            return value;
    }
    return 0;
}
function detectBrand(productName, fallbackBrand) {
    for (const entry of KNOWN_BRANDS) {
        if (entry.patterns.some((re) => re.test(productName))) {
            return entry.name;
        }
    }
    return fallbackBrand ?? 'VNB';
}
function buildVariants(kind, rawSwatches, basePrice) {
    const uniqueSwatches = Array.from(new Set(rawSwatches
        .map((s) => s.replace(/\s+/g, ' ').trim())
        .filter((s) => s.length > 0 && s.length <= 40)));
    if (kind === 'racket') {
        const values = uniqueSwatches.length > 0
            ? uniqueSwatches.map((v) => /^([2345]U)\s*G?([456])$/i.test(v)
                ? v.replace(/^([2345]U)\s*G?([456])$/i, (_, u, g) => `${u.toUpperCase()} G${g}`)
                : v)
            : ['3U G5', '4U G5'];
        return Array.from(new Set(values))
            .slice(0, 6)
            .map((v) => ({
            variantName: v,
            option1Name: 'Trọng lượng / Cán',
            option1Value: v,
            price: basePrice,
        }));
    }
    if (kind === 'shoe') {
        const numeric = uniqueSwatches.filter((v) => /^(3[5-9]|4[0-6])$/.test(v));
        const values = numeric.length > 0 ? numeric : ['39', '40', '41', '42', '43'];
        return values.slice(0, 6).map((v) => ({
            variantName: `Size ${v}`,
            option1Name: 'Size',
            option1Value: v,
            price: basePrice,
        }));
    }
    if (kind === 'shirt') {
        const valid = uniqueSwatches.filter((v) => /^(XS|S|M|L|XL|XXL|2XL|3XL)$/i.test(v));
        const values = valid.length > 0 ? valid.map((v) => v.toUpperCase()) : ['S', 'M', 'L', 'XL'];
        return Array.from(new Set(values))
            .slice(0, 6)
            .map((v) => ({
            variantName: `Size ${v}`,
            option1Name: 'Size',
            option1Value: v,
            price: basePrice,
        }));
    }
    const values = uniqueSwatches.length > 0 ? uniqueSwatches.slice(0, 5) : ['Tiêu chuẩn'];
    return values.map((v) => ({
        variantName: v,
        option1Name: 'Phân loại',
        option1Value: v,
        price: basePrice,
    }));
}
async function scrapeProductDetail(detailUrl, fallbackTitle, fallbackImg, fallbackPrice, target, isFeatured) {
    const html = await fetchHtml(detailUrl);
    const $ = cheerio.load(html);
    const name = $('h1').first().text().replace(/\s+/g, ' ').trim() || fallbackTitle;
    const priceText = $('.special-price .price, .price-box .price, .product-price').first().text().trim() || '';
    const price = parsePrice(priceText) || fallbackPrice;
    if (!name || price <= 0)
        return null;
    const galleryImages = [];
    $('.gallery-thumbs img, .slider-for img, .product-image img, #gallery_01 img, .swiper-slide img').each((_, el) => {
        const candidate = $(el).attr('data-src') || $(el).attr('data-lazyload') || $(el).attr('src');
        const full = upgradeThumbnailUrl(candidate ?? '');
        if (full && !full.includes('placeholder') && !galleryImages.includes(full)) {
            galleryImages.push(full);
        }
    });
    const ogImage = upgradeThumbnailUrl($('meta[property="og:image"]').attr('content') ?? '');
    const imageUrl = galleryImages[0] || ogImage || upgradeThumbnailUrl(fallbackImg);
    if (!imageUrl)
        return null;
    const specs = [];
    $('table tr')
        .slice(0, 8)
        .each((_, tr) => {
        const cells = $(tr)
            .find('td, th')
            .map((__, td) => $(td).text().replace(/\s+/g, ' ').trim())
            .get()
            .filter(Boolean);
        if (cells.length >= 2) {
            const key = cells[0].replace(/:+$/, '');
            const val = cells.slice(1).join(' ');
            if (key.length <= 50 && val.length <= 120) {
                specs.push(`• ${key}: ${val}`);
            }
        }
    });
    const rawDesc = $('#tab-1, .product-content, .rte')
        .first()
        .text()
        .replace(/\s+/g, ' ')
        .trim()
        .slice(0, 320);
    const descriptionParts = [
        rawDesc ? rawDesc.replace(/\s+\S*$/, '') : `Sản phẩm ${name} chính hãng tại SAC.`,
        specs.length > 0 ? specs.join('\n') : '',
    ].filter(Boolean);
    const rawSwatches = $('.swatch-element, .select-swatch input, .variant-option')
        .map((_, el) => $(el).attr('data-value') || $(el).attr('value') || $(el).text())
        .get();
    const brandName = detectBrand(name, target.fallbackBrand);
    const variants = buildVariants(target.kind, rawSwatches, price);
    return {
        slug: extractSlug(detailUrl),
        name,
        sourceUrl: detailUrl,
        categoryName: target.categoryName,
        parentCategoryName: target.parentCategoryName,
        brandName,
        kind: target.kind,
        price,
        imageUrl,
        description: descriptionParts.join('\n\n'),
        isFeatured,
        variants,
    };
}
async function main() {
    const seenSlugs = new Set();
    const seenNames = new Set();
    const collected = [];
    for (const target of CRAWL_TARGETS) {
        console.log(`[crawl] ${target.categoryName} (${target.categoryUrl}) -> limit ${target.limit}`);
        try {
            const listHtml = await fetchHtml(target.categoryUrl);
            const $ = cheerio.load(listHtml);
            const candidates = [];
            $('.item_product_main').each((_, el) => {
                const titleEl = $(el).find('.product-name a, h3 a').first();
                const title = (titleEl.attr('title') || titleEl.text()).replace(/\s+/g, ' ').trim();
                const href = titleEl.attr('href');
                if (!title || !href || !href.endsWith('.html'))
                    return;
                const url = normalizeAbsoluteUrl(href);
                const slug = extractSlug(url);
                if (seenSlugs.has(slug) || seenNames.has(title.toLowerCase()))
                    return;
                const price = parsePrice($(el).find('.price').first().text());
                const imgEl = $(el).find('img').first();
                const img = imgEl.attr('data-src') || imgEl.attr('data-lazyload') || imgEl.attr('src') || '';
                candidates.push({ title, url, img, price });
            });
            let pickedCount = 0;
            for (const candidate of candidates) {
                if (pickedCount >= target.limit)
                    break;
                await sleep(900 + Math.floor(Math.random() * 600));
                try {
                    const isFeatured = pickedCount === 0 && collected.length < 14;
                    const product = await scrapeProductDetail(candidate.url, candidate.title, candidate.img, candidate.price, target, isFeatured);
                    if (!product || seenSlugs.has(product.slug) || seenNames.has(product.name.toLowerCase())) {
                        continue;
                    }
                    seenSlugs.add(product.slug);
                    seenNames.add(product.name.toLowerCase());
                    collected.push(product);
                    pickedCount += 1;
                    console.log(`  + [${collected.length}] ${product.name} | ${product.brandName} | ${product.price} đ | variants=${product.variants.length}`);
                }
                catch (err) {
                    console.warn(`  ! Skip ${candidate.url}:`, err instanceof Error ? err.message : err);
                }
            }
            await sleep(800);
        }
        catch (err) {
            console.error(`[crawl] Failed category ${target.categoryUrl}:`, err instanceof Error ? err.message : err);
        }
    }
    const summary = {
        source: BASE_URL,
        crawledAt: new Date().toISOString(),
        totalProducts: collected.length,
        withImages: collected.filter((p) => Boolean(p.imageUrl)).length,
        totalVariants: collected.reduce((sum, p) => sum + p.variants.length, 0),
        categories: Array.from(new Set(collected.map((p) => p.categoryName))),
        brands: Array.from(new Set(collected.map((p) => p.brandName))),
        products: collected,
    };
    (0, utils_1.saveJson)(summary, 'vnb-catalog.json');
    console.log(`[crawl] Completed: ${summary.totalProducts} products, ${summary.totalVariants} variants, ${summary.withImages} images -> data-crawl/vnb-catalog.json`);
}
main().catch((err) => {
    console.error(err);
    process.exit(1);
});
