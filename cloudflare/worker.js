// Cloudflare Worker: 反向代理到 GitHub Pages
// https://ikun-god.ccwu.cc/  ->  https://jackace688.github.io/qx-stealth/
//
// 缓存策略（2027-01-02 起）：
// - 入口 HTML 每次向源站校验（Cache-Control: no-cache），保证部署后立即生效；
// - Worker 按 HTML 正文哈希把引擎的 index.js / index.wasm / index.pck 重写为
//   index.v-<hash>.js|wasm|pck，这些带版本号的资源返回一年 immutable 长缓存；
// - 每次构建内容变化时版本号随之变化，浏览器会直接复用旧版本缓存而不会下载错文件。

const ORIGIN = "https://jackace688.github.io";
const BASE_PATH = "/qx-stealth";

const VERSIONED_ASSET_PATTERN = /^(.*\/)?index\.v-([0-9a-f]{8,})\.(js|wasm|pck)$/;
const IMMUTABLE_CACHE = "public, max-age=31536000, immutable";
const REVALIDATE_CACHE = "no-cache, must-revalidate";

function resolveAppPath(pathname) {
  if (pathname === BASE_PATH || pathname === BASE_PATH + "/") {
    return "/";
  }
  if (pathname.startsWith(BASE_PATH + "/")) {
    return pathname.slice(BASE_PATH.length);
  }
  return pathname;
}

function resolveUpstreamPath(pathname) {
  let appPath = resolveAppPath(pathname);
  const match = appPath.match(VERSIONED_ASSET_PATTERN);
  if (match) {
    appPath = `${match[1] || "/"}index.${match[3]}`;
  }
  return BASE_PATH + appPath;
}

function isHtmlPath(upstreamPath) {
  return upstreamPath === BASE_PATH + "/" || upstreamPath === BASE_PATH + "/index.html";
}

function versionedAssetPath(upstreamPath, version, extension) {
  const directory = upstreamPath.slice(0, upstreamPath.lastIndexOf("/") + 1);
  return `${directory}index.v-${version}.${extension}`;
}

function rewriteHtml(html, version) {
  return html
    .replace(/(<script[^>]*\bsrc=["'])index\.js(["'])/gi, `$1index.v-${version}.js$2`)
    .replace(/"executable"\s*:\s*"index"/g, `"executable":"index.v-${version}"`)
    .replace(/"index\.pck"/g, `"index.v-${version}.pck"`)
    .replace(/"index\.wasm"/g, `"index.v-${version}.wasm"`);
}

async function computeVersion(text) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  const bytes = new Uint8Array(digest).slice(0, 8);
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

function rewriteLocation(location, origin) {
  try {
    const target = new URL(location, origin);
    if (target.origin === origin && (target.pathname === BASE_PATH || target.pathname.startsWith(BASE_PATH + "/"))) {
      return (target.pathname.slice(BASE_PATH.length) || "/") + target.search;
    }
  } catch (_) {
    // fall through and keep the original Location
  }
  return location;
}

export default {
  async fetch(request) {
    const url = new URL(request.url);
    const upstreamPath = resolveUpstreamPath(url.pathname);
    const versionedAsset = VERSIONED_ASSET_PATTERN.test(url.pathname);
    const target = new URL(ORIGIN);
    target.pathname = upstreamPath;
    target.search = url.search;

    const method = request.method;
    const forwardedHeaders = new Headers(request.headers);
    // 入口 HTML 不把条件请求传给源站：Worker 需要正文来计算版本号，
    // 随后用自己生成的强 ETag 判断客户端缓存是否仍然有效。
    if (!versionedAsset && isHtmlPath(upstreamPath)) {
      forwardedHeaders.delete("if-none-match");
      forwardedHeaders.delete("if-modified-since");
    }

    const init = {
      method,
      headers: forwardedHeaders,
      redirect: "manual",
    };
    if (method !== "GET" && method !== "HEAD") {
      init.body = request.body;
    }

    const upstream = await fetch(target.toString(), init);
    const headers = new Headers(upstream.headers);
    headers.delete("set-cookie");

    const location = headers.get("location");
    if (location) {
      headers.set("location", rewriteLocation(location, ORIGIN));
    }

    const contentType = headers.get("content-type") || "";
    const isHtmlResponse = contentType.includes("text/html");
    const isSuccessfulHtml = isHtmlPath(upstreamPath) && isHtmlResponse && upstream.status === 200 && method === "GET";

    if (isSuccessfulHtml) {
      const html = await upstream.text();
      const version = await computeVersion(html);
      const etag = `"${version}"`;
      headers.set("Cache-Control", REVALIDATE_CACHE);
      headers.set("ETag", etag);
      headers.delete("content-length");
      headers.delete("content-encoding");

      const ifNoneMatch = request.headers.get("if-none-match") || "";
      if (ifNoneMatch.split(",").some((value) => value.trim() === etag || value.trim() === `W/${etag}`)) {
        return new Response(null, { status: 304, statusText: "Not Modified", headers });
      }

      const body = rewriteHtml(html, version);
      return new Response(body, {
        status: 200,
        statusText: upstream.statusText,
        headers,
      });
    }

    if (versionedAsset && method === "GET" && upstream.status === 200) {
      headers.set("Cache-Control", IMMUTABLE_CACHE);
    } else {
      headers.set("Cache-Control", REVALIDATE_CACHE);
      headers.delete("etag");
    }

    return new Response(method === "HEAD" ? null : upstream.body, {
      status: upstream.status,
      statusText: upstream.statusText,
      headers,
    });
  },
};
