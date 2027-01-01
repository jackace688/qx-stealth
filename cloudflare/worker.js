// Cloudflare Worker: 反向代理到 GitHub Pages
// https://ikun-god.ccwu.cc/  ->  https://jackace688.github.io/qx-stealth/
const ORIGIN = "https://jackace688.github.io";
const BASE_PATH = "/qx-stealth";

export default {
  async fetch(request) {
    const url = new URL(request.url);
    const target = new URL(ORIGIN);

    let path = url.pathname === "/" ? "/" : url.pathname;
    if (path === BASE_PATH || path.startsWith(BASE_PATH + "/")) {
      target.pathname = path;
    } else {
      target.pathname = BASE_PATH + path;
    }
    target.search = url.search;

    const method = request.method;
    const init = {
      method,
      headers: request.headers,
      redirect: "manual",
    };
    if (method !== "GET" && method !== "HEAD") {
      init.body = request.body;
    }

    const upstream = await fetch(target.toString(), init);
    const headers = new Headers(upstream.headers);
    headers.delete("set-cookie");
    // 开发阶段强制浏览器每次重新验证，避免旧版 index.js / index.pck 缓存造成"修了却还看到旧画面"。
    headers.set("Cache-Control", "no-cache, must-revalidate");

    // 把返回给浏览器的重定向改写到本站路径，避免暴露 github.io 地址
    const location = headers.get("location");
    if (location) {
      try {
        const u = new URL(location, ORIGIN);
        if (u.origin === ORIGIN && (u.pathname === BASE_PATH || u.pathname.startsWith(BASE_PATH + "/"))) {
          headers.set("location", (u.pathname.slice(BASE_PATH.length) || "/") + u.search);
        }
      } catch (_) {
        // 保留原 Location
      }
    }

    return new Response(upstream.body, {
      status: upstream.status,
      statusText: upstream.statusText,
      headers,
    });
  },
};
