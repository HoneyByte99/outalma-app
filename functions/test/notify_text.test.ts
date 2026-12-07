// Regression 2026-12-06: notification texts shipped without accents and with
// plain spaces before French punctuation, which lock screens wrapped alone.

import {
  frenchSpacing,
  reasonClause,
  messagePreview,
  messageNotification,
  MESSAGE_PREVIEW_MAX,
} from '../src/notify';

describe('messagePreview', () => {
  it('shows the text itself, on one line', () => {
    expect(messagePreview({ type: 'text', text: '  Bonjour,\n\nje serai là  à 10h ' })).toBe('Bonjour, je serai là à 10h');
  });

  it('names a photo or a voice message instead of an empty body', () => {
    expect(messagePreview({ type: 'image' })).toBe('📷 Photo');
    expect(messagePreview({ type: 'voice' })).toBe('🎤 Message vocal');
  });

  it('falls back when there is nothing to show', () => {
    expect(messagePreview({ type: 'text', text: '   ' })).toBe('Nouveau message');
    expect(messagePreview({})).toBe('Nouveau message');
    expect(messagePreview({ type: 'text', text: 'secret', deleted: true })).toBe('Nouveau message');
  });

  it('cuts a long message on a word, with an ellipsis', () => {
    const long = 'mot '.repeat(80).trim();
    const out = messagePreview({ type: 'text', text: long });
    expect(out.length).toBeLessThanOrEqual(MESSAGE_PREVIEW_MAX + 1);
    expect(out.endsWith('mot…')).toBe(true);
  });

  it('cuts a message without spaces at the limit', () => {
    const out = messagePreview({ type: 'text', text: 'x'.repeat(300) });
    expect(out).toBe('x'.repeat(MESSAGE_PREVIEW_MAX) + '…');
  });

  it('never cuts an emoji in half', () => {
    const out = messagePreview({ type: 'text', text: '😀'.repeat(200) });
    expect(out).toBe('😀'.repeat(MESSAGE_PREVIEW_MAX) + '…');
  });
});

describe('messageNotification', () => {
  it('titles the notification with the sender, like a messaging app', () => {
    expect(messageNotification({ type: 'text', text: 'Salut' }, 'Awa Diop')).toEqual({ title: 'Awa Diop', body: 'Salut' });
  });

  it('keeps a title when the sender has no name', () => {
    expect(messageNotification({ type: 'image' }, null)).toEqual({ title: 'Nouveau message', body: '📷 Photo' });
  });
});

const NBSP = ' ';
const NNBSP = ' ';

describe('frenchSpacing', () => {
  it('binds a colon to the word before it', () => {
    expect(frenchSpacing('Rappel : prestation demain')).toBe(`Rappel${NBSP}: prestation demain`);
  });

  it('puts a narrow no-break space before ! ? ;', () => {
    expect(frenchSpacing('Comment ça va ? Bien !')).toBe(`Comment ça va${NNBSP}? Bien${NNBSP}!`);
    expect(frenchSpacing('un ; deux')).toBe(`un${NNBSP}; deux`);
  });

  it('pads guillemets with no-break spaces, even when written tight', () => {
    expect(frenchSpacing('«Ménage» est en ligne')).toBe(`«${NBSP}Ménage${NBSP}» est en ligne`);
    expect(frenchSpacing('« Ménage » est en ligne')).toBe(`«${NBSP}Ménage${NBSP}» est en ligne`);
  });

  it('leaves times, links and text already spaced untouched', () => {
    const text = `Prévue à 14:00, voir https://outalma.app${NBSP}: ok`;
    expect(frenchSpacing(text)).toBe(text);
    expect(frenchSpacing(frenchSpacing('Bien !'))).toBe(`Bien${NNBSP}!`);
  });
});

describe('reasonClause', () => {
  it('drops the final stop so the sentence can go on', () => {
    expect(reasonClause(' Photos floues. ')).toBe('Photos floues');
    expect(reasonClause('Photos floues')).toBe('Photos floues');
  });
});
