import type { Metadata } from 'next';

import { content } from '@/content';
import { SITE_NAME, canonicalUrl } from '@/content/site';
import { type Locale, alternates, localePath } from '@/i18n/locale';

/**
 * Les métadonnées d’une page : titre, description, canonique, équivalents
 * et carte de partage.
 *
 * TOUTE PAGE PASSE ICI. Next remplace `openGraph` en bloc, sans le fusionner
 * avec celui de la mise en page : une page qui ne le déclarait pas annonçait
 * l’adresse et le titre de l’accueil à chaque partage.
 */
export function pageMetadata(
  locale: Locale,
  path: string,
  {
    title,
    description,
    absolute = false,
    article,
  }: {
    title: string;
    description: string;
    /** Le titre porte déjà la marque : ne pas la répéter. */
    absolute?: boolean;
    article?: { published: string; updated?: string };
  },
): Metadata {
  const common = {
    locale: content(locale).pages.chrome.ogLocale,
    siteName: SITE_NAME,
    title,
    description,
    url: canonicalUrl(localePath(locale, path)),
    images: [{ url: '/opengraph-image.png', width: 1200, height: 630 }],
  };

  return {
    title: absolute ? { absolute: title } : title,
    description,
    alternates: alternates(locale, path),
    openGraph: article
      ? {
          ...common,
          type: 'article',
          publishedTime: article.published,
          modifiedTime: article.updated ?? article.published,
        }
      : { ...common, type: 'website' },
    twitter: {
      card: 'summary_large_image',
      title,
      description,
      images: ['/opengraph-image.png'],
    },
  };
}
