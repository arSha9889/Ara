import { paletteThemes } from '../src/theme/theme';

describe('seasonal palette isolation', () => {
  it('keeps the dark winter palette independent from the main green palette', () => {
    expect(paletteThemes.newYear.dark.canvas).toBe('#111416');
    expect(paletteThemes.newYear.dark.borderInteractive).toBe('#B99E60');
    expect(paletteThemes.newYear.dark.accent).toBe('#4DB887');
    expect(paletteThemes.green.dark.canvas).toBe('#121614');
    expect(paletteThemes.green.dark.borderInteractive).toBe('#607364');
  });
});
