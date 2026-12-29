export function copyText(text: string): Promise<void> {
  if (navigator.clipboard?.writeText) {
    return navigator.clipboard.writeText(text);
  }
  const textarea = document.createElement('textarea');
  textarea.value = text;
  textarea.setAttribute('readonly', '');
  textarea.style.position = 'fixed';
  textarea.style.opacity = '0';
  document.body.appendChild(textarea);
  textarea.focus();
  textarea.select();
  const ok = document.execCommand('copy');
  document.body.removeChild(textarea);
  if (!ok) return Promise.reject(new Error('copy failed'));
  return Promise.resolve();
}

export function copyTextFromPromise(getText: () => Promise<string>): Promise<void> {
  if (typeof ClipboardItem !== 'undefined' && navigator.clipboard?.write) {
    try {
      const blobPromise = getText().then((text) => new Blob([text], { type: 'text/plain' }));
      return navigator.clipboard
        .write([new ClipboardItem({ 'text/plain': blobPromise })])
        .catch(() => getText().then((text) => copyText(text)));
    } catch {
      return getText().then((text) => copyText(text));
    }
  }
  return getText().then((text) => copyText(text));
}
