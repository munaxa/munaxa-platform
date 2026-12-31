'use client';

import { useEffect, useMemo, useRef, useState } from 'react';
import NumberFlow, { type Format } from '@number-flow/react';

/**
 * A figure that rolls into place (owner, 31 Dec 2026: NumberFlow for the number cards, kept in the
 * shared kit). The first time it scrolls into view the digits roll up from 0; after that, a new
 * `value` rolls only the digits that change.
 *
 * Progressive: the server HTML (and any page without the NumberFlow element, such as a test DOM)
 * gets the plain formatted value, so it is never blank. Under prefers-reduced-motion it shows the
 * value at once and never rolls. Digits are Western (1, 2, 3)
 * in every language, as Munaxa's cards show them.
 */
export function CountUp({
  value,
  decimals = 0,
  durationMs,
  prefix = '',
  suffix = '',
  separator = ',',
  locales = 'en-GB',
  className,
}: {
  value: number;
  decimals?: number;
  /** How long one roll takes. Leave out for NumberFlow's own timing. */
  durationMs?: number;
  prefix?: string;
  suffix?: string;
  /** ',' groups thousands (the default); '' turns grouping off. */
  separator?: ',' | '';
  /** Number format. Keep the default unless a page needs another digit set. */
  locales?: Intl.LocalesArgument;
  className?: string;
}) {
  const ref = useRef<HTMLSpanElement | null>(null);
  const [shown, setShown] = useState(value);
  const [seen, setSeen] = useState(false);
  const [rolls, setRolls] = useState(false);
  const format = useMemo<Format>(
    () => ({
      minimumFractionDigits: decimals,
      maximumFractionDigits: decimals,
      useGrouping: separator === ',',
    }),
    [decimals, separator],
  );

  // NumberFlow only where its custom element is registered (a browser). Elsewhere it cannot update.
  useEffect(() => {
    setRolls(typeof customElements !== 'undefined' && !!customElements.get('number-flow-react'));
  }, []);

  // Roll up from 0 the first time the figure scrolls into view.
  useEffect(() => {
    const node = ref.current;
    if (!node || seen || !rolls) return;
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      setSeen(true);
      return;
    }
    setShown(0);
    const io = new IntersectionObserver(
      (entries) => {
        if (!entries.some((entry) => entry.isIntersecting)) return;
        io.disconnect();
        requestAnimationFrame(() => setSeen(true));
      },
      { threshold: 0.4 },
    );
    io.observe(node);
    return () => io.disconnect();
  }, [seen, rolls]);

  useEffect(() => {
    if (seen) setShown(value);
  }, [seen, value]);

  if (!rolls) {
    return (
      <span ref={ref} className={className}>
        {prefix}
        {new Intl.NumberFormat(locales, format).format(value)}
        {suffix}
      </span>
    );
  }

  return (
    <span ref={ref} className={className}>
      <NumberFlow
        value={shown}
        animated={seen}
        locales={locales}
        format={format}
        {...(prefix ? { prefix } : {})}
        {...(suffix ? { suffix } : {})}
        {...(durationMs === undefined
          ? {}
          : { spinTiming: { duration: durationMs, easing: 'cubic-bezier(0.16, 1, 0.3, 1)' } })}
      />
    </span>
  );
}
