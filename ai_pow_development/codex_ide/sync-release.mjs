// Run in the AUR checkout before makepkg evaluates its source and checksum arrays.
import { readFileSync, writeFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import assert from 'node:assert/strict';

function fromMirror(path) {
  return execFileSync('git', ['-C', 'codex-desktop-linux', 'show', 'refs/heads/main:' + path]);
}

// Use the same verifier and signing key as install.sh from the build's Git mirror.
writeFileSync('verify.cjs', fromMirror('scripts/lib/upstream-linux-package.js'));
writeFileSync('key.base64', fromMirror('assets/openai-codex-linux-repository-key.gpg.base64'));
const { default: verifier } = await import('./verify.cjs');
const release = await verifier.resolveOfficialPackage({
  architecture: 'amd64', metadataOnly: true, outputDir: 'apt',
  metadataPath: 'release.json', keyBase64Path: 'key.base64',
});
const { version, sha256, repositoryPath } = release;
assert.equal(release.signatureVerification, 'verified');
assert.match(version, /^\d+\.\d+\.\d+$/);
assert.match(sha256, /^[a-f0-9]{64}$/);
assert.equal(repositoryPath, `pool/main/c/chatgpt/chatgpt_${version}_amd64.deb`);

const old = JSON.parse(fromMirror('nix/upstream-linux-packages.json'));
let recipe = readFileSync('PKGBUILD', 'utf8');
function replaceOnce(before, after) {
  assert.equal(recipe.split(before).length, 2, 'Unexpected PKGBUILD layout: ' + before);
  recipe = recipe.replace(before, () => after);
}
replaceOnce('_appver=' + old.version, '_appver=' + version);
replaceOnce('pkgver=' + old.version, 'pkgver=' + version);
replaceOnce(old.amd64.sha256, sha256);

// This AUR recipe only builds x86_64. Install its manifest before prepare() checks it.
const sri = 'sha256-' + Buffer.from(sha256, 'hex').toString('base64');
const manifest = { version, amd64: { repositoryPath, sha256, sri } };
writeFileSync('pins.json', JSON.stringify(manifest, null, 2) + '\n');
replaceOnce('    local pinned_version pinned_sha',
  '    cp "$startdir/pins.json" nix/upstream-linux-packages.json || return 1\n' +
  '    local pinned_version pinned_sha');
writeFileSync('PKGBUILD', recipe);
console.log('Using signed stable release', version, sha256);
