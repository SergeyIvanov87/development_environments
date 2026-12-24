"""Check the built-in extensions that code --list-extensions omits."""
import json
from pathlib import Path


def verify(root):
    product = json.loads((root / "product.json").read_text())
    copilot = "GitHub.copilot-chat"
    if product.get("defaultChatAgent", {}).get("chatExtensionId") != copilot:
        raise SystemExit("Code OSS does not register GitHub Copilot as its chat agent")
    if copilot not in product.get("trustedExtensionAuthAccess", {}).get("github", []):
        raise SystemExit("Code OSS lacks GitHub authentication access for Copilot")

    for folder, expected in (("copilot", copilot), ("github-authentication", "vscode.github-authentication")):
        directory = root / "extensions" / folder
        manifest = json.loads((directory / "package.json").read_text())
        if f"{manifest['publisher']}.{manifest['name']}" != expected:
            raise SystemExit(f"Expected {expected} in {directory}")
        entry = directory / manifest["main"]
        if not entry.is_file() and not entry.with_suffix(".js").is_file():
            raise SystemExit(f"Missing entry point for {expected} at {entry}")
        print(f"Built-in {expected}@{manifest['version']}")


if __name__ == "__main__":
    verify(Path("/usr/lib/code"))
