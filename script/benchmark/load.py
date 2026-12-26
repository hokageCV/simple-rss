"""Closed-loop HTTP client for bin/benchmark. Uses only the Python standard library."""

import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from http.client import HTTPConnection, HTTPException
import json
import math
import os
import re
from threading import Event
from time import perf_counter
from urllib.parse import urlencode, urlsplit


ARTICLE_ID = re.compile(rb'\bid="article_\d+"')


def request(connection, path, *, cookie="", form=None):
    headers = {"Accept": "text/html", "Cookie": cookie}
    if form is None:
        connection.request("GET", path, headers=headers)
    else:
        headers["Content-Type"] = "application/x-www-form-urlencoded"
        headers["Origin"] = f"https://127.0.0.1:{connection.port}"
        connection.request("POST", path, urlencode(form), headers)
    response = connection.getresponse()
    return response, response.read()


def page_error(response, body):
    if response.status != 200:
        return f"HTTP {response.status}"
    if not response.headers.get("Content-Type", "").startswith("text/html"):
        return "unexpected content type"
    if (b"Recent Articles" not in body or b"Synthetic RSS article #1<" not in body
            or len(ARTICLE_ID.findall(body)) != 50
            or b'id="articles_after_' not in body):
        return "unexpected article page"
    return None


def get_session(port):
    connection = HTTPConnection("127.0.0.1", port, timeout=10)
    try:
        response, _ = request(connection, "/")
        if response.status != 302 or urlsplit(response.headers.get("Location", "")).path != "/session/new":
            raise RuntimeError(f"Expected anonymous GET / to redirect to sign-in, got HTTP {response.status}")
        response, body = request(connection, "/session/new")
        token = re.search(rb'<meta name="csrf-token" content="([^"]+)"', body)
        csrf_cookie = "; ".join(value.split(";", 1)[0] for value in response.headers.get_all("Set-Cookie", []))
        if response.status != 200 or token is None or not csrf_cookie:
            raise RuntimeError(f"Could not load the sign-in form, got HTTP {response.status}")
        response, _ = request(connection, "/session", cookie=csrf_cookie, form={
            "authenticity_token": token[1].decode("ascii"),
            "email_address": "reader@example.invalid",
            "password": os.environ["BENCHMARK_PASSWORD"],
        })
        cookie = next((value.split(";", 1)[0] for value in response.headers.get_all("Set-Cookie", [])
                       if value.startswith("session_id=")), None)
        if response.status != 302 or not cookie:
            raise RuntimeError(f"Sign-in did not issue a session cookie, got HTTP {response.status}")
        response, body = request(connection, "/", cookie=cookie)
        error = page_error(response, body)
        if error:
            raise RuntimeError(f"Authenticated GET / validation failed: {error}")
        excluded_titles = (b"Synthetic RSS article #2<", b"Synthetic RSS article #19<", b"Synthetic RSS article #21<")
        if any(title in body for title in excluded_titles):
            raise RuntimeError("Authenticated GET / included a read, paused-feed or other user's article")
        print(f"Validated anonymous redirect and authenticated GET /: 50 articles, next cursor, {len(body)} bytes.")
        return cookie
    finally:
        connection.close()


def run_stage(port, cookie, concurrency, seconds):
    start = Event()

    def worker():
        connection = HTTPConnection("127.0.0.1", port, timeout=10)
        latencies = []
        errors = Counter()
        start.wait()
        try:
            while (before := perf_counter()) < deadline:
                try:
                    response, body = request(connection, "/", cookie=cookie)
                    elapsed_ms = (perf_counter() - before) * 1000
                    error = page_error(response, body)
                    if error:
                        errors[error] += 1
                    else:
                        latencies.append(elapsed_ms)
                except (OSError, HTTPException) as error:
                    errors[type(error).__name__] += 1
                    connection.close()
        finally:
            connection.close()
        return latencies, errors

    with ThreadPoolExecutor(max_workers=concurrency) as pool:
        futures = [pool.submit(worker) for _ in range(concurrency)]
        started_at = perf_counter()
        deadline = started_at + seconds
        start.set()
        latencies = []
        errors = Counter()
        for future in futures:
            samples, failures = future.result()
            latencies.extend(samples)
            errors.update(failures)
        elapsed = perf_counter() - started_at

    return elapsed, sorted(latencies), errors


def snapshot(port):
    connection = HTTPConnection("127.0.0.1", port, timeout=5)
    try:
        response, body = request(connection, "/__profile")
        if response.status != 200:
            raise RuntimeError("Profiler unavailable")
        return json.loads(body)
    finally:
        connection.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seconds", type=float, default=15, help="seconds per measured stage (default: 15)")
    parser.add_argument("--warmup", type=float, default=5, help="seconds to warm up with one client (default: 5)")
    parser.add_argument("--concurrency", type=int, nargs="+", default=[1, 2, 4, 8, 16, 32])
    args = parser.parse_args()
    if (not math.isfinite(args.seconds) or args.seconds <= 0
            or not math.isfinite(args.warmup) or args.warmup < 0
            or args.concurrency != sorted(set(args.concurrency)) or args.concurrency[0] < 1):
        parser.error("use positive stage duration, nonnegative warmup and strictly increasing positive concurrency")

    port = int(os.environ["BENCHMARK_PORT"])
    cookie = get_session(port)
    if args.warmup:
        _, samples, errors = run_stage(port, cookie, 1, args.warmup)
        print(f"Warmup ({args.warmup:g}s): {len(samples)} valid, errors: {dict(errors)}")
        if errors or not samples:
            return 1

    profile = os.environ.get("BENCHMARK_PROFILE") == "1"
    header = "clients,seconds,requests,valid,errors,error_pct,valid_rps,p50_ms,p95_ms,p99_ms,max_ms,error_types"
    counters = ["rack_ms", "queries", "sql_ms", "cpu_ms", "objects", "gc_ms"]
    if profile:
        header += ",mean_client_ms," + ",".join(counters) + ",cpu_pct,rss_mib"
    print(header)
    failed = False
    for concurrency in args.concurrency:
        if profile:
            before = snapshot(port)
        elapsed, samples, errors = run_stage(port, cookie, concurrency, args.seconds)
        error_count = sum(errors.values())
        requests = len(samples) + error_count
        percentiles = [f"{samples[math.ceil(len(samples) * p) - 1]:.1f}" if samples else ""
                       for p in (0.50, 0.95, 0.99, 1.00)]
        error_types = "; ".join(f"{kind}={count}" for kind, count in errors.items())
        row = [concurrency, f"{elapsed:.2f}", requests, len(samples), error_count,
               f"{100 * error_count / max(requests, 1):.2f}", f"{len(samples) / elapsed:.2f}",
               *percentiles, error_types]
        if profile:
            after = snapshot(port)
            row.append(round(sum(samples) / len(samples), 2) if samples else "")
            row.extend(round((after[key] - before[key]) / requests, 2) if requests else "" for key in counters)
            row.extend([round((after["cpu_ms"] - before["cpu_ms"]) / elapsed / 10, 1), round(after["rss_mib"], 1)])
        print(",".join(map(str, row)))
        failed |= bool(errors) or not samples
    return int(failed)


if __name__ == "__main__":
    raise SystemExit(main())
