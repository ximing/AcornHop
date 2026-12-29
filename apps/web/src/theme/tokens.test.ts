import assert from 'node:assert/strict';
import test from 'node:test';
import { theme } from './tokens';

function luminance(color: string) {
  const [r, g, b] = color.match(/[\da-f]{2}/gi)!.map((hex) => {
    const c = parseInt(hex, 16) / 255;
    return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

test('login labels and button text remain legible on both themes', () => {
  for (const t of Object.values(theme)) {
    for (const [text, background] of [
      [t.onAuthPrimary, t.authPrimary],
      [t.textSecondary, t.bgAuth],
      [t.textMuted, t.bgSurface],
      [t.textMuted, t.bgAuth],
      [t.accent, t.authSecondary],
    ]) {
      const a = luminance(text);
      const b = luminance(background);
      const contrast = (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
      assert.ok(contrast >= 4.5, `${text} on ${background} has contrast ${contrast}`);
    }
  }
});

test('mint login fill is separate from links and dark surfaces are neutral', () => {
  assert.equal(theme.light.authPrimary, '#A4EECB');
  assert.notEqual(theme.light.authPrimary, theme.light.accent);
  const t = theme.dark;
  for (const color of [
    t.bgAuth,
    t.bgPrimary,
    t.bgSidebar,
    t.bgSurface,
    t.bgElevated,
    t.borderSubtle,
  ]) {
    assert.match(color, /^#([\da-f]{2})\1\1$/i);
  }
});
