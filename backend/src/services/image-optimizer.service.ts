import sharp from "sharp";

export type ImagePreset = "general" | "avatar";

export interface OptimizedImageResult {
  buffer: Buffer;
  mimeType: string;
  extension: string;
  sizeBytes: number;
  width: number | null;
  height: number | null;
  optimized: boolean;
}

const PRESET_CONFIG: Record<ImagePreset, { maxDimension: number; quality: number }> = {
  general: { maxDimension: 1280, quality: 80 },
  avatar: { maxDimension: 512, quality: 78 },
};

const FALLBACK_EXTENSIONS: Record<string, string> = {
  "image/jpeg": ".jpg",
  "image/png": ".png",
  "image/webp": ".webp",
};

/**
 * Optimizes an uploaded image buffer into a lightweight WebP asset while preserving sharpness.
 * Falls back to the original buffer when input bytes cannot be decoded (e.g. synthetic test payloads).
 */
export const optimizeImageBuffer = async (
  inputBuffer: Buffer,
  originalMimeType: string,
  preset: ImagePreset = "general",
): Promise<OptimizedImageResult> => {
  const { maxDimension, quality } = PRESET_CONFIG[preset];

  try {
    const { data, info } = await sharp(inputBuffer, { failOn: "error" })
      .rotate()
      .resize({
        width: maxDimension,
        height: maxDimension,
        fit: "inside",
        withoutEnlargement: true,
      })
      .webp({ quality, effort: 4 })
      .toBuffer({ resolveWithObject: true });

    return {
      buffer: data,
      mimeType: "image/webp",
      extension: ".webp",
      sizeBytes: info.size,
      width: info.width,
      height: info.height,
      optimized: true,
    };
  } catch {
    return {
      buffer: inputBuffer,
      mimeType: originalMimeType,
      extension: FALLBACK_EXTENSIONS[originalMimeType] ?? ".jpg",
      sizeBytes: inputBuffer.length,
      width: null,
      height: null,
      optimized: false,
    };
  }
};
