import type { Metadata } from 'next';
import Link from 'next/link';

import { IconMark, domainIcon } from '@/components/icon';
import {
  ActionLink,
  PageHeader,
  Section,
  SectionHeading,
} from '@/components/ui';
import { pageMetadata } from '@/components/metadata';
import { content, featurePageOf } from '@/content';
import { PRICE } from '@/content/site';
import { type Locale, localePath } from '@/i18n/locale';

export function featuresMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.features;
  return pageMetadata(locale, '/fonctionnalites', {
    title: t.meta.title,
    description: t.meta.description,
  });
}

/**
 * Les six domaines sur une seule page : une icône, un titre, une phrase, et
 * le lien vers la page qui le détaille (ADR-066).
 *
 * Chaque bloc porte l’ancre de son domaine.
 */
export function FeaturesPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.features;
  const l = (path: string) => localePath(locale, path);

  return (
    <>
      <PageHeader title={t.title} lead={t.lead} />

      <Section>
        <ul className="grid gap-x-12 gap-y-14 md:grid-cols-2 lg:grid-cols-3">
          {c.featureGroups.map((group) => (
            <li
              key={group.slug}
              id={group.slug}
              className="group appear scroll-mt-24"
            >
              <IconMark name={domainIcon(group.slug)} />
              <h2 className="mt-4 text-2xl font-bold tracking-tight text-balance">
                {group.title}
              </h2>
              <p className="mt-3 leading-relaxed text-pretty text-blue-primary/80">
                {group.intro}
              </p>
              <Link
                href={l(
                  `/fonctionnalites/${featurePageOf(c, group.slug).slug}`,
                )}
                className="mt-3 inline-flex min-h-11 items-center font-bold underline decoration-2 underline-offset-8 hover:underline-offset-4"
              >
                {featurePageOf(c, group.slug).name}
              </Link>
            </li>
          ))}
        </ul>
      </Section>

      <Section divided>
        <SectionHeading title={t.moreTitle} lead={t.moreLead} />
        <div className="mt-8 flex flex-wrap gap-3">
          <ActionLink href={c.trialUrl}>
            {c.pages.chrome.ctaTry(PRICE.trialDays)}
          </ActionLink>
          <ActionLink
            href={l('/fonctionnalites/plusieurs-fermes-avicoles')}
            variant="secondary"
          >
            {t.moreLink}
          </ActionLink>
        </div>
      </Section>
    </>
  );
}
