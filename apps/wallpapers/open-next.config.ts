import { defineCloudflareConfig } from "@opennextjs/cloudflare";

// No incremental cache: the one page reads Neon on each visit, so the app
// needs no R2 or KV storage and fits Cloudflare's free plan.
export default defineCloudflareConfig({});
