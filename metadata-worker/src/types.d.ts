declare module "*.json" {
  const value: any;
  export default value;
}

declare global {
  // Cloudflare Workers provides `caches.default` (a Cache instance).
  // Some TypeScript lib definitions only model `caches` as CacheStorage.
  interface CacheStorage {
    readonly default: Cache;
  }
}

export {};
