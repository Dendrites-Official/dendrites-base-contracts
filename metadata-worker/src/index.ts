import template1 from "./templates/1.json";
import template2 from "./templates/2.json";
import template3 from "./templates/3.json";
import template4 from "./templates/4.json";
import template5 from "./templates/5.json";
import template6 from "./templates/6.json";
import template7 from "./templates/7.json";

type TemplateJson = Record<string, unknown>;

export interface Env {
  RPC_URL: string;
  CONTRACT_ADDRESS: string;
  APPEND_TOKEN_ID_TO_NAME?: string;
  CORS_ORIGIN?: string;
}

const OWNER_OF_SELECTOR = "0x6352211e"; // ownerOf(uint256)
const TOKEN_TIER_SELECTOR = "0x649e705f"; // tokenTier(uint256)

const TEMPLATES: readonly TemplateJson[] = [
  template1,
  template2,
  template3,
  template4,
  template5,
  template6,
  template7,
] as const;

function jsonResponse(body: unknown, init: ResponseInit = {}, corsOrigin = "*") {
  const headers = new Headers(init.headers);
  headers.set("content-type", "application/json; charset=utf-8");
  headers.set("access-control-allow-origin", corsOrigin);
  headers.set("access-control-allow-methods", "GET, OPTIONS");
  headers.set("access-control-allow-headers", "content-type");
  headers.set("access-control-max-age", "86400");
  return new Response(JSON.stringify(body), { ...init, headers });
}

function emptyResponse(init: ResponseInit = {}, corsOrigin = "*") {
  const headers = new Headers(init.headers);
  headers.set("access-control-allow-origin", corsOrigin);
  headers.set("access-control-allow-methods", "GET, OPTIONS");
  headers.set("access-control-allow-headers", "content-type");
  headers.set("access-control-max-age", "86400");
  return new Response(null, { ...init, headers });
}

function encodeUint256(value: bigint): string {
  const hex = value.toString(16);
  return hex.padStart(64, "0");
}

function decodeAddressFromCallResult(resultHex: string): string {
  // result is 32 bytes, address is right-most 20 bytes.
  const h = resultHex.startsWith("0x") ? resultHex.slice(2) : resultHex;
  if (h.length < 64) throw new Error("bad eth_call result");
  const addr = h.slice(24); // 12 bytes (24 hex chars) + 20 bytes address = 64
  return "0x" + addr;
}

function decodeUint8FromCallResult(resultHex: string): number {
  const h = resultHex.startsWith("0x") ? resultHex.slice(2) : resultHex;
  if (h.length < 64) throw new Error("bad eth_call result");
  const lastByteHex = h.slice(62, 64);
  return Number.parseInt(lastByteHex, 16);
}

async function ethCall(env: Env, to: string, data: string): Promise<string> {
  const payload = {
    jsonrpc: "2.0",
    id: 1,
    method: "eth_call",
    params: [{ to, data }, "latest"],
  };

  const res = await fetch(env.RPC_URL, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify(payload),
  });

  const json = (await res.json()) as {
    result?: string;
    error?: { code?: number; message?: string; data?: unknown };
  };

  if (!res.ok) {
    throw new Error(`RPC HTTP ${res.status}`);
  }
  if (json.error) {
    // includes revert / execution error
    const msg = json.error.message ?? "RPC error";
    throw new Error(msg);
  }
  if (!json.result || typeof json.result !== "string") {
    throw new Error("RPC missing result");
  }

  return json.result;
}

function isLikelyRevertError(err: unknown): boolean {
  const msg = err instanceof Error ? err.message : String(err);
  // Common node/client messages for reverted eth_call
  return /revert|execution reverted|CALL_EXCEPTION/i.test(msg);
}

function normalizeAddress(addr: string): string {
  return addr.trim();
}

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    const corsOrigin = env.CORS_ORIGIN && env.CORS_ORIGIN.length > 0 ? env.CORS_ORIGIN : "*";

    if (request.method === "OPTIONS") {
      return emptyResponse({ status: 204 }, corsOrigin);
    }

    const url = new URL(request.url);

    // GET /season0_v2/:tokenId
    const match = url.pathname.match(/^\/season0_v2\/(\d+)$/);
    if (!match) {
      return jsonResponse({ error: "not found" }, { status: 404 }, corsOrigin);
    }

    if (request.method !== "GET") {
      return jsonResponse({ error: "method not allowed" }, { status: 405 }, corsOrigin);
    }

    const tokenIdStr = match[1];
    let tokenId: bigint;
    try {
      tokenId = BigInt(tokenIdStr);
    } catch {
      return jsonResponse({ error: "invalid tokenId" }, { status: 400 }, corsOrigin);
    }

    if (tokenId <= 0n) {
      return jsonResponse({ error: "invalid tokenId" }, { status: 400 }, corsOrigin);
    }

    const contract = normalizeAddress(env.CONTRACT_ADDRESS);
    if (!env.RPC_URL || !contract) {
      return jsonResponse({ error: "server misconfigured" }, { status: 500 }, corsOrigin);
    }

    const append = (env.APPEND_TOKEN_ID_TO_NAME ?? "false").toLowerCase() === "true";

    const edgeCache = caches.default;

    // Edge cache: cache the final JSON by tokenId for 1 hour.
    // Cache key includes contract + append flag so config changes do not serve stale data.
    const cacheUrl = new URL(request.url);
    cacheUrl.searchParams.set("__contract", contract.toLowerCase());
    cacheUrl.searchParams.set("__append", append ? "1" : "0");
    const cacheKey = new Request(cacheUrl.toString(), { method: "GET" });

    const cached = await edgeCache.match(cacheKey);
    if (cached) {
      return cached;
    }

    const tokenIdArg = encodeUint256(tokenId);

    // 1) ownerOf(tokenId) to check existence. If it reverts => 404.
    try {
      const ownerData = OWNER_OF_SELECTOR + tokenIdArg;
      const ownerRes = await ethCall(env, contract, ownerData);
      void decodeAddressFromCallResult(ownerRes);
    } catch (err) {
      // Only return 404 when the contract indicates nonexistence (revert).
      // If the RPC is down/rate-limited, return 502 instead of masking it as 404.
      if (!isLikelyRevertError(err)) {
        return jsonResponse({ error: "rpc failure" }, { status: 502 }, corsOrigin);
      }

      const notFound = jsonResponse(
        { error: "not found" },
        {
          status: 404,
          headers: {
            // Cache 404 briefly to reduce repeated RPC misses,
            // but avoid long-lived negative caching in case a token is minted later.
            "cache-control": "public, max-age=60",
          },
        },
        corsOrigin
      );
      ctx.waitUntil(edgeCache.put(cacheKey, notFound.clone()));
      return notFound;
    }

    // 2) tokenTier(tokenId)
    let tier: number;
    try {
      const tierData = TOKEN_TIER_SELECTOR + tokenIdArg;
      const tierRes = await ethCall(env, contract, tierData);
      tier = decodeUint8FromCallResult(tierRes);
    } catch {
      return jsonResponse({ error: "tier lookup failed" }, { status: 502 }, corsOrigin);
    }

    if (tier < 0 || tier > 6) {
      return jsonResponse({ error: "invalid tier" }, { status: 502 }, corsOrigin);
    }

    const template = structuredClone(TEMPLATES[tier]);
    if (append && typeof template.name === "string") {
      template.name = `${template.name} #${tokenIdStr}`;
    }

    const ok = jsonResponse(
      template,
      {
        status: 200,
        headers: {
          "cache-control": "public, max-age=3600",
        },
      },
      corsOrigin
    );

    ctx.waitUntil(edgeCache.put(cacheKey, ok.clone()));
    return ok;
  },
};
