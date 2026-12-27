import { existsSync } from "node:fs";
import { readFile } from "node:fs/promises";
import { join, resolve } from "node:path";
import { getCollection } from "astro:content";

const assetsDir = resolve("user-guides/user-guide-assets");

export async function getStaticPaths() {
  const guides = await getCollection("userGuides", ({ data }) => data.inApp);
  const assets = new Set();
  for (const guide of guides) {
    for (const asset of guide.data.inAppAssets) {
      if (existsSync(join(assetsDir, asset))) {
        assets.add(asset);
      }
    }
  }
  return Array.from(assets, (path) => ({ params: { path } }));
}

export async function GET({ params }) {
  return new Response(await readFile(join(assetsDir, params.path)));
}
