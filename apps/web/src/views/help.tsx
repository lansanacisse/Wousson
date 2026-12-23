import type { Metadata } from 'next';
import { notFound } from 'next/navigation';

import { Breadcrumb } from '@/components/breadcrumb';
import { IconMark, helpIcon } from '@/components/icon';
import {
  ActionLink,
  Faq,
  LinkCard,
  PageHeader,
  PagerNav,
  Section,
  SectionHeading,
  Screenshot,
} from '@/components/ui';
import { pageMetadata } from '@/components/metadata';
import { content, findHelpCategory } from '@/content';
import { helpScreen } from '@/content/screens';
import { type Locale, localePath } from '@/i18n/locale';

export function helpMetadata(locale: Locale): Metadata {
  const t = content(locale).pages.help;
  return pageMetadata(locale, '/centre-aide', {
    title: t.meta.title,
    description: t.meta.description,
  });
}

export function HelpPage({ locale }: { locale: Locale }) {
  const c = content(locale);
  const t = c.pages.help;
  const articleCount = c.helpCategories.reduce(
    (total, category) => total + category.articles.length,
    0,
  );

  return (
    <>
      <PageHeader title={t.title} lead={t.lead(articleCount)} />

      <Section>
        {/*
          Pas de champ de recherche : il exigerait du JavaScript et un index,
          pour parcourir dix catégories qu’un œil balaie plus vite. La
          recherche du navigateur suffit sur une page de détail.
        */}
        <ul className="grid gap-6 sm:grid-cols-2">
          {c.helpCategories.map((category) => (
            <LinkCard
              key={category.slug}
              href={localePath(locale, `/centre-aide/${category.slug}`)}
              icon={<IconMark name={helpIcon(category.slug)} />}
              title={category.title}
              description={category.summary}
              meta={t.answers(category.articles.length)}
            />
          ))}
        </ul>
      </Section>

      <Section divided>
        <SectionHeading title={t.notFoundTitle} lead={t.notFoundLead} />
        <div className="mt-8 flex flex-wrap gap-3">
          <ActionLink href={c.whatsappUrl} variant="secondary" external>
            {c.pages.chrome.footerWhatsapp}
          </ActionLink>
        </div>
      </Section>
    </>
  );
}

/**
 * Les dix catégories sont connues à la compilation.
 *
 * Le site est donc entièrement statique : aucune requête au chargement,
 * ce qui compte sur une connexion mobile lente.
 */
export function helpCategoryParams(locale: Locale) {
  return content(locale).helpCategories.map((category) => ({
    categorie: category.slug,
  }));
}

export function helpCategoryMetadata(locale: Locale, slug: string): Metadata {
  const c = content(locale);
  const category = findHelpCategory(c, slug);

  if (!category) {
    return { title: c.pages.help.notFound };
  }

  return pageMetadata(locale, `/centre-aide/${category.slug}`, {
    title: category.title,
    description: category.summary,
  });
}

export function HelpCategoryPage({
  locale,
  slug,
}: {
  locale: Locale;
  slug: string;
}) {
  const c = content(locale);
  const t = c.pages.help;
  const l = (path: string) => localePath(locale, path);
  const category = findHelpCategory(c, slug);

  if (!category) {
    notFound();
  }

  const screen = helpScreen(category.slug, locale);

  return (
    <>
      <PageHeader
        title={category.title}
        lead={category.summary}
        before={
          <Breadcrumb
            label={c.pages.chrome.breadcrumb}
            items={[
              { href: l('/centre-aide'), label: t.title },
              {
                href: l(`/centre-aide/${category.slug}`),
                label: category.title,
              },
            ]}
          />
        }
      />

      <Section>
        {screen ? <Screenshot src={screen.src} alt={screen.alt} /> : null}
        <Faq
          items={category.articles.map((article) => ({
            id: article.slug,
            question: article.question,
            answer: article.answer,
          }))}
        />

        {/* Une liste ordonnée : le numéro se lit à voix haute comme à l’œil. */}
        {category.howTo?.map((howTo) => (
          <section
            key={howTo.slug}
            id={howTo.slug}
            className="mt-16 max-w-3xl scroll-mt-24"
          >
            <h2 className="text-2xl font-bold tracking-tight text-balance">
              {howTo.title}
            </h2>
            <ol className="mt-6 space-y-8">
              {howTo.steps.map((step, index) => (
                <li key={step.title} className="flex gap-4">
                  <span
                    aria-hidden="true"
                    className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-blue-primary text-sm font-bold text-surface"
                  >
                    {index + 1}
                  </span>
                  <div>
                    <h3 className="text-lg font-bold">{step.title}</h3>
                    <div className="mt-2 space-y-3 leading-relaxed text-blue-primary/80">
                      {step.body.map((paragraph) => (
                        <p key={paragraph}>{paragraph}</p>
                      ))}
                    </div>
                  </div>
                </li>
              ))}
            </ol>
          </section>
        ))}

        <PagerNav
          label={t.title}
          links={[{ href: l('/centre-aide'), title: t.allCategories }]}
        />
      </Section>
    </>
  );
}
