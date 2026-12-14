import { neon } from "@neondatabase/serverless";

/** One hearted wallpaper: links and details only, never the file. */
export type Heart = {
  id: string;
  page_url: string;
  image_url: string;
  thumb_url: string;
  thumb_small: string | null;
  width: number | null;
  height: number | null;
  purity: string | null;
  category: string | null;
  colors: string[];
  tags: string[];
  uploader: string | null;
  hearted_at: string;
};

/**
 * The heart list, newest first, read fresh on every visit (one small query;
 * a new heart shows at once, and no cache storage is needed on Cloudflare's
 * free plan). x00-wall-sync writes it to Neon from the laptop; without
 * DATABASE_URL (local dev) it reads .data/hearts.json, which
 * `x00-wall-sync --json .data/hearts.json` writes (or HEARTS_JSON, for a sample).
 */
export async function getHearts(): Promise<Heart[]> {
  const url = process.env.DATABASE_URL;
  if (!url) {
    const { readFile } = await import("node:fs/promises");
    try {
      return JSON.parse(await readFile(process.env.HEARTS_JSON ?? ".data/hearts.json", "utf8")) as Heart[];
    } catch {
      return [];
    }
  }
  try {
    const sql = neon(url);
    const rows = await sql`
      select id, page_url, image_url, thumb_url, thumb_small, width, height,
             purity, category, colors, tags, uploader, hearted_at
      from hearts order by hearted_at desc`;
    return rows.map((r) => ({
      ...(r as Heart),
      hearted_at: new Date(r.hearted_at as string).toISOString(),
    }));
  } catch (error) {
    // No table yet (the first sync creates it) or the database is asleep.
    console.error("getHearts:", error);
    return [];
  }
}
