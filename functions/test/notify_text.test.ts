// Regression 2026-12-06: notification texts shipped without accents and with
// plain spaces before French punctuation, which lock screens wrapped alone.

import { frenchSpacing, reasonClause } from '../src/notify';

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
