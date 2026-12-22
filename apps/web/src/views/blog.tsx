import type { Metadata } from 'next';
import Link from 'next/link';
import { notFound } from 'next/navigation';

import { Breadcrumb } from '@/components/breadcrumb';
import { IconMark, blogIcon } from '@/components/icon';
import {
  ActionLink,
  DataTable,
  LinkCard,
  PageHeader,
  PagerNav,
  Section,
} from '@/components/ui';
import { JsonLd, articleNode } from '@/components/json-ld';
import { pageMetadata } from '@/components/metadata';
import { content, findBlogArticle, findFeaturePage } from '@/content';
import { type Locale, localePath } from '@/i18n/locale';

export function blogMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.blog;
  return pageMetadata(locale, '/blog', {
    title: t.meta.title,
    description: t.meta.description,
  });
}

/** « 27 septembre 2026 », « 27 September 2026 ». */
function formatDate(iso: string, dateLocale: string): string {
  return new Intl.DateTimeFormat(dateLocale, {
    day: 'numeric',
    month: 'long',
    year: 'numeric',
    timeZone: 'UTC',
  }).format(new Date(`${iso}T00:00:00Z`));
}

export function BlogPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.blog;

  return (
    <>
      <PageHeader title={t.title} lead={t.lead} />

      <Section>
        <ul className="grid gap-6 md:grid-cols-3">
          {c.blogArticles.map((article) => (
            <LinkCard
              key={article.slug}
              href={localePath(locale, `/blog/${article.slug}`)}
              icon={<IconMark name={blogIcon(article.slug)} />}
              title={article.title}
              description={article.summary}
              meta={formatDate(article.published, t.dateLocale)}
            />
          ))}
        </ul>
      </Section>
    </>
  );
}

/** Les articles publiés. Les mêmes dans les deux langues. */
export function blogArticleParams(locale: Locale) {
  return content(locale).blogArticles.map((article) => ({
    article: article.slug,
  }));
}

export function blogArticleMetadata(locale: Locale, slug: string): Metadata {
  const c = content(locale);
  const article = findBlogArticle(c, slug);

  if (!article) {
    return { title: c.pages.blog.notFound };
  }

  return pageMetadata(locale, `/blog/${article.slug}`, {
    title: article.metaTitle ?? article.title,
    description: article.summary,
    article: { published: article.published, updated: article.updated },
  });
}

export function BlogArticlePage({
  locale,
  slug,
}: {
  locale: Locale;
  slug: string;
}) {
  const c = content(locale);
  const t = c.pages.blog;
  const l = (path: string) => localePath(locale, path);
  const article = findBlogArticle(c, slug);

  if (!article) {
    notFound();
  }

  const feature = findFeaturePage(c, article.feature);
  // Trois lectures, le même sujet d’abord : la liste entière est sur /blog.
  const others = c.blogArticles.filter((item) => item.slug !== article.slug);
  const next = [
    ...others.filter((item) => item.feature === article.feature),
    ...others.filter((item) => item.feature !== article.feature),
  ].slice(0, 3);

  return (
    <>
      <JsonLd nodes={[articleNode(locale, article)]} />
      <PageHeader
        title={article.title}
        lead={article.summary}
        before={
          <Breadcrumb
            label={c.pages.chrome.breadcrumb}
            items={[
              { href: l('/blog'), label: 'Blog' },
              { href: l(`/blog/${article.slug}`), label: article.title },
            ]}
          />
        }
      >
        <p className="mt-4 text-sm text-blue-primary/80">
          {t.published(formatDate(article.published, t.dateLocale))}
          {article.updated
            ? `, ${t.updated(formatDate(article.updated, t.dateLocale))}`
            : null}
        </p>
      </PageHeader>

      <Section>
        <article className="max-w-3xl space-y-10">
          {article.sections.map((section, index) => (
            <section key={section.title ?? index}>
              {section.title ? (
                <h2 className="text-2xl font-bold tracking-tight text-balance">
                  {section.title}
                </h2>
              ) : null}
              {section.body.map((paragraph) => (
                <p
                  key={paragraph}
                  className={`${section.title ? 'mt-4' : ''} text-lg leading-relaxed text-pretty text-blue-primary/80`}
                >
                  {paragraph}
                </p>
              ))}
              {section.list ? (
                <ul className="mt-4 list-disc space-y-2 pl-6 text-lg leading-relaxed text-blue-primary/80">
                  {section.list.map((item) => (
                    <li key={item}>{item}</li>
                  ))}
                </ul>
              ) : null}
              {section.table ? <DataTable {...section.table} /> : null}
              {section.link ? (
                <p className="mt-4">
                  <Link
                    href={l(section.link.href)}
                    className="font-medium underline underline-offset-4 hover:no-underline"
                  >
                    {section.link.label}
                  </Link>
                </p>
              ) : null}
            </section>
          ))}
          {article.sources ? (
            <section>
              <h2 className="text-lg font-bold">{t.sources}</h2>
              <ul className="mt-3 space-y-2 text-sm leading-relaxed">
                {article.sources.map((source) => (
                  <li key={source.href}>
                    <a
                      href={source.href}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="underline underline-offset-4 hover:no-underline"
                    >
                      {source.label}
                    </a>
                  </li>
                ))}
              </ul>
            </section>
          ) : null}
        </article>

        <div className="mt-14 flex flex-wrap gap-3">
          <ActionLink href={c.trialUrl}>{c.pages.chrome.tryWousson}</ActionLink>
          {feature ? (
            <ActionLink
              href={l(`/fonctionnalites/${feature.slug}`)}
              variant="secondary"
            >
              {feature.name}
            </ActionLink>
          ) : null}
        </div>

        <PagerNav
          label={t.nextReads}
          links={next.map((item) => ({
            href: l(`/blog/${item.slug}`),
            hint: t.nextReads,
            title: item.title,
          }))}
        />
      </Section>
    </>
  );
}
