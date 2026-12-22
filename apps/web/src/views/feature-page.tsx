import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import { Breadcrumb } from '@/components/breadcrumb';
import { pageMetadata } from '@/components/metadata';
import {
  ActionLink,
  Faq,
  IconList,
  PageHeader,
  PagerNav,
  Screenshot,
  Section,
  SectionHeading,
} from '@/components/ui';
import {
  content,
  findBlogArticle,
  findFeaturePage,
  findGuideJourney,
} from '@/content';
import { FEATURE_PAGE_LINKS } from '@/content/feature-pages';
import { screenOf } from '@/content/screens';
import { PRICE } from '@/content/site';
import { type Locale, localePath } from '@/i18n/locale';

export function featurePageParams(locale: Locale) {
  return content(locale).featurePages.map((page) => ({ page: page.slug }));
}

export function featurePageMetadata(locale: Locale, slug: string): Metadata {
  const c = content(locale);
  const page = findFeaturePage(c, slug);

  if (!page) {
    return { title: c.pages.featurePage.notFound };
  }

  return pageMetadata(locale, `/fonctionnalites/${page.slug}`, page.meta);
}

const PROSE = 'mt-4 text-lg leading-relaxed text-pretty text-blue-primary/80';

/**
 * Une page de fonctionnalité (ADR-066) : le problème de l’éleveur, ce que
 * Wousson y répond, un exemple, les questions, puis où continuer.
 */
export function FeatureDetailPage({
  locale,
  slug,
}: {
  locale: Locale;
  slug: string;
}) {
  const c = content(locale);
  const t = c.pages.featurePage;
  const l = (path: string) => localePath(locale, path);
  const page = findFeaturePage(c, slug);
  const links = FEATURE_PAGE_LINKS[slug];

  if (!page || !links) {
    notFound();
  }

  const screen = links.screen ? screenOf(links.screen, locale) : undefined;
  const related = [
    ...links.guides.flatMap((item) => {
      const journey = findGuideJourney(c, item);
      return journey
        ? [
            {
              href: l(`/guide/${journey.slug}`),
              hint: c.pages.chrome.inGuide,
              title: journey.title,
            },
          ]
        : [];
    }),
    ...links.articles.flatMap((item) => {
      const article = findBlogArticle(c, item);
      return article
        ? [
            {
              href: l(`/blog/${article.slug}`),
              hint: t.inBlog,
              title: article.title,
            },
          ]
        : [];
    }),
    ...links.pages.flatMap((item) => {
      const other = findFeaturePage(c, item);
      return other
        ? [
            {
              href: l(`/fonctionnalites/${other.slug}`),
              hint: t.alsoSee,
              title: other.name,
            },
          ]
        : [];
    }),
  ];

  return (
    <>
      <PageHeader
        title={page.title}
        lead={page.lead}
        before={
          <Breadcrumb
            label={c.pages.chrome.breadcrumb}
            items={[
              { href: l('/fonctionnalites'), label: t.breadcrumb },
              { href: l(`/fonctionnalites/${page.slug}`), label: page.name },
            ]}
          />
        }
      >
        <div className="mt-8 flex flex-wrap gap-3">
          <ActionLink href={c.trialUrl}>
            {c.pages.chrome.ctaTry(PRICE.trialDays)}
          </ActionLink>
          <ActionLink href={l('/tarifs')} variant="secondary">
            {c.pages.home.seePricing}
          </ActionLink>
        </div>
      </PageHeader>

      <Section>
        <div className="max-w-3xl">
          <SectionHeading title={page.problemTitle} />
          {page.problem.map((paragraph) => (
            <p key={paragraph} className={PROSE}>
              {paragraph}
            </p>
          ))}
        </div>
      </Section>

      <Section divided>
        <SectionHeading title={page.solutionTitle} />
        <div className="mt-12">
          {screen ? <Screenshot src={screen.src} alt={screen.alt} /> : null}
          <IconList
            columns={2}
            headingLevel="h3"
            items={page.solution.map((item) => ({
              ...item,
              icon: 'checkCircle',
            }))}
          />
        </div>
      </Section>

      <Section divided>
        <div className="max-w-3xl">
          <SectionHeading title={page.exampleTitle} />
          {page.example.map((paragraph) => (
            <p key={paragraph} className={PROSE}>
              {paragraph}
            </p>
          ))}
        </div>
      </Section>

      <Section divided>
        <SectionHeading title={t.faqTitle} />
        <div className="mt-10">
          <Faq items={page.faq} />
        </div>
      </Section>

      <Section divided>
        <SectionHeading
          title={t.ctaTitle}
          lead={c.pages.home.ctaBody(PRICE.trialDays)}
        />
        <div className="mt-8 flex flex-wrap gap-3">
          <ActionLink href={c.trialUrl}>
            {c.pages.chrome.ctaTry(PRICE.trialDays)}
          </ActionLink>
          <ActionLink href={c.whatsappUrl} variant="secondary" external>
            {c.pages.home.ctaWhatsapp}
          </ActionLink>
        </div>

        <PagerNav label={t.goFurther} links={related} />
      </Section>
    </>
  );
}
