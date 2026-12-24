/**
 * Image link cleanup for imported catalogue rows.
 *
 * The kikidrop workbook links many images with an `.avif` name and uses
 * `image-placeholder.svg` for products without a photo. Tested on the Android
 * phone: the `.avif` links serve JPEG/WebP/PNG bytes and display fine, but the
 * SVG placeholder cannot be decoded (the Android decoder logs "Format is not
 * supported"). So the import drops only the SVG links and keeps the rest; the
 * app shows its own fallback icon when a link is null.
 */

/** True when [url] points at an SVG file the phone image decoder cannot show. */
export function isUnsupportedImageUrl(url: string): boolean {
  const value = (url ?? '').trim();
  if (value.length === 0) return false;
  const path = value.split(/[?#]/)[0].toLowerCase();
  return path.endsWith('.svg');
}

/**
 * Returns a link the app can show, or null when the link must be dropped.
 *
 * - Non-http values and empty strings become null (unchanged behaviour).
 * - `.svg` links become null.
 * - Every other link is kept as is (AVIF links included: they display fine).
 */
export function sanitizeImageUrl(raw: string | null | undefined): string | null {
  const value = (raw ?? '').trim();
  if (!/^https?:\/\//i.test(value)) return null;
  if (isUnsupportedImageUrl(value)) return null;
  return value;
}
