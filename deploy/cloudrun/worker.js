// Cloudflare Worker in front of the Cloud Run service.
//
// Replaces the Cloudflare Tunnel: a tunnel needs a process running beside the
// app, and a service that scales to zero has none while it sleeps, so the
// domain would 530. A Worker forwards each request to Cloud Run, which wakes it.
//
// Routes: coastalpatrol.app/*  and  station.coastalpatrol.app/*
// ORIGIN is the Cloud Run service URL. An ORIGIN variable on the Worker overrides it.
//
// The public hostname keeps the tunnel's ALLOWLIST (deploy/cloudflared-config.yml):
// only the demo page, its live feed, tiles, crops, frames and static assets.
// Everything else 404s here, so upload, model and database endpoints are not
// on the public name. The station hostname passes everything through.

const DEFAULT_ORIGIN = "https://coastal-patrol-990667092263.asia-southeast1.run.app";
const PUBLIC_HOST = "coastalpatrol.app";
const PUBLIC_ALLOW = /^\/(api\/(demo|live|tiles|crops|frames)(\/.*)?|static\/.*)?$/;

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const host = url.hostname.toLowerCase();

    if (host === PUBLIC_HOST && !PUBLIC_ALLOW.test(url.pathname)) {
      return new Response("Not found", { status: 404 });
    }

    const origin = new URL((env && env.ORIGIN) || DEFAULT_ORIGIN);
    const target = new URL(url.pathname + url.search, origin);

    const headers = new Headers(request.headers);
    headers.set("X-Forwarded-Host", host);
    headers.set("X-Forwarded-Proto", "https");

    const init = {
      method: request.method,
      headers,
      redirect: "manual",
    };
    if (request.method !== "GET" && request.method !== "HEAD") {
      init.body = request.body;
    }
    return fetch(target.toString(), init);
  },
};
