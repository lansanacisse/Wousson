import { content } from '@/content';
import type { BlogArticle } from '@/content/blog';
import { PUBLISHER } from '@/content/legal';
import { APP_URL, PRICE, SITE_NAME, canonicalUrl } from '@/content/site';
import { type Locale, localePath } from '@/i18n/locale';

/**
 * Données structurées (schema.org), ADR-066.
 *
 * ELLES RÉPÈTENT CE QUE LA PAGE AFFICHE, RIEN DE PLUS. Ni note, ni avis, ni
 * nombre de clients : aucun n’existe. Le prix vient de `PRICE`, comme celui
 * de la page Tarifs.
 */
const ORGANIZATION_ID = `${canonicalUrl('/')}#organization`;
const WEBSITE_ID = `${canonicalUrl('/')}#website`;
const SOFTWARE_ID = `${canonicalUrl('/')}#software`;

type Node = Readonly<Record<string, unknown>>;

export function JsonLd({ nodes }: { nodes: readonly Node[] }) {
  const json = JSON.stringify({
    '@context': 'https://schema.org',
    '@graph': nodes,
  });
  return (
    <script
      type="application/ld+json"
      // `<` échappé : un texte ne peut pas fermer la balise.
      dangerouslySetInnerHTML={{ __html: json.replace(/</g, '\\u003c') }}
    />
  );
}

export function organizationNode(): Node {
  return {
    '@type': 'Organization',
    '@id': ORGANIZATION_ID,
    name: PUBLISHER.name,
    brand: { '@type': 'Brand', name: SITE_NAME },
    url: canonicalUrl('/'),
    logo: new URL('/apple-icon.png', canonicalUrl('/')).toString(),
    email: PUBLISHER.email,
    contactPoint: {
      '@type': 'ContactPoint',
      contactType: 'customer support',
      telephone: PUBLISHER.whatsapp,
      email: PUBLISHER.email,
      availableLanguage: ['fr', 'en'],
    },
  };
}

export function websiteNode(): Node {
  return {
    '@type': 'WebSite',
    '@id': WEBSITE_ID,
    name: SITE_NAME,
    url: canonicalUrl('/'),
    inLanguage: ['fr', 'en'],
    publisher: { '@id': ORGANIZATION_ID },
  };
}

export function softwareNode(locale: Locale): Node {
  const c = content(locale);
  return {
    '@type': 'SoftwareApplication',
    '@id': SOFTWARE_ID,
    name: SITE_NAME,
    description: c.pages.home.meta.description,
    applicationCategory: 'BusinessApplication',
    operatingSystem: 'Web',
    url: canonicalUrl(localePath(locale, '/')),
    installUrl: APP_URL,
    inLanguage: ['fr', 'en'],
    featureList: c.featureGroups.map((group) => group.title),
    publisher: { '@id': ORGANIZATION_ID },
    offers: {
      '@type': 'Offer',
      url: canonicalUrl(localePath(locale, '/tarifs')),
      price: PRICE.amount,
      priceCurrency: 'EUR',
      priceSpecification: {
        '@type': 'UnitPriceSpecification',
        price: PRICE.amount,
        priceCurrency: 'EUR',
        valueAddedTaxIncluded: false,
        billingDuration: 1,
        unitCode: 'MON',
      },
    },
  };
}

export function articleNode(locale: Locale, article: BlogArticle): Node {
  const url = canonicalUrl(localePath(locale, `/blog/${article.slug}`));
  const organization = organizationNode();
  return {
    '@type': 'BlogPosting',
    '@id': `${url}#article`,
    mainEntityOfPage: url,
    headline: article.title,
    description: article.summary,
    inLanguage: locale,
    datePublished: article.published,
    dateModified: article.updated ?? article.published,
    image: new URL('/opengraph-image.png', canonicalUrl('/')).toString(),
    author: organization,
    publisher: organization,
  };
}

/** Le fil d’Ariane affiché, dans le même ordre. */
export function breadcrumbNode(
  items: readonly { href: string; label: string }[],
): Node {
  return {
    '@type': 'BreadcrumbList',
    itemListElement: items.map((item, index) => ({
      '@type': 'ListItem',
      position: index + 1,
      name: item.label,
      item: canonicalUrl(item.href),
    })),
  };
}
