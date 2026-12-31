import { describe, expect, it } from 'vitest';
import { render } from '@testing-library/react';
import { renderToStaticMarkup } from 'react-dom/server';

import { CountUp } from './count-up.js';

/**
 * `CountUp` rolls with NumberFlow only where its custom element is registered. On the server and
 * in a test DOM it is the plain formatted figure, so the value is always there to read and a
 * re-render never reaches an element that cannot update (31 Dec 2026, Docs' a11y suite).
 */
describe('CountUp', () => {
  it('puts the plain formatted figure in the server HTML', () => {
    const html = renderToStaticMarkup(<CountUp value={18420.5} decimals={3} suffix=" JOD" />);
    expect(html).toContain('18,420.500 JOD');
    expect(html).not.toContain('number-flow');
  });

  it('turns grouping off with an empty separator', () => {
    expect(renderToStaticMarkup(<CountUp value={1234} separator="" />)).toContain('>1234<');
  });

  it('shows the figure and survives a new value where NumberFlow is not registered', () => {
    const { container, rerender } = render(<CountUp value={12} suffix="%" />);
    expect(container.textContent).toBe('12%');
    rerender(<CountUp value={1250} />);
    expect(container.textContent).toBe('1,250');
  });
});
