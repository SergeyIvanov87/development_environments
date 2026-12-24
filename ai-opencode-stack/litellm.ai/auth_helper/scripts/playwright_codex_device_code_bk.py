import html
import os
import tempfile
from playwright.sync_api import sync_playwright

URL = os.environ.get("DEVICE_URL", "https://auth.openai.com/codex/device")
CODE = os.environ.get("DEVICE_CODE", "").strip()
PROFILE_DIR = os.environ.get("PLAYWRIGHT_PROFILE_DIR", "/app/.config/litellm/chatgpt/pw-profile")


def write_code_page(code: str) -> str:
    safe_code = html.escape(code or "(no DEVICE_CODE set)")
    content = f"""<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <title>index.html</title>
  <style>
    body {{ font-family: system-ui, sans-serif; padding: 2rem; background: #111; color: #eee; }}
    .code {{ font-size: 2rem; font-family: monospace; padding: 0.75rem 1rem; background: #222; border-radius: 8px; display: inline-block; margin: 1rem 0; }}
    button {{ padding: 0.6rem 1rem; font-size: 1rem; cursor: pointer; }}
  </style>
</head>
<body>
  <h1>Codex Device Code</h1>
  <div id="code" class="code">{safe_code}</div><br />
  <button onclick="navigator.clipboard?.writeText(document.getElementById('code').textContent)">Copy code</button>
</body>
</html>"""
    path = os.path.join(tempfile.gettempdir(), "codex_device_code.html")
    with open(path, "w", encoding="utf-8") as f:
        f.write(content)
    return "file://" + path


with sync_playwright() as p:
    context = p.chromium.launch_persistent_context(
        user_data_dir=PROFILE_DIR,
        headless=False,
    )

    page = context.new_page()
    page.goto(URL, wait_until="domcontentloaded")

    code_page = context.new_page()
    code_page.goto(write_code_page(CODE), wait_until="domcontentloaded")
    code_page.evaluate("document.title = 'index.html'")

    print(f"Opened {URL} and code tab. Complete sign-in/approval in the browser, then press Enter to exit.")
    input()
    context.close()
