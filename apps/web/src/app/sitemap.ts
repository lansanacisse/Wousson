import type { MetadataRoute } from 'next';

import { content } from '@/content';
import { canonicalUrl } from '@/content/site';
import { LOCALES, localePath } from '@/i18n/locale';

// Sans serveur, ce fichier est produit une fois a la construction.
// Next l’exige explicitement en export statique.
export const dynamic = 'force-static';

/**
 * Plan du site.
 *
 * IL SE DÉDUIT DU CONTENU. Ajouter une rubrique d’aide ou un parcours de
 * guide l’inscrit ici sans qu’on y pense : une liste tenue à la main
 * finit toujours par mentir.
 *
 * `/informations-legales` y figure depuis que l’éditeur est identifié.
 * Elle porte une priorité basse : on la cherche, on ne tombe pas dessus.
 *
 * `lastModified` ne figure que là où une vraie date existe. Mise à la date
 * de construction partout, elle disait à chaque publication que tout avait
 * changé, et un moteur cesse alors de la croire.
 *
 * CHAQUE PAGE EXISTE DANS LES DEUX LANGUES (ADR-022), et chaque entrée
 * annonce son équivalent. Les slugs étant communs, le contenu français
 * suffit à lister les chemins ; `content/index.ts` garantit que l’anglais
 * a les mêmes.
 */
export default function sitemap(): MetadataRoute.Sitemap {
  const fr = content('fr');

  const paths: {
    path: string;
    priority: number;
    changeFrequency: 'monthly' | 'yearly';
    lastModified?: string;
  }[] = [
    { path: '/', priority: 1, changeFrequency: 'monthly' },
    { path: '/fonctionnalites', priority: 0.9, changeFrequency: 'monthly' },
    { path: '/tarifs', priority: 0.9, changeFrequency: 'monthly' },
    { path: '/a-propos', priority: 0.7, changeFrequency: 'monthly' },
    { path: '/contact', priority: 0.6, changeFrequency: 'monthly' },
    { path: '/blog', priority: 0.7, changeFrequency: 'monthly' },
    { path: '/centre-aide', priority: 0.8, changeFrequency: 'monthly' },
    { path: '/guide', priority: 0.8, changeFrequency: 'monthly' },
    ...fr.legalDocuments.map((doc) => ({
      path: `/informations-legales/${doc.slug}`,
      priority: 0.2,
      changeFrequency: 'yearly' as const,
      lastModified: doc.updated,
    })),
    ...fr.featurePages.map((page) => ({
      path: `/fonctionnalites/${page.slug}`,
      priority: 0.8,
      changeFrequency: 'monthly' as const,
    })),
    ...fr.helpCategories.map((category) => ({
      path: `/centre-aide/${category.slug}`,
      priority: 0.6,
      changeFrequency: 'monthly' as const,
    })),
    ...fr.blogArticles.map((article) => ({
      path: `/blog/${article.slug}`,
      priority: 0.6,
      changeFrequency: 'yearly' as const,
      lastModified: article.updated ?? article.published,
    })),
    ...fr.guideJourneys.map((journey) => ({
      path: `/guide/${journey.slug}`,
      priority: 0.6,
      changeFrequency: 'monthly' as const,
    })),
  ];

  return paths.flatMap(({ path, priority, changeFrequency, lastModified }) =>
    LOCALES.map((locale) => ({
      url: canonicalUrl(localePath(locale, path)),
      ...(lastModified ? { lastModified } : {}),
      changeFrequency,
      priority,
      alternates: {
        languages: {
          ...Object.fromEntries(
            LOCALES.map((other) => [
              other,
              canonicalUrl(localePath(other, path)),
            ]),
          ),
          'x-default': canonicalUrl(localePath('fr', path)),
        },
      },
    })),
  );
}
