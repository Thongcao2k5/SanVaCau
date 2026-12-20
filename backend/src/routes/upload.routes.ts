import type { NextFunction, Request, Response } from "express";
import { Router } from "express";
import multer from "multer";
import { createAuditLog } from "../lib/audit-log.js";
import { prisma } from "../lib/prisma.js";
import { requireAuth } from "../middleware/auth.middleware.js";
import { requireRole } from "../middleware/role.middleware.js";
import {
  type ImagePreset,
  optimizeImageBuffer,
} from "../services/image-optimizer.service.js";

export const uploadRouter = Router();
export const mediaRouter = Router();

interface CachedMediaEntry {
  mimeType: string;
  sizeBytes: number;
  buffer: Buffer;
}

const MAX_MEDIA_CACHE_BYTES = 16 * 1024 * 1024;
const mediaMemoryCache = new Map<string, CachedMediaEntry>();
let mediaCacheTotalBytes = 0;

const setCachedMedia = (filename: string, entry: CachedMediaEntry) => {
  if (entry.sizeBytes > MAX_MEDIA_CACHE_BYTES / 2) return;
  const existing = mediaMemoryCache.get(filename);
  if (existing) {
    mediaCacheTotalBytes -= existing.sizeBytes;
    mediaMemoryCache.delete(filename);
  }
  while (mediaCacheTotalBytes + entry.sizeBytes > MAX_MEDIA_CACHE_BYTES) {
    const oldestKey = mediaMemoryCache.keys().next().value;
    if (!oldestKey) break;
    const evicted = mediaMemoryCache.get(oldestKey);
    if (evicted) mediaCacheTotalBytes -= evicted.sizeBytes;
    mediaMemoryCache.delete(oldestKey);
  }
  mediaMemoryCache.set(filename, entry);
  mediaCacheTotalBytes += entry.sizeBytes;
};

const allowedMimeTypes = new Set(["image/jpeg", "image/png", "image/webp"]);

const upload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: 5 * 1024 * 1024, // 5MB input cap before WebP compression
  },
  fileFilter: (_req, file, cb) => {
    if (allowedMimeTypes.has(file.mimetype)) {
      cb(null, true);
    } else {
      cb(new Error("LIMIT_UNEXPECTED_FILE_TYPE"));
    }
  },
});

const runSingleImageUpload = (req: Request, res: Response, next: NextFunction) => {
  upload.single("image")(req, res, (err: unknown) => {
    if (!err) {
      next();
      return;
    }

    if (err instanceof multer.MulterError) {
      if (err.code === "LIMIT_FILE_SIZE") {
        res.status(400).json({
          success: false,
          message: "File is too large. Max size is 5MB.",
        });
        return;
      }
      res.status(400).json({
        success: false,
        message: `Upload error: ${err.message}`,
      });
      return;
    }

    if (err instanceof Error && err.message === "LIMIT_UNEXPECTED_FILE_TYPE") {
      res.status(400).json({
        success: false,
        message: "Invalid file type. Only JPEG, PNG, and WebP are allowed.",
      });
      return;
    }

    next(err);
  });
};

const saveUploadedImageToDb = async (
  file: Express.Multer.File,
  preset: ImagePreset,
) => {
  const processed = await optimizeImageBuffer(file.buffer, file.mimetype, preset);
  const filename = `${Date.now()}-${Math.round(Math.random() * 1e9)}${processed.extension}`;

  await prisma.media_file.create({
    data: {
      filename,
      mime_type: processed.mimeType,
      size_bytes: processed.sizeBytes,
      width: processed.width,
      height: processed.height,
      data: Uint8Array.from(processed.buffer),
    },
  });

  return {
    url: `/uploads/images/${filename}`,
    sizeBytes: processed.sizeBytes,
    optimized: processed.optimized,
  };
};

uploadRouter.post(
  "/image",
  requireAuth,
  requireRole("ADMIN"),
  runSingleImageUpload,
  async (req, res, next) => {
    try {
      if (!req.file) {
        res.status(400).json({
          success: false,
          message: "No image file provided",
        });
        return;
      }

      const saved = await saveUploadedImageToDb(req.file, "general");

      res.status(200).json({
        success: true,
        message: "Image uploaded successfully",
        data: {
          imageUrl: saved.url,
          sizeBytes: saved.sizeBytes,
          optimized: saved.optimized,
        },
      });

      createAuditLog({
        actorId: req.user!.id,
        actorRole: req.user!.role,
        action: "IMAGE_UPLOADED",
        entityType: "upload",
        afterData: {
          imageUrl: saved.url,
          originalName: req.file.originalname,
          originalSize: req.file.size,
          storedSize: saved.sizeBytes,
          optimized: saved.optimized,
        },
        ipAddress: req.ip ?? null,
        userAgent: req.headers["user-agent"] ?? null,
      });
    } catch (error) {
      next(error);
    }
  },
);

uploadRouter.post(
  "/avatar",
  requireAuth,
  runSingleImageUpload,
  async (req, res, next) => {
    try {
      if (!req.file) {
        res.status(400).json({ success: false, message: "No image file provided" });
        return;
      }

      const saved = await saveUploadedImageToDb(req.file, "avatar");
      await prisma.app_user.update({
        where: { id: BigInt(req.user!.id) },
        data: { avatar_url: saved.url, updated_at: new Date() },
      });

      res.json({
        success: true,
        message: "Avatar updated successfully",
        data: {
          avatarUrl: saved.url,
          sizeBytes: saved.sizeBytes,
          optimized: saved.optimized,
        },
      });
    } catch (error) {
      next(error);
    }
  },
);

mediaRouter.get("/images/:filename", async (req, res, next) => {
  try {
    const rawFilename = req.params.filename;
    const filename = typeof rawFilename === "string" ? rawFilename.trim() : "";

    if (!filename || filename.includes("/") || filename.includes("\\")) {
      next();
      return;
    }

    const cached = mediaMemoryCache.get(filename);
    if (cached) {
      res.setHeader("Content-Type", cached.mimeType);
      res.setHeader("Content-Length", String(cached.sizeBytes));
      res.setHeader("Cache-Control", "public, max-age=31536000, immutable");
      res.send(cached.buffer);
      return;
    }

    const media = await prisma.media_file.findUnique({
      where: { filename },
      select: {
        mime_type: true,
        size_bytes: true,
        data: true,
      },
    });

    if (!media) {
      next();
      return;
    }

    const buffer = Buffer.from(media.data);
    setCachedMedia(filename, {
      mimeType: media.mime_type,
      sizeBytes: media.size_bytes,
      buffer,
    });

    res.setHeader("Content-Type", media.mime_type);
    res.setHeader("Content-Length", String(media.size_bytes));
    res.setHeader("Cache-Control", "public, max-age=31536000, immutable");
    res.send(buffer);
  } catch (error) {
    next(error);
  }
});
