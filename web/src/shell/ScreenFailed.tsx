// A screen that failed as it was drawn (PLAN's S36c; SPEC, Accessibility and language), in the shell, whose ways on stay,
// in place of the router's own page for it, which has no heading, no words and no style: its heading takes the focus,
// which what failed has dropped, and the alert says what to do.
import { Link } from '@tanstack/react-router';
import { useEffect, useRef } from 'react';
import { copy } from '../copy';
import { takeHeadingFocus } from './headingFocus';
import { useDocumentTitle } from './useDocumentTitle';

export function ScreenFailed() {
  const heading = useRef<HTMLHeadingElement>(null);
  useDocumentTitle(copy.screenFailed.title);
  useEffect(() => takeHeadingFocus(heading.current), []);
  return (
    <section className="screen">
      <h1 ref={heading} tabIndex={-1}>
        {copy.screenFailed.title}
      </h1>
      <p className="error" role="alert">
        {copy.screenFailed.body}
      </p>
      <p>
        <Link to="/browse">{copy.notFound.toBrowse}</Link>
      </p>
    </section>
  );
}
